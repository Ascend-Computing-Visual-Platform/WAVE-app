import { http } from '@kit.NetworkKit';
import { DEBUG } from 'BuildProfile';
import {
  CUSTOM_API_ADDRESS_ENABLED,
  DEFAULT_API_ADDRESS,
  DEMO_BUILD,
  RELEASE_API_PLACEHOLDER
} from '../config/MobileConfig';
import { DemoCloud, DemoResponse } from '../demo/DemoCloud';
import { SensitiveDataRedactor } from '../security/SensitiveDataRedactor';

export interface RawApiResponse {
  statusCode: number;
  body: string;
}

export class ApiClient {
  private apiBase: string;
  private activeRequests: Array<http.HttpRequest> = [];
  private unauthorizedHandler: (() => void) | null = null;

  constructor(apiBase: string) {
    this.apiBase = this.normalizeBase(apiBase);
  }

  setApiBase(apiBase: string): void {
    const normalized: string = this.normalizeBase(apiBase);
    if (!CUSTOM_API_ADDRESS_ENABLED && normalized !== this.normalizeBase(DEFAULT_API_ADDRESS)) {
      throw new Error('正式构建不允许切换 WAVE API 地址');
    }
    this.apiBase = normalized;
  }

  getApiBase(): string {
    return this.apiBase;
  }

  setUnauthorizedHandler(handler: (() => void) | null): void {
    this.unauthorizedHandler = handler;
  }

  assertEnvelopeSuccess(response: RawApiResponse, ok: boolean,
    error: string | undefined, detail: string | undefined, action: string): void {
    if (response.statusCode === 401) {
      throw new Error('会话已失效，请重新登录');
    }
    if (response.statusCode === 403) {
      throw new Error(detail ?? error ?? '当前账号无权执行此操作');
    }
    if (response.statusCode >= 200 && response.statusCode < 300 && ok) {
      return;
    }
    const serverMessage: string = detail ?? error ?? '';
    if (serverMessage.length > 0) {
      throw new Error(SensitiveDataRedactor.redact(serverMessage));
    }
    if (response.statusCode === 402) {
      throw new Error('余额不足或当前算力规格不可用');
    }
    if (response.statusCode === 404) {
      throw new Error(`${action}失败：目标不存在或已不可访问`);
    }
    if (response.statusCode === 409) {
      throw new Error(`${action}失败：当前状态或幂等键冲突`);
    }
    if (response.statusCode === 422) {
      throw new Error(`${action}失败：请求参数未通过校验`);
    }
    throw new Error(`${action}失败（HTTP ${response.statusCode}）`);
  }

  async get(path: string, token: string): Promise<RawApiResponse> {
    return this.request(path, http.RequestMethod.GET, '', token, 'application/json');
  }

  async postForm(path: string, formBody: string, token: string = ''): Promise<RawApiResponse> {
    return this.request(path, http.RequestMethod.POST, formBody, token, 'application/x-www-form-urlencoded');
  }

  async postJson(path: string, jsonBody: string, token: string): Promise<RawApiResponse> {
    return this.request(path, http.RequestMethod.POST, jsonBody, token, 'application/json');
  }

  async postJsonIdempotent(path: string, jsonBody: string, token: string,
    idempotencyKey: string): Promise<RawApiResponse> {
    return this.request(
      path, http.RequestMethod.POST, jsonBody, token, 'application/json', idempotencyKey);
  }

  async postMultipartImage(path: string, jpeg: ArrayBuffer, token: string,
    remoteFileName: string = 'wave-camera-frame.jpg'): Promise<RawApiResponse> {
    if (DEMO_BUILD) {
      return this.demoRequest('POST', path, '', '', remoteFileName);
    }
    this.requireAllowedTransport();
    const request: http.HttpRequest = http.createHttp();
    this.track(request);
    try {
      const parts: Array<http.MultiFormData> = [{
        name: 'file',
        contentType: 'image/jpeg',
        remoteFileName: remoteFileName,
        data: jpeg
      }];
      const response: http.HttpResponse = await request.request(`${this.apiBase}${path}`, {
        method: http.RequestMethod.POST,
        multiFormDataList: parts,
        expectDataType: http.HttpDataType.STRING,
        usingCache: false,
        connectTimeout: 15000,
        readTimeout: 30000,
        maxLimit: 20 * 1024 * 1024,
        header: {
          'Accept': 'application/json',
          'Authorization': `Bearer ${token}`
        }
      });
      if (typeof response.result !== 'string') {
        throw new Error('WAVE API 返回了非文本响应');
      }
      if (response.responseCode === 401 && this.unauthorizedHandler) {
        this.unauthorizedHandler();
      }
      return {
        statusCode: response.responseCode,
        body: response.result
      };
    } catch (error) {
      if (error instanceof Error) {
        throw error;
      }
      throw new Error('图片推理网络请求失败');
    } finally {
      this.untrack(request);
      request.destroy();
    }
  }


  private async request(path: string, method: http.RequestMethod, body: string,
    token: string, contentType: string, idempotencyKey: string = ''): Promise<RawApiResponse> {
    if (DEMO_BUILD) {
      return this.demoRequest(method === http.RequestMethod.GET ? 'GET' : 'POST',
        path, body, idempotencyKey, '');
    }
    this.requireAllowedTransport();
    const request: http.HttpRequest = http.createHttp();
    this.track(request);
    try {
      const response: http.HttpResponse = await request.request(`${this.apiBase}${path}`, {
        method: method,
        extraData: body,
        expectDataType: http.HttpDataType.STRING,
        usingCache: false,
        connectTimeout: 15000,
        readTimeout: 30000,
        header: {
          'Accept': 'application/json',
          'Content-Type': contentType,
          'Authorization': token.length > 0 ? `Bearer ${token}` : '',
          'Idempotency-Key': idempotencyKey
        }
      });
      if (typeof response.result !== 'string') {
        throw new Error('WAVE API 返回了非文本响应');
      }
      if (response.responseCode === 401 && this.unauthorizedHandler) {
        this.unauthorizedHandler();
      }
      return {
        statusCode: response.responseCode,
        body: response.result
      };
    } catch (error) {
      if (error instanceof Error) {
        throw error;
      }
      throw new Error('WAVE API 网络请求失败');
    } finally {
      this.untrack(request);
      request.destroy();
    }
  }

  /** 演示构建：由内置 DemoCloud 应答，并模拟网络往返耗时。 */
  private async demoRequest(method: string, path: string, body: string,
    idempotencyKey: string, fileName: string): Promise<RawApiResponse> {
    const reply: DemoResponse = DemoCloud.shared().handle(method, path, body, idempotencyKey, fileName);
    await new Promise<void>((resolve: () => void) => {
      setTimeout(() => {
        resolve();
      }, reply.delayMs);
    });
    if (reply.statusCode === 401 && this.unauthorizedHandler) {
      this.unauthorizedHandler();
    }
    return {
      statusCode: reply.statusCode,
      body: reply.body
    };
  }

  private normalizeBase(value: string): string {
    const trimmed: string = value.trim();
    if (!DEBUG && (trimmed.length === 0 || trimmed === RELEASE_API_PLACEHOLDER ||
      trimmed.startsWith('@param:'))) {
      throw new Error('正式构建缺少 RELEASE_API_BASE_URL');
    }
    const lower: string = trimmed.toLocaleLowerCase();
    if (!lower.startsWith('http://') && !lower.startsWith('https://')) {
      throw new Error('WAVE API 地址必须使用 http:// 或 https://');
    }
    if (trimmed.includes('@') || trimmed.includes('#') || trimmed.includes('?')) {
      throw new Error('WAVE API 地址不能包含凭据、fragment 或 query');
    }
    const normalized: string = trimmed.endsWith('/') ?
      trimmed.substring(0, trimmed.length - 1) : trimmed;
    if (!normalized.toLocaleLowerCase().endsWith('/api/v1')) {
      throw new Error('WAVE API 地址必须以 /api/v1 结尾');
    }
    return normalized;
  }

  private requireAllowedTransport(): void {
    if (!DEBUG && !this.apiBase.toLocaleLowerCase().startsWith('https://')) {
      throw new Error('正式构建只允许 HTTPS WAVE API 地址');
    }
  }

  cancelAll(): void {
    const pending: Array<http.HttpRequest> = this.activeRequests.slice();
    this.activeRequests = [];
    pending.forEach((request: http.HttpRequest) => {
      request.destroy();
    });
  }

  private track(request: http.HttpRequest): void {
    this.activeRequests.push(request);
  }

  private untrack(request: http.HttpRequest): void {
    const index: number = this.activeRequests.indexOf(request);
    if (index >= 0) {
      this.activeRequests.splice(index, 1);
    }
  }
}
