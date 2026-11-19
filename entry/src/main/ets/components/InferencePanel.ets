import { Context } from '@kit.AbilityKit';
import { CameraFrameController, CameraFrameListener } from '../camera/CameraFrameController';
import { CompressedFrame, FrameCompressor } from '../camera/FrameCompressor';
import { OverlayMapper } from '../inference/OverlayMapper';
import {
  InferenceData,
  InferencePrediction,
  ModelSummary,
  OverlayBox
} from '../models/InferenceModels';
import { ApiClient } from '../services/ApiClient';
import { InferenceService } from '../services/InferenceService';
import { ProjectSummary } from '../models/ConsoleModels';
import { DEFAULT_DEV_API_ADDRESS, DEMO_BUILD } from '../config/MobileConfig';
import { DemoCloud } from '../demo/DemoCloud';
import { DEMO_SCENE_KEYS, demoMedia } from '../demo/DemoMedia';
import { BRAND_GRADIENT, BUTTON_GRADIENT, WaveColors } from '../theme/WaveTheme';

const DEFAULT_FRAME_INTERVAL_MS: number = DEMO_BUILD ? 200 : 500;
const MAX_ADAPTIVE_INTERVAL_MS: number = 2000;
const SCENE_NAMES: Array<string> = ['街区路口', '训练场', '园区远景', '山地林区', '电力走廊', '居民区围栏'];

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

@Styles
function inferenceCard() {
  .backgroundColor(Color.White)
  .borderRadius(20)
  .shadow({ radius: 18, color: '#144D1BD6', offsetX: 0, offsetY: 6 })
}

@Extend(Text)
function chipText(selected: boolean) {
  .fontSize(13)
  .fontWeight(selected ? FontWeight.Medium : FontWeight.Normal)
  .fontColor(selected ? Color.White : WaveColors.TEXT_2)
  .padding({ left: 14, right: 14, top: 8, bottom: 8 })
  .borderRadius(16)
  .backgroundColor(selected ? WaveColors.PRIMARY : WaveColors.SURFACE_MUTED)
}

@Component
export struct InferencePanel {
  @Prop apiAddress: string = '';
  @Prop token: string = '';
  @Prop projects: Array<ProjectSummary> = [];
  @Prop initialProjectId: number = 0;
  @Prop initialModelId: string = '';
  onUnauthorized: () => void = () => {
  };

  @Consume('pathStack') pathStack: NavPathStack;
  @StorageProp('waveTopInset') private topInset: number = 36;
  @StorageProp('waveBottomInset') private bottomInset: number = 20;

  private readonly surfaceController: XComponentController = new XComponentController();
  private cameraController: CameraFrameController | null = null;
  private frameTimer: number = -1;
  private surfaceId: string = '';
  private client: ApiClient = new ApiClient(DEFAULT_DEV_API_ADDRESS);
  private service: InferenceService = new InferenceService(this.client);
  private compressor: FrameCompressor = new FrameCompressor();
  private active: boolean = true;
  private lifecycleGeneration: number = 0;
  private latencyTotal: number = 0;

  @State private models: Array<ModelSummary> = [];
  @State private selectedProjectId: number = 0;
  @State private selectedModelId: string = '';
  @State private cameraReady: boolean = false;
  @State private cameraPurposeAccepted: boolean = false;
  @State private loadingModels: boolean = false;
  @State private inferenceBusy: boolean = false;
  @State private continuous: boolean = false;
  @State private statusMessage: string = '';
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
  @State private sceneIndex: number = 0;
  @State private kenScale: number = 1.0;
  @State private kenOffset: number = 0;

  aboutToAppear(): void {
    this.active = true;
    this.client.setApiBase(this.apiAddress);
    this.client.setUnauthorizedHandler(() => {
      this.stopContinuous();
      this.onUnauthorized();
    });
    this.selectedProjectId = this.initialProjectId > 0 ?
      this.initialProjectId : (this.projects[0]?.id ?? 0);
    this.selectedModelId = this.initialModelId;
    if (DEMO_BUILD) {
      this.cameraPurposeAccepted = true;
      this.cameraReady = true;
      DemoCloud.shared().setActiveScene(DEMO_SCENE_KEYS[0]);
      this.statusMessage = '视频源已接入，点击开始识别';
    } else {
      this.statusMessage = '开启摄像头后即可开始识别';
    }
    this.loadModels();
  }

  onPageShow(): void {
    this.active = true;
    if (!DEMO_BUILD && this.cameraPurposeAccepted && this.surfaceId.length > 0 && !this.cameraReady) {
      this.initializeCamera();
    }
  }

  onPageHide(): void {
    this.active = false;
    this.lifecycleGeneration += 1;
    this.stopContinuous();
    this.client.cancelAll();
    if (!DEMO_BUILD) {
      this.releaseCamera();
    }
  }

  aboutToDisappear(): void {
    this.active = false;
    this.lifecycleGeneration += 1;
    this.stopContinuous();
    this.client.cancelAll();
    if (!DEMO_BUILD) {
      this.releaseCamera();
    }
  }

  build(): void {
    NavDestination() {
      Stack({ alignContent: Alignment.Top }) {
        Scroll() {
          Column() {
            Stack({ alignContent: Alignment.Top }) {
              Column()
                .width('100%')
                .height(170 + this.topInset)
                .linearGradient({ direction: GradientDirection.Bottom, colors: BRAND_GRADIENT })
              Row({ space: 12 }) {
                Stack() {
                  SymbolGlyph($r('sys.symbol.chevron_left'))
                    .fontSize(22)
                    .fontColor([Color.White])
                }
                .width(40)
                .height(40)
                .borderRadius(20)
                .backgroundColor('#26FFFFFF')
                .onClick(() => {
                  this.pathStack.pop();
                })
                Column({ space: 2 }) {
                  Text('实时识别')
                    .fontSize(22)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(Color.White)
                  Text('画面实时上传 · 云端模型推理 · 结果回传')
                    .fontSize(12)
                    .fontColor(WaveColors.TEXT_ON_DARK_2)
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
                if (this.loadingModels) {
                  LoadingProgress()
                    .width(24)
                    .height(24)
                    .color(Color.White)
                }
              }
              .width('100%')
              .padding({ left: 18, right: 18, top: 12 + this.topInset })
            }
            Column({ space: 16 }) {
              this.ViewfinderCard()
              this.StatsRow()
              this.ControlCard()
              if (this.errorMessage.length > 0) {
                Text(this.errorMessage)
                  .width('100%')
                  .fontSize(13)
                  .fontColor(WaveColors.DANGER)
                  .padding(14)
                  .borderRadius(14)
                  .backgroundColor(WaveColors.DANGER_PALE)
              }
              if (this.lastResult) {
                this.ResultCard()
              }
            }
            .width('100%')
            .padding({ left: 16, right: 16, bottom: 32 + this.bottomInset })
            .margin({ top: -96 })
          }
          .width('100%')
        }
        .width('100%')
        .height('100%')
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
        Column()
          .width('100%')
          .height(this.topInset)
          .backgroundColor(WaveColors.PRIMARY_DARK)
      }
      .width('100%')
      .height('100%')
      .backgroundColor(WaveColors.PAGE)
    }
    .hideTitleBar(true)
  }

  @Builder
  private ViewfinderCard(): void {
    Column({ space: 12 }) {
      Stack({ alignContent: Alignment.TopStart }) {
        if (DEMO_BUILD) {
          Stack({ alignContent: Alignment.TopStart }) {
            Image(demoMedia(DEMO_SCENE_KEYS[this.sceneIndex]))
              .width('100%')
              .height('100%')
              .objectFit(ImageFit.Cover)
            this.OverlayLayer()
          }
          .width('100%')
          .height('100%')
          .scale({ x: this.kenScale, y: this.kenScale })
          .translate({ x: this.kenOffset })
        } else {
          XComponent({
            id: 'wave-camera-preview',
            type: XComponentType.SURFACE,
            controller: this.surfaceController
          })
            .width('100%')
            .height('100%')
            .onLoad(() => {
              this.surfaceId = this.surfaceController.getXComponentSurfaceId();
            })
            .onDestroy(() => {
              this.surfaceId = '';
              this.releaseCamera();
            })
          this.OverlayLayer()
        }
        Row({ space: 6 }) {
          Circle()
            .width(8)
            .height(8)
            .fill(this.continuous ? '#FF4D4F' : '#9A97B0')
          Text(this.continuous ? 'LIVE' : (this.cameraReady ? '就绪' : '未开启'))
            .fontSize(11)
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)
        }
        .padding({ left: 8, right: 10, top: 4, bottom: 4 })
        .borderRadius(12)
        .backgroundColor('#80000000')
        .position({ x: 12, y: 12 })
        if (this.continuous) {
          Text(`${this.effectiveFps().toFixed(1)} FPS`)
            .fontSize(11)
            .fontWeight(FontWeight.Bold)
            .fontColor(WaveColors.DETECTION)
            .padding({ left: 8, right: 8, top: 4, bottom: 4 })
            .borderRadius(12)
            .backgroundColor('#80000000')
            .position({ x: '100%', y: 12 })
            .translate({ x: -78 })
          Text(`云端 ${this.serverLatency()} ms · ${this.overlays.length.toString()} 个目标`)
            .fontSize(11)
            .fontColor(Color.White)
            .padding({ left: 8, right: 8, top: 4, bottom: 4 })
            .borderRadius(12)
            .backgroundColor('#80000000')
            .position({ x: 12, y: '100%' })
            .translate({ y: -36 })
        }
        if (!this.cameraReady && !DEMO_BUILD) {
          Column({ space: 10 }) {
            SymbolGlyph($r('sys.symbol.camera_fill'))
              .fontSize(34)
              .fontColor([WaveColors.PRIMARY_LIGHT])
            Text(this.cameraPurposeAccepted ? '正在开启摄像头…' : '摄像头未开启')
              .fontSize(13)
              .fontColor(WaveColors.TEXT_ON_DARK_2)
          }
          .width('100%')
          .height('100%')
          .justifyContent(FlexAlign.Center)
        }
      }
      .width('100%')
      .aspectRatio(DEMO_BUILD ? 16 / 9 : 4 / 3)
      .backgroundColor(WaveColors.VIEWFINDER)
      .borderRadius(18)
      .clip(true)
      .onAreaChange((oldValue: Area, newValue: Area) => {
        this.previewWidth = this.lengthValue(newValue.width);
        this.previewHeight = this.lengthValue(newValue.height);
        this.updateOverlays();
      })
      if (DEMO_BUILD) {
        Scroll() {
          Row({ space: 8 }) {
            ForEach(SCENE_NAMES, (name: string, index: number) => {
              Row({ space: 6 }) {
                SymbolGlyph($r('sys.symbol.camera_fill'))
                  .fontSize(13)
                  .fontColor([index === this.sceneIndex ? Color.White : WaveColors.TEXT_3])
                Text(name)
                  .fontSize(13)
                  .fontColor(index === this.sceneIndex ? Color.White : WaveColors.TEXT_2)
              }
              .padding({ left: 12, right: 14, top: 8, bottom: 8 })
              .borderRadius(16)
              .backgroundColor(index === this.sceneIndex ? WaveColors.PRIMARY : WaveColors.SURFACE_MUTED)
              .onClick(() => {
                this.selectScene(index);
              })
            }, (name: string) => `scene-${name}`)
          }
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .width('100%')
      }
      Row({ space: 8 }) {
        Circle()
          .width(6)
          .height(6)
          .fill(this.cameraReady ? WaveColors.SUCCESS : WaveColors.WARNING)
        Text(this.statusMessage)
          .fontSize(12)
          .fontColor(WaveColors.TEXT_2)
          .layoutWeight(1)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .width('100%')
      if (!DEMO_BUILD && !this.cameraPurposeAccepted) {
        Text('开启后，后置摄像头画面会按设定帧率压缩上传到 WAVE 云端完成识别，原图不在本机保存。拒绝授权不影响其他功能。')
          .fontSize(12)
          .lineHeight(18)
          .fontColor(WaveColors.TEXT_3)
        Button('开启摄像头')
          .width('100%')
          .height(46)
          .fontSize(15)
          .fontColor(Color.White)
          .backgroundColor(WaveColors.PRIMARY)
          .linearGradient({ angle: 90, colors: BUTTON_GRADIENT })
          .onClick(() => {
            this.cameraPurposeAccepted = true;
            this.initializeCamera();
          })
      } else if (!DEMO_BUILD && !this.cameraReady) {
        Button('重新开启摄像头')
          .width('100%')
          .height(44)
          .fontSize(14)
          .fontColor(WaveColors.PRIMARY)
          .backgroundColor(WaveColors.PRIMARY_PALE)
          .onClick(() => {
            this.restartCamera();
          })
      }
    }
    .width('100%')
    .padding(12)
    .inferenceCard()
  }

  @Builder
  private OverlayLayer(): void {
    if (this.overlays.length > 0) {
      this.BoxSlot(0)
    }
    if (this.overlays.length > 1) {
      this.BoxSlot(1)
    }
    if (this.overlays.length > 2) {
      this.BoxSlot(2)
    }
    if (this.overlays.length > 3) {
      this.BoxSlot(3)
    }
  }

  /** 固定槽位读取 this.overlays[i]：逐帧刷新位置与置信度，并保留平滑过渡。 */
  @Builder
  private BoxSlot(slot: number): void {
    Column()
      .width(this.slotBox(slot).width)
      .height(this.slotBox(slot).height)
      .border({ width: 2, color: WaveColors.DETECTION, radius: 4 })
      .shadow({ radius: 8, color: '#662BE3A2', offsetX: 0, offsetY: 0 })
      .position({ x: this.slotBox(slot).x, y: this.slotBox(slot).y })
      .animation({ duration: 180, curve: Curve.Linear })
    Text(`${this.slotBox(slot).label} ${(this.slotBox(slot).confidence * 100).toFixed(1)}%`)
      .fontSize(10)
      .fontWeight(FontWeight.Bold)
      .fontColor('#06281C')
      .maxLines(1)
      .padding({ left: 5, right: 5, top: 1, bottom: 1 })
      .borderRadius(4)
      .backgroundColor(WaveColors.DETECTION)
      .position({
        x: this.slotBox(slot).x,
        y: this.slotBox(slot).y < 22 ? this.slotBox(slot).y + this.slotBox(slot).height + 3 : this.slotBox(slot).y - 20
      })
      .animation({ duration: 180, curve: Curve.Linear })
  }

  @Builder
  private StatsRow(): void {
    Row({ space: 10 }) {
      this.StatTile('frames', '已识别帧')
      this.StatTile('server', '云端耗时 ms')
      this.StatTile('e2e', '端到端 ms')
      this.StatTile('targets', '当前目标')
    }
    .width('100%')
  }

  @Builder
  private StatTile(kind: string, label: string): void {
    Column({ space: 3 }) {
      Text(this.statValue(kind))
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor(WaveColors.TEXT)
      Text(label)
        .fontSize(11)
        .fontColor(WaveColors.TEXT_3)
    }
    .layoutWeight(1)
    .padding({ top: 12, bottom: 12 })
    .inferenceCard()
  }

  @Builder
  private ControlCard(): void {
    Column({ space: 14 }) {
      Text('识别模型')
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor(WaveColors.TEXT_2)
        .width('100%')
      if (this.projects.length > 1) {
        Scroll() {
          Row({ space: 8 }) {
            ForEach(this.projects, (project: ProjectSummary) => {
              Text(project.name)
                .chipText(project.id === this.selectedProjectId)
                .onClick(() => {
                  if (!this.continuous && !this.inferenceBusy) {
                    this.selectProject(project.id);
                  }
                })
            }, (project: ProjectSummary) => `inference-project-${project.id.toString()}`)
          }
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .width('100%')
      }
      if (this.models.length === 0) {
        Text(this.loadingModels ? '正在加载模型…' : '该项目暂无可用模型，训练完成后会自动出现在这里')
          .fontSize(13)
          .fontColor(WaveColors.TEXT_3)
          .width('100%')
      } else {
        ForEach(this.models, (model: ModelSummary, index: number) => {
          Row({ space: 12 }) {
            Stack() {
              SymbolGlyph($r('sys.symbol.cube_and_arrow_down'))
                .fontSize(18)
                .fontColor([model.id === this.selectedModelId ? Color.White : WaveColors.PRIMARY])
            }
            .width(38)
            .height(38)
            .borderRadius(12)
            .backgroundColor(model.id === this.selectedModelId ? WaveColors.PRIMARY : WaveColors.PRIMARY_TINT)
            Column({ space: 2 }) {
              Text(model.filename)
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor(WaveColors.TEXT)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              Text(`${(model.size_bytes / 1024 / 1024).toFixed(1)} MB · ONNX`)
                .fontSize(12)
                .fontColor(WaveColors.TEXT_3)
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)
            if (index === 0) {
              Text('最新')
                .fontSize(11)
                .fontColor(WaveColors.PRIMARY)
                .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                .borderRadius(8)
                .backgroundColor(WaveColors.PRIMARY_PALE)
            }
          }
          .width('100%')
          .padding(12)
          .borderRadius(16)
          .backgroundColor(model.id === this.selectedModelId ? WaveColors.PRIMARY_TINT : Color.White)
          .border({ width: 1.5, color: model.id === this.selectedModelId ? WaveColors.PRIMARY_LIGHT : WaveColors.BORDER })
          .onClick(() => {
            if (this.continuous) {
              return;
            }
            this.selectedModelId = model.id;
            this.overlays = [];
            this.lastResult = null;
          })
        }, (model: ModelSummary) => model.id)
      }
      Row() {
        Text('识别帧率')
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor(WaveColors.TEXT_2)
        Blank()
        Text(`间隔 ${(this.adaptiveFrameIntervalMs / 1000).toFixed(1)} s`)
          .fontSize(12)
          .fontColor(WaveColors.TEXT_3)
      }
      .width('100%')
      Row({ space: 8 }) {
        Text('5 FPS')
          .chipText(this.baseFrameIntervalMs === 200)
          .onClick(() => {
            this.selectFrameInterval(200);
          })
        Text('2 FPS')
          .chipText(this.baseFrameIntervalMs === 500)
          .onClick(() => {
            this.selectFrameInterval(500);
          })
        Text('1 FPS')
          .chipText(this.baseFrameIntervalMs === 1000)
          .onClick(() => {
            this.selectFrameInterval(1000);
          })
        Text('0.5 FPS')
          .chipText(this.baseFrameIntervalMs === 2000)
          .onClick(() => {
            this.selectFrameInterval(2000);
          })
      }
      .width('100%')
      Button() {
        Row({ space: 8 }) {
          SymbolGlyph(this.continuous ? $r('sys.symbol.stop_circle_fill') : $r('sys.symbol.play_fill'))
            .fontSize(18)
            .fontColor([Color.White])
          Text(this.continuous ? '停止识别' : '开始识别')
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor(Color.White)
        }
      }
      .width('100%')
      .height(52)
      .backgroundColor(this.continuous ? WaveColors.DANGER : WaveColors.PRIMARY)
      .linearGradient({
        angle: 90,
        colors: this.continuous ? [['#E5484D', 0], ['#F04438', 1]] : BUTTON_GRADIENT
      })
      .enabled(this.cameraReady && this.selectedModelId.length > 0)
      .onClick(() => {
        if (this.continuous) {
          this.stopContinuous();
        } else {
          this.startContinuous();
        }
      })
    }
    .width('100%')
    .padding(16)
    .inferenceCard()
  }

  @Builder
  private ResultCard(): void {
    Column({ space: 12 }) {
      Row() {
        Text('识别结果')
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(WaveColors.TEXT)
        Blank()
        Text(this.lastResult ? this.lastResult.runtime : '')
          .fontSize(12)
          .fontColor(WaveColors.TEXT_3)
      }
      .width('100%')
      if (this.visiblePredictions().length === 0) {
        Text('当前画面未检测到目标')
          .fontSize(13)
          .fontColor(WaveColors.TEXT_3)
          .width('100%')
      }
      ForEach(this.visiblePredictions(), (prediction: InferencePrediction, index: number) => {
        Column({ space: 6 }) {
          Row({ space: 8 }) {
            Text(`#${(index + 1).toString()}`)
              .fontSize(12)
              .fontWeight(FontWeight.Bold)
              .fontColor(WaveColors.PRIMARY)
            Text(prediction.class_name)
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor(WaveColors.TEXT)
            if (this.isSmallTarget(prediction)) {
              Text('小目标')
                .fontSize(11)
                .fontColor('#1A9FB8')
                .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                .borderRadius(6)
                .backgroundColor(WaveColors.ACCENT_PALE)
            }
            Blank()
            Text(`${(prediction.confidence * 100).toFixed(1)}%`)
              .fontSize(14)
              .fontWeight(FontWeight.Bold)
              .fontColor(WaveColors.SUCCESS)
          }
          .width('100%')
          Stack({ alignContent: Alignment.Start }) {
            Row()
              .width('100%')
              .height(6)
              .borderRadius(3)
              .backgroundColor(WaveColors.SUCCESS_PALE)
            Row()
              .width(`${(prediction.confidence * 100).toFixed(0)}%`)
              .height(6)
              .borderRadius(3)
              .backgroundColor(WaveColors.SUCCESS)
          }
          .width('100%')
          Text(this.predictionMeta(prediction))
            .fontSize(11)
            .fontColor(WaveColors.TEXT_3)
            .width('100%')
        }
        .width('100%')
        .padding(12)
        .borderRadius(14)
        .backgroundColor(WaveColors.SURFACE_MUTED)
      }, (prediction: InferencePrediction, index: number) => `pred-${index.toString()}-${prediction.confidence.toString()}`)
      if (this.lastResult) {
        Text(`模型 ${this.lastResult.model_version ?? '--'} · 输入 ${this.lastResult.image.width.toString()}×${this.lastResult.image.height.toString()} · 请求 ${this.lastResult.request_id}`)
          .fontSize(11)
          .fontColor(WaveColors.TEXT_3)
          .width('100%')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
    }
    .width('100%')
    .padding(16)
    .inferenceCard()
  }

  // ---------------------------------------------------------------- 逻辑

  private selectScene(index: number): void {
    this.sceneIndex = index;
    this.overlays = [];
    this.lastResult = null;
    DemoCloud.shared().setActiveScene(DEMO_SCENE_KEYS[index]);
    this.statusMessage = `已切换至「${SCENE_NAMES[index]}」视频源`;
  }

  private startKenBurns(): void {
    if (!DEMO_BUILD) {
      return;
    }
    this.kenScale = 1.0;
    this.kenOffset = 0;
    this.getUIContext().animateTo({
      duration: 7000,
      curve: Curve.EaseInOut,
      iterations: -1,
      playMode: PlayMode.Alternate
    }, () => {
      this.kenScale = 1.08;
      this.kenOffset = -10;
    });
  }

  private stopKenBurns(): void {
    if (!DEMO_BUILD) {
      return;
    }
    this.getUIContext().animateTo({ duration: 400, curve: Curve.EaseOut }, () => {
      this.kenScale = 1.0;
      this.kenOffset = 0;
    });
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
      this.errorMessage = this.errorText(error, '模型列表加载失败');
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
    if (DEMO_BUILD || !this.cameraPurposeAccepted || this.surfaceId.length === 0 || this.cameraController) {
      return;
    }
    const context: Context | undefined = this.getUIContext().getHostContext();
    if (!context) {
      this.statusMessage = '无法开启摄像头，请重新进入页面';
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
    const controller: CameraFrameController = new CameraFrameController(context, listener);
    this.cameraController = controller;
    try {
      await controller.requestPermissionAndStart(this.surfaceId);
      if (!controller.isReady() && this.cameraController === controller) {
        this.cameraController = null;
        await controller.release(false);
      }
    } catch (error) {
      if (this.cameraController === controller) {
        this.cameraController = null;
      }
      await controller.release(false);
      this.statusMessage = '摄像头初始化失败，请重试';
    }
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
    if (!this.cameraReady || this.selectedModelId.length === 0) {
      return;
    }
    if (!DEMO_BUILD && !this.cameraController) {
      return;
    }
    this.stopContinuous();
    this.continuous = true;
    this.active = true;
    this.sessionStartedAt = Date.now();
    this.uploadedFrames = 0;
    this.skippedFrames = 0;
    this.latencyTotal = 0;
    this.adaptiveFrameIntervalMs = this.baseFrameIntervalMs;
    this.statusMessage = '正在实时识别…';
    this.startKenBurns();
    this.captureOnce();
    this.scheduleNextFrame();
  }

  private captureOnce(): void {
    if (DEMO_BUILD) {
      this.handleFrame(new ArrayBuffer(8));
    } else if (this.cameraController) {
      this.cameraController.capture();
    }
  }

  private scheduleNextFrame(): void {
    if (!this.continuous) {
      return;
    }
    this.frameTimer = setTimeout(() => {
      if (!this.continuous) {
        return;
      }
      if (!this.inferenceBusy) {
        this.captureOnce();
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
    if (this.continuous) {
      this.statusMessage = `已停止 · 共识别 ${this.uploadedFrames.toString()} 帧`;
      this.stopKenBurns();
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
    const generation: number = this.lifecycleGeneration;
    this.errorMessage = '';
    const startedAt: number = Date.now();
    try {
      let payload: ArrayBuffer = jpeg;
      if (!DEMO_BUILD) {
        const compressed: CompressedFrame = await this.compressor.jpeg(jpeg, 640, 72);
        payload = compressed.data;
      }
      const result: InferenceData = await this.service.infer(
        this.selectedModelId, payload, 0.25, this.token);
      if (generation !== this.lifecycleGeneration || !this.active || !this.continuous) {
        return;
      }
      this.lastResult = result;
      this.uploadedFrames += 1;
      this.lastClientRttMs = Date.now() - startedAt;
      this.latencyTotal += this.lastClientRttMs;
      this.adaptFrameInterval(this.lastClientRttMs);
      this.updateOverlays();
    } catch (error) {
      if (generation === this.lifecycleGeneration) {
        this.errorMessage = this.errorText(error, '识别请求失败');
        this.stopContinuous();
      }
    } finally {
      this.inferenceBusy = false;
    }
  }

  private selectFrameInterval(intervalMs: number): void {
    if (this.continuous) {
      return;
    }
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

  private slotBox(slot: number): OverlayBox {
    const box: OverlayBox | undefined = this.overlays[slot];
    if (box) {
      return box;
    }
    const empty: OverlayBox = { x: 0, y: 0, width: 0, height: 0, label: '', confidence: 0 };
    return empty;
  }

  private statValue(kind: string): string {
    if (kind === 'frames') {
      return this.uploadedFrames.toString();
    }
    if (kind === 'server') {
      return this.serverLatency();
    }
    if (kind === 'e2e') {
      return this.averageLatency();
    }
    return this.overlays.length.toString();
  }

  private serverLatency(): string {
    return this.lastResult ? this.lastResult.server_total_latency_ms.toFixed(0) : '--';
  }

  private averageLatency(): string {
    return this.uploadedFrames > 0 ? (this.latencyTotal / this.uploadedFrames).toFixed(0) : '--';
  }

  private updateOverlays(): void {
    if (!this.lastResult) {
      this.overlays = [];
      return;
    }
    const mapped: Array<OverlayBox> = OverlayMapper.cover(
      this.lastResult.predictions,
      this.lastResult.image.width,
      this.lastResult.image.height,
      this.previewWidth,
      this.previewHeight);
    this.overlays = mapped.map((box: OverlayBox) => {
      const minimum: number = 22;
      if (box.width >= minimum && box.height >= minimum) {
        return box;
      }
      const centerX: number = box.x + box.width / 2;
      const centerY: number = box.y + box.height / 2;
      const width: number = Math.max(box.width, minimum);
      const height: number = Math.max(box.height, minimum);
      const enlarged: OverlayBox = {
        x: centerX - width / 2,
        y: centerY - height / 2,
        width: width,
        height: height,
        label: box.label,
        confidence: box.confidence
      };
      return enlarged;
    });
  }

  private visiblePredictions(): Array<InferencePrediction> {
    if (!this.lastResult) {
      return [];
    }
    return this.lastResult.predictions.slice(0, 20);
  }

  private isSmallTarget(prediction: InferencePrediction): boolean {
    if (!prediction.bbox || !this.lastResult) {
      return false;
    }
    const area: number = this.lastResult.image.width * this.lastResult.image.height;
    return area > 0 && prediction.bbox.width * prediction.bbox.height / area < 0.0015;
  }

  private predictionMeta(prediction: InferencePrediction): string {
    let meta: string = '';
    if (prediction.bbox) {
      meta = `位置 (${prediction.bbox.x.toFixed(0)}, ${prediction.bbox.y.toFixed(0)}) · ` +
        `尺寸 ${prediction.bbox.width.toFixed(0)}×${prediction.bbox.height.toFixed(0)} px`;
    }
    if (prediction.track_id !== undefined && prediction.track_id !== null) {
      meta += ` · 轨迹 ${prediction.track_id.toString()}`;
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
