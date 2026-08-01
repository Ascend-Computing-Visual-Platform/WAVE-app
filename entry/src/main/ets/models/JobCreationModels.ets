import { TrainingJobSummary } from './ConsoleModels';

export interface TaskTemplateModel {
  name: string;
  label: string;
  family: string;
  tasks: Array<string>;
  pretrained: boolean;
}

export interface TaskTemplateTrainDefaults {
  epochs: number;
  batch: number | string;
  imgsz: number;
  optimizer: string;
  lr: number;
  workers: number;
  seed: number;
}

export interface TaskTemplate {
  task_type: string;
  label: string;
  description: string;
  dataset_formats: Array<string>;
  recommended_models: Array<TaskTemplateModel>;
  default_model: string;
  default_train: TaskTemplateTrainDefaults;
  export_formats: Array<string>;
}

export interface TaskTemplateEnvelope {
  ok: boolean;
  data?: Array<TaskTemplate>;
  error?: string;
  detail?: string;
}

export interface MobileDatasetSpec {
  id: string;
  version_id: string | null;
  format: string;
  local_path: string | null;
}

export interface MobileModelSpec {
  name: string;
  pretrained: boolean;
  checkpoint: string | null;
}

export interface MobileTrainConfig {
  epochs: number;
  batch: number | string;
  imgsz: number;
  optimizer: string;
  lr: number;
  workers: number;
  seed: number;
}

export interface MobileDistillConfig {
  enabled: boolean;
  teacher_model: string | null;
  alpha: number | null;
  temperature: number | null;
}

export interface MobilePruneConfig {
  enabled: boolean;
  method: string;
  ratio: number;
  finetune_epochs: number;
}

export interface MobileQuantizeConfig {
  enabled: boolean;
  method: string;
  backend: string;
}

export interface MobileCompressionConfig {
  distill: MobileDistillConfig;
  prune: MobilePruneConfig;
  quantize: MobileQuantizeConfig;
}

export interface MobileComputeConfig {
  provider: string;
  profile_id: string | null;
  max_budget: number | null;
  max_hours: number;
  gpu_type: string | null;
  image_id: string | null;
  image_label: string | null;
}

export interface MobileExportConfig {
  formats: Array<string>;
  benchmark: boolean;
}

export interface MobileTaskSpec {
  task_type: string;
  dataset: MobileDatasetSpec;
  model: MobileModelSpec;
  train: MobileTrainConfig;
  compression: MobileCompressionConfig;
  compute: MobileComputeConfig;
  export: MobileExportConfig;
}

export interface TaskValidationData {
  valid: boolean;
  task_spec: MobileTaskSpec;
  warnings: Array<string>;
}

export interface TaskValidationEnvelope {
  ok: boolean;
  data?: TaskValidationData;
  error?: string;
  detail?: string;
}

export interface PipelineStepSummary {
  id: string;
  type: string;
  name: string;
  status: string;
}

export interface PipelinePreviewSummary {
  id: string;
  status: string;
  task_type: string;
  provider: string;
  steps: Array<PipelineStepSummary>;
}

export interface PipelinePreviewEnvelope {
  ok: boolean;
  data?: PipelinePreviewSummary;
  error?: string;
  detail?: string;
}

export interface PipelineJobData {
  job: TrainingJobSummary;
  pipeline: PipelinePreviewSummary;
  warnings: Array<string>;
  remote_job_id: string | null;
  accelerator: string | null;
  idempotent_replay: boolean;
}

export interface PipelineJobEnvelope {
  ok: boolean;
  data?: PipelineJobData;
  error?: string;
  detail?: string;
}
