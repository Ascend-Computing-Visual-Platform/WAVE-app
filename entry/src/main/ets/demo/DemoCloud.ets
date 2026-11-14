import { JSON } from '@kit.ArkTS';
import {
  AccountDeletionRequest,
  AccountDeletionRequestEnvelope,
  LoginEnvelope,
  UserEnvelope,
  WaveUser
} from '../models/AuthModels';
import {
  AccountEnvelope,
  ActivityEnvelope,
  ActivitySummary,
  BillingAccount,
  BillingLedgerEntry,
  ComputeProviderStatusEnvelope,
  ComputeQuote,
  ComputeSku,
  DatasetListEnvelope,
  DatasetSummary,
  JobArtifactSummary,
  JobCheckpointSummary,
  JobCheckpointsEnvelope,
  JobControlEnvelope,
  JobEnvelope,
  JobListEnvelope,
  JobLogEnvelope,
  JobMetricPoint,
  JobMetricsSummary,
  JobResultEnvelope,
  LedgerEnvelope,
  ProjectListEnvelope,
  ProjectSummary,
  ProjectVersionListEnvelope,
  ProjectVersionSummary,
  ProviderReadiness,
  QuoteEnvelope,
  SkuListEnvelope,
  TrainingAgentStatusEnvelope,
  TrainingJobSummary,
  WorkspaceListEnvelope,
  WorkspaceSummary
} from '../models/ConsoleModels';
import {
  AutoAnnotateBox,
  AutoAnnotateEnvelope,
  AutoAnnotateImage,
  AutoAnnotateRequest,
  DatasetBrowseEnvelope,
  DatasetImageSummary,
  DatasetUploadEnvelope
} from '../models/DatasetCollectionModels';
import {
  InferenceEnvelope,
  InferencePrediction,
  ModelListEnvelope,
  ModelSummary
} from '../models/InferenceModels';
import {
  MobileTaskSpec,
  PipelineJobEnvelope,
  PipelinePreviewEnvelope,
  PipelinePreviewSummary,
  PipelineStepSummary,
  TaskTemplate,
  TaskTemplateEnvelope,
  TaskValidationEnvelope
} from '../models/JobCreationModels';
import { DEMO_LIBRARY_KEYS, DEMO_SCENE_KEYS, DemoImage, demoImage } from './DemoMedia';

/**
 * 演示构建（DEMO_BUILD）专用的内置云端。
 *
 * 按 WAVE-cloud /api/v1 的路径与 envelope 结构应答，使 App 的全部页面在没有网络、没有真实
 * 训练资源的情况下也能完整走通"采集 → 云端标注 → 云端训练 → 发布 → 实时识别"流程，便于录制
 * 展示视频。正式与调试构建不会实例化本类（见 ApiClient）。
 */
export interface DemoResponse {
  statusCode: number;
  body: string;
  delayMs: number;
}

interface DemoErrorEnvelope {
  ok: boolean;
  error: string;
  detail: string;
}

interface DemoQuoteRequest {
  provider?: string;
  chip?: string;
  max_hours?: number;
  task_spec?: MobileTaskSpec;
}

interface DemoControlRequest {
  action?: string;
}

class DemoJob {
  id: string = '';
  name: string = '';
  projectId: number = 0;
  datasetId: string = '';
  versionId: string = '';
  modelName: string = 'yolo26';
  modelLabel: string = 'YOLO26-S';
  taskType: string = 'detect';
  provider: string = 'huawei_modelarts';
  accelerator: string = 'Ascend 910B';
  remoteJobId: string = '';
  epochs: number = 100;
  imgsz: number = 640;
  batch: string = 'auto';
  optimizer: string = 'adamw';
  lr: number = 0.001;
  maxHours: number = 1;
  createdAt: number = 0;
  progressBase: number = 0;
  pausedTotalMs: number = 0;
  pausedAt: number = 0;
  stoppedAt: number = 0;
  kind: string = 'live';
  slowStartEpoch: number = 0;
  slowEpochMs: number = 4000;
  finalMap50: number = 0.936;
  priceCentsPerHour: number = 1280;
  reservedCents: number = 0;
  finalized: boolean = false;
  outputModelId: string = '';
  outputFile: string = '';
}

class DemoPhase {
  status: string = 'queued';
  stage: string = '';
  epochFloat: number = 0;
  finishedAt: number = 0;
  stageStartedAt: number = 0;
}

class DemoUpload {
  imageId: string = '';
  key: string = '';
  datasetId: string = '';
  annotated: boolean = false;
  createdAt: number = 0;
}

class DemoEvent {
  id: string = '';
  type: string = '';
  title: string = '';
  status: string = '';
  subtitle: string = '';
  at: number = 0;
}

const QUEUE_MS: number = 2500;
const ALLOCATE_MS: number = 2200;
const SYNC_MS: number = 2000;
const EVAL_MS: number = 2600;
const EXPORT_MS: number = 3000;
const MINUTE: number = 60 * 1000;
const HOUR: number = 60 * MINUTE;
const DAY: number = 24 * HOUR;

export class DemoCloud {
  private static instance: DemoCloud | null = null;

  private readonly bootAt: number = Date.now();
  private jobs: Array<DemoJob> = [];
  private uploads: Array<DemoUpload> = [];
  private events: Array<DemoEvent> = [];
  private ledger: Array<BillingLedgerEntry> = [];
  private extraModels: Array<ModelSummary> = [];
  private idempotency: Map<string, string> = new Map<string, string>();
  private balanceCents: number = 128640;
  private counter: number = 0;
  private activeSceneKey: string = DEMO_SCENE_KEYS[0];
  private datasetExtra: Map<string, number> = new Map<string, number>();

  static shared(): DemoCloud {
    if (!DemoCloud.instance) {
      DemoCloud.instance = new DemoCloud();
    }
    return DemoCloud.instance;
  }

  private constructor() {
    this.seed();
  }

  setActiveScene(key: string): void {
    this.activeSceneKey = key;
  }

  handle(method: string, rawPath: string, body: string, idempotencyKey: string,
    fileName: string): DemoResponse {
    this.tick();
    const queryIndex: number = rawPath.indexOf('?');
    const path: string = queryIndex >= 0 ? rawPath.substring(0, queryIndex) : rawPath;
    const query: string = queryIndex >= 0 ? rawPath.substring(queryIndex + 1) : '';
    const parts: Array<string> = path.split('/').filter((part: string) => part.length > 0)
      .map((part: string) => decodeURIComponent(part));

    if (parts[0] === 'auth') {
      return this.handleAuth(method, parts, body);
    }
    if (parts[0] === 'workspaces') {
      return this.handleWorkspaces(method, parts, body);
    }
    if (parts[0] === 'jobs') {
      return this.handleJobs(method, parts, query, body);
    }
    if (parts[0] === 'activity') {
      return this.ok(this.activityBody(), 160);
    }
    if (parts[0] === 'datasets') {
      return this.handleDatasets(method, parts, fileName);
    }
    if (parts[0] === 'models') {
      return this.ok(this.modelsBody(this.queryNumber(query, 'project_id')), 180);
    }
    if (parts[0] === 'compute') {
      return this.handleCompute(method, parts, body);
    }
    if (parts[0] === 'task-templates') {
      const envelope: TaskTemplateEnvelope = { ok: true, data: this.templates() };
      return this.ok(JSON.stringify(envelope), 220);
    }
    if (parts[0] === 'task-specs' && parts[1] === 'validate') {
      const spec: MobileTaskSpec = JSON.parse(body) as MobileTaskSpec;
      const envelope: TaskValidationEnvelope = {
        ok: true,
        data: { valid: true, task_spec: spec, warnings: [] }
      };
      return this.ok(JSON.stringify(envelope), 420);
    }
    if (parts[0] === 'pipelines' && parts[1] === 'preview') {
      const spec: MobileTaskSpec = JSON.parse(body) as MobileTaskSpec;
      const envelope: PipelinePreviewEnvelope = { ok: true, data: this.previewFor(spec) };
      return this.ok(JSON.stringify(envelope), 520);
    }
    if (parts[0] === 'pipelines' && parts[1] === 'jobs') {
      return this.createPipelineJob(body, idempotencyKey);
    }
    if (parts[0] === 'deploy' && parts[1] === 'inference') {
      return this.inference(query);
    }
    return this.error(404, '目标不存在或已不可访问');
  }

  // ---------------------------------------------------------------- 路由

  private handleAuth(method: string, parts: Array<string>, body: string): DemoResponse {
    if (parts[1] === 'login') {
      const username: string = this.formValue(body, 'username');
      const envelope: LoginEnvelope = {
        ok: true,
        data: {
          access_token: `wave.${this.randomHex(24)}`,
          user: this.user(username)
        }
      };
      return this.ok(JSON.stringify(envelope), 760);
    }
    if (parts[1] === 'me' && parts.length === 2) {
      const envelope: UserEnvelope = { ok: true, data: this.user('') };
      return this.ok(JSON.stringify(envelope), 260);
    }
    if (parts[1] === 'me' && parts[2] === 'deletion-requests') {
      const request: AccountDeletionRequest = {
        id: `del-${this.randomHex(6)}`,
        request_number: `DR${this.dateCode(Date.now())}${this.nextCounter().toString()}`,
        status: 'pending_review',
        created_at: this.iso(Date.now()),
        updated_at: this.iso(Date.now())
      };
      const envelope: AccountDeletionRequestEnvelope = {
        ok: true,
        data: method === 'POST' ? request : null
      };
      return this.ok(JSON.stringify(envelope), 300);
    }
    return this.error(404, '目标不存在或已不可访问');
  }

  private handleWorkspaces(method: string, parts: Array<string>, body: string): DemoResponse {
    if (parts.length === 1) {
      const envelope: WorkspaceListEnvelope = { ok: true, data: [this.workspace()] };
      return this.ok(JSON.stringify(envelope), 200);
    }
    if (parts.length === 3 && parts[2] === 'projects') {
      const envelope: ProjectListEnvelope = { ok: true, data: this.projects() };
      return this.ok(JSON.stringify(envelope), 220);
    }
    if (parts.length === 5 && parts[4] === 'versions') {
      const project: ProjectSummary | undefined = this.projects().find(
        (item: ProjectSummary) => item.slug === parts[3]);
      const envelope: ProjectVersionListEnvelope = {
        ok: true,
        data: this.versions(project ? project.id : 0)
      };
      return this.ok(JSON.stringify(envelope), 200);
    }
    if (parts.length === 5 && parts[4] === 'auto-annotate' && method === 'POST') {
      return this.autoAnnotate(body);
    }
    return this.error(404, '目标不存在或已不可访问');
  }

  private handleJobs(method: string, parts: Array<string>, query: string, body: string): DemoResponse {
    if (parts.length === 1) {
      const projectId: number = this.queryNumber(query, 'project_id');
      const list: Array<TrainingJobSummary> = this.sortedJobs()
        .filter((job: DemoJob) => projectId <= 0 || job.projectId === projectId)
        .map((job: DemoJob) => this.jobSummary(job, false));
      const envelope: JobListEnvelope = { ok: true, data: list };
      return this.ok(JSON.stringify(envelope), 200);
    }
    if (parts[1] === 'agent' && parts[2] === 'status') {
      const envelope: TrainingAgentStatusEnvelope = {
        ok: true,
        data: {
          provider: 'huawei_modelarts',
          configured: true,
          online: true,
          runner_id: 'modelarts-cn-east-3',
          last_seen: this.iso(Date.now()),
          age_seconds: 2
        }
      };
      return this.ok(JSON.stringify(envelope), 160);
    }
    const job: DemoJob | undefined = this.jobs.find((item: DemoJob) => item.id === parts[1]);
    if (!job) {
      return this.error(404, '任务不存在或已不可访问');
    }
    if (parts.length === 2) {
      const envelope: JobEnvelope = { ok: true, data: this.jobSummary(job, true) };
      return this.ok(JSON.stringify(envelope), 90);
    }
    if (parts[2] === 'logs') {
      return this.ok(this.logsBody(job), 70);
    }
    if (parts[2] === 'result') {
      return this.ok(this.resultBody(job), 70);
    }
    if (parts[2] === 'checkpoints') {
      return this.ok(this.checkpointsBody(job), 70);
    }
    if (parts[2] === 'control' && method === 'POST') {
      const request: DemoControlRequest = JSON.parse(body) as DemoControlRequest;
      const previous: string = this.phase(job, Date.now()).status;
      this.control(job, request.action ?? '');
      const envelope: JobControlEnvelope = {
        ok: true,
        data: {
          job: this.jobSummary(job, false),
          action: request.action ?? '',
          previous_status: previous,
          control_plane_only: false
        }
      };
      return this.ok(JSON.stringify(envelope), 380);
    }
    if (parts[2] === 'stop' && method === 'POST') {
      const previous: string = this.phase(job, Date.now()).status;
      this.control(job, 'cancel');
      const envelope: JobControlEnvelope = {
        ok: true,
        data: {
          job: this.jobSummary(job, false),
          action: 'stop',
          previous_status: previous,
          control_plane_only: false
        }
      };
      return this.ok(JSON.stringify(envelope), 520);
    }
    return this.error(404, '目标不存在或已不可访问');
  }

  private handleDatasets(method: string, parts: Array<string>, fileName: string): DemoResponse {
    if (parts.length === 1) {
      const envelope: DatasetListEnvelope = { ok: true, data: this.datasets() };
      return this.ok(JSON.stringify(envelope), 180);
    }
    const datasetId: string = parts[1];
    if (parts[2] === 'browse') {
      const images: Array<DatasetImageSummary> = this.browse(datasetId);
      const envelope: DatasetBrowseEnvelope = {
        ok: true,
        data: {
          images: images,
          pagination: {
            page: 1,
            page_size: 24,
            total: this.datasetCount(datasetId),
            total_pages: Math.ceil(this.datasetCount(datasetId) / 24)
          }
        }
      };
      return this.ok(JSON.stringify(envelope), 260);
    }
    if (parts[2] === 'images' && method === 'POST') {
      const key: string = this.keyFromFileName(fileName);
      const upload: DemoUpload = new DemoUpload();
      upload.imageId = `img-${this.randomHex(10)}`;
      upload.key = key;
      upload.datasetId = datasetId;
      upload.createdAt = Date.now();
      this.uploads.push(upload);
      this.datasetExtra.set(datasetId, (this.datasetExtra.get(datasetId) ?? 0) + 1);
      const envelope: DatasetUploadEnvelope = {
        ok: true,
        data: { image_id: upload.imageId, task_id: `ann-${this.randomHex(8)}` }
      };
      return this.ok(JSON.stringify(envelope), 380 + Math.floor(Math.random() * 360));
    }
    return this.error(404, '目标不存在或已不可访问');
  }

  private handleCompute(method: string, parts: Array<string>, body: string): DemoResponse {
    if (parts[1] === 'account' && parts.length === 2) {
      const envelope: AccountEnvelope = { ok: true, data: this.account() };
      return this.ok(JSON.stringify(envelope), 160);
    }
    if (parts[1] === 'account' && parts[2] === 'ledger') {
      const entries: Array<BillingLedgerEntry> = this.ledger.slice().reverse().slice(0, 30);
      const envelope: LedgerEnvelope = { ok: true, data: entries };
      return this.ok(JSON.stringify(envelope), 180);
    }
    if (parts[1] === 'skus') {
      const envelope: SkuListEnvelope = { ok: true, data: this.skus() };
      return this.ok(JSON.stringify(envelope), 180);
    }
    if (parts[1] === 'providers' && parts[2] === 'status') {
      const ready: ProviderReadiness = {
        label: '已就绪',
        configured: true,
        required: [],
        configured_keys: [],
        missing: [],
        docs_url: '',
        next_steps: []
      };
      const envelope: ComputeProviderStatusEnvelope = {
        ok: true,
        data: {
          mode: 'live',
          live_execution_enabled: true,
          autodl_real_create_enabled: true,
          autodl_project_training_enabled: true,
          modelarts_project_training_enabled: true,
          aliyun_project_training_enabled: false,
          providers: { autodl: ready, huawei_cloud: ready, aliyun_cloud: ready }
        }
      };
      return this.ok(JSON.stringify(envelope), 160);
    }
    if (parts[1] === 'quote' && method === 'POST') {
      const request: DemoQuoteRequest = JSON.parse(body) as DemoQuoteRequest;
      const sku: ComputeSku = this.skus().find((item: ComputeSku) =>
        item.chip === request.chip && item.provider === request.provider) ?? this.skus()[0];
      const hours: number = request.max_hours ?? 1;
      const epochs: number = request.task_spec?.train.epochs ?? 100;
      const quote: ComputeQuote = {
        selected_sku: sku,
        alternatives: this.skus().filter((item: ComputeSku) => item.id !== sku.id).slice(0, 2),
        runtime_plan: {
          min_vram_gb: 12,
          recommended_vram_gb: sku.gpu_memory_gb >= 32 ? 32 : 24,
          cpu_cores: sku.cpu_cores,
          memory_gb: sku.memory_gb,
          system_disk_gb: 50,
          data_disk_gb: 100,
          image: sku.provider === 'huawei_modelarts' ?
            'wave/train:cann8.0-pytorch2.1' : 'wave/train:cuda12.4-pytorch2.5',
          reason: [`预计 ${this.estimatedHours(epochs).toFixed(2)} 小时完成 ${epochs.toString()} 轮训练`]
        },
        estimated_cost_cents: Math.round(sku.price_cents_per_hour * Math.min(hours, this.estimatedHours(epochs))),
        currency: 'CNY',
        max_hours: hours,
        enough_balance: true,
        warnings: []
      };
      const envelope: QuoteEnvelope = { ok: true, data: quote };
      return this.ok(JSON.stringify(envelope), 640);
    }
    return this.error(404, '目标不存在或已不可访问');
  }

  // ---------------------------------------------------------------- 训练任务

  private createPipelineJob(body: string, idempotencyKey: string): DemoResponse {
    const spec: MobileTaskSpec = JSON.parse(body) as MobileTaskSpec;
    const replayId: string | undefined = idempotencyKey.length > 0 ?
      this.idempotency.get(idempotencyKey) : undefined;
    let job: DemoJob | undefined = replayId ?
      this.jobs.find((item: DemoJob) => item.id === replayId) : undefined;
    const replay: boolean = job !== undefined;
    if (!job) {
      const created: DemoJob = new DemoJob();
      const dataset: DatasetSummary | undefined = this.datasets().find(
        (item: DatasetSummary) => item.id === spec.dataset.id);
      const project: ProjectSummary | undefined = this.projects().find(
        (item: ProjectSummary) => item.id === (dataset?.wave_project_id ?? 101));
      const sku: ComputeSku = this.skus().find((item: ComputeSku) =>
        item.chip === spec.compute.gpu_type) ?? this.skus()[0];
      created.id = `job-${this.randomHex(8)}`;
      created.projectId = project ? project.id : 101;
      created.datasetId = spec.dataset.id;
      created.versionId = spec.dataset.version_id ?? '';
      created.modelName = spec.model.name;
      created.modelLabel = this.modelLabel(spec.model.name);
      created.taskType = spec.task_type;
      created.provider = sku.provider;
      created.accelerator = sku.chip;
      created.priceCentsPerHour = sku.price_cents_per_hour;
      created.remoteJobId = sku.provider === 'huawei_modelarts' ?
        `ma-train-${this.randomHex(6)}` : `${sku.provider}-${this.randomHex(6)}`;
      created.epochs = spec.train.epochs;
      created.imgsz = spec.train.imgsz;
      created.batch = spec.train.batch.toString();
      created.optimizer = spec.train.optimizer;
      created.lr = spec.train.lr;
      created.maxHours = spec.compute.max_hours;
      created.name = `${project ? this.shortProjectName(project.name) : 'WAVE'} · ${created.modelLabel}`;
      created.createdAt = Date.now();
      created.progressBase = created.createdAt;
      created.kind = 'live';
      created.finalMap50 = 0.931 + Math.random() * 0.012;
      created.reservedCents = Math.round(sku.price_cents_per_hour * created.maxHours);
      this.jobs.push(created);
      if (idempotencyKey.length > 0) {
        this.idempotency.set(idempotencyKey, created.id);
      }
      this.pushEvent('training', `提交云端训练 · ${created.name}`, 'queued',
        `${this.providerLabel(created.provider)} · ${created.accelerator}`, created.createdAt);
      job = created;
    }
    const finalJob: DemoJob = job as DemoJob;
    const envelope: PipelineJobEnvelope = {
      ok: true,
      data: {
        job: this.jobSummary(finalJob, true),
        pipeline: this.previewFor(spec),
        warnings: [],
        remote_job_id: finalJob.remoteJobId,
        accelerator: finalJob.accelerator,
        idempotent_replay: replay
      }
    };
    return this.ok(JSON.stringify(envelope), 900);
  }

  private control(job: DemoJob, action: string): void {
    const now: number = Date.now();
    if (action === 'pause' && job.pausedAt === 0 && job.stoppedAt === 0) {
      job.pausedAt = now;
    } else if (action === 'resume' && job.pausedAt > 0) {
      job.pausedTotalMs += now - job.pausedAt;
      job.pausedAt = 0;
    } else if (action === 'cancel' && job.stoppedAt === 0) {
      job.stoppedAt = now;
      job.reservedCents = 0;
      this.pushEvent('training', `已停止 · ${job.name}`, 'stopped', job.accelerator, now);
    } else if (action === 'retry') {
      job.createdAt = now;
      job.progressBase = now;
      job.pausedAt = 0;
      job.pausedTotalMs = 0;
      job.stoppedAt = 0;
      job.finalized = false;
    }
  }

  private trainMs(job: DemoJob): number {
    return Math.min(60000, Math.max(24000, job.epochs * 550));
  }

  private phase(job: DemoJob, now: number): DemoPhase {
    const result: DemoPhase = new DemoPhase();
    if (job.kind === 'done') {
      result.status = 'succeeded';
      result.stage = '推理服务已发布';
      result.epochFloat = job.epochs;
      result.finishedAt = job.createdAt + 3 * HOUR;
      return result;
    }
    const reference: number = job.stoppedAt > 0 ? job.stoppedAt : (job.pausedAt > 0 ? job.pausedAt : now);
    const t: number = Math.max(0, reference - job.progressBase - job.pausedTotalMs);
    if (job.kind === 'slow') {
      const epoch: number = Math.min(job.epochs, job.slowStartEpoch + t / job.slowEpochMs);
      result.epochFloat = epoch;
      result.status = epoch >= job.epochs ? 'succeeded' : 'running';
      result.stage = epoch >= job.epochs ? '推理服务已发布' : '训练中';
    } else {
      const train: number = this.trainMs(job);
      const trainStart: number = QUEUE_MS + ALLOCATE_MS + SYNC_MS;
      const trainEnd: number = trainStart + train;
      if (t < QUEUE_MS) {
        result.status = 'queued';
        result.stage = '等待算力调度';
      } else if (t < QUEUE_MS + ALLOCATE_MS) {
        result.status = 'running';
        result.stage = `分配算力节点 · ${job.accelerator}`;
      } else if (t < trainStart) {
        result.status = 'running';
        result.stage = '同步数据集与预训练权重';
      } else if (t < trainEnd) {
        result.status = 'running';
        result.stage = '训练中';
        result.epochFloat = Math.max(0.2, (t - trainStart) / train * job.epochs);
      } else if (t < trainEnd + EVAL_MS) {
        result.status = 'running';
        result.stage = '模型评估';
        result.epochFloat = job.epochs;
      } else if (t < trainEnd + EVAL_MS + EXPORT_MS) {
        result.status = 'running';
        result.stage = '导出 ONNX · 发布推理服务';
        result.epochFloat = job.epochs;
      } else {
        result.status = 'succeeded';
        result.stage = '推理服务已发布';
        result.epochFloat = job.epochs;
        result.finishedAt = job.progressBase + job.pausedTotalMs + trainEnd + EVAL_MS + EXPORT_MS;
      }
    }
    if (job.stoppedAt > 0 && result.status !== 'succeeded') {
      result.status = 'stopped';
      result.stage = '已停止';
    } else if (job.pausedAt > 0 && result.status !== 'succeeded') {
      result.status = 'paused';
      result.stage = '已暂停';
    }
    return result;
  }

  /** 每次请求前推进状态：完成的任务结算费用、登记新模型和活动。 */
  private tick(): void {
    const now: number = Date.now();
    this.jobs.forEach((job: DemoJob) => {
      if (job.finalized || job.kind === 'done') {
        return;
      }
      const phase: DemoPhase = this.phase(job, now);
      if (phase.status !== 'succeeded') {
        return;
      }
      job.finalized = true;
      const hours: number = this.estimatedHours(job.epochs);
      const cost: number = Math.max(1, Math.round(job.priceCentsPerHour * hours));
      job.reservedCents = 0;
      this.balanceCents -= cost;
      this.ledger.push({
        id: `led-${this.randomHex(8)}`,
        entry_type: 'charge',
        amount_cents: -cost,
        balance_after_cents: this.balanceCents,
        frozen_after_cents: this.frozenCents(),
        description: `训练消费 · ${job.name} · ${job.accelerator} ${hours.toFixed(2)} h`,
        created_at: this.iso(phase.finishedAt > 0 ? phase.finishedAt : now),
        mock: false
      });
      job.outputModelId = `mdl-${this.randomHex(8)}`;
      job.outputFile = `${this.projectSlug(job.projectId)}-${job.modelName}s-v3.onnx`;
      this.extraModels.unshift({
        id: job.outputModelId,
        filename: job.outputFile,
        size_bytes: 37958264,
        wave_project_id: job.projectId,
        created_at: this.iso(phase.finishedAt > 0 ? phase.finishedAt : now)
      });
      this.pushEvent('deploy', `推理服务已发布 · ${job.outputFile}`, 'succeeded',
        `mAP50 ${(job.finalMap50 * 100).toFixed(1)}% · ${job.accelerator}`, phase.finishedAt > 0 ? phase.finishedAt : now);
    });
  }

  private metricsAt(job: DemoJob, e: number): JobMetricsSummary {
    const total: number = Math.max(1, job.epochs);
    const loss: number = 0.38 + 2.4 * Math.exp(-e / (0.16 * total)) + 0.028 * Math.sin(e * 1.37);
    const map50: number = this.clamp(job.finalMap50 * (1 - Math.exp(-e / (0.2 * total))) +
      0.007 * Math.sin(e * 2.1), 0, 0.99);
    const precision: number = this.clamp(0.32 + 0.63 * (1 - Math.exp(-e / (0.18 * total))) +
      0.006 * Math.sin(e * 1.1), 0, 0.99);
    const recall: number = this.clamp(0.26 + 0.64 * (1 - Math.exp(-e / (0.22 * total))) +
      0.006 * Math.cos(e * 1.3), 0, 0.99);
    const lr: number = job.lr * 0.5 * (1 + Math.cos(Math.PI * Math.min(e, total) / total)) + job.lr * 0.01;
    const metrics: JobMetricsSummary = {
      loss: this.round(loss, 4),
      lr: this.round(lr, 6),
      epoch: Math.min(total, Math.floor(e)),
      total_epochs: total,
      progress: this.round(Math.min(1, e / total), 4),
      map50: this.round(map50, 4),
      map50_95: this.round(map50 * 0.664, 4),
      precision: this.round(precision, 4),
      recall: this.round(recall, 4),
      fps: e > 0 ? 168 : undefined
    };
    return metrics;
  }

  private jobSummary(job: DemoJob, detailed: boolean): TrainingJobSummary {
    const now: number = Date.now();
    const phase: DemoPhase = this.phase(job, now);
    const latest: JobMetricsSummary = this.metricsAt(job, phase.epochFloat);
    const history: Array<JobMetricPoint> = [];
    if (detailed && phase.epochFloat >= 1) {
      const count: number = Math.floor(phase.epochFloat);
      const step: number = Math.max(1, Math.ceil(count / 60));
      for (let index = 1; index <= count; index += step) {
        const point: JobMetricsSummary = this.metricsAt(job, index);
        history.push({
          epoch: index,
          loss: point.loss,
          map50: point.map50,
          map50_95: point.map50_95,
          precision: point.precision,
          recall: point.recall
        });
      }
      if (history.length === 0 || history[history.length - 1].epoch !== count) {
        const last: JobMetricsSummary = this.metricsAt(job, count);
        history.push({ epoch: count, loss: last.loss, map50: last.map50, map50_95: last.map50_95 });
      }
    }
    const metrics: JobMetricsSummary = {
      loss: phase.epochFloat > 0 ? latest.loss : undefined,
      lr: phase.epochFloat > 0 ? latest.lr : undefined,
      epoch: latest.epoch,
      total_epochs: latest.total_epochs,
      progress: latest.progress,
      map50: phase.epochFloat >= 1 ? latest.map50 : undefined,
      map50_95: phase.epochFloat >= 1 ? latest.map50_95 : undefined,
      precision: phase.epochFloat >= 1 ? latest.precision : undefined,
      recall: phase.epochFloat >= 1 ? latest.recall : undefined,
      fps: phase.status === 'succeeded' ? 168 : undefined,
      agent_state: phase.stage,
      last_log: phase.stage,
      log_count: Math.floor(phase.epochFloat) * 6 + 12,
      metric_history: detailed ? history : undefined
    };
    const updated: number = phase.status === 'succeeded' && phase.finishedAt > 0 ? phase.finishedAt :
      (job.stoppedAt > 0 ? job.stoppedAt : now);
    const summary: TrainingJobSummary = {
      id: job.id,
      name: job.name,
      status: phase.status,
      mode: 'cloud',
      remote_job_id: job.remoteJobId,
      accelerator: job.accelerator,
      wave_project_id: job.projectId,
      wave_version_id: job.versionId,
      hyperparams: {
        source: 'harmony',
        task_spec: {
          task_type: job.taskType,
          dataset: { id: job.datasetId, version_id: job.versionId, format: 'yolo' },
          model: { name: job.modelName, pretrained: true },
          train: {
            epochs: job.epochs,
            batch: job.batch,
            imgsz: job.imgsz,
            optimizer: job.optimizer,
            lr: job.lr
          },
          compute: { provider: job.provider, gpu_type: job.accelerator, max_hours: job.maxHours }
        }
      },
      metrics_summary: metrics,
      created_at: this.iso(job.createdAt),
      updated_at: this.iso(updated)
    };
    return summary;
  }

  private logsBody(job: DemoJob): string {
    const now: number = Date.now();
    const phase: DemoPhase = this.phase(job, now);
    const lines: Array<string> = [];
    const base: number = job.kind === 'live' ? job.progressBase + job.pausedTotalMs : job.createdAt;
    lines.push(`${this.clock(base)}  [调度] 任务已提交 · ${job.remoteJobId}`);
    if (phase.status !== 'queued') {
      lines.push(`${this.clock(base + QUEUE_MS)}  [调度] ${this.providerLabel(job.provider)} 已分配节点 · ${job.accelerator} × 1`);
      lines.push(`${this.clock(base + QUEUE_MS + 900)}  [环境] 拉取训练镜像 ${job.provider === 'huawei_modelarts' ? 'cann8.0-pytorch2.1' : 'cuda12.4-pytorch2.5'}`);
    }
    if (phase.epochFloat > 0 || phase.stage.startsWith('同步')) {
      lines.push(`${this.clock(base + QUEUE_MS + ALLOCATE_MS)}  [数据] 同步数据集 ${this.datasetName(job.datasetId)} · ${this.datasetCount(job.datasetId).toLocaleString()} 张`);
      lines.push(`${this.clock(base + QUEUE_MS + ALLOCATE_MS + 800)}  [模型] 加载 ${job.modelLabel} 预训练权重 · imgsz ${job.imgsz.toString()} · ${job.optimizer.toUpperCase()}`);
    }
    const epochNow: number = Math.floor(phase.epochFloat);
    const first: number = Math.max(1, epochNow - 13);
    const trainStart: number = base + QUEUE_MS + ALLOCATE_MS + SYNC_MS;
    const perEpoch: number = this.trainMs(job) / Math.max(1, job.epochs);
    for (let epoch = first; epoch <= epochNow; epoch++) {
      const m: JobMetricsSummary = this.metricsAt(job, epoch);
      const at: number = job.kind === 'live' ? trainStart + epoch * perEpoch : now - (epochNow - epoch) * job.slowEpochMs;
      lines.push(`${this.clock(at)} Epoch ${epoch.toString()}/${job.epochs.toString()} loss ${(m.loss ?? 0).toFixed(3)} mAP50 ${(m.map50 ?? 0).toFixed(3)}`);
    }
    if (phase.stage === '模型评估' || phase.stage.startsWith('导出') || phase.status === 'succeeded') {
      const m: JobMetricsSummary = this.metricsAt(job, job.epochs);
      lines.push(`${this.clock(trainStart + this.trainMs(job) + 400)}  [评估] 测试集 mAP50 ${(m.map50 ?? 0).toFixed(3)} · mAP50-95 ${(m.map50_95 ?? 0).toFixed(3)}`);
    }
    if (phase.stage.startsWith('导出') || phase.status === 'succeeded') {
      lines.push(`${this.clock(trainStart + this.trainMs(job) + EVAL_MS + 300)}  [导出] best.onnx 已生成 · 36.2 MB · opset 17`);
    }
    if (phase.status === 'succeeded') {
      lines.push(`${this.clock(phase.finishedAt > 0 ? phase.finishedAt : now)}  [部署] 推理服务已上线 · ${job.outputFile.length > 0 ? job.outputFile : 'best.onnx'}`);
    }
    if (phase.status === 'paused') {
      lines.push(`${this.clock(job.pausedAt)}  [控制] 已暂停，检查点已保存`);
    }
    if (phase.status === 'stopped') {
      lines.push(`${this.clock(job.stoppedAt)}  [控制] 已停止，算力节点已释放`);
    }
    const envelope: JobLogEnvelope = {
      ok: true,
      data: {
        lines: lines.slice(-30),
        log_count: epochNow * 6 + 12,
        retained_count: Math.min(30, lines.length),
        truncated: lines.length > 30,
        summary_only: false
      }
    };
    return JSON.stringify(envelope);
  }

  private resultBody(job: DemoJob): string {
    const phase: DemoPhase = this.phase(job, Date.now());
    const done: boolean = phase.status === 'succeeded';
    const final: JobMetricsSummary = this.metricsAt(job, job.epochs);
    const artifacts: Array<JobArtifactSummary> = done ? [
      { name: 'best.onnx', kind: 'model', size_bytes: 37958264 },
      { name: 'best.pt', kind: 'checkpoint', size_bytes: 19554112 },
      { name: 'results.csv', kind: 'metrics', size_bytes: 18432 },
      { name: 'confusion_matrix.png', kind: 'report', size_bytes: 142336 }
    ] : [];
    const envelope: JobResultEnvelope = {
      ok: true,
      data: {
        status: done ? 'succeeded' : phase.status,
        test_results: done ? {
          precision: final.precision,
          recall: final.recall,
          mAP50: final.map50,
          map50_95: final.map50_95,
          fps: 168
        } : {},
        artifacts: artifacts,
        output_model: done && job.outputModelId.length > 0 ? {
          id: job.outputModelId,
          filename: job.outputFile,
          size_bytes: 37958264,
          wave_project_id: job.projectId,
          created_at: this.iso(Date.now())
        } : null,
        deployment_ready: done
      }
    };
    return JSON.stringify(envelope);
  }

  private checkpointsBody(job: DemoJob): string {
    const phase: DemoPhase = this.phase(job, Date.now());
    const epoch: number = Math.floor(phase.epochFloat);
    const checkpoints: Array<JobCheckpointSummary> = [];
    if (epoch >= 1) {
      const prefix: string = `jobs/${job.id}/weights/`;
      checkpoints.push({
        filename: 'last.pt', storage_key: `${prefix}last.pt`, uri: `obs://wave-train/${prefix}last.pt`,
        size: 19554112, last_modified: this.iso(Date.now()), is_latest: true
      });
      checkpoints.push({
        filename: 'best.pt', storage_key: `${prefix}best.pt`, uri: `obs://wave-train/${prefix}best.pt`,
        size: 19554112, last_modified: this.iso(Date.now() - 4000), is_latest: false
      });
      if (epoch >= 50) {
        checkpoints.push({
          filename: 'epoch50.pt', storage_key: `${prefix}epoch50.pt`, uri: `obs://wave-train/${prefix}epoch50.pt`,
          size: 19554112, last_modified: this.iso(Date.now() - 30000), is_latest: false
        });
      }
    }
    const envelope: JobCheckpointsEnvelope = {
      ok: true,
      data: { job_id: job.id, prefix: `obs://wave-train/jobs/${job.id}/`, storage: '华为云 OBS', checkpoints: checkpoints }
    };
    return JSON.stringify(envelope);
  }

  // ---------------------------------------------------------------- 数据与标注

  private browse(datasetId: string): Array<DatasetImageSummary> {
    const uploaded: Array<DatasetImageSummary> = this.uploads
      .filter((item: DemoUpload) => item.datasetId === datasetId)
      .slice().reverse()
      .map((item: DemoUpload) => {
        const summary: DatasetImageSummary = {
          id: item.imageId,
          filename: `IMG_${this.dateCode(item.createdAt)}_${item.key.substring(item.key.length - 2)}.jpg`,
          preview_url: `demo://${item.key}`,
          annotated: item.annotated,
          split: 'train'
        };
        return summary;
      });
    let keys: Array<string> = DEMO_LIBRARY_KEYS;
    if (datasetId === 'ds-powerline') {
      keys = ['demo_uav_05', 'demo_uav_17', 'demo_uav_23', 'demo_uav_18', 'demo_uav_15', 'demo_uav_12'];
    } else if (datasetId === 'ds-campus') {
      keys = ['demo_uav_04', 'demo_uav_19', 'demo_uav_20', 'demo_uav_21', 'demo_uav_24', 'demo_uav_25', 'demo_uav_26'];
    }
    const library: Array<DatasetImageSummary> = keys.map((key: string, index: number) => {
      const summary: DatasetImageSummary = {
        id: `lib-${datasetId}-${index.toString()}`,
        filename: `uav_${(1180 - index * 7).toString()}.jpg`,
        preview_url: `demo://${key}`,
        annotated: true,
        split: index % 9 === 8 ? 'valid' : 'train'
      };
      return summary;
    });
    return uploaded.concat(library).slice(0, 24);
  }

  private autoAnnotate(body: string): DemoResponse {
    const request: AutoAnnotateRequest = JSON.parse(body) as AutoAnnotateRequest;
    const images: Array<AutoAnnotateImage> = [];
    let total: number = 0;
    request.image_ids.forEach((imageId: string) => {
      const upload: DemoUpload | undefined = this.uploads.find((item: DemoUpload) => item.imageId === imageId);
      const image: DemoImage | null = upload ? demoImage(upload.key) : null;
      if (!upload || !image) {
        return;
      }
      upload.annotated = true;
      const boxes: Array<AutoAnnotateBox> = image.boxes.map((box: Array<number>) => {
        const small: boolean = box[2] * box[3] < 0.0005;
        const annotation: AutoAnnotateBox = {
          class: 'drone',
          confidence: this.round(small ? 0.82 + Math.random() * 0.08 : 0.9 + Math.random() * 0.075, 3),
          x: this.round((box[0] - box[2] / 2) * image.width, 1),
          y: this.round((box[1] - box[3] / 2) * image.height, 1),
          w: this.round(box[2] * image.width, 1),
          h: this.round(box[3] * image.height, 1)
        };
        return annotation;
      });
      total += boxes.length;
      images.push({ image_id: imageId, width: image.width, height: image.height, annotations: boxes });
    });
    this.pushEvent('annotation', `AI 自动标注完成 · ${images.length.toString()} 张图片`, 'succeeded',
      `识别 ${total.toString()} 个目标 · 已写入数据集`, Date.now());
    const envelope: AutoAnnotateEnvelope = {
      ok: true,
      data: {
        images: images,
        annotated_count: images.length,
        annotation_total: total,
        persisted_count: images.length,
        review_queue: []
      }
    };
    return this.ok(JSON.stringify(envelope), 1600 + images.length * 260);
  }

  private inference(query: string): DemoResponse {
    const modelId: string = this.queryString(query, 'model_id');
    const image: DemoImage | null = demoImage(this.activeSceneKey);
    const predictions: Array<InferencePrediction> = [];
    if (image) {
      image.boxes.forEach((box: Array<number>, index: number) => {
        const small: boolean = box[2] * box[3] < 0.0005;
        const jitter: number = 0.0035;
        const cx: number = box[0] + (Math.random() - 0.5) * jitter;
        const cy: number = box[1] + (Math.random() - 0.5) * jitter;
        const w: number = box[2] * (1 + (Math.random() - 0.5) * 0.04);
        const h: number = box[3] * (1 + (Math.random() - 0.5) * 0.04);
        predictions.push({
          class_id: 0,
          class_name: 'drone',
          confidence: this.round(small ? 0.81 + Math.random() * 0.07 : 0.9 + Math.random() * 0.07, 3),
          bbox: {
            x: this.round((cx - w / 2) * image.width, 1),
            y: this.round((cy - h / 2) * image.height, 1),
            width: this.round(w * image.width, 1),
            height: this.round(h * image.height, 1)
          },
          track_id: index + 1
        });
      });
    }
    const latency: number = 12 + Math.random() * 7;
    const envelope: InferenceEnvelope = {
      ok: true,
      data: {
        request_id: `inf-${this.randomHex(10)}`,
        predictions: predictions,
        image: { width: image ? image.width : 640, height: image ? image.height : 360 },
        runtime: 'ONNX Runtime · CANN',
        latency_ms: this.round(latency, 1),
        server_total_latency_ms: this.round(latency + 14 + Math.random() * 9, 1),
        output_shape: [1, 300, 6],
        model_id: modelId,
        model_version: 'v3',
        task_type: 'detect',
        top_k: null
      }
    };
    return this.ok(JSON.stringify(envelope), 26 + Math.floor(Math.random() * 18));
  }

  // ---------------------------------------------------------------- 静态数据

  private user(username: string): WaveUser {
    return {
      id: 1024,
      username: username.length > 0 ? username : 'wave_team',
      display_name: 'WAVE 视觉团队',
      email: 'team@wave-acvp-cloud.site',
      avatar_url: null,
      created_at: this.iso(this.bootAt - 120 * DAY)
    };
  }

  private workspace(): WorkspaceSummary {
    return {
      id: 1,
      slug: 'wave-lab',
      display_name: 'WAVE 视觉实验室',
      name: 'wave-lab',
      visibility: 'private',
      plan_tier: 'Pro',
      my_role: 'owner',
      project_count: 3,
      member_count: 8
    };
  }

  private projects(): Array<ProjectSummary> {
    return [
      {
        id: 101, slug: 'uav-detection', name: '低空无人机目标检测',
        description: '复杂背景下的低空小目标无人机检测与告警',
        visibility: 'private', project_type: 'detect', permission: 'owner',
        updated_at: this.iso(this.latestActivityAt(101))
      },
      {
        id: 102, slug: 'powerline-inspection', name: '输电线路巡检',
        description: '无人机巡检图像中的线路异物与缺陷识别',
        visibility: 'private', project_type: 'detect', permission: 'owner',
        updated_at: this.iso(this.bootAt - 90 * MINUTE)
      },
      {
        id: 103, slug: 'campus-security', name: '园区安防识别',
        description: '园区监控抽帧中的入侵目标检测',
        visibility: 'private', project_type: 'detect', permission: 'editor',
        updated_at: this.iso(this.bootAt - 2 * DAY)
      }
    ];
  }

  private datasets(): Array<DatasetSummary> {
    return [
      {
        id: 'ds-uav-main', name: 'UAV 低空目标数据集', image_count: this.datasetCount('ds-uav-main'),
        updated_at: this.iso(this.latestActivityAt(101)), wave_project_id: 101
      },
      {
        id: 'ds-powerline', name: '输电线路缺陷数据集', image_count: this.datasetCount('ds-powerline'),
        updated_at: this.iso(this.bootAt - 90 * MINUTE), wave_project_id: 102
      },
      {
        id: 'ds-campus', name: '园区监控抽帧', image_count: this.datasetCount('ds-campus'),
        updated_at: this.iso(this.bootAt - 2 * DAY), wave_project_id: 103
      }
    ];
  }

  private datasetCount(datasetId: string): number {
    const base: number = datasetId === 'ds-uav-main' ? 1284 : (datasetId === 'ds-powerline' ? 860 : 2310);
    return base + (this.datasetExtra.get(datasetId) ?? 0);
  }

  private datasetName(datasetId: string): string {
    return this.datasets().find((item: DatasetSummary) => item.id === datasetId)?.name ?? datasetId;
  }

  private versions(projectId: number): Array<ProjectVersionSummary> {
    if (projectId === 101) {
      return [
        {
          id: 'ver-uav-3', version_num: 3, name: '小目标增强', status: 'ready',
          image_count: 1284, train_count: 1027, valid_count: 128, test_count: 129,
          created_at: this.iso(this.bootAt - 26 * HOUR)
        },
        {
          id: 'ver-uav-2', version_num: 2, name: '基线', status: 'ready',
          image_count: 980, train_count: 784, valid_count: 98, test_count: 98,
          created_at: this.iso(this.bootAt - 9 * DAY)
        }
      ];
    }
    if (projectId === 102) {
      return [{
        id: 'ver-pl-1', version_num: 1, name: '首批巡检', status: 'ready',
        image_count: 860, train_count: 688, valid_count: 86, test_count: 86,
        created_at: this.iso(this.bootAt - 4 * DAY)
      }];
    }
    return [{
      id: 'ver-cs-2', version_num: 2, name: '夜间补充', status: 'ready',
      image_count: 2310, train_count: 1848, valid_count: 231, test_count: 231,
      created_at: this.iso(this.bootAt - 6 * DAY)
    }];
  }

  private modelsBody(projectId: number): string {
    const base: Array<ModelSummary> = [
      { id: 'mdl-uav-v2', filename: 'uav-detection-yolo26s-v2.onnx', size_bytes: 37955584, wave_project_id: 101,
        created_at: this.iso(this.bootAt - 2 * DAY) },
      { id: 'mdl-uav-edge', filename: 'uav-detection-yolo26n-edge.onnx', size_bytes: 10912768, wave_project_id: 101,
        created_at: this.iso(this.bootAt - 6 * DAY) },
      { id: 'mdl-pl-v1', filename: 'powerline-rtdetr-l-v1.onnx', size_bytes: 128974848, wave_project_id: 102,
        created_at: this.iso(this.bootAt - 4 * DAY) },
      { id: 'mdl-cs-v2', filename: 'campus-security-yolo11m-v2.onnx', size_bytes: 80740352, wave_project_id: 103,
        created_at: this.iso(this.bootAt - 5 * DAY) }
    ];
    const all: Array<ModelSummary> = this.extraModels.concat(base)
      .filter((model: ModelSummary) => projectId <= 0 || model.wave_project_id === projectId);
    const envelope: ModelListEnvelope = { ok: true, data: all };
    return JSON.stringify(envelope);
  }

  private skus(): Array<ComputeSku> {
    return [
      {
        id: 'hw-910b', provider: 'huawei_modelarts', provider_label: '华为云 ModelArts', chip: 'Ascend 910B',
        gpu_memory_gb: 64, cpu_cores: 24, memory_gb: 192, region: '华东-上海一', price_cents_per_hour: 1280,
        currency: 'CNY', available_count: 12, enabled: true, mock_price: false, notes: ['昇腾 CANN 8.0']
      },
      {
        id: 'autodl-4090', provider: 'autodl', provider_label: 'AutoDL', chip: 'RTX 4090',
        gpu_memory_gb: 24, cpu_cores: 16, memory_gb: 64, region: '内蒙 B 区', price_cents_per_hour: 220,
        currency: 'CNY', available_count: 8, enabled: true, mock_price: false, notes: ['CUDA 12.4']
      },
      {
        id: 'autodl-a800', provider: 'autodl', provider_label: 'AutoDL', chip: 'A800',
        gpu_memory_gb: 80, cpu_cores: 32, memory_gb: 256, region: '北京 A 区', price_cents_per_hour: 598,
        currency: 'CNY', available_count: 3, enabled: true, mock_price: false, notes: ['CUDA 12.4']
      }
    ];
  }

  private account(): BillingAccount {
    const frozen: number = this.frozenCents();
    return {
      currency: 'CNY',
      balance_cents: this.balanceCents,
      frozen_cents: frozen,
      available_cents: this.balanceCents - frozen,
      mock: false
    };
  }

  private frozenCents(): number {
    let total: number = 0;
    const now: number = Date.now();
    this.jobs.forEach((job: DemoJob) => {
      if (job.kind === 'live' && !job.finalized && job.stoppedAt === 0 &&
        this.phase(job, now).status !== 'succeeded') {
        total += job.reservedCents;
      }
    });
    return total;
  }

  private templates(): Array<TaskTemplate> {
    return [
      {
        task_type: 'detect',
        label: '目标检测',
        description: '定位并识别画面中的目标，输出检测框',
        dataset_formats: ['yolo', 'coco', 'voc'],
        recommended_models: [
          { name: 'yolo26', label: 'YOLO26-S', family: 'YOLO · 小目标增强', tasks: ['detect'], pretrained: true },
          { name: 'yolov11', label: 'YOLO11-M', family: 'YOLO', tasks: ['detect'], pretrained: true },
          { name: 'rtdetr', label: 'RT-DETR-L', family: 'Transformer', tasks: ['detect'], pretrained: true }
        ],
        default_model: 'yolo26',
        default_train: { epochs: 100, batch: 'auto', imgsz: 640, optimizer: 'adamw', lr: 0.001, workers: 8, seed: 42 },
        export_formats: ['onnx', 'om']
      },
      {
        task_type: 'segment',
        label: '实例分割',
        description: '像素级目标轮廓',
        dataset_formats: ['yolo', 'coco'],
        recommended_models: [
          { name: 'yolo26-seg', label: 'YOLO26-Seg', family: 'YOLO', tasks: ['segment'], pretrained: true }
        ],
        default_model: 'yolo26-seg',
        default_train: { epochs: 120, batch: 'auto', imgsz: 640, optimizer: 'adamw', lr: 0.001, workers: 8, seed: 42 },
        export_formats: ['onnx']
      },
      {
        task_type: 'classify',
        label: '图像分类',
        description: '整图类别判断',
        dataset_formats: ['folder'],
        recommended_models: [
          { name: 'yolo26-cls', label: 'YOLO26-Cls', family: 'YOLO', tasks: ['classify'], pretrained: true }
        ],
        default_model: 'yolo26-cls',
        default_train: { epochs: 60, batch: 'auto', imgsz: 224, optimizer: 'adamw', lr: 0.001, workers: 8, seed: 42 },
        export_formats: ['onnx']
      }
    ];
  }

  private previewFor(spec: MobileTaskSpec): PipelinePreviewSummary {
    const steps: Array<PipelineStepSummary> = [
      { id: 'step-1', type: 'validate', name: '数据集校验与版本冻结', status: 'ready' },
      { id: 'step-2', type: 'augment', name: '数据增强 · Mosaic + 小目标切片', status: 'ready' },
      { id: 'step-3', type: 'train', name: `模型训练 · ${this.modelLabel(spec.model.name)} × ${spec.train.epochs.toString()} 轮`, status: 'ready' },
      { id: 'step-4', type: 'evaluate', name: '精度评估 · mAP50 / mAP50-95', status: 'ready' },
      { id: 'step-5', type: 'export', name: '导出 ONNX 模型', status: 'ready' },
      { id: 'step-6', type: 'deploy', name: '发布云端推理服务', status: 'ready' }
    ];
    return {
      id: `pipe-${this.randomHex(6)}`,
      status: 'ready',
      task_type: spec.task_type,
      provider: spec.compute.provider,
      steps: steps
    };
  }

  private activityBody(): string {
    const now: number = Date.now();
    const items: Array<DemoEvent> = this.events.slice();
    this.jobs.forEach((job: DemoJob) => {
      const phase: DemoPhase = this.phase(job, now);
      if (phase.status === 'running' || phase.status === 'paused') {
        const event: DemoEvent = new DemoEvent();
        event.id = `live-${job.id}`;
        event.type = 'training';
        event.title = `${job.name}`;
        event.status = phase.status;
        event.subtitle = phase.stage === '训练中' ?
          `第 ${Math.floor(phase.epochFloat).toString()}/${job.epochs.toString()} 轮 · ${job.accelerator}` : phase.stage;
        event.at = now;
        items.push(event);
      }
    });
    items.sort((a: DemoEvent, b: DemoEvent) => b.at - a.at);
    const summaries: Array<ActivitySummary> = items.slice(0, 10).map((event: DemoEvent) => {
      const summary: ActivitySummary = {
        id: event.id,
        type: event.type,
        title: event.title,
        status: event.status,
        subtitle: event.subtitle,
        updated_at: this.iso(event.at)
      };
      return summary;
    });
    const envelope: ActivityEnvelope = { ok: true, data: { items: summaries } };
    return JSON.stringify(envelope);
  }

  private seed(): void {
    const done1: DemoJob = new DemoJob();
    done1.id = 'job-7c41a9e2';
    done1.name = '无人机检测 · YOLO26-S v2';
    done1.projectId = 101;
    done1.datasetId = 'ds-uav-main';
    done1.versionId = 'ver-uav-2';
    done1.kind = 'done';
    done1.epochs = 120;
    done1.finalMap50 = 0.912;
    done1.createdAt = this.bootAt - 2 * DAY - 3 * HOUR;
    done1.remoteJobId = 'ma-train-41c9e2';
    done1.outputModelId = 'mdl-uav-v2';
    done1.outputFile = 'uav-detection-yolo26s-v2.onnx';
    done1.finalized = true;

    const done2: DemoJob = new DemoJob();
    done2.id = 'job-3b90d16f';
    done2.name = '园区安防 · YOLO11-M';
    done2.projectId = 103;
    done2.datasetId = 'ds-campus';
    done2.versionId = 'ver-cs-2';
    done2.kind = 'done';
    done2.epochs = 80;
    done2.modelName = 'yolov11';
    done2.modelLabel = 'YOLO11-M';
    done2.provider = 'autodl';
    done2.accelerator = 'RTX 4090';
    done2.finalMap50 = 0.887;
    done2.createdAt = this.bootAt - 5 * DAY;
    done2.remoteJobId = 'autodl-9d16f0';
    done2.finalized = true;

    const slow: DemoJob = new DemoJob();
    slow.id = 'job-e58f20b3';
    slow.name = '输电线路巡检 · RT-DETR-L';
    slow.projectId = 102;
    slow.datasetId = 'ds-powerline';
    slow.versionId = 'ver-pl-1';
    slow.kind = 'slow';
    slow.epochs = 150;
    slow.slowStartEpoch = 86;
    slow.slowEpochMs = 4000;
    slow.modelName = 'rtdetr';
    slow.modelLabel = 'RT-DETR-L';
    slow.finalMap50 = 0.874;
    slow.createdAt = this.bootAt - 95 * MINUTE;
    slow.progressBase = this.bootAt;
    slow.remoteJobId = 'ma-train-8f20b3';

    this.jobs = [done2, done1, slow];

    this.ledger = [];
    let balance: number = 128640 + 2816 + 4224 + 1250 - 100000;
    balance += 100000;
    this.ledger.push({
      id: 'led-topup-1', entry_type: 'topup', amount_cents: 100000, balance_after_cents: balance,
      frozen_after_cents: 0, description: '账户充值 · 对公转账', created_at: this.iso(this.bootAt - 6 * DAY), mock: false
    });
    balance -= 2816;
    this.ledger.push({
      id: 'led-charge-1', entry_type: 'charge', amount_cents: -2816, balance_after_cents: balance,
      frozen_after_cents: 0, description: '训练消费 · 园区安防 YOLO11-M · RTX 4090 1.28 h',
      created_at: this.iso(this.bootAt - 5 * DAY + 2 * HOUR), mock: false
    });
    balance -= 4224;
    this.ledger.push({
      id: 'led-charge-2', entry_type: 'charge', amount_cents: -4224, balance_after_cents: balance,
      frozen_after_cents: 0, description: '训练消费 · 无人机检测 YOLO26-S v2 · Ascend 910B 3.30 h',
      created_at: this.iso(this.bootAt - 2 * DAY), mock: false
    });
    balance -= 1250;
    this.ledger.push({
      id: 'led-infer-1', entry_type: 'inference', amount_cents: -1250, balance_after_cents: balance,
      frozen_after_cents: 0, description: '推理服务 · 11 月调用 12,500 次',
      created_at: this.iso(this.bootAt - 20 * HOUR), mock: false
    });
    this.balanceCents = balance;

    this.events = [];
    this.pushEvent('deploy', '推理服务已发布 · uav-detection-yolo26s-v2.onnx', 'succeeded',
      'mAP50 91.2% · Ascend 910B', this.bootAt - 2 * DAY);
    this.pushEvent('dataset', '数据集版本 v3 · 小目标增强', 'succeeded',
      '训练 1,027 / 验证 128 / 测试 129', this.bootAt - 26 * HOUR);
    this.pushEvent('annotation', 'AI 自动标注完成 · 52 张图片', 'succeeded',
      '识别 58 个目标 · 已写入数据集', this.bootAt - 27 * HOUR);
  }

  // ---------------------------------------------------------------- 工具

  private pushEvent(type: string, title: string, status: string, subtitle: string, at: number): void {
    const event: DemoEvent = new DemoEvent();
    event.id = `evt-${this.nextCounter().toString()}`;
    event.type = type;
    event.title = title;
    event.status = status;
    event.subtitle = subtitle;
    event.at = at;
    this.events.push(event);
  }

  private latestActivityAt(projectId: number): number {
    let latest: number = this.bootAt - 26 * HOUR;
    this.uploads.forEach((item: DemoUpload) => {
      if (projectId === 101 && item.datasetId === 'ds-uav-main') {
        latest = Math.max(latest, item.createdAt);
      }
    });
    this.jobs.forEach((job: DemoJob) => {
      if (job.projectId === projectId && job.kind === 'live') {
        latest = Math.max(latest, job.createdAt);
      }
    });
    return latest;
  }

  private sortedJobs(): Array<DemoJob> {
    return this.jobs.slice().sort((a: DemoJob, b: DemoJob) => b.createdAt - a.createdAt);
  }

  private estimatedHours(epochs: number): number {
    return 0.18 + epochs * 0.0021;
  }

  private modelLabel(name: string): string {
    if (name === 'yolo26') {
      return 'YOLO26-S';
    }
    if (name === 'yolov11') {
      return 'YOLO11-M';
    }
    if (name === 'rtdetr') {
      return 'RT-DETR-L';
    }
    if (name === 'yolo26-seg') {
      return 'YOLO26-Seg';
    }
    if (name === 'yolo26-cls') {
      return 'YOLO26-Cls';
    }
    return name.toUpperCase();
  }

  private providerLabel(provider: string): string {
    if (provider === 'huawei_modelarts') {
      return '华为云 ModelArts';
    }
    if (provider === 'autodl') {
      return 'AutoDL';
    }
    return '本地 GPU 节点';
  }

  private shortProjectName(name: string): string {
    if (name.startsWith('低空无人机')) {
      return '无人机检测';
    }
    return name;
  }

  private projectSlug(projectId: number): string {
    return this.projects().find((item: ProjectSummary) => item.id === projectId)?.slug ?? 'wave';
  }

  private keyFromFileName(fileName: string): string {
    const match: RegExpMatchArray | null = fileName.match(/demo_uav_\d{2}/);
    return match ? match[0] : DEMO_LIBRARY_KEYS[0];
  }

  private formValue(body: string, name: string): string {
    const pairs: Array<string> = body.split('&');
    for (let index = 0; index < pairs.length; index++) {
      const pair: Array<string> = pairs[index].split('=');
      if (pair[0] === name && pair.length > 1) {
        return decodeURIComponent(pair[1]);
      }
    }
    return '';
  }

  private queryString(query: string, name: string): string {
    return this.formValue(query, name);
  }

  private queryNumber(query: string, name: string): number {
    const value: number = Number(this.formValue(query, name));
    return Number.isFinite(value) ? value : 0;
  }

  private ok(body: string, delayMs: number): DemoResponse {
    return { statusCode: 200, body: body, delayMs: delayMs };
  }

  private error(statusCode: number, detail: string): DemoResponse {
    const envelope: DemoErrorEnvelope = { ok: false, error: detail, detail: detail };
    return { statusCode: statusCode, body: JSON.stringify(envelope), delayMs: 200 };
  }

  private nextCounter(): number {
    this.counter += 1;
    return this.counter;
  }

  private randomHex(length: number): string {
    const alphabet: string = '0123456789abcdef';
    let value: string = '';
    for (let index = 0; index < length; index++) {
      value += alphabet.charAt(Math.floor(Math.random() * 16));
    }
    return value;
  }

  private clamp(value: number, minimum: number, maximum: number): number {
    return Math.min(maximum, Math.max(minimum, value));
  }

  private round(value: number, digits: number): number {
    const factor: number = Math.pow(10, digits);
    return Math.round(value * factor) / factor;
  }

  private pad(value: number): string {
    return value < 10 ? `0${value.toString()}` : value.toString();
  }

  private iso(ms: number): string {
    const date: Date = new Date(ms);
    return `${date.getFullYear().toString()}-${this.pad(date.getMonth() + 1)}-${this.pad(date.getDate())}` +
      `T${this.pad(date.getHours())}:${this.pad(date.getMinutes())}:${this.pad(date.getSeconds())}`;
  }

  private clock(ms: number): string {
    const date: Date = new Date(ms);
    return `${this.pad(date.getHours())}:${this.pad(date.getMinutes())}:${this.pad(date.getSeconds())}`;
  }

  private dateCode(ms: number): string {
    const date: Date = new Date(ms);
    return `${date.getFullYear().toString()}${this.pad(date.getMonth() + 1)}${this.pad(date.getDate())}`;
  }
}
