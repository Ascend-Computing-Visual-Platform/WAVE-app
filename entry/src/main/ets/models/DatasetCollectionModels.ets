export interface DatasetImageSummary {
  id: string;
  filename: string;
  preview_url: string;
  annotated: boolean;
  split?: string | null;
}

export interface DatasetBrowsePagination {
  page: number;
  page_size: number;
  total: number;
  total_pages: number;
}

export interface DatasetBrowseData {
  images: Array<DatasetImageSummary>;
  pagination: DatasetBrowsePagination;
}

export interface DatasetBrowseEnvelope {
  ok: boolean;
  data?: DatasetBrowseData;
  error?: string;
  detail?: string;
}

export interface DatasetUploadData {
  image_id: string;
  task_id: string;
}

export interface DatasetUploadEnvelope {
  ok: boolean;
  data?: DatasetUploadData;
  error?: string;
  detail?: string;
}

/** POST /workspaces/{ws}/projects/{slug}/auto-annotate（WAVE-cloud projects.router）。 */
export interface AutoAnnotateRequest {
  image_ids: Array<string>;
  model_id?: string | null;
  confidence_threshold: number;
}

export interface AutoAnnotateBox {
  class: string;
  confidence: number;
  x: number;
  y: number;
  w: number;
  h: number;
}

export interface AutoAnnotateImage {
  image_id: string;
  width: number;
  height: number;
  annotations: Array<AutoAnnotateBox>;
}

export interface AutoAnnotateData {
  images: Array<AutoAnnotateImage>;
  annotated_count: number;
  annotation_total: number;
  persisted_count: number;
  review_queue: Array<string>;
}

export interface AutoAnnotateEnvelope {
  ok: boolean;
  data?: AutoAnnotateData;
  error?: string;
  detail?: string;
}
