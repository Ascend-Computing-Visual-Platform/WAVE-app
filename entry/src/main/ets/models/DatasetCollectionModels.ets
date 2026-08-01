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
