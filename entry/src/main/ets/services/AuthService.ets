import { JSON } from '@kit.ArkTS';
import {
  AccountDeletionRequest,
  AccountDeletionRequestBody,
  AccountDeletionRequestEnvelope,
  LoginEnvelope,
  UserEnvelope,
  WaveUser
} from '../models/AuthModels';
import { ApiClient, RawApiResponse } from './ApiClient';

export interface AuthResult {
  token: string;
  user: WaveUser;
}

export class AuthService {
  private readonly client: ApiClient;

  constructor(client: ApiClient) {
    this.client = client;
  }

  async login(username: string, password: string): Promise<AuthResult> {
    const body: string = `username=${encodeURIComponent(username)}&password=${encodeURIComponent(password)}`;
    const response: RawApiResponse = await this.client.postForm('/auth/login', body);
    const envelope: LoginEnvelope = JSON.parse(response.body) as LoginEnvelope;
    this.client.assertEnvelopeSuccess(
      response, envelope.ok, envelope.error, envelope.detail, '登录');
    if (!envelope.ok || !envelope.data || envelope.data.access_token.length === 0) {
      throw new Error(envelope.error ?? '登录失败：WAVE API 未返回访问令牌');
    }
    return {
      token: envelope.data.access_token,
      user: envelope.data.user
    };
  }

  async me(token: string): Promise<WaveUser> {
    const response: RawApiResponse = await this.client.get('/auth/me', token);
    const envelope: UserEnvelope = JSON.parse(response.body) as UserEnvelope;
    this.client.assertEnvelopeSuccess(
      response, envelope.ok, envelope.error, envelope.detail, '会话恢复');
    if (!envelope.data) {
      throw new Error('会话恢复接口未返回用户数据');
    }
    return envelope.data;
  }

  async createDeletionRequest(token: string): Promise<AccountDeletionRequest> {
    const body: AccountDeletionRequestBody = {
      confirmation: 'REQUEST ACCOUNT DELETION'
    };
    const response: RawApiResponse = await this.client.postJson(
      '/auth/me/deletion-requests', JSON.stringify(body), token);
    const envelope: AccountDeletionRequestEnvelope =
      JSON.parse(response.body) as AccountDeletionRequestEnvelope;
    this.client.assertEnvelopeSuccess(
      response, envelope.ok, envelope.error, envelope.detail, '提交账号与数据删除申请');
    if (!envelope.data) {
      throw new Error('删除申请接口未返回请求编号');
    }
    return envelope.data;
  }

  async latestDeletionRequest(token: string): Promise<AccountDeletionRequest | null> {
    const response: RawApiResponse = await this.client.get(
      '/auth/me/deletion-requests/latest', token);
    const envelope: AccountDeletionRequestEnvelope =
      JSON.parse(response.body) as AccountDeletionRequestEnvelope;
    this.client.assertEnvelopeSuccess(
      response, envelope.ok, envelope.error, envelope.detail, '查询账号与数据删除申请');
    return envelope.data ?? null;
  }
}
