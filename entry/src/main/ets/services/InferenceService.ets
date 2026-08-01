import { JSON } from '@kit.ArkTS';
import {
  InferenceData,
  InferenceEnvelope,
  ModelListEnvelope,
  ModelSummary
} from '../models/InferenceModels';
import { ApiClient, RawApiResponse } from './ApiClient';

export class InferenceService {
  private readonly client: ApiClient;

  constructor(client: ApiClient) {
    this.client = client;
  }

  async models(token: string, projectId: number = 0): Promise<Array<ModelSummary>> {
    const path: string = projectId > 0 ? `/models?project_id=${projectId.toString()}` : '/models';
    const response: RawApiResponse = await this.client.get(path, token);
    const envelope: ModelListEnvelope = JSON.parse(response.body) as ModelListEnvelope;
    this.client.assertEnvelopeSuccess(response, envelope.ok, envelope.error, envelope.detail, '读取模型');
    return (envelope.data ?? []).filter((model: ModelSummary) =>
      model.filename.toLocaleLowerCase().endsWith('.onnx'));
  }

  async infer(modelId: string, jpeg: ArrayBuffer, confidenceThreshold: number,
    token: string): Promise<InferenceData> {
    const path: string = `/deploy/inference?model_id=${encodeURIComponent(modelId)}` +
      `&confidence_threshold=${confidenceThreshold.toString()}`;
    const response: RawApiResponse = await this.client.postMultipartImage(path, jpeg, token);
    const envelope: InferenceEnvelope = JSON.parse(response.body) as InferenceEnvelope;
    this.client.assertEnvelopeSuccess(response, envelope.ok, envelope.error, envelope.detail, '图片推理');
    if (!envelope.data) {
      throw new Error('推理接口未返回结果数据');
    }
    return envelope.data;
  }

}
