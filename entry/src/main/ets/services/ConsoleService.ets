import { JSON } from '@kit.ArkTS';
import {
  AccountEnvelope,
  ActivityEnvelope,
  ActivitySummary,
  BillingAccount,
  BillingLedgerEntry,
  ComputeQuote,
  ComputeProviderStatus,
  ComputeProviderStatusEnvelope,
  ComputeSku,
  DatasetListEnvelope,
  DatasetSummary,
  JobControlEnvelope,
  JobCheckpointsData,
  JobCheckpointsEnvelope,
  JobEnvelope,
  JobListEnvelope,
  JobLogData,
  JobLogEnvelope,
  JobResultData,
  JobResultEnvelope,
  LedgerEnvelope,
  MockGrantEnvelope,
  MockGrantData,
  ProjectListEnvelope,
  ProjectSummary,
  ProjectVersionListEnvelope,
  ProjectVersionSummary,
  QuoteEnvelope,
  SkuListEnvelope,
  TrainingJobSummary,
  TrainingAgentStatus,
  TrainingAgentStatusEnvelope,
  WorkspaceListEnvelope,
  WorkspaceSummary
} from '../models/ConsoleModels';
import { ModelListEnvelope, ModelSummary } from '../models/InferenceModels';
import { MobileTaskSpec } from '../models/JobCreationModels';
import { ApiClient, RawApiResponse } from './ApiClient';

interface ComputeQuoteRequest {
  task_spec: MobileTaskSpec;
  provider: string;
  chip: string;
  max_hours: number;
}

export class ConsoleService {
  private readonly client: ApiClient;

  constructor(client: ApiClient) {
    this.client = client;
  }

  async workspaces(token: string): Promise<Array<WorkspaceSummary>> {
    const response: RawApiResponse = await this.client.get('/workspaces/', token);
    const envelope: WorkspaceListEnvelope = JSON.parse(response.body) as WorkspaceListEnvelope;
    this.client.assertEnvelopeSuccess(response, envelope.ok, envelope.error, envelope.detail, '读取工作区');
    return envelope.data ?? [];
  }

  async projects(workspaceSlug: string, token: string): Promise<Array<ProjectSummary>> {
    const response: RawApiResponse = await this.client.get(
      `/workspaces/${encodeURIComponent(workspaceSlug)}/projects`, token);
    const envelope: ProjectListEnvelope = JSON.parse(response.body) as ProjectListEnvelope;
    this.client.assertEnvelopeSuccess(response, envelope.ok, envelope.error, envelope.detail, '读取项目');
    return envelope.data ?? [];
  }

  async jobs(token: string): Promise<Array<TrainingJobSummary>> {
    const response: RawApiResponse = await this.client.get('/jobs', token);
    const envelope: JobListEnvelope = JSON.parse(response.body) as JobListEnvelope;
    this.client.assertEnvelopeSuccess(response, envelope.ok, envelope.error, envelope.detail, '读取任务');
    return envelope.data ?? [];
  }

  async trainingAgentStatus(token: string): Promise<TrainingAgentStatus> {
    const response: RawApiResponse = await this.client.get('/jobs/agent/status', token);
    const envelope: TrainingAgentStatusEnvelope =
      JSON.parse(response.body) as TrainingAgentStatusEnvelope;
    this.client.assertEnvelopeSuccess(
      response, envelope.ok, envelope.error, envelope.detail, '读取 Training Agent 状态');
    if (!envelope.data) {
      throw new Error('Training Agent 状态接口未返回数据');
    }
    return envelope.data;
  }

  async jobsForProject(projectId: number, token: string): Promise<Array<TrainingJobSummary>> {
    const response: RawApiResponse = await this.client.get(`/jobs?project_id=${projectId.toString()}`, token);
    const envelope: JobListEnvelope = JSON.parse(response.body) as JobListEnvelope;
    this.client.assertEnvelopeSuccess(response, envelope.ok, envelope.error, envelope.detail, '读取项目任务');
    return envelope.data ?? [];
  }

  async job(jobId: string, token: string): Promise<TrainingJobSummary> {
    const response: RawApiResponse = await this.client.get(`/jobs/${encodeURIComponent(jobId)}`, token);
    const envelope: JobEnvelope = JSON.parse(response.body) as JobEnvelope;
    this.client.assertEnvelopeSuccess(response, envelope.ok, envelope.error, envelope.detail, '读取任务详情');
    if (!envelope.data) {
      throw new Error('任务详情接口未返回数据');
    }
    return envelope.data;
  }

  async jobLogs(jobId: string, token: string): Promise<JobLogData> {
    const response: RawApiResponse = await this.client.get(
      `/jobs/${encodeURIComponent(jobId)}/logs?limit=30`, token);
    const envelope: JobLogEnvelope = JSON.parse(response.body) as JobLogEnvelope;
    this.client.assertEnvelopeSuccess(response, envelope.ok, envelope.error, envelope.detail, '读取任务日志');
    if (!envelope.data) {
      throw new Error('任务日志接口未返回数据');
    }
    return envelope.data;
  }

  async jobResult(jobId: string, token: string): Promise<JobResultData> {
    const response: RawApiResponse = await this.client.get(
      `/jobs/${encodeURIComponent(jobId)}/result`, token);
    const envelope: JobResultEnvelope = JSON.parse(response.body) as JobResultEnvelope;
    this.client.assertEnvelopeSuccess(response, envelope.ok, envelope.error, envelope.detail, '读取任务结果');
    if (!envelope.data) {
      throw new Error('任务结果接口未返回数据');
    }
    return envelope.data;
  }

  async jobCheckpoints(jobId: string, token: string): Promise<JobCheckpointsData> {
    const response: RawApiResponse = await this.client.get(
      `/jobs/${encodeURIComponent(jobId)}/checkpoints`, token);
    const envelope: JobCheckpointsEnvelope =
      JSON.parse(response.body) as JobCheckpointsEnvelope;
    this.client.assertEnvelopeSuccess(response, envelope.ok, envelope.error, envelope.detail, '读取 checkpoint');
    if (!envelope.data) {
      throw new Error('checkpoint 接口未返回数据');
    }
    return envelope.data;
  }

  async activities(token: string): Promise<Array<ActivitySummary>> {
    const response: RawApiResponse = await this.client.get('/activity/?limit=10', token);
    const envelope: ActivityEnvelope = JSON.parse(response.body) as ActivityEnvelope;
    this.client.assertEnvelopeSuccess(response, envelope.ok, envelope.error, envelope.detail, '读取最近活动');
    return envelope.data?.items ?? [];
  }

  async datasets(token: string): Promise<Array<DatasetSummary>> {
    const response: RawApiResponse = await this.client.get('/datasets', token);
    const envelope: DatasetListEnvelope = JSON.parse(response.body) as DatasetListEnvelope;
    this.client.assertEnvelopeSuccess(response, envelope.ok, envelope.error, envelope.detail, '读取数据集');
    return envelope.data ?? [];
  }

  async modelsForProject(projectId: number, token: string): Promise<Array<ModelSummary>> {
    const response: RawApiResponse = await this.client.get(`/models?project_id=${projectId.toString()}`, token);
    const envelope: ModelListEnvelope = JSON.parse(response.body) as ModelListEnvelope;
    this.client.assertEnvelopeSuccess(response, envelope.ok, envelope.error, envelope.detail, '读取项目模型');
    return envelope.data ?? [];
  }

  async projectVersions(workspaceSlug: string, projectSlug: string,
    token: string): Promise<Array<ProjectVersionSummary>> {
    const response: RawApiResponse = await this.client.get(
      `/workspaces/${encodeURIComponent(workspaceSlug)}/projects/${encodeURIComponent(projectSlug)}/versions`,
      token);
    const envelope: ProjectVersionListEnvelope =
      JSON.parse(response.body) as ProjectVersionListEnvelope;
    this.client.assertEnvelopeSuccess(response, envelope.ok, envelope.error, envelope.detail, '读取数据集版本');
    return envelope.data ?? [];
  }

  async account(token: string): Promise<BillingAccount> {
    const response: RawApiResponse = await this.client.get('/compute/account', token);
    const envelope: AccountEnvelope = JSON.parse(response.body) as AccountEnvelope;
    this.client.assertEnvelopeSuccess(response, envelope.ok, envelope.error, envelope.detail, '读取余额');
    if (!envelope.data) {
      throw new Error('余额接口未返回账户数据');
    }
    return envelope.data;
  }

  async skus(token: string): Promise<Array<ComputeSku>> {
    const response: RawApiResponse = await this.client.get('/compute/skus', token);
    const envelope: SkuListEnvelope = JSON.parse(response.body) as SkuListEnvelope;
    this.client.assertEnvelopeSuccess(response, envelope.ok, envelope.error, envelope.detail, '读取算力规格');
    return envelope.data ?? [];
  }

  async providerStatus(token: string): Promise<ComputeProviderStatus> {
    const response: RawApiResponse = await this.client.get('/compute/providers/status', token);
    const envelope: ComputeProviderStatusEnvelope =
      JSON.parse(response.body) as ComputeProviderStatusEnvelope;
    this.client.assertEnvelopeSuccess(
      response, envelope.ok, envelope.error, envelope.detail, '读取 Provider readiness');
    if (!envelope.data) {
      throw new Error('Provider readiness 接口未返回数据');
    }
    return envelope.data;
  }

  async ledger(token: string): Promise<Array<BillingLedgerEntry>> {
    const response: RawApiResponse = await this.client.get('/compute/account/ledger?limit=30', token);
    const envelope: LedgerEnvelope = JSON.parse(response.body) as LedgerEnvelope;
    this.client.assertEnvelopeSuccess(response, envelope.ok, envelope.error, envelope.detail, '读取账本');
    return envelope.data ?? [];
  }

  async mockGrant(amountCents: number, idempotencyKey: string, token: string): Promise<MockGrantData> {
    const payload: string = JSON.stringify({
      amount_cents: amountCents,
      idempotency_key: idempotencyKey
    });
    const response: RawApiResponse = await this.client.postJson('/compute/account/mock-grant', payload, token);
    const envelope: MockGrantEnvelope = JSON.parse(response.body) as MockGrantEnvelope;
    this.client.assertEnvelopeSuccess(response, envelope.ok, envelope.error, envelope.detail, '模拟充值');
    if (!envelope.data || !envelope.data.mock) {
      throw new Error('模拟充值接口未返回明确的 mock 账变');
    }
    return envelope.data;
  }

  async quote(sku: ComputeSku, token: string): Promise<ComputeQuote> {
    const payload: string = JSON.stringify({
      task_spec: {
        task_type: 'detect',
        dataset: {
          id: 'harmony-quote-dataset',
          format: 'yolo',
          local_path: null
        },
        model: {
          name: 'yolo26',
          pretrained: true
        },
        train: {
          epochs: 50,
          batch: 'auto',
          imgsz: 640,
          optimizer: 'adamw',
          lr: 0.001,
          workers: 4,
          seed: 42
        },
        compression: {
          distill: { enabled: false },
          prune: { enabled: false, method: 'magnitude', ratio: 0.2, finetune_epochs: 5 },
          quantize: { enabled: false, method: 'fp16', backend: 'torch' }
        },
        compute: {
          provider: 'local_docker',
          max_hours: 1,
          gpu_type: sku.chip
        },
        export: {
          formats: ['onnx'],
          benchmark: true
        }
      },
      provider: sku.provider,
      chip: sku.chip,
      max_hours: 1
    });
    const response: RawApiResponse = await this.client.postJson('/compute/quote', payload, token);
    const envelope: QuoteEnvelope = JSON.parse(response.body) as QuoteEnvelope;
    this.client.assertEnvelopeSuccess(response, envelope.ok, envelope.error, envelope.detail, '计算报价');
    if (!envelope.data) {
      throw new Error('报价接口未返回数据');
    }
    return envelope.data;
  }

  async quoteTask(sku: ComputeSku, spec: MobileTaskSpec,
    token: string): Promise<ComputeQuote> {
    const request: ComputeQuoteRequest = {
      task_spec: spec,
      provider: sku.provider,
      chip: sku.chip,
      max_hours: spec.compute.max_hours
    };
    const response: RawApiResponse = await this.client.postJson(
      '/compute/quote', JSON.stringify(request), token);
    const envelope: QuoteEnvelope = JSON.parse(response.body) as QuoteEnvelope;
    this.client.assertEnvelopeSuccess(response, envelope.ok, envelope.error, envelope.detail, '计算报价');
    if (!envelope.data) {
      throw new Error('报价接口未返回数据');
    }
    return envelope.data;
  }

  async createQueuedLocalJob(name: string, token: string): Promise<TrainingJobSummary> {
    const payload: string = JSON.stringify({
      name: name,
      mode: 'local',
      status: 'queued'
    });
    const response: RawApiResponse = await this.client.postJson('/jobs', payload, token);
    const envelope: JobEnvelope = JSON.parse(response.body) as JobEnvelope;
    this.client.assertEnvelopeSuccess(response, envelope.ok, envelope.error, envelope.detail, '创建任务');
    if (!envelope.data) {
      throw new Error('任务接口未返回任务数据');
    }
    return envelope.data;
  }

  async controlJob(jobId: string, action: string, token: string): Promise<TrainingJobSummary> {
    const payload: string = JSON.stringify({ action: action });
    const response: RawApiResponse = await this.client.postJson(
      `/jobs/${encodeURIComponent(jobId)}/control`, payload, token);
    const envelope: JobControlEnvelope = JSON.parse(response.body) as JobControlEnvelope;
    this.client.assertEnvelopeSuccess(response, envelope.ok, envelope.error, envelope.detail, '更新任务状态');
    if (!envelope.data) {
      throw new Error('任务接口未返回更新后的任务');
    }
    return envelope.data.job;
  }

  async stopRemoteJob(jobId: string, token: string): Promise<void> {
    const response: RawApiResponse = await this.client.postJson(
      `/jobs/${encodeURIComponent(jobId)}/stop`, '{}', token);
    const envelope: JobControlEnvelope = JSON.parse(response.body) as JobControlEnvelope;
    this.client.assertEnvelopeSuccess(
      response, envelope.ok, envelope.error, envelope.detail, '远程停止');
  }

}
