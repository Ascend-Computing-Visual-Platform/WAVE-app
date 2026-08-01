import {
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
