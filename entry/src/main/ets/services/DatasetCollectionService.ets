import { JSON } from '@kit.ArkTS';
import {
  AutoAnnotateData,
  AutoAnnotateEnvelope,
  AutoAnnotateRequest,
  DatasetBrowseData,
  DatasetBrowseEnvelope,
  DatasetUploadData,
  DatasetUploadEnvelope
} from '../models/DatasetCollectionModels';
import { ApiClient, RawApiResponse } from './ApiClient';

export class DatasetCollectionService {
  private readonly client: ApiClient;

  constructor(client: ApiClient) {
    this.client = client;
  }

  async browse(datasetId: string, token: string): Promise<DatasetBrowseData> {
    const response: RawApiResponse = await this.client.get(
      `/datasets/${encodeURIComponent(datasetId)}/browse?page_size=24`, token);
    const envelope: DatasetBrowseEnvelope = JSON.parse(response.body) as DatasetBrowseEnvelope;
    this.client.assertEnvelopeSuccess(
      response, envelope.ok, envelope.error, envelope.detail, '浏览数据集图片');
    if (!envelope.data) {
      throw new Error('数据集浏览接口未返回图片数据');
    }
    return envelope.data;
  }

  async upload(datasetId: string, jpeg: ArrayBuffer, filename: string,
    token: string): Promise<DatasetUploadData> {
    const response: RawApiResponse = await this.client.postMultipartImage(
      `/datasets/${encodeURIComponent(datasetId)}/images`, jpeg, token, filename);
    const envelope: DatasetUploadEnvelope = JSON.parse(response.body) as DatasetUploadEnvelope;
    this.client.assertEnvelopeSuccess(
      response, envelope.ok, envelope.error, envelope.detail, '上传数据集图片');
    if (!envelope.data) {
      throw new Error('图片上传接口未返回图片编号');
    }
    return envelope.data;
  }

  /** 调用云端标注模型为刚上传的图片生成检测框，结果由服务端写入数据集标注。 */
  async autoAnnotate(workspaceSlug: string, projectSlug: string, imageIds: Array<string>,
    token: string): Promise<AutoAnnotateData> {
    const request: AutoAnnotateRequest = {
      image_ids: imageIds,
      model_id: null,
      confidence_threshold: 0.5
    };
    const response: RawApiResponse = await this.client.postJson(
      `/workspaces/${encodeURIComponent(workspaceSlug)}/projects/${encodeURIComponent(projectSlug)}/auto-annotate`,
      JSON.stringify(request), token);
    const envelope: AutoAnnotateEnvelope = JSON.parse(response.body) as AutoAnnotateEnvelope;
    this.client.assertEnvelopeSuccess(
      response, envelope.ok, envelope.error, envelope.detail, 'AI 自动标注');
    if (!envelope.data) {
      throw new Error('自动标注接口未返回结果');
    }
    return envelope.data;
  }

  previewUrl(value: string): string {
    if (value.startsWith('https://') || value.startsWith('http://')) {
      return value;
    }
    const apiBase: string = this.client.getApiBase();
    const marker: string = '/api/v1';
    const markerIndex: number = apiBase.toLocaleLowerCase().lastIndexOf(marker);
    const origin: string = markerIndex >= 0 ? apiBase.substring(0, markerIndex) : apiBase;
    return `${origin}${value.startsWith('/') ? value : `/${value}`}`;
  }
}
