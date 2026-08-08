import { Context } from '@kit.AbilityKit';
import { CameraFrameController, CameraFrameListener } from '../camera/CameraFrameController';
import { CompressedFrame, FrameCompressor } from '../camera/FrameCompressor';
import { OverlayMapper } from '../inference/OverlayMapper';
import {
  InferenceData,
  InferencePrediction,
  InferenceTopKItem,
  ModelSummary,
  OverlayBox
} from '../models/InferenceModels';
import { ApiClient } from '../services/ApiClient';
import { InferenceService } from '../services/InferenceService';
import { ProjectSummary } from '../models/ConsoleModels';
import { DEFAULT_DEV_API_ADDRESS } from '../config/MobileConfig';

const DEFAULT_FRAME_INTERVAL_MS: number = 500;
const MAX_ADAPTIVE_INTERVAL_MS: number = 2000;

class PanelCameraListener implements CameraFrameListener {
  private readonly frameHandler: (jpeg: ArrayBuffer) => void;
  private readonly statusHandler: (message: string, ready: boolean) => void;

  constructor(frameHandler: (jpeg: ArrayBuffer) => void,
    statusHandler: (message: string, ready: boolean) => void) {
    this.frameHandler = frameHandler;
    this.statusHandler = statusHandler;
  }

  onFrame(jpeg: ArrayBuffer): void {
    this.frameHandler(jpeg);
  }

  onStatus(message: string, ready: boolean): void {
    this.statusHandler(message, ready);
  }
}

@Component
export struct InferencePanel {
  @Prop apiAddress: string = '';
  @Prop token: string = '';
  @Prop projects: Array<ProjectSummary> = [];
  @Prop initialProjectId: number = 0;
  onUnauthorized: () => void = () => {
  };

  private readonly surfaceController: XComponentController = new XComponentController();
  private cameraController: CameraFrameController | null = null;
  private frameTimer: number = -1;
  private surfaceId: string = '';
  private client: ApiClient = new ApiClient(DEFAULT_DEV_API_ADDRESS);
  private service: InferenceService = new InferenceService(this.client);
  private compressor: FrameCompressor = new FrameCompressor();
  private active: boolean = true;

  @State private models: Array<ModelSummary> = [];
  @State private selectedProjectId: number = 0;
  @State private selectedModelId: string = '';
  @State private cameraReady: boolean = false;
  @State private cameraPurposeAccepted: boolean = false;
  @State private loadingModels: boolean = false;
  @State private inferenceBusy: boolean = false;
  @State private continuous: boolean = false;
  @State private statusMessage: string = '等待摄像头预览 Surface';
  @State private errorMessage: string = '';
  @State private overlays: Array<OverlayBox> = [];
  @State private lastResult: InferenceData | null = null;
  @State private previewWidth: number = 0;
  @State private previewHeight: number = 0;
  @State private baseFrameIntervalMs: number = DEFAULT_FRAME_INTERVAL_MS;
  @State private adaptiveFrameIntervalMs: number = DEFAULT_FRAME_INTERVAL_MS;
  @State private uploadedFrames: number = 0;
  @State private skippedFrames: number = 0;
  @State private sessionStartedAt: number = 0;
  @State private lastClientRttMs: number = 0;
  @State private lastUploadBytes: number = 0;
  @State private lastOutputWidth: number = 0;
  @State private lastOutputHeight: number = 0;

  aboutToAppear(): void {
    this.active = true;
    this.client.setApiBase(this.apiAddress);
    this.client.setUnauthorizedHandler(() => {
      this.stopContinuous();
      this.onUnauthorized();
    });
    this.selectedProjectId = this.initialProjectId > 0 ?
      this.initialProjectId : (this.projects[0]?.id ?? 0);
    this.loadModels();
  }

  onPageShow(): void {
    this.active = true;
    if (this.cameraPurposeAccepted && this.surfaceId.length > 0 && !this.cameraReady) {
      this.initializeCamera();
    }
  }

  onPageHide(): void {
    this.active = false;
    this.stopContinuous();
    this.client.cancelAll();
    this.releaseCamera();
  }

  aboutToDisappear(): void {
    this.active = false;
    this.stopContinuous();
    this.client.cancelAll();
    this.releaseCamera();
  }

  build(): void {
    NavDestination() {
      Scroll() {
        Column({ space: 14 }) {
        Row() {
          Column({ space: 3 }) {
            Text('摄像头云推理')
              .fontSize(20)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
            Text('Camera Kit JPEG 抽帧 → JWT → 用户自有 ONNX Runtime')
              .fontSize(11)
              .fontColor($r('app.color.text_muted'))
          }
          .alignItems(HorizontalAlign.Start)
          Blank()
          if (this.loadingModels) {
            LoadingProgress()
              .width(22)
              .height(22)
              .color($r('app.color.brand_primary'))
          }
          Button('刷新模型')
            .fontSize(11)
            .height(32)
            .backgroundColor($r('app.color.brand_primary'))
            .borderRadius(16)
            .onClick(() => {
              this.loadModels();
            })
        }
        .width('100%')

        Stack({ alignContent: Alignment.TopStart }) {
          XComponent({
            id: 'wave-camera-preview',
            type: XComponentType.SURFACE,
            controller: this.surfaceController
          })
            .width('100%')
            .height(300)
            .onLoad(() => {
              this.surfaceId = this.surfaceController.getXComponentSurfaceId();
              this.statusMessage = '摄像头尚未开启；请先阅读下方上传用途并主动授权。';
            })
            .onDestroy(() => {
              this.surfaceId = '';
              this.releaseCamera();
            })
          ForEach(this.overlays, (box: OverlayBox, index: number) => {
            Column() {
              Text(`${box.label} ${(box.confidence * 100).toFixed(1)}%`)
                .fontSize(10)
                .fontColor('#FFFFFF')
                .padding({ left: 4, right: 4, top: 2, bottom: 2 })
                .backgroundColor('#DC2626')
            }
            .alignItems(HorizontalAlign.Start)
            .width(box.width)
            .height(box.height)
            .border({ width: 2, color: '#EF4444' })
            .position({ x: box.x, y: box.y })
          }, (box: OverlayBox, index: number) => `${index.toString()}-${box.label}-${box.x.toFixed(1)}`)
        }
        .width('100%')
        .height(300)
        .backgroundColor('#0F172A')
        .borderRadius(14)
        .clip(true)
        .onAreaChange((oldValue: Area, newValue: Area) => {
          this.previewWidth = this.lengthValue(newValue.width);
          this.previewHeight = this.lengthValue(newValue.height);
          this.updateOverlays();
        })

        Text(this.statusMessage)
          .width('100%')
          .fontSize(11)
          .fontColor(this.cameraReady ? '#15803D' : $r('app.color.text_muted'))
        if (!this.cameraPurposeAccepted) {
          Text('用途说明：后置摄像头用于当前页面预览。开始推理后，客户端会将压缩 JPEG 抽帧上传到当前 WAVE API，只用于当次推理，本地不默认保存。拒绝授权不影响其他控制台页面。')
            .width('100%')
            .fontSize(10)
            .fontColor($r('app.color.text_muted'))
          Button('了解并请求摄像头权限')
            .width('100%')
            .height(36)
            .backgroundColor($r('app.color.brand_primary'))
            .borderRadius(18)
            .onClick(() => {
              this.cameraPurposeAccepted = true;
              this.initializeCamera();
            })
        } else if (!this.cameraReady) {
          Button('重试授权/初始化（若已永久拒绝，请先到系统设置中允许）')
            .width('100%')
            .height(40)
            .fontSize(10)
            .backgroundColor('#334155')
            .onClick(() => {
              this.restartCamera();
            })
        }
        if (this.errorMessage.length > 0) {
          Text(this.errorMessage)
            .width('100%')
            .fontSize(11)
            .fontColor('#B91C1C')
            .padding(10)
            .backgroundColor($r('app.color.soft_red'))
            .borderRadius(10)
        }

        Text('选择项目')
          .width('100%')
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
        if (this.projects.length === 0) {
          Text('当前工作区没有可读项目。')
            .width('100%')
            .fontSize(11)
            .fontColor('#92400E')
        } else {
          ForEach(this.projects, (project: ProjectSummary) => {
            Button(project.name)
              .width('100%')
              .fontSize(10)
              .enabled(!this.continuous && !this.inferenceBusy)
              .backgroundColor(project.id === this.selectedProjectId ? $r('app.color.brand_primary') : '#64748B')
              .borderRadius(16)
              .onClick(() => {
                this.selectProject(project.id);
              })
          }, (project: ProjectSummary) => `inference-project-${project.id.toString()}`)
        }

        Text('选择项目内 ONNX 模型')
          .width('100%')
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
        if (this.models.length === 0) {
          Text('当前账号没有 ONNX 模型。请先从 Web/控制面上传真实 ONNX 文件；客户端不会生成固定检测结果。')
            .width('100%')
            .fontSize(12)
            .fontColor('#92400E')
            .padding(14)
            .backgroundColor($r('app.color.soft_yellow'))
            .borderRadius(12)
        } else {
          ForEach(this.models, (model: ModelSummary) => {
            Row() {
              Column({ space: 3 }) {
                Text(model.filename)
                  .fontSize(13)
                  .fontColor($r('app.color.text_primary'))
                  .maxLines(2)
                Text(`${(model.size_bytes / 1024 / 1024).toFixed(2)} MB · ${model.created_at ?? '版本时间未知'}`)
                  .fontSize(9)
                  .fontColor($r('app.color.text_muted'))
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)
              Text(model.id === this.selectedModelId ? '已选择' : '选择')
                .fontSize(11)
                .fontColor(model.id === this.selectedModelId ? '#15803D' : $r('app.color.brand_text'))
            }
            .width('100%')
            .padding(12)
            .backgroundColor(model.id === this.selectedModelId ?
              $r('app.color.soft_green') : $r('app.color.surface_background'))
            .borderRadius(12)
            .onClick(() => {
              this.selectedModelId = model.id;
              this.overlays = [];
              this.lastResult = null;
            })
          }, (model: ModelSummary) => model.id)
        }

        Text('抽帧目标（网络拥塞时会自适应降速）')
          .width('100%')
          .fontSize(12)
          .fontColor($r('app.color.text_secondary'))
        Row({ space: 8 }) {
          Button('5 FPS')
            .layoutWeight(1)
            .fontSize(9)
            .height(32)
            .enabled(!this.continuous)
            .backgroundColor(this.baseFrameIntervalMs === 200 ? $r('app.color.brand_primary') : '#64748B')
            .borderRadius(16)
            .onClick(() => {
              this.selectFrameInterval(200);
            })
          Button('2 FPS')
            .layoutWeight(1)
            .fontSize(9)
            .height(32)
            .enabled(!this.continuous)
            .backgroundColor(this.baseFrameIntervalMs === 500 ? $r('app.color.brand_primary') : '#64748B')
            .borderRadius(16)
            .onClick(() => {
              this.selectFrameInterval(500);
            })
          Button('1 FPS')
            .layoutWeight(1)
            .fontSize(9)
            .height(32)
            .enabled(!this.continuous)
            .backgroundColor(this.baseFrameIntervalMs === 1000 ? $r('app.color.brand_primary') : '#64748B')
            .borderRadius(16)
            .onClick(() => {
              this.selectFrameInterval(1000);
            })
          Button('0.5 FPS')
            .layoutWeight(1)
            .fontSize(9)
            .height(32)
            .enabled(!this.continuous)
            .backgroundColor(this.baseFrameIntervalMs === 2000 ? $r('app.color.brand_primary') : '#64748B')
            .borderRadius(16)
            .onClick(() => {
              this.selectFrameInterval(2000);
            })
        }
        .width('100%')
        Row({ space: 10 }) {
          Button(this.continuous ? '停止抽帧' : '开始抽帧推理')
            .layoutWeight(1)
            .height(42)
            .enabled(this.cameraReady && this.selectedModelId.length > 0 && !this.inferenceBusy)
            .backgroundColor(this.continuous ? '#B91C1C' : $r('app.color.brand_primary'))
            .borderRadius(21)
            .onClick(() => {
              if (this.continuous) {
                this.stopContinuous();
              } else {
                this.startContinuous();
              }
            })
          if (this.inferenceBusy) {
            LoadingProgress()
              .width(30)
              .height(30)
              .color($r('app.color.brand_primary'))
          }
        }
        .width('100%')
        Text(`当前间隔 ${(this.adaptiveFrameIntervalMs / 1000).toFixed(1)}s · 有效 ${this.effectiveFps().toFixed(2)} FPS · 上传 ${this.uploadedFrames.toString()} · 跳过 ${this.skippedFrames.toString()}`)
          .fontSize(10)
          .fontColor($r('app.color.brand_text'))
        Text(`上次客户端 RTT ${this.lastClientRttMs.toFixed(0)} ms · ${(this.lastUploadBytes / 1024).toFixed(1)} KB · ${this.lastOutputWidth.toString()}×${this.lastOutputHeight.toString()} JPEG。长边限 640、quality 72；上个请求未完成时不会并发上传。`)
          .fontSize(10)
          .fontColor($r('app.color.text_muted'))
        Text('原图不落盘；停止、离开页面或进入后台后会停止调度并释放相机。')
          .fontSize(10)
          .fontColor($r('app.color.text_muted'))

        if (this.lastResult) {
          Column({ space: 5 }) {
            Text('真实后端响应')
              .fontSize(15)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_primary'))
            Text(`${this.lastResult.runtime} · ONNX ${this.lastResult.latency_ms.toFixed(1)} ms · 总计 ${this.lastResult.server_total_latency_ms.toFixed(1)} ms`)
              .fontSize(11)
              .fontColor($r('app.color.brand_text'))
            Text(`${this.lastResult.task_type} · ${this.lastResult.predictions.length} 结果 · request ${this.lastResult.request_id}`)
              .fontSize(10)
              .fontColor($r('app.color.text_muted'))
              .maxLines(2)
            Text(`模型版本 ${this.lastResult.model_version ?? '未知'} · 输入 ${this.lastResult.image.width}×${this.lastResult.image.height}`)
              .fontSize(10)
              .fontColor($r('app.color.text_muted'))
            if (this.classificationTopK().length > 0) {
              Text('分类 Top-K')
                .fontSize(11)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_primary'))
              ForEach(this.classificationTopK(), (item: InferenceTopKItem) => {
                Text(`${item.class_name} · ${(item.confidence * 100).toFixed(1)}%`)
                  .fontSize(10)
                  .fontColor($r('app.color.text_secondary'))
              }, (item: InferenceTopKItem) => `${item.class_id.toString()}-${item.class_name}`)
            }
            if (this.visiblePredictions().length > 0) {
              Text('结构化结果（最多显示 20 条）')
                .fontSize(11)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_primary'))
              ForEach(this.visiblePredictions(), (prediction: InferencePrediction, index: number) => {
                Column({ space: 2 }) {
                  Text(`${prediction.class_name} · ${(prediction.confidence * 100).toFixed(1)}%`)
                    .fontSize(10)
                    .fontColor($r('app.color.text_primary'))
                  Text(this.predictionMeta(prediction))
                    .fontSize(9)
                    .fontColor($r('app.color.text_muted'))
                    .maxLines(2)
                }
                .width('100%')
                .alignItems(HorizontalAlign.Start)
              }, (prediction: InferencePrediction, index: number) =>
                `${index.toString()}-${prediction.class_id.toString()}-${prediction.class_name}`)
            }
          }
          .width('100%')
          .padding(13)
          .backgroundColor($r('app.color.soft_purple'))
          .borderRadius(12)
        }
      }
        .width('100%')
        .padding(18)
      }
      .width('100%')
      .height('100%')
    }
    .title('摄像头云推理')
  }

  private async loadModels(): Promise<void> {
    if (this.token.length === 0) {
      return;
    }
    this.loadingModels = true;
    this.errorMessage = '';
    this.client.setApiBase(this.apiAddress);
    try {
      this.models = await this.service.models(this.token, this.selectedProjectId);
      if (this.models.length > 0 && !this.models.some((model: ModelSummary) =>
        model.id === this.selectedModelId)) {
        this.selectedModelId = this.models[0].id;
      }
    } catch (error) {
      this.errorMessage = this.errorText(error, 'ONNX 模型加载失败');
    } finally {
      this.loadingModels = false;
    }
  }

  private async selectProject(projectId: number): Promise<void> {
    this.stopContinuous();
    this.selectedProjectId = projectId;
    this.selectedModelId = '';
    this.models = [];
    this.overlays = [];
    this.lastResult = null;
    await this.loadModels();
  }

  private async initializeCamera(): Promise<void> {
    if (!this.cameraPurposeAccepted || this.surfaceId.length === 0 || this.cameraController) {
      return;
    }
    const context: Context | undefined = this.getUIContext().getHostContext();
    if (!context) {
      this.statusMessage = '无法取得 UIAbility Context，摄像头未启动';
      return;
    }
    const listener: CameraFrameListener = new PanelCameraListener(
      (jpeg: ArrayBuffer) => {
        this.handleFrame(jpeg);
      },
      (message: string, ready: boolean) => {
        this.statusMessage = message;
        this.cameraReady = ready;
        if (!ready) {
          this.stopContinuous();
        }
      });
    this.cameraController = new CameraFrameController(context, listener);
    await this.cameraController.requestPermissionAndStart(this.surfaceId);
  }

  private async releaseCamera(): Promise<void> {
    const controller: CameraFrameController | null = this.cameraController;
    this.cameraController = null;
    this.cameraReady = false;
    if (controller) {
      await controller.release();
    }
  }

  private async restartCamera(): Promise<void> {
    this.stopContinuous();
    await this.releaseCamera();
    await this.initializeCamera();
  }

  private startContinuous(): void {
    if (!this.cameraController || !this.cameraReady || this.selectedModelId.length === 0) {
      return;
    }
    this.stopContinuous();
    this.continuous = true;
    this.active = true;
    this.sessionStartedAt = Date.now();
    this.uploadedFrames = 0;
    this.skippedFrames = 0;
    this.adaptiveFrameIntervalMs = this.baseFrameIntervalMs;
    this.cameraController.capture();
    this.scheduleNextFrame();
  }

  private scheduleNextFrame(): void {
    if (!this.continuous) {
      return;
    }
    this.frameTimer = setTimeout(() => {
      if (!this.continuous) {
        return;
      }
      if (!this.inferenceBusy && this.cameraController) {
        this.cameraController.capture();
      } else {
        this.skippedFrames += 1;
      }
      this.scheduleNextFrame();
    }, this.adaptiveFrameIntervalMs);
  }

  private stopContinuous(): void {
    if (this.frameTimer >= 0) {
      clearTimeout(this.frameTimer);
      this.frameTimer = -1;
    }
    this.continuous = false;
  }

  private async handleFrame(jpeg: ArrayBuffer): Promise<void> {
    if (!this.active || this.inferenceBusy ||
      this.selectedModelId.length === 0 || this.token.length === 0) {
      this.skippedFrames += 1;
      return;
    }
    this.inferenceBusy = true;
    this.errorMessage = '';
    const startedAt: number = Date.now();
    try {
      const compressed: CompressedFrame = await this.compressor.jpeg(jpeg, 640, 72);
      const result: InferenceData = await this.service.infer(
        this.selectedModelId, compressed.data, 0.25, this.token);
      if (!this.active) {
        return;
      }
      this.lastResult = result;
      this.uploadedFrames += 1;
      this.lastClientRttMs = Date.now() - startedAt;
      this.lastUploadBytes = compressed.data.byteLength;
      this.lastOutputWidth = compressed.output_width;
      this.lastOutputHeight = compressed.output_height;
      this.adaptFrameInterval(this.lastClientRttMs);
      this.updateOverlays();
      this.statusMessage = `已完成真实 ONNX 推理 · ${this.lastResult.request_id}`;
    } catch (error) {
      this.errorMessage = this.errorText(error, '摄像头帧推理失败');
      this.stopContinuous();
    } finally {
      this.inferenceBusy = false;
    }
  }

  private selectFrameInterval(intervalMs: number): void {
    this.baseFrameIntervalMs = intervalMs;
    this.adaptiveFrameIntervalMs = intervalMs;
  }

  private adaptFrameInterval(clientRttMs: number): void {
    if (clientRttMs > this.adaptiveFrameIntervalMs * 1.5) {
      const congestionInterval: number = Math.round(clientRttMs * 0.75);
      this.adaptiveFrameIntervalMs = Math.min(
        MAX_ADAPTIVE_INTERVAL_MS,
        Math.max(this.baseFrameIntervalMs, congestionInterval));
      return;
    }
    if (clientRttMs < this.baseFrameIntervalMs &&
      this.adaptiveFrameIntervalMs > this.baseFrameIntervalMs) {
      this.adaptiveFrameIntervalMs = Math.max(
        this.baseFrameIntervalMs, this.adaptiveFrameIntervalMs - 100);
    }
  }

  private effectiveFps(): number {
    if (this.sessionStartedAt <= 0 || this.uploadedFrames <= 0) {
      return 0;
    }
    const elapsedSeconds: number = Math.max((Date.now() - this.sessionStartedAt) / 1000, 0.001);
    return this.uploadedFrames / elapsedSeconds;
  }

  private updateOverlays(): void {
    if (!this.lastResult) {
      this.overlays = [];
      return;
    }
    this.overlays = OverlayMapper.cover(
      this.lastResult.predictions,
      this.lastResult.image.width,
      this.lastResult.image.height,
      this.previewWidth,
      this.previewHeight);
  }

  private classificationTopK(): Array<InferenceTopKItem> {
    if (!this.lastResult || !this.lastResult.top_k) {
      return [];
    }
    return this.lastResult.top_k;
  }

  private visiblePredictions(): Array<InferencePrediction> {
    if (!this.lastResult) {
      return [];
    }
    return this.lastResult.predictions.slice(0, 20);
  }

  private predictionMeta(prediction: InferencePrediction): string {
    let meta: string = '无 bbox';
    if (prediction.bbox) {
      meta = `bbox ${prediction.bbox.x.toFixed(1)},${prediction.bbox.y.toFixed(1)} ` +
        `${prediction.bbox.width.toFixed(1)}×${prediction.bbox.height.toFixed(1)}`;
    }
    if (prediction.track_id !== undefined && prediction.track_id !== null) {
      meta += ` · track ${prediction.track_id}`;
    }
    if (prediction.timestamp_ms !== undefined && prediction.timestamp_ms !== null) {
      meta += ` · ${prediction.timestamp_ms.toFixed(0)} ms`;
    }
    if (prediction.polygon && prediction.polygon.length > 0) {
      meta += ` · polygon ${prediction.polygon.length.toString()} 值`;
    }
    if ((prediction.mask_rle && prediction.mask_rle.length > 0) || prediction.mask) {
      meta += ' · mask';
    }
    return meta;
  }

  private lengthValue(value: Length): number {
    if (typeof value === 'number') {
      return value;
    }
    if (typeof value === 'string') {
      return Number.parseFloat(value);
    }
    return 0;
  }

  private errorText(error: Object, fallback: string): string {
    if (error instanceof Error && error.message.length > 0) {
      return error.message;
    }
    return fallback;
  }
}
