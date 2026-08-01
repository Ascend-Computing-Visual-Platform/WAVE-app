import { JSON } from '@kit.ArkTS';
import {
  MobileTaskSpec,
  PipelineJobData,
  PipelineJobEnvelope,
  PipelinePreviewEnvelope,
  PipelinePreviewSummary,
  TaskTemplate,
  TaskTemplateEnvelope,
  TaskValidationData,
  TaskValidationEnvelope
} from '../models/JobCreationModels';
import { ApiClient, RawApiResponse } from './ApiClient';

export class JobCreationService {
  private readonly client: ApiClient;

  constructor(client: ApiClient) {
    this.client = client;
  }

  async templates(token: string): Promise<Array<TaskTemplate>> {
    const response: RawApiResponse = await this.client.get('/task-templates', token);
    const envelope: TaskTemplateEnvelope = JSON.parse(response.body) as TaskTemplateEnvelope;
    this.client.assertEnvelopeSuccess(response, envelope.ok, envelope.error, envelope.detail, '读取训练模板');
    return envelope.data ?? [];
  }

  async validate(spec: MobileTaskSpec, token: string): Promise<TaskValidationData> {
    const response: RawApiResponse = await this.client.postJson(
      '/task-specs/validate', JSON.stringify(spec), token);
    const envelope: TaskValidationEnvelope = JSON.parse(response.body) as TaskValidationEnvelope;
    this.client.assertEnvelopeSuccess(response, envelope.ok, envelope.error, envelope.detail, '校验训练参数');
    if (!envelope.data) {
      throw new Error('参数校验接口未返回数据');
    }
    return envelope.data;
  }

  async preview(spec: MobileTaskSpec, token: string): Promise<PipelinePreviewSummary> {
    const response: RawApiResponse = await this.client.postJson(
      '/pipelines/preview', JSON.stringify(spec), token);
    const envelope: PipelinePreviewEnvelope = JSON.parse(response.body) as PipelinePreviewEnvelope;
    this.client.assertEnvelopeSuccess(response, envelope.ok, envelope.error, envelope.detail, '生成流水线预览');
    if (!envelope.data) {
      throw new Error('流水线预览接口未返回数据');
    }
    return envelope.data;
  }

  async create(spec: MobileTaskSpec, idempotencyKey: string,
    token: string): Promise<PipelineJobData> {
    const response: RawApiResponse = await this.client.postJsonIdempotent(
      '/pipelines/jobs', JSON.stringify(spec), token, idempotencyKey);
    const envelope: PipelineJobEnvelope = JSON.parse(response.body) as PipelineJobEnvelope;
    this.client.assertEnvelopeSuccess(response, envelope.ok, envelope.error, envelope.detail, '创建训练任务');
    if (!envelope.data) {
      throw new Error('训练接口未返回任务数据');
    }
    return envelope.data;
  }

}
