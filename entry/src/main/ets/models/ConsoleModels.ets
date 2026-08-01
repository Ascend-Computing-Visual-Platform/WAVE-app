export interface WorkspaceSummary {
  id: number;
  slug: string;
  display_name: string;
  name: string;
  visibility: string;
  plan_tier: string;
  my_role?: string;
  project_count?: number;
  member_count?: number;
}

export interface WorkspaceListEnvelope {
  ok: boolean;
  data?: Array<WorkspaceSummary>;
  error?: string;
  detail?: string;
}

export interface ProjectSummary {
  id: number;
  slug: string;
  name: string;
  description?: string | null;
  visibility: string;
  project_type?: string | null;
  permission?: string;
  updated_at?: string | null;
}

export interface ProjectListEnvelope {
  ok: boolean;
  data?: Array<ProjectSummary>;
  error?: string;
  detail?: string;
}

export interface JobMetricPoint {
  loss?: number;
  epoch?: number;
  map50?: number;
  map50_95?: number;
  precision?: number;
  recall?: number;
  fps?: number;
}

export interface JobMetricsSummary {
  loss?: number;
  lr?: number;
  epoch?: number;
  total_epochs?: number;
  progress?: number;
  map50?: number;
  map50_95?: number;
  precision?: number;
  recall?: number;
  fps?: number;
  speed_fps?: number;
  error?: string;
  failure_reason?: string;
  last_log?: string;
  log_count?: number;
  agent_state?: string;
  latest_metrics?: JobMetricsSummary;
  metric_history?: Array<JobMetricPoint>;
}

export interface JobDatasetSpecSummary {
  id: string;
  version_id?: string | null;
  format?: string;
}

export interface JobModelSpecSummary {
  name?: string | null;
  pretrained?: boolean;
}

export interface JobTrainSpecSummary {
  epochs?: number;
  batch?: number | string;
  imgsz?: number;
  optimizer?: string;
  lr?: number;
}

export interface JobComputeSpecSummary {
  provider?: string;
  gpu_type?: string | null;
  max_hours?: number;
}

export interface JobTaskSpecSummary {
  task_type?: string;
  dataset?: JobDatasetSpecSummary;
  model?: JobModelSpecSummary;
  train?: JobTrainSpecSummary;
  compute?: JobComputeSpecSummary;
}

export interface JobHyperparamsSummary {
  source?: string;
  task_spec?: JobTaskSpecSummary;
}

export interface TrainingJobSummary {
  id: string;
  name: string;
  status: string;
  mode: string;
  remote_job_id?: string | null;
  accelerator?: string | null;
  git_commit?: string | null;
  obs_checkpoint_key?: string | null;
  wave_project_id?: number | null;
  wave_version_id?: string | null;
  hyperparams?: JobHyperparamsSummary | null;
  metrics_summary?: JobMetricsSummary | null;
  created_at?: string | null;
  updated_at?: string | null;
}

export interface JobListEnvelope {
  ok: boolean;
  data?: Array<TrainingJobSummary>;
  error?: string;
  detail?: string;
}

export interface JobEnvelope {
  ok: boolean;
  data?: TrainingJobSummary;
  error?: string;
  detail?: string;
}

export interface JobControlData {
  job: TrainingJobSummary;
  action: string;
  previous_status: string;
  control_plane_only: boolean;
}

export interface JobControlEnvelope {
  ok: boolean;
  data?: JobControlData;
  error?: string;
  detail?: string;
}

export interface TrainingAgentStatus {
  provider: string;
  configured: boolean;
  online: boolean;
  runner_id?: string | null;
  last_seen?: string | null;
  age_seconds?: number | null;
}

export interface TrainingAgentStatusEnvelope {
  ok: boolean;
  data?: TrainingAgentStatus;
  error?: string;
  detail?: string;
}

export interface BillingAccount {
  currency: string;
  balance_cents: number;
  frozen_cents: number;
  available_cents: number;
  mock: boolean;
}

export interface AccountEnvelope {
  ok: boolean;
  data?: BillingAccount;
  error?: string;
  detail?: string;
}

export interface ComputeSku {
  id: string;
  provider: string;
  provider_label: string;
  chip: string;
  gpu_memory_gb: number;
  cpu_cores: number;
  memory_gb: number;
  region: string;
  price_cents_per_hour: number;
  currency: string;
  available_count: number;
  enabled: boolean;
  mock_price: boolean;
  notes: Array<string>;
}

export interface SkuListEnvelope {
  ok: boolean;
  data?: Array<ComputeSku>;
  error?: string;
  detail?: string;
}

export interface ProviderReadiness {
  label: string;
  configured: boolean;
  required: Array<string>;
  configured_keys: Array<string>;
  missing: Array<string>;
  docs_url: string;
  next_steps: Array<string>;
}

export interface CloudProviderReadinessMap {
  autodl: ProviderReadiness;
  huawei_cloud: ProviderReadiness;
  aliyun_cloud: ProviderReadiness;
}

export interface ComputeProviderStatus {
  mode: string;
  live_execution_enabled: boolean;
  autodl_real_create_enabled: boolean;
  autodl_project_training_enabled: boolean;
  modelarts_project_training_enabled: boolean;
  aliyun_project_training_enabled: boolean;
  providers: CloudProviderReadinessMap;
}

export interface ComputeProviderStatusEnvelope {
  ok: boolean;
  data?: ComputeProviderStatus;
  error?: string;
  detail?: string;
}

export interface RuntimePlan {
  min_vram_gb: number;
  recommended_vram_gb: number;
  cpu_cores: number;
  memory_gb: number;
  system_disk_gb: number;
  data_disk_gb: number;
  image: string;
  reason: Array<string>;
}

export interface ComputeQuote {
  selected_sku?: ComputeSku | null;
  alternatives: Array<ComputeSku>;
  runtime_plan: RuntimePlan;
  estimated_cost_cents: number;
  currency: string;
  max_hours: number;
  enough_balance?: boolean | null;
  warnings: Array<string>;
}

export interface QuoteEnvelope {
  ok: boolean;
  data?: ComputeQuote;
  error?: string;
  detail?: string;
}

export interface BillingLedgerEntry {
  id: string;
  entry_type: string;
  amount_cents: number;
  balance_after_cents: number;
  frozen_after_cents: number;
  description?: string | null;
  created_at?: string | null;
  mock: boolean;
}

export interface LedgerEnvelope {
  ok: boolean;
  data?: Array<BillingLedgerEntry>;
  error?: string;
  detail?: string;
}

export interface MockGrantData {
  ledger_id: string;
  amount_cents: number;
  balance_before_cents: number;
  balance_after_cents: number;
  idempotent_replay: boolean;
  mock: boolean;
  account: BillingAccount;
}

export interface MockGrantEnvelope {
  ok: boolean;
  data?: MockGrantData;
  error?: string;
  detail?: string;
}

export interface DatasetSummary {
  id: string;
  name: string;
  image_count: number;
  updated_at?: string | null;
  wave_project_id?: number | null;
}

export interface DatasetListEnvelope {
  ok: boolean;
  data?: Array<DatasetSummary>;
  error?: string;
  detail?: string;
}

export interface ProjectVersionSummary {
  id: string;
  version_num: number;
  name: string;
  status: string;
  image_count: number;
  train_count: number;
  valid_count: number;
  test_count: number;
  created_at?: string | null;
}

export interface ProjectVersionListEnvelope {
  ok: boolean;
  data?: Array<ProjectVersionSummary>;
  error?: string;
  detail?: string;
}

export interface ActivitySummary {
  id: string;
  type: string;
  title: string;
  status: string;
  subtitle: string;
  updated_at?: string | null;
}

export interface ActivityData {
  items: Array<ActivitySummary>;
}

export interface ActivityEnvelope {
  ok: boolean;
  data?: ActivityData;
  error?: string;
  detail?: string;
}

export interface JobLogData {
  lines: Array<string>;
  log_count: number;
  retained_count: number;
  truncated: boolean;
  summary_only: boolean;
}

export interface JobLogEnvelope {
  ok: boolean;
  data?: JobLogData;
  error?: string;
  detail?: string;
}

export interface JobTestResultsSummary {
  precision?: number;
  recall?: number;
  mAP50?: number;
  map50?: number;
  map50_95?: number;
  fps?: number;
  loss?: number;
}

export interface JobArtifactSummary {
  name: string;
  kind: string;
  path?: string | null;
  size_bytes?: number;
}

export interface JobResultData {
  status: string;
  test_results: JobTestResultsSummary;
  artifacts: Array<JobArtifactSummary>;
  output_model?: ModelResultSummary | null;
  deployment_ready: boolean;
}

export interface ModelResultSummary {
  id: string;
  filename: string;
  size_bytes: number;
  wave_project_id?: number | null;
  created_at?: string | null;
}

export interface JobResultEnvelope {
  ok: boolean;
  data?: JobResultData;
  error?: string;
  detail?: string;
}

export interface JobCheckpointSummary {
  filename: string;
  storage_key: string;
  uri: string;
  size: number;
  last_modified?: string | null;
  is_latest: boolean;
}

export interface JobCheckpointsData {
  job_id: string;
  prefix: string;
  storage: string;
  checkpoints: Array<JobCheckpointSummary>;
}

export interface JobCheckpointsEnvelope {
  ok: boolean;
  data?: JobCheckpointsData;
  error?: string;
  detail?: string;
}
