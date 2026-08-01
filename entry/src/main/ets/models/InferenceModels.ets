export interface ModelSummary {
  id: string;
  filename: string;
  size_bytes: number;
  wave_project_id?: number | null;
  created_at?: string | null;
}

export interface ModelListEnvelope {
  ok: boolean;
  data?: Array<ModelSummary>;
  error?: string;
  detail?: string;
}

export interface InferenceBoundingBox {
  x: number;
  y: number;
  width: number;
  height: number;
}

export interface InferenceTopKItem {
  class_id: number;
  class_name: string;
  confidence: number;
}

export interface InferenceMask {
  encoding: string;
  data: string;
  width: number;
  height: number;
}

export interface InferencePrediction {
  class_id: number;
  class_name: string;
  confidence: number;
  bbox?: InferenceBoundingBox | null;
  track_id?: string | number | null;
  timestamp_ms?: number | null;
  polygon?: Array<number> | null;
  mask_rle?: string | null;
  mask?: InferenceMask | null;
}

export interface InferenceImageInfo {
  width: number;
  height: number;
}

export interface InferenceData {
  request_id: string;
  predictions: Array<InferencePrediction>;
  image: InferenceImageInfo;
  runtime: string;
  latency_ms: number;
  server_total_latency_ms: number;
  output_shape: Array<number>;
  model_id: string;
  model_version?: string | null;
  task_type: string;
  top_k?: Array<InferenceTopKItem> | null;
}

export interface InferenceEnvelope {
  ok: boolean;
  data?: InferenceData;
  error?: string;
  detail?: string;
}

export interface OverlayBox {
  x: number;
  y: number;
  width: number;
  height: number;
  label: string;
  confidence: number;
}
