import { Context } from '@kit.AbilityKit';
import { util } from '@kit.ArkTS';
import { connection } from '@kit.NetworkKit';
import { InferencePanel } from '../components/InferencePanel';
import { DatasetCollectorPanel } from '../components/DatasetCollectorPanel';
import {
  CUSTOM_API_ADDRESS_ENABLED,
  DEFAULT_API_ADDRESS,
  DEMO_BUILD,
  INTERNAL_DIAGNOSTICS_ENABLED,
  MOCK_GRANT_UI_ENABLED
} from '../config/MobileConfig';
import {
  PRIVACY_POLICY_CONTENT,
  PRIVACY_POLICY_TITLE,
  USER_AGREEMENT_CONTENT,
  USER_AGREEMENT_TITLE
} from '../legal/LegalContent';
import { AccountDeletionRequest, WaveUser } from '../models/AuthModels';
import { CachedSummary } from '../models/CacheModels';
import {
  ActivitySummary,
  BillingAccount,
  BillingLedgerEntry,
  ComputeProviderStatus,
  ComputeQuote,
  ComputeSku,
  DatasetSummary,
  JobLogData,
  JobArtifactSummary,
  JobCheckpointSummary,
  JobCheckpointsData,
  JobMetricPoint,
  JobMetricsSummary,
  JobResultData,
  MockGrantData,
  ProviderReadiness,
  ProjectSummary,
  ProjectVersionSummary,
  TrainingAgentStatus,
  TrainingJobSummary,
  WorkspaceSummary
} from '../models/ConsoleModels';
import { ModelSummary } from '../models/InferenceModels';
import {
  MobileCompressionConfig,
  MobileComputeConfig,
  MobileDatasetSpec,
  MobileDistillConfig,
  MobileExportConfig,
  MobileModelSpec,
  MobilePruneConfig,
  MobileQuantizeConfig,
  MobileTaskSpec,
  MobileTrainConfig,
  PipelineJobData,
  PipelinePreviewSummary,
  PipelineStepSummary,
  TaskTemplate,
  TaskTemplateModel
} from '../models/JobCreationModels';
import { TokenVault } from '../security/TokenVault';
import { ApiClient } from '../services/ApiClient';
import { AuthResult, AuthService } from '../services/AuthService';
import { ConsoleService } from '../services/ConsoleService';
import { JobCreationService } from '../services/JobCreationService';
import { AppSession } from '../state/AppSession';
import { SummaryCache } from '../state/SummaryCache';
import {
  PrivacyConsentPolicy,
  PrivacyConsentRecord,
  PrivacyConsentStore
} from '../state/PrivacyConsentStore';
import { BRAND_GRADIENT, BUTTON_GRADIENT, WaveColors, WaveFont, WaveStatus } from '../theme/WaveTheme';
import { ProgressLine, StatusChip } from '../components/WaveWidgets';

const JOB_POLL_INTERVAL_MS: number = DEMO_BUILD ? 1000 : 5000;
const LEGACY_LOCAL_API_ADDRESS: string = 'http://127.0.0.1:5000/api/v1';

interface TabItem {
  label: string;
  icon: Resource;
}

interface PipelineStageView {
  title: string;
  detail: string;
  state: string;
}

interface DetailRow {
  label: string;
  value: string;
}

const TAB_ITEMS: Array<TabItem> = [
  { label: '首页', icon: $r('sys.symbol.house_fill') },
  { label: '项目', icon: $r('sys.symbol.folder_fill') },
  { label: '任务', icon: $r('sys.symbol.list_bullet') },
  { label: '我的', icon: $r('sys.symbol.person_crop_circle_fill') }
];

const EMPTY_JOB: TrainingJobSummary = { id: '', name: '', status: 'queued', mode: 'cloud' };

const EPOCH_CHOICES: Array<string> = ['50', '100', '150', '200'];
const BATCH_CHOICES: Array<string> = ['auto', '16', '32', '64'];
const IMGSZ_CHOICES: Array<string> = ['640', '960', '1280'];
const OPTIMIZER_CHOICES: Array<string> = ['adamw', 'sgd'];
const WORKER_CHOICES: Array<string> = ['4', '8', '16'];
const HOUR_CHOICES: Array<string> = ['1', '2', '4'];

@Styles
function waveCard() {
  .backgroundColor(Color.White)
  .borderRadius(20)
  .shadow({ radius: 18, color: '#144D1BD6', offsetX: 0, offsetY: 6 })
}

@Extend(Button)
function wavePrimary() {
  .height(50)
  .fontSize(16)
  .fontWeight(FontWeight.Medium)
  .fontColor(Color.White)
  .borderRadius(25)
  .backgroundColor(WaveColors.PRIMARY)
  .linearGradient({ angle: 90, colors: BUTTON_GRADIENT })
  .shadow({ radius: 16, color: '#406C2FF4', offsetX: 0, offsetY: 6 })
}

@Extend(Button)
function waveSoft() {
  .height(44)
  .fontSize(14)
  .fontWeight(FontWeight.Medium)
  .fontColor(WaveColors.PRIMARY)
  .borderRadius(22)
  .backgroundColor(WaveColors.PRIMARY_PALE)
}

@Extend(Button)
function waveDanger() {
  .height(44)
  .fontSize(14)
  .fontWeight(FontWeight.Medium)
  .fontColor(WaveColors.DANGER)
  .borderRadius(22)
  .backgroundColor(WaveColors.DANGER_PALE)
}

@Extend(Text)
function waveSection() {
  .fontSize(WaveFont.HEADLINE)
  .fontWeight(FontWeight.Bold)
  .fontColor(WaveColors.TEXT)
}

@Extend(Text)
function waveChipText(selected: boolean) {
  .fontSize(13)
  .fontWeight(selected ? FontWeight.Medium : FontWeight.Normal)
  .fontColor(selected ? Color.White : WaveColors.TEXT_2)
  .padding({ left: 14, right: 14, top: 8, bottom: 8 })
  .borderRadius(16)
  .backgroundColor(selected ? WaveColors.PRIMARY : WaveColors.SURFACE_MUTED)
}

@Entry
@Component
struct Index {
  @Provide('pathStack') private pathStack: NavPathStack = new NavPathStack();
  private readonly client: ApiClient = new ApiClient(DEFAULT_API_ADDRESS);
  private readonly auth: AuthService = new AuthService(this.client);
  private readonly consoleService: ConsoleService = new ConsoleService(this.client);
  private readonly jobCreationService: JobCreationService = new JobCreationService(this.client);
  private readonly vault: TokenVault = new TokenVault();
  private readonly session: AppSession = AppSession.shared();
  private readonly summaryCache: SummaryCache = new SummaryCache();
  private readonly privacyConsentStore: PrivacyConsentStore = new PrivacyConsentStore();
  private readonly tabsController: TabsController = new TabsController();
  private pollTimer: number = -1;
  private pollInFlight: boolean = false;
  private pollCount: number = 0;
  private infoTimer: number = -1;
  private errorTimer: number = -1;
  private knownJobStatus: Map<string, string> = new Map<string, string>();

  // 沉浸式窗口下的系统避让高度（vp），由 EntryAbility 写入。
  @StorageProp('waveTopInset') private topInset: number = 36;
  @StorageProp('waveBottomInset') private bottomInset: number = 20;
  @State private apiAddress: string = DEFAULT_API_ADDRESS;
  @State private username: string = '';
  @State private password: string = '';
  @State private busy: boolean = true;
  @State private refreshing: boolean = false;
  @State private authenticated: boolean = false;
  @State private displayName: string = '';
  @State @Watch('onErrorChange') private errorMessage: string = '';
  @State @Watch('onInfoChange') private infoMessage: string = '';
  @State private selectedTab: number = 0;
  @State private online: boolean = true;
  @State private usingCache: boolean = false;
  @State private cacheUpdatedAt: string = '';
  @State private workspaces: Array<WorkspaceSummary> = [];
  @State private selectedWorkspaceSlug: string = '';
  @State private projects: Array<ProjectSummary> = [];
  @State private activities: Array<ActivitySummary> = [];
  @State private allDatasets: Array<DatasetSummary> = [];
  @State private projectDatasets: Array<DatasetSummary> = [];
  @State private projectModels: Array<ModelSummary> = [];
  @State private projectJobs: Array<TrainingJobSummary> = [];
  @State private projectVersions: Array<ProjectVersionSummary> = [];
  @State private selectedProjectId: number = 0;
  @State private selectedProjectName: string = '';
  @State private jobs: Array<TrainingJobSummary> = [];
  @State private selectedJob: TrainingJobSummary | null = null;
  @State private selectedJobLogs: JobLogData | null = null;
  @State private selectedJobResult: JobResultData | null = null;
  @State private selectedJobCheckpoints: JobCheckpointsData | null = null;
  @State private jobProjectFilterId: number = 0;
  @State private jobStatusFilter: string = 'all';
  @State private account: BillingAccount | null = null;
  @State private skus: Array<ComputeSku> = [];
  @State private providerStatus: ComputeProviderStatus | null = null;
  @State private trainingAgentStatus: TrainingAgentStatus | null = null;
  @State private ledger: Array<BillingLedgerEntry> = [];
  @State private quote: ComputeQuote | null = null;
  @State private mockGrantCentsText: string = '';
  @State private mockGrantKey: string = '';
  @State private lastMockLedgerId: string = '';
  @State private taskTemplates: Array<TaskTemplate> = [];
  @State private createFlowVisible: boolean = false;
  @State private createStep: number = 1;
  @State private createTaskType: string = 'detect';
  @State private createDatasetId: string = '';
  @State private createDatasetFormat: string = 'yolo';
  @State private createVersionId: string = '';
  @State private createModelName: string = 'yolo26';
  @State private createPretrained: boolean = true;
  @State private createCheckpoint: string = '';
  @State private createEpochsText: string = '100';
  @State private createBatchText: string = 'auto';
  @State private createImageSizeText: string = '640';
  @State private createOptimizer: string = 'adamw';
  @State private createLearningRateText: string = '0.001';
  @State private createWorkersText: string = '8';
  @State private createProvider: string = 'local_gpu_agent';
  @State private createSkuId: string = '';
  @State private createMaxHoursText: string = '1';
  @State private createSubmitting: boolean = false;
  @State private createIdempotencyKey: string = '';
  @State private createWarnings: Array<string> = [];
  @State private createPreview: PipelinePreviewSummary | null = null;
  @State private quoting: boolean = false;
  @State private privacyGateLoaded: boolean = false;
  @State private privacyConsented: boolean = false;
  @State private legalDocumentTitle: string = '';
  @State private legalDocumentContent: string = '';
  @State private deletionRequest: AccountDeletionRequest | null = null;
  @State private chartWidth: number = 300;
  @State private inferenceProjectId: number = 0;
  @State private inferenceModelId: string = '';

  aboutToAppear(): void {
    this.client.setUnauthorizedHandler(() => {
      this.invalidateExpiredSession();
    });
    this.mockGrantKey = this.newGrantKey();
    this.createIdempotencyKey = this.newTrainingKey();
    if (DEMO_BUILD) {
      this.username = 'wave_team';
      this.password = 'wave@2026';
    }
    this.initializePrivacyGate();
  }

  onPageShow(): void {
    if (this.privacyConsented && this.authenticated) {
      this.startPolling();
    }
  }

  onPageHide(): void {
    this.stopPolling();
    this.client.cancelAll();
  }

  onErrorChange(): void {
    if (this.errorTimer >= 0) {
      clearTimeout(this.errorTimer);
      this.errorTimer = -1;
    }
    if (this.errorMessage.length > 0) {
      this.errorTimer = setTimeout(() => {
        this.errorMessage = '';
      }, 6000);
    }
  }

  onInfoChange(): void {
    if (this.infoTimer >= 0) {
      clearTimeout(this.infoTimer);
      this.infoTimer = -1;
    }
    if (this.infoMessage.length > 0) {
      this.infoTimer = setTimeout(() => {
        this.infoMessage = '';
      }, 3500);
    }
  }

  build(): void {
    Navigation(this.pathStack) {
      Stack({ alignContent: Alignment.Top }) {
        if (!this.privacyGateLoaded || this.busy) {
          this.SplashPanel()
        } else if (!this.privacyConsented) {
          this.PrivacyConsentPanel()
        } else if (this.authenticated) {
          this.HomePanel()
        } else {
          this.LoginScreen()
        }
        if (this.errorMessage.length > 0 || this.infoMessage.length > 0) {
          this.MessageBanner()
        }
        if (this.legalDocumentContent.length > 0) {
          this.LegalDocumentOverlay()
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor(WaveColors.PAGE)
    }
    .title('WAVE')
    .hideTitleBar(true)
    .hideToolBar(true)
    .mode(NavigationMode.Stack)
    .navDestination(this.pathMap)
    .width('100%')
    .height('100%')
  }

  @Builder
  private pathMap(routeName: string): void {
    if (routeName === 'CameraInference') {
      InferencePanel({
        apiAddress: this.apiAddress,
        token: this.session.token(),
        projects: this.projects,
        initialProjectId: this.inferenceProjectId > 0 ? this.inferenceProjectId : this.selectedProjectId,
        initialModelId: this.inferenceModelId,
        onUnauthorized: () => {
          this.invalidateExpiredSession();
        }
      })
    } else if (routeName === 'DatasetCollector') {
      DatasetCollectorPanel({
        apiAddress: this.apiAddress,
        token: this.session.token(),
        datasets: this.allDatasets,
        projects: this.projects,
        workspaceSlug: this.selectedWorkspaceSlug,
        initialDatasetId: this.projectDatasets[0]?.id ?? '',
        onUnauthorized: () => {
          this.invalidateExpiredSession();
        },
        onStartTraining: () => {
          this.startTrainingFromCollector();
        },
        onDataChanged: () => {
          this.refreshDatasets();
        }
      })
    } else if (routeName === 'JobDetail') {
      NavDestination() {
        this.JobDetailPage()
      }
      .hideTitleBar(true)
      .backgroundColor(WaveColors.PAGE)
      .onDisAppear(() => {
        this.selectedJob = null;
        this.selectedJobLogs = null;
        this.selectedJobResult = null;
        this.selectedJobCheckpoints = null;
      })
    } else if (routeName === 'CreateTraining') {
      NavDestination() {
        this.CreateFlowPage()
      }
      .hideTitleBar(true)
      .backgroundColor(WaveColors.PAGE)
      .onBackPressed((): boolean => {
        if (this.createStep > 1 && !this.createSubmitting) {
          this.createStep -= 1;
          return true;
        }
        this.createFlowVisible = false;
        return false;
      })
    }
  }

  // ================================================================ 通用组件

  @Builder
  private HeaderBackdrop(height: number): void {
    Stack() {
      Circle()
        .width(260)
        .height(260)
        .fill(Color.White)
        .fillOpacity(0.06)
        .position({ x: '58%', y: -90 })
      Circle()
        .width(150)
        .height(150)
        .fill(WaveColors.PRIMARY_LIGHT)
        .fillOpacity(0.12)
        .position({ x: '78%', y: height - 120 })
    }
    .width('100%')
    .height(height + this.topInset)
    .clip(true)
    .linearGradient({ direction: GradientDirection.Bottom, colors: BRAND_GRADIENT })
  }

  @Builder
  private StatusBarStrip(): void {
    Column()
      .width('100%')
      .height(this.topInset)
      .backgroundColor(WaveColors.PRIMARY_DARK)
  }

  @Builder
  private LogoTile(size: number): void {
    Stack() {
      Image($r('app.media.wave_app_icon'))
        .width(size * 1.3)
        .height(size * 1.3)
        .objectFit(ImageFit.Contain)
    }
    .width(size)
    .height(size)
    .borderRadius(size * 0.28)
    .clip(true)
    .backgroundColor(Color.White)
    .shadow({ radius: 24, color: '#40170B4A', offsetX: 0, offsetY: 8 })
  }

  @Builder
  private Avatar(size: number): void {
    Text(this.avatarLetter())
      .width(size)
      .height(size)
      .borderRadius(size / 2)
      .textAlign(TextAlign.Center)
      .fontSize(size * 0.42)
      .fontWeight(FontWeight.Bold)
      .fontColor(WaveColors.PRIMARY)
      .backgroundColor(Color.White)
  }

  @Builder
  private IconTile(icon: Resource, tint: string, background: string, size: number): void {
    Stack() {
      SymbolGlyph(icon)
        .fontSize(size * 0.5)
        .fontColor([tint])
    }
    .width(size)
    .height(size)
    .borderRadius(size * 0.32)
    .backgroundColor(background)
  }

  @Builder
  private TagText(label: string, color: string, background: string): void {
    Text(label)
      .fontSize(11)
      .fontWeight(FontWeight.Medium)
      .fontColor(color)
      .padding({ left: 8, right: 8, top: 3, bottom: 3 })
      .borderRadius(8)
      .backgroundColor(background)
  }

  @Builder
  private SectionHeader(title: string, trailing: string): void {
    Row() {
      Text(title)
        .waveSection()
      Blank()
      if (trailing.length > 0) {
        Text(trailing)
          .fontSize(13)
          .fontColor(WaveColors.TEXT_3)
      }
    }
    .width('100%')
  }

  @Builder
  private EmptyCard(icon: Resource, message: string): void {
    Column({ space: 10 }) {
      SymbolGlyph(icon)
        .fontSize(30)
        .fontColor([WaveColors.PRIMARY_LIGHT])
      Text(message)
        .fontSize(13)
        .fontColor(WaveColors.TEXT_3)
        .textAlign(TextAlign.Center)
    }
    .width('100%')
    .padding({ top: 26, bottom: 26, left: 18, right: 18 })
    .waveCard()
  }

  @Builder
  private BackButton(action: () => void): void {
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
      action();
    })
  }

  @Builder
  private MessageBanner(): void {
    Row({ space: 10 }) {
      SymbolGlyph(this.errorMessage.length > 0 ? $r('sys.symbol.xmark') : $r('sys.symbol.checkmark_circle_fill'))
        .fontSize(18)
        .fontColor([this.errorMessage.length > 0 ? WaveColors.DANGER : WaveColors.SUCCESS])
      Text(this.errorMessage.length > 0 ? this.errorMessage : this.infoMessage)
        .fontSize(13)
        .fontColor(WaveColors.TEXT)
        .layoutWeight(1)
        .maxLines(3)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .width('92%')
    .padding({ left: 14, right: 14, top: 12, bottom: 12 })
    .margin({ top: 8 + this.topInset })
    .borderRadius(16)
    .backgroundColor(Color.White)
    .border({ width: { left: 4 }, color: this.errorMessage.length > 0 ? WaveColors.DANGER : WaveColors.SUCCESS })
    .shadow({ radius: 24, color: '#26170B4A', offsetX: 0, offsetY: 8 })
    .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: -20 })))
    .zIndex(20)
    .onClick(() => {
      this.errorMessage = '';
      this.infoMessage = '';
    })
  }

  // ================================================================ 启动 / 隐私 / 登录

  @Builder
  private SplashPanel(): void {
    Stack() {
      this.HeaderBackdrop(900)
      Column({ space: 18 }) {
        this.LogoTile(104)
        Text('WAVE')
          .fontSize(36)
          .fontWeight(FontWeight.Bold)
          .fontColor(Color.White)
          .letterSpacing(10)
        Text('Visual AI Platform')
          .fontSize(13)
          .fontColor(WaveColors.TEXT_ON_DARK_2)
          .letterSpacing(3)
        LoadingProgress()
          .width(32)
          .height(32)
          .color(Color.White)
          .margin({ top: 36 })
        Text(this.privacyGateLoaded ? '正在连接 WAVE 云端…' : '正在启动…')
          .fontSize(13)
          .fontColor(WaveColors.TEXT_ON_DARK_2)
      }
      .justifyContent(FlexAlign.Center)
      .width('100%')
      .height('100%')
    }
    .width('100%')
    .height('100%')
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }

  @Builder
  private PrivacyConsentPanel(): void {
    Stack({ alignContent: Alignment.Top }) {
      this.StatusBarStrip()
      Scroll() {
        Column() {
          Stack({ alignContent: Alignment.Top }) {
            this.HeaderBackdrop(330)
            Column({ space: 14 }) {
              this.LogoTile(84)
              Text('欢迎使用 WAVE')
                .fontSize(WaveFont.TITLE + 4)
                .fontWeight(FontWeight.Bold)
                .fontColor(Color.White)
              Text('视觉 AI 云端协同平台')
                .fontSize(14)
                .fontColor(WaveColors.TEXT_ON_DARK_2)
            }
            .padding({ top: 40 + this.topInset })
          }
          Column({ space: 16 }) {
            Text('使用前请阅读')
              .waveSection()
            Text('WAVE 会在你同意后连接所配置的 WAVE 云端服务，用于账号登录、项目同步、数据上传、云端训练与识别。摄像头仅在你进入实时识别并主动开启时使用，画面会压缩后上传到云端完成识别。')
              .fontSize(14)
              .lineHeight(22)
              .fontColor(WaveColors.TEXT_2)
            Row({ space: 12 }) {
              Button('隐私政策')
                .waveSoft()
                .layoutWeight(1)
                .onClick(() => {
                  this.openLegalDocument(PRIVACY_POLICY_TITLE, PRIVACY_POLICY_CONTENT);
                })
              Button('用户协议')
                .waveSoft()
                .layoutWeight(1)
                .onClick(() => {
                  this.openLegalDocument(USER_AGREEMENT_TITLE, USER_AGREEMENT_CONTENT);
                })
            }
            .width('100%')
            Button('同意并继续')
              .wavePrimary()
              .width('100%')
              .onClick(() => {
                this.acceptPrivacyConsent();
              })
            Text('暂不同意时不会登录、同步数据、申请摄像头或上传图片，你可以继续查看政策与协议，或直接退出应用。')
              .fontSize(12)
              .lineHeight(18)
              .fontColor(WaveColors.TEXT_3)
              .textAlign(TextAlign.Center)
          }
          .padding(22)
          .margin({ left: 16, right: 16, top: -56 })
          .waveCard()
        }
        .width('100%')
        .padding({ bottom: 32 })
      }
      .width('100%')
      .height('100%')
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  private LegalDocumentOverlay(): void {
    Column() {
      Row() {
        Text(this.legalDocumentTitle)
          .fontSize(WaveFont.TITLE)
          .fontWeight(FontWeight.Bold)
          .fontColor(WaveColors.TEXT)
          .layoutWeight(1)
        Stack() {
          SymbolGlyph($r('sys.symbol.xmark'))
            .fontSize(18)
            .fontColor([WaveColors.TEXT_2])
        }
        .width(38)
        .height(38)
        .borderRadius(19)
        .backgroundColor(WaveColors.SURFACE_MUTED)
        .onClick(() => {
          this.legalDocumentTitle = '';
          this.legalDocumentContent = '';
        })
      }
      .width('100%')
      .padding({ left: 20, right: 16, top: 16 + this.topInset, bottom: 12 })
      Scroll() {
        Text(this.legalDocumentContent)
          .width('100%')
          .fontSize(14)
          .fontColor(WaveColors.TEXT_2)
          .lineHeight(24)
          .padding({ left: 20, right: 20, bottom: 32 })
      }
      .layoutWeight(1)
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Color.White)
    .zIndex(30)
  }

  @Builder
  private LoginScreen(): void {
    Stack({ alignContent: Alignment.Top }) {
      this.StatusBarStrip()
      Scroll() {
        Column() {
          Stack({ alignContent: Alignment.Top }) {
            this.HeaderBackdrop(380)
            Column({ space: 14 }) {
              this.LogoTile(88)
              Text('WAVE')
                .fontSize(34)
                .fontWeight(FontWeight.Bold)
                .fontColor(Color.White)
                .letterSpacing(9)
              Text('视觉 AI 云端协同平台')
                .fontSize(14)
                .fontColor(WaveColors.TEXT_ON_DARK_2)
                .letterSpacing(1)
            }
            .padding({ top: 46 + this.topInset })
          }
          Column({ space: 16 }) {
            Column({ space: 4 }) {
              Text('欢迎回来')
                .fontSize(WaveFont.TITLE)
                .fontWeight(FontWeight.Bold)
                .fontColor(WaveColors.TEXT)
              Text('登录 WAVE 账号，随时随地管理数据、训练与识别')
                .fontSize(13)
                .fontColor(WaveColors.TEXT_3)
            }
            .alignItems(HorizontalAlign.Start)
            .width('100%')
            if (CUSTOM_API_ADDRESS_ENABLED) {
              Row({ space: 10 }) {
                SymbolGlyph($r('sys.symbol.link'))
                  .fontSize(18)
                  .fontColor([WaveColors.TEXT_3])
                TextInput({ text: this.apiAddress, placeholder: '服务地址（需包含 /api/v1）' })
                  .type(InputType.Normal)
                  .fontSize(13)
                  .backgroundColor(Color.Transparent)
                  .layoutWeight(1)
                  .onChange((value: string) => {
                    this.apiAddress = value;
                  })
              }
              .height(50)
              .padding({ left: 14 })
              .borderRadius(14)
              .backgroundColor(WaveColors.SURFACE_MUTED)
            }
            Row({ space: 10 }) {
              SymbolGlyph($r('sys.symbol.person_fill'))
                .fontSize(18)
                .fontColor([WaveColors.PRIMARY])
              TextInput({ text: this.username, placeholder: '用户名' })
                .type(InputType.Normal)
                .fontSize(15)
                .backgroundColor(Color.Transparent)
                .layoutWeight(1)
                .onChange((value: string) => {
                  this.username = value;
                })
            }
            .height(52)
            .padding({ left: 14 })
            .borderRadius(14)
            .backgroundColor(WaveColors.SURFACE_MUTED)
            Row({ space: 10 }) {
              SymbolGlyph($r('sys.symbol.lock_fill'))
                .fontSize(18)
                .fontColor([WaveColors.PRIMARY])
              TextInput({ text: this.password, placeholder: '密码' })
                .type(InputType.Password)
                .fontSize(15)
                .backgroundColor(Color.Transparent)
                .layoutWeight(1)
                .onChange((value: string) => {
                  this.password = value;
                })
            }
            .height(52)
            .padding({ left: 14 })
            .borderRadius(14)
            .backgroundColor(WaveColors.SURFACE_MUTED)
            Button('登录')
              .wavePrimary()
              .width('100%')
              .margin({ top: 6 })
              .enabled(this.username.trim().length > 0 && this.password.length > 0)
              .onClick(() => {
                this.login();
              })
            Row({ space: 6 }) {
              SymbolGlyph($r('sys.symbol.lock_fill'))
                .fontSize(12)
                .fontColor([WaveColors.TEXT_3])
              Text('登录凭证仅保存在设备安全存储中')
                .fontSize(12)
                .fontColor(WaveColors.TEXT_3)
            }
          }
          .padding(24)
          .margin({ left: 16, right: 16, top: -64 })
          .waveCard()
          Text('WAVE · Visual AI Platform')
            .fontSize(12)
            .fontColor(WaveColors.TEXT_3)
            .letterSpacing(1)
            .margin({ top: 28 })
        }
        .width('100%')
        .padding({ bottom: 32 })
      }
      .width('100%')
      .height('100%')
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
  }

  // ================================================================ 主框架

  @Builder
  private HomePanel(): void {
    Stack({ alignContent: Alignment.Top }) {
      Column() {
        Tabs({ barPosition: BarPosition.End, index: this.selectedTab, controller: this.tabsController }) {
          TabContent() {
            this.DashboardTab()
          }
          TabContent() {
            this.ProjectsTab()
          }
          TabContent() {
            this.JobsTab()
          }
          TabContent() {
            this.ProfileTab()
          }
        }
        .barHeight(0)
        .scrollable(false)
        .animationDuration(0)
        .layoutWeight(1)
        .onChange((index: number) => {
          this.selectedTab = index;
        })
        this.BottomBar()
      }
      .width('100%')
      .height('100%')
      this.StatusBarStrip()
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  private BottomBar(): void {
    Column() {
      Row() {
        ForEach(TAB_ITEMS, (item: TabItem, index: number) => {
          Column({ space: 4 }) {
            SymbolGlyph(item.icon)
              .fontSize(22)
              .fontColor([index === this.selectedTab ? WaveColors.PRIMARY : '#A9A4C2'])
            Text(item.label)
              .fontSize(11)
              .fontWeight(index === this.selectedTab ? FontWeight.Medium : FontWeight.Normal)
              .fontColor(index === this.selectedTab ? WaveColors.PRIMARY : WaveColors.TEXT_3)
          }
          .layoutWeight(1)
          .height(60)
          .justifyContent(FlexAlign.Center)
          .onClick(() => {
            this.switchTab(index);
          })
        }, (item: TabItem) => item.label)
      }
      .width('100%')
      .height(60)
    }
    .width('100%')
    .padding({ bottom: this.bottomInset })
    .backgroundColor(Color.White)
    .border({ width: { top: 0.5 }, color: WaveColors.BORDER })
  }

  // ================================================================ 首页

  @Builder
  private DashboardTab(): void {
    Scroll() {
      Column() {
        Stack({ alignContent: Alignment.Top }) {
          this.HeaderBackdrop(270)
          Column({ space: 18 }) {
            Row({ space: 12 }) {
              this.Avatar(44)
              Column({ space: 2 }) {
                Text(this.greeting())
                  .fontSize(13)
                  .fontColor(WaveColors.TEXT_ON_DARK_2)
                Text(this.displayName.length > 0 ? this.displayName : 'WAVE')
                  .fontSize(20)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(Color.White)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)
              this.ConnectionPill()
            }
            .width('100%')
            Column({ space: 16 }) {
              Row() {
                Text('云端协同概览')
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(Color.White)
                Blank()
                Text(this.currentWorkspaceName())
                  .fontSize(12)
                  .fontColor(WaveColors.TEXT_ON_DARK_2)
              }
              .width('100%')
              Row() {
                this.HeroStat('projects', '项目')
                this.HeroDivider()
                this.HeroStat('images', '数据图片')
                this.HeroDivider()
                this.HeroStat('jobs', '训练任务')
                this.HeroDivider()
                this.HeroStat('active', '进行中')
              }
              .width('100%')
            }
            .width('100%')
            .padding(16)
            .borderRadius(20)
            .backgroundColor('#1FFFFFFF')
            .border({ width: 1, color: '#33FFFFFF' })
          }
          .width('100%')
          .padding({ left: 20, right: 20, top: 14 + this.topInset })
        }
        Column({ space: 20 }) {
          Column({ space: 12 }) {
            Row({ space: 12 }) {
              this.QuickAction($r('sys.symbol.camera_fill'), '现场采集', '拍摄上传 · AI 标注',
                WaveColors.PRIMARY, WaveColors.PRIMARY_PALE, 0)
              this.QuickAction($r('sys.symbol.icloud_fill'), '云端训练', '一键提交训练任务',
                '#1A9FB8', WaveColors.ACCENT_PALE, 1)
            }
            .width('100%')
            Row({ space: 12 }) {
              this.QuickAction($r('sys.symbol.scope'), '实时识别', '调用云端模型推理',
                '#E0567B', '#FDEBF1', 2)
              this.QuickAction($r('sys.symbol.list_bullet'), '任务中心', '进度、日志与指标',
                '#2E90FA', WaveColors.INFO_PALE, 3)
            }
            .width('100%')
          }
          .width('100%')
          if (this.featuredJob() !== null) {
            this.SectionHeader('训练动态', this.activeJobCount() > 0 ? `${this.activeJobCount().toString()} 个进行中` : '')
            this.FeaturedJobCard()
          }
          if (this.account !== null) {
            this.AccountMiniCard()
          }
          this.SectionHeader('最近动态', '')
          if (this.activities.length === 0) {
            this.EmptyCard($r('sys.symbol.clock'), this.usingCache ? '离线状态下暂不显示动态' : '暂无最近动态')
          } else {
            Column() {
              ForEach(this.activities.slice(0, 6), (activity: ActivitySummary, index: number) => {
                this.ActivityRow(activity, index === Math.min(this.activities.length, 6) - 1)
              }, (activity: ActivitySummary) => `${activity.type}-${activity.id}-${activity.status}-${activity.subtitle}-${activity.updated_at ?? ''}`)
            }
            .width('100%')
            .padding({ left: 16, right: 16, top: 6, bottom: 6 })
            .waveCard()
          }
        }
        .width('100%')
        .padding({ left: 16, right: 16, bottom: 28 })
        .margin({ top: -34 })
      }
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
  }

  @Builder
  private ConnectionPill(): void {
    Row({ space: 6 }) {
      Circle()
        .width(8)
        .height(8)
        .fill(this.online && !this.usingCache ? '#3DF5A6' : '#FFC24B')
      Text(this.online ? (this.usingCache ? '缓存数据' : '云端在线') : '离线')
        .fontSize(12)
        .fontColor(Color.White)
      if (this.refreshing) {
        LoadingProgress()
          .width(14)
          .height(14)
          .color(Color.White)
      }
    }
    .padding({ left: 10, right: 12, top: 6, bottom: 6 })
    .borderRadius(16)
    .backgroundColor('#26FFFFFF')
    .onClick(() => {
      this.loadAll();
    })
  }

  @Builder
  private HeroStat(kind: string, label: string): void {
    Column({ space: 4 }) {
      Text(this.heroValue(kind))
        .fontSize(22)
        .fontWeight(FontWeight.Bold)
        .fontColor(Color.White)
      Text(label)
        .fontSize(11)
        .fontColor(WaveColors.TEXT_ON_DARK_2)
    }
    .layoutWeight(1)
  }

  @Builder
  private HeroDivider(): void {
    Column()
      .width(1)
      .height(28)
      .backgroundColor('#33FFFFFF')
  }

  @Builder
  private QuickAction(icon: Resource, title: string, subtitle: string, tint: string,
    background: string, action: number): void {
    Column({ space: 12 }) {
      this.IconTile(icon, tint, background, 42)
      Column({ space: 3 }) {
        Text(title)
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor(WaveColors.TEXT)
        Text(subtitle)
          .fontSize(12)
          .fontColor(WaveColors.TEXT_3)
      }
      .alignItems(HorizontalAlign.Start)
    }
    .alignItems(HorizontalAlign.Start)
    .padding(16)
    .layoutWeight(1)
    .waveCard()
    .onClick(() => {
      this.runQuickAction(action);
    })
  }

  @Builder
  private FeaturedJobCard(): void {
    if (this.featuredJob() !== null) {
      this.FeaturedJobBody()
    }
  }

  @Builder
  private FeaturedJobBody(): void {
    Column({ space: 12 }) {
      Row({ space: 12 }) {
        this.IconTile($r('sys.symbol.bolt_fill'), '#FFFFFF', WaveColors.PRIMARY, 40)
        Column({ space: 3 }) {
          Text(this.fj().name)
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor(WaveColors.TEXT)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(this.jobStageText(this.fj()))
            .fontSize(12)
            .fontColor(WaveColors.TEXT_3)
            .maxLines(1)
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        StatusChip({ status: this.fj().status })
      }
      .width('100%')
      ProgressLine({ value: this.jobProgress(this.fj()) })
      Row() {
        Text(this.metricEpochLabel(this.fj()))
          .fontSize(12)
          .fontColor(WaveColors.TEXT_2)
        Blank()
        Text(`mAP50 ${this.metricPercent(this.effectiveMetrics(this.fj())?.map50)}`)
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .fontColor(WaveColors.PRIMARY)
        Text(`  ·  ${this.fj().accelerator ?? '等待分配算力'}`)
          .fontSize(12)
          .fontColor(WaveColors.TEXT_3)
      }
      .width('100%')
    }
    .width('100%')
    .padding(16)
    .waveCard()
    .onClick(() => {
      this.openJobPage(this.fj().id);
    })
  }

  @Builder
  private AccountMiniCard(): void {
    Row({ space: 14 }) {
      this.IconTile($r('sys.symbol.creditcard_fill'), '#B54708', WaveColors.WARNING_PALE, 42)
      Column({ space: 3 }) {
        Row({ space: 6 }) {
          Text('算力账户')
            .fontSize(13)
            .fontColor(WaveColors.TEXT_3)
          if (this.account?.mock ?? false) {
            this.TagText('测试额度', '#B54708', WaveColors.WARNING_PALE)
          }
        }
        Text(`¥ ${this.formatCents(this.account?.available_cents ?? 0)}`)
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor(WaveColors.TEXT)
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      Column({ space: 3 }) {
        Text(`${this.enabledSkuCount().toString()} 种算力`)
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(WaveColors.PRIMARY)
        Text('可随时调度')
          .fontSize(11)
          .fontColor(WaveColors.TEXT_3)
      }
      .alignItems(HorizontalAlign.End)
    }
    .width('100%')
    .padding(16)
    .waveCard()
    .onClick(() => {
      this.switchTab(3);
    })
  }

  @Builder
  private ActivityRow(activity: ActivitySummary, last: boolean): void {
    Row({ space: 12 }) {
      this.IconTile(this.activityIcon(activity.type), this.activityTint(activity.type),
        this.activityBackground(activity.type), 36)
      Column({ space: 3 }) {
        Text(activity.title)
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor(WaveColors.TEXT)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(`${activity.subtitle}${activity.subtitle.length > 0 ? ' · ' : ''}${this.relativeTime(activity.updated_at)}`)
          .fontSize(12)
          .fontColor(WaveColors.TEXT_3)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      StatusChip({ status: activity.status })
    }
    .width('100%')
    .padding({ top: 12, bottom: 12 })
    .border({ width: { bottom: last ? 0 : 0.5 }, color: WaveColors.DIVIDER })
  }

  // ================================================================ 项目

  @Builder
  private ProjectsTab(): void {
    Scroll() {
      Column() {
        Stack({ alignContent: Alignment.Top }) {
          this.HeaderBackdrop(200)
          Column({ space: 6 }) {
            Text('项目')
              .fontSize(28)
              .fontWeight(FontWeight.Bold)
              .fontColor(Color.White)
            Text(`${this.currentWorkspaceName()} · ${this.projects.length.toString()} 个项目`)
              .fontSize(13)
              .fontColor(WaveColors.TEXT_ON_DARK_2)
            if (this.workspaces.length > 1) {
              Scroll() {
                Row({ space: 8 }) {
                  ForEach(this.workspaces, (workspace: WorkspaceSummary) => {
                    Text(workspace.display_name)
                      .fontSize(12)
                      .fontColor(workspace.slug === this.selectedWorkspaceSlug ? WaveColors.PRIMARY : Color.White)
                      .padding({ left: 12, right: 12, top: 6, bottom: 6 })
                      .borderRadius(14)
                      .backgroundColor(workspace.slug === this.selectedWorkspaceSlug ? Color.White : '#26FFFFFF')
                      .onClick(() => {
                        this.selectWorkspace(workspace.slug);
                      })
                  }, (workspace: WorkspaceSummary) => workspace.slug)
                }
              }
              .scrollable(ScrollDirection.Horizontal)
              .scrollBar(BarState.Off)
              .margin({ top: 8 })
            }
          }
          .alignItems(HorizontalAlign.Start)
          .width('100%')
          .padding({ left: 20, right: 20, top: 18 + this.topInset })
        }
        Column({ space: 14 }) {
          if (this.projects.length === 0) {
            this.EmptyCard($r('sys.symbol.folder'), '当前工作区暂无项目')
          } else {
            ForEach(this.projects, (project: ProjectSummary, index: number) => {
              this.ProjectCard(project, index)
            }, (project: ProjectSummary) => `${project.id.toString()}-${project.updated_at ?? ''}`)
          }
          if (this.selectedProjectId > 0) {
            this.ProjectDetailPanel()
          }
        }
        .width('100%')
        .padding({ left: 16, right: 16, bottom: 28 })
        .margin({ top: -60 })
      }
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
  }

  @Builder
  private ProjectCard(project: ProjectSummary, index: number): void {
    Row({ space: 14 }) {
      Text(project.name.substring(0, 1))
        .width(48)
        .height(48)
        .borderRadius(16)
        .textAlign(TextAlign.Center)
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor(Color.White)
        .linearGradient({ angle: 135, colors: this.projectGradient(index) })
      Column({ space: 5 }) {
        Text(project.name)
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor(WaveColors.TEXT)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        if ((project.description ?? '').length > 0) {
          Text(project.description ?? '')
            .fontSize(12)
            .fontColor(WaveColors.TEXT_3)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        Row({ space: 6 }) {
          this.TagText(this.projectTypeLabel(project.project_type ?? 'vision'), WaveColors.PRIMARY, WaveColors.PRIMARY_PALE)
          this.TagText(this.permissionLabel(project.permission ?? 'read'), WaveColors.TEXT_2, WaveColors.SURFACE_MUTED)
          Text(this.relativeTime(project.updated_at))
            .fontSize(11)
            .fontColor(WaveColors.TEXT_3)
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      SymbolGlyph($r('sys.symbol.chevron_right'))
        .fontSize(18)
        .fontColor([project.id === this.selectedProjectId ? WaveColors.PRIMARY : '#C4BFD9'])
    }
    .width('100%')
    .padding(16)
    .waveCard()
    .border({ width: project.id === this.selectedProjectId ? 1.5 : 0, color: WaveColors.PRIMARY_LIGHT })
    .onClick(() => {
      this.selectProject(project);
    })
  }

  @Builder
  private ProjectDetailPanel(): void {
    Column({ space: 16 }) {
      Row() {
        Column({ space: 3 }) {
          Text(this.selectedProjectName)
            .fontSize(WaveFont.HEADLINE)
            .fontWeight(FontWeight.Bold)
            .fontColor(WaveColors.TEXT)
          Text(`更新于 ${this.relativeTime(this.selectedProjectUpdatedAt())}`)
            .fontSize(12)
            .fontColor(WaveColors.TEXT_3)
        }
        .alignItems(HorizontalAlign.Start)
        Blank()
        this.TagText('资源概览', WaveColors.PRIMARY, WaveColors.PRIMARY_PALE)
      }
      .width('100%')
      Row({ space: 10 }) {
        this.MiniStat('images', '数据图片', WaveColors.PRIMARY_TINT)
        this.MiniStat('models', '模型', WaveColors.ACCENT_PALE)
        this.MiniStat('jobs', '训练任务', WaveColors.SUCCESS_PALE)
      }
      .width('100%')
      Text('数据集')
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor(WaveColors.TEXT_2)
        .width('100%')
      if (this.projectDatasets.length === 0) {
        Text('该项目暂无数据集')
          .fontSize(13)
          .fontColor(WaveColors.TEXT_3)
      } else {
        ForEach(this.projectDatasets.slice(0, 4), (dataset: DatasetSummary) => {
          this.ResourceRow($r('sys.symbol.picture'), dataset.name,
            `${dataset.image_count.toLocaleString()} 张图片 · ${this.relativeTime(dataset.updated_at)}`)
        }, (dataset: DatasetSummary) => dataset.id)
      }
      if (this.projectVersions.length > 0) {
        Text('数据集版本')
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor(WaveColors.TEXT_2)
          .width('100%')
        ForEach(this.projectVersions.slice(0, 3), (version: ProjectVersionSummary) => {
          this.VersionRow(version, false)
        }, (version: ProjectVersionSummary) => version.id)
      }
      Text('模型')
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor(WaveColors.TEXT_2)
        .width('100%')
      if (this.projectModels.length === 0) {
        Text('训练完成后，模型会出现在这里')
          .fontSize(13)
          .fontColor(WaveColors.TEXT_3)
      } else {
        ForEach(this.projectModels.slice(0, 4), (model: ModelSummary) => {
          this.ResourceRow($r('sys.symbol.cube_and_arrow_down'), model.filename,
            `${(model.size_bytes / 1024 / 1024).toFixed(1)} MB · ${this.relativeTime(model.created_at)}`)
        }, (model: ModelSummary) => model.id)
      }
      if (this.projectJobs.length > 0) {
        Text('最近训练')
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor(WaveColors.TEXT_2)
          .width('100%')
        ForEach(this.projectJobs.slice(0, 3), (job: TrainingJobSummary) => {
          Row({ space: 10 }) {
            Text(job.name)
              .fontSize(14)
              .fontColor(WaveColors.TEXT)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)
            StatusChip({ status: job.status })
          }
          .width('100%')
          .onClick(() => {
            this.openJobPage(job.id);
          })
        }, (job: TrainingJobSummary) => job.id)
      }
      Row({ space: 10 }) {
        Button('采集数据')
          .waveSoft()
          .layoutWeight(1)
          .enabled(this.online && !this.usingCache && this.projectDatasets.length > 0)
          .onClick(() => {
            this.pathStack.pushPathByName('DatasetCollector', null);
          })
        Button('云端训练')
          .wavePrimary()
          .height(44)
          .fontSize(14)
          .layoutWeight(1)
          .enabled(this.online && !this.usingCache && this.projectDatasets.length > 0)
          .onClick(() => {
            this.prepareCreateFlow();
          })
        Button('实时识别')
          .waveSoft()
          .layoutWeight(1)
          .enabled(this.online && !this.usingCache && this.projectModels.length > 0)
          .onClick(() => {
            this.openInference(this.selectedProjectId, '');
          })
      }
      .width('100%')
    }
    .width('100%')
    .padding(18)
    .waveCard()
  }

  @Builder
  private MiniStat(kind: string, label: string, background: string): void {
    Column({ space: 3 }) {
      Text(this.miniValue(kind))
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor(WaveColors.TEXT)
      Text(label)
        .fontSize(12)
        .fontColor(WaveColors.TEXT_3)
    }
    .layoutWeight(1)
    .padding({ top: 12, bottom: 12 })
    .borderRadius(14)
    .backgroundColor(background)
  }

  @Builder
  private ResourceRow(icon: Resource, title: string, subtitle: string): void {
    Row({ space: 12 }) {
      this.IconTile(icon, WaveColors.PRIMARY, WaveColors.PRIMARY_TINT, 34)
      Column({ space: 2 }) {
        Text(title)
          .fontSize(14)
          .fontColor(WaveColors.TEXT)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(subtitle)
          .fontSize(12)
          .fontColor(WaveColors.TEXT_3)
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
    }
    .width('100%')
  }

  @Builder
  private VersionRow(version: ProjectVersionSummary, selectable: boolean): void {
    Column({ space: 8 }) {
      Row({ space: 8 }) {
        Text(`v${version.version_num.toString()}`)
          .fontSize(13)
          .fontWeight(FontWeight.Bold)
          .fontColor(WaveColors.PRIMARY)
        Text(version.name)
          .fontSize(14)
          .fontColor(WaveColors.TEXT)
          .layoutWeight(1)
        Text(`${version.image_count.toLocaleString()} 张`)
          .fontSize(12)
          .fontColor(WaveColors.TEXT_3)
        if (selectable) {
          SymbolGlyph(version.id === this.createVersionId ? $r('sys.symbol.checkmark_circle_fill') : $r('sys.symbol.checkmark'))
            .fontSize(18)
            .fontColor([version.id === this.createVersionId ? WaveColors.PRIMARY : '#D6D1EA'])
        }
      }
      .width('100%')
      Row() {
        Row()
          .height(6)
          .layoutWeight(Math.max(1, version.train_count))
          .backgroundColor(WaveColors.PRIMARY)
        Row()
          .height(6)
          .layoutWeight(Math.max(1, version.valid_count))
          .backgroundColor(WaveColors.ACCENT)
        Row()
          .height(6)
          .layoutWeight(Math.max(1, version.test_count))
          .backgroundColor(WaveColors.WARNING)
      }
      .width('100%')
      .borderRadius(3)
      .clip(true)
      Text(`训练 ${version.train_count.toLocaleString()} · 验证 ${version.valid_count.toLocaleString()} · 测试 ${version.test_count.toLocaleString()}`)
        .fontSize(11)
        .fontColor(WaveColors.TEXT_3)
        .width('100%')
    }
    .width('100%')
    .padding(12)
    .borderRadius(14)
    .backgroundColor(selectable && version.id === this.createVersionId ? WaveColors.PRIMARY_TINT : WaveColors.SURFACE_MUTED)
    .border({ width: selectable && version.id === this.createVersionId ? 1.5 : 0, color: WaveColors.PRIMARY_LIGHT })
    .onClick(() => {
      if (selectable) {
        this.createVersionId = version.id;
      }
    })
  }

  // ================================================================ 任务

  @Builder
  private JobsTab(): void {
    Scroll() {
      Column() {
        Stack({ alignContent: Alignment.Top }) {
          this.HeaderBackdrop(214)
          Column({ space: 6 }) {
            Row() {
              Column({ space: 6 }) {
                Text('训练任务')
                  .fontSize(28)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(Color.White)
                Text(`${this.activeJobCount().toString()} 个进行中 · 共 ${this.jobs.length.toString()} 个`)
                  .fontSize(13)
                  .fontColor(WaveColors.TEXT_ON_DARK_2)
              }
              .alignItems(HorizontalAlign.Start)
              Blank()
              Button() {
                Row({ space: 6 }) {
                  SymbolGlyph($r('sys.symbol.plus'))
                    .fontSize(16)
                    .fontColor([WaveColors.PRIMARY])
                  Text('新建训练')
                    .fontSize(14)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(WaveColors.PRIMARY)
                }
              }
              .height(40)
              .padding({ left: 14, right: 16 })
              .backgroundColor(Color.White)
              .enabled(this.online && !this.usingCache)
              .onClick(() => {
                this.prepareCreateFlow();
              })
            }
            .width('100%')
          }
          .width('100%')
          .padding({ left: 20, right: 20, top: 18 + this.topInset })
        }
        Column({ space: 14 }) {
          Column({ space: 10 }) {
            Scroll() {
              Row({ space: 8 }) {
                ForEach(this.jobStatusOptions(), (status: string) => {
                  Text(WaveStatus.label(status))
                    .waveChipText(this.jobStatusFilter === status)
                    .onClick(() => {
                      this.jobStatusFilter = status;
                    })
                }, (status: string) => `status-filter-${status}`)
              }
              .padding({ left: 14, right: 14 })
            }
            .scrollable(ScrollDirection.Horizontal)
            .scrollBar(BarState.Off)
            .width('100%')
            if (this.projects.length > 1) {
              Scroll() {
                Row({ space: 8 }) {
                  Text('全部项目')
                    .waveChipText(this.jobProjectFilterId === 0)
                    .onClick(() => {
                      this.jobProjectFilterId = 0;
                    })
                  ForEach(this.projects, (project: ProjectSummary) => {
                    Text(project.name)
                      .waveChipText(this.jobProjectFilterId === project.id)
                      .onClick(() => {
                        this.jobProjectFilterId = project.id;
                      })
                  }, (project: ProjectSummary) => `job-filter-${project.id.toString()}`)
                }
                .padding({ left: 14, right: 14 })
              }
              .scrollable(ScrollDirection.Horizontal)
              .scrollBar(BarState.Off)
              .width('100%')
            }
          }
          .width('100%')
          .padding({ top: 14, bottom: 14 })
          .waveCard()
          if (this.visibleJobs().length === 0) {
            this.EmptyCard($r('sys.symbol.list_bullet'), '当前筛选条件下暂无训练任务')
          } else {
            ForEach(this.visibleJobs(), (job: TrainingJobSummary) => {
              this.JobCard(job)
            }, (job: TrainingJobSummary) => `${job.id}-${job.status}-${job.updated_at ?? ''}`)
          }
        }
        .width('100%')
        .padding({ left: 16, right: 16, bottom: 28 })
        .margin({ top: -60 })
      }
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
  }

  @Builder
  private JobCard(job: TrainingJobSummary): void {
    Column({ space: 12 }) {
      Row({ space: 10 }) {
        StatusChip({ status: job.status })
        Blank()
        Text(this.relativeTime(job.updated_at ?? job.created_at))
          .fontSize(12)
          .fontColor(WaveColors.TEXT_3)
      }
      .width('100%')
      Column({ space: 4 }) {
        Text(job.name)
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor(WaveColors.TEXT)
          .maxLines(2)
          .width('100%')
        Text(`${this.providerLabel(job.hyperparams?.task_spec?.compute?.provider ?? job.mode)} · ${job.accelerator ?? '等待分配算力'}`)
          .fontSize(12)
          .fontColor(WaveColors.TEXT_3)
          .width('100%')
      }
      if (WaveStatus.isActive(job.status)) {
        ProgressLine({ value: this.jobProgress(job) })
        Row() {
          Text(this.jobStageText(job))
            .fontSize(12)
            .fontColor(WaveColors.TEXT_2)
            .layoutWeight(1)
            .maxLines(1)
          Text(`${this.jobProgress(job).toFixed(0)}%`)
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(WaveColors.PRIMARY)
        }
        .width('100%')
      }
      if (this.effectiveMetrics(job)?.map50 !== undefined) {
        Row({ space: 8 }) {
          this.InlineMetric('mAP50', this.metricPercent(this.effectiveMetrics(job)?.map50))
          this.InlineMetric('Loss', this.metricNumber(this.effectiveMetrics(job)?.loss))
          this.InlineMetric('轮次', this.metricEpoch(job))
        }
        .width('100%')
      }
    }
    .width('100%')
    .padding(16)
    .waveCard()
    .onClick(() => {
      this.openJobPage(job.id);
    })
  }

  @Builder
  private InlineMetric(label: string, value: string): void {
    Column({ space: 2 }) {
      Text(value)
        .fontSize(15)
        .fontWeight(FontWeight.Bold)
        .fontColor(WaveColors.TEXT)
      Text(label)
        .fontSize(11)
        .fontColor(WaveColors.TEXT_3)
    }
    .layoutWeight(1)
    .padding({ top: 8, bottom: 8 })
    .borderRadius(12)
    .backgroundColor(WaveColors.SURFACE_MUTED)
  }

  // ================================================================ 任务详情页

  @Builder
  private JobDetailPage(): void {
    Stack({ alignContent: Alignment.Top }) {
      if (this.selectedJob !== null) {
        this.JobDetailBody()
      } else {
        Column() {
          LoadingProgress()
            .width(36)
            .height(36)
            .color(WaveColors.PRIMARY)
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
      }
      this.StatusBarStrip()
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  private JobDetailBody(): void {
    Scroll() {
      Column() {
        Stack({ alignContent: Alignment.Top }) {
          this.HeaderBackdrop(300)
          Column({ space: 16 }) {
            Row() {
              this.BackButton(() => {
                this.pathStack.pop();
              })
              Blank()
              Row({ space: 6 }) {
                Circle()
                  .width(8)
                  .height(8)
                  .fill(this.dj().status === 'running' ? '#3DF5A6' : (this.dj().status === 'succeeded' ? '#3DF5A6' : '#FFC24B'))
                Text(WaveStatus.label(this.dj().status))
                  .fontSize(13)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(Color.White)
              }
              .padding({ left: 12, right: 12, top: 7, bottom: 7 })
              .borderRadius(16)
              .backgroundColor('#26FFFFFF')
            }
            .width('100%')
            Row({ space: 18 }) {
              Stack() {
                Progress({ value: this.jobProgress(this.dj()), total: 100, type: ProgressType.Ring })
                  .width(96)
                  .height(96)
                  .color(Color.White)
                  .backgroundColor('#2EFFFFFF')
                  .style({ strokeWidth: 9 })
                Column({ space: 0 }) {
                  Text(`${this.jobProgress(this.dj()).toFixed(0)}%`)
                    .fontSize(22)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(Color.White)
                  Text(this.metricEpoch(this.dj()))
                    .fontSize(11)
                    .fontColor(WaveColors.TEXT_ON_DARK_2)
                }
              }
              Column({ space: 6 }) {
                Text(this.dj().name)
                  .fontSize(20)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(Color.White)
                  .maxLines(2)
                Text(this.jobStageText(this.dj()))
                  .fontSize(13)
                  .fontColor(WaveColors.TEXT_ON_DARK_2)
                  .maxLines(2)
                Row({ space: 6 }) {
                  SymbolGlyph($r('sys.symbol.icloud_fill'))
                    .fontSize(14)
                    .fontColor([WaveColors.TEXT_ON_DARK_2])
                  Text(`${this.providerLabel(this.dj().hyperparams?.task_spec?.compute?.provider ?? this.dj().mode)} · ${this.dj().accelerator ?? '等待分配'}`)
                    .fontSize(12)
                    .fontColor(WaveColors.TEXT_ON_DARK_2)
                    .maxLines(1)
                }
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)
            }
            .width('100%')
          }
          .width('100%')
          .padding({ left: 18, right: 18, top: 10 + this.topInset })
        }
        Column({ space: 16 }) {
          Column({ space: 12 }) {
            Row({ space: 10 }) {
              this.MetricTile('mAP50', 'map50', WaveColors.PRIMARY)
              this.MetricTile('mAP50-95', 'map50_95', WaveColors.PRIMARY_DEEP)
              this.MetricTile('Loss', 'loss', '#E0567B')
            }
            .width('100%')
            Row({ space: 10 }) {
              this.MetricTile('Precision', 'precision', '#1A9FB8')
              this.MetricTile('Recall', 'recall', '#2E90FA')
              this.MetricTile('推理 FPS', 'fps', WaveColors.SUCCESS)
            }
            .width('100%')
          }
          .width('100%')
          .padding(14)
          .waveCard()
          this.TrainingChart()
          this.PipelineCard()
          if (this.dj().status === 'succeeded') {
            this.DeploymentCard()
          }
          this.LogCard()
          this.JobInfoCard()
          if (this.jobControlsVisible(this.dj())) {
            this.JobControls()
          }
        }
        .width('100%')
        .padding({ left: 16, right: 16, bottom: 32 })
        .margin({ top: -28 })
      }
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
  }

  @Builder
  private MetricTile(label: string, kind: string, color: string): void {
    Column({ space: 4 }) {
      Text(this.detailMetric(kind))
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor(color)
      Text(label)
        .fontSize(11)
        .fontColor(WaveColors.TEXT_3)
    }
    .layoutWeight(1)
    .padding({ top: 12, bottom: 12 })
    .borderRadius(14)
    .backgroundColor(WaveColors.SURFACE_MUTED)
  }

  @Builder
  private TrainingChart(): void {
    Column({ space: 12 }) {
      Row({ space: 14 }) {
        Text('训练曲线')
          .waveSection()
        Blank()
        Row({ space: 5 }) {
          Circle()
            .width(8)
            .height(8)
            .fill(WaveColors.PRIMARY)
          Text('mAP50')
            .fontSize(12)
            .fontColor(WaveColors.TEXT_2)
        }
        Row({ space: 5 }) {
          Circle()
            .width(8)
            .height(8)
            .fill('#E0567B')
          Text('Loss')
            .fontSize(12)
            .fontColor(WaveColors.TEXT_2)
        }
      }
      .width('100%')
      if (this.historyPoints(this.dj()).length > 1) {
        Stack({ alignContent: Alignment.TopStart }) {
          Column() {
            Divider().color(WaveColors.DIVIDER)
            Blank()
            Divider().color(WaveColors.DIVIDER)
            Blank()
            Divider().color(WaveColors.DIVIDER)
            Blank()
            Divider().color(WaveColors.DIVIDER)
          }
          .width('100%')
          .height(150)
          Polygon({ width: this.chartWidth, height: 150 })
            .points(this.chartArea(this.dj()))
            .fill(WaveColors.PRIMARY)
            .fillOpacity(0.10)
            .strokeWidth(0)
          Polyline({ width: this.chartWidth, height: 150 })
            .points(this.chartLine(this.dj(), 'map'))
            .fillOpacity(0)
            .stroke(WaveColors.PRIMARY)
            .strokeWidth(2.5)
            .strokeLineJoin(LineJoinStyle.Round)
            .strokeLineCap(LineCapStyle.Round)
          Polyline({ width: this.chartWidth, height: 150 })
            .points(this.chartLine(this.dj(), 'loss'))
            .fillOpacity(0)
            .stroke('#E0567B')
            .strokeWidth(2)
            .strokeLineJoin(LineJoinStyle.Round)
            .strokeLineCap(LineCapStyle.Round)
        }
        .width('100%')
        .height(150)
        .onAreaChange((oldValue: Area, newValue: Area) => {
          const width: number = Number(newValue.width);
          if (width > 0 && Math.abs(width - this.chartWidth) > 1) {
            this.chartWidth = width;
          }
        })
        Row() {
          Text('Epoch 1')
            .fontSize(11)
            .fontColor(WaveColors.TEXT_3)
          Blank()
          Text(`Epoch ${this.lastHistoryEpoch(this.dj()).toString()}`)
            .fontSize(11)
            .fontColor(WaveColors.TEXT_3)
        }
        .width('100%')
      } else {
        Column({ space: 8 }) {
          LoadingProgress()
            .width(28)
            .height(28)
            .color(WaveColors.PRIMARY_LIGHT)
          Text(WaveStatus.isActive(this.dj().status) ? '训练开始后将实时绘制曲线' : '该任务暂无曲线数据')
            .fontSize(13)
            .fontColor(WaveColors.TEXT_3)
        }
        .width('100%')
        .height(120)
        .justifyContent(FlexAlign.Center)
      }
    }
    .width('100%')
    .padding(16)
    .waveCard()
  }

  @Builder
  private PipelineCard(): void {
    Column({ space: 4 }) {
      this.SectionHeader('执行流水线', this.providerLabel(this.dj().hyperparams?.task_spec?.compute?.provider ?? this.dj().mode))
      Column() {
        ForEach(this.pipelineStages(this.dj()), (stage: PipelineStageView, index: number) => {
          Row({ space: 12 }) {
            Column() {
              Stack() {
                if (stage.state === 'done') {
                  SymbolGlyph($r('sys.symbol.checkmark'))
                    .fontSize(14)
                    .fontColor([Color.White])
                } else if (stage.state === 'active') {
                  LoadingProgress()
                    .width(20)
                    .height(20)
                    .color(Color.White)
                } else {
                  Text((index + 1).toString())
                    .fontSize(12)
                    .fontColor(WaveColors.TEXT_3)
                }
              }
              .width(26)
              .height(26)
              .borderRadius(13)
              .backgroundColor(stage.state === 'todo' ? WaveColors.SURFACE_MUTED :
                (stage.state === 'done' ? WaveColors.SUCCESS : WaveColors.PRIMARY))
              if (index < this.pipelineStages(this.dj()).length - 1) {
                Column()
                  .width(2)
                  .height(22)
                  .backgroundColor(stage.state === 'done' ? '#A6E9C9' : WaveColors.DIVIDER)
              }
            }
            Column({ space: 2 }) {
              Text(stage.title)
                .fontSize(14)
                .fontWeight(stage.state === 'active' ? FontWeight.Bold : FontWeight.Normal)
                .fontColor(stage.state === 'todo' ? WaveColors.TEXT_3 : WaveColors.TEXT)
              if (stage.detail.length > 0) {
                Text(stage.detail)
                  .fontSize(12)
                  .fontColor(stage.state === 'active' ? WaveColors.PRIMARY : WaveColors.TEXT_3)
              }
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)
            .margin({ top: 3 })
          }
          .width('100%')
          .alignItems(VerticalAlign.Top)
        }, (stage: PipelineStageView) => `${stage.title}-${stage.state}-${stage.detail}`)
      }
      .width('100%')
      .margin({ top: 10 })
    }
    .width('100%')
    .padding(16)
    .waveCard()
  }

  @Builder
  private DeploymentCard(): void {
    Column({ space: 14 }) {
      Row({ space: 12 }) {
        this.IconTile($r('sys.symbol.checkmark_circle_fill'), WaveColors.SUCCESS, '#FFFFFF', 44)
        Column({ space: 3 }) {
          Text(this.selectedJobResult?.deployment_ready ?? false ? '模型已发布为云端推理服务' : '训练已完成')
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)
          Text(this.outputModelName())
            .fontSize(12)
            .fontColor('#D9FFEE')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
      }
      .width('100%')
      if ((this.selectedJobResult?.artifacts.length ?? 0) > 0) {
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(this.selectedJobResult?.artifacts ?? [], (artifact: JobArtifactSummary) => {
            Text(`${artifact.name} · ${this.formatBytes(artifact.size_bytes ?? 0)}`)
              .fontSize(11)
              .fontColor(Color.White)
              .padding({ left: 10, right: 10, top: 5, bottom: 5 })
              .borderRadius(10)
              .backgroundColor('#26FFFFFF')
              .margin({ right: 6, bottom: 6 })
          }, (artifact: JobArtifactSummary) => `${artifact.kind}-${artifact.name}`)
        }
        .width('100%')
      }
      Button() {
        Row({ space: 8 }) {
          SymbolGlyph($r('sys.symbol.scope'))
            .fontSize(18)
            .fontColor([WaveColors.SUCCESS])
          Text('立即实时识别')
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor('#067647')
        }
      }
      .width('100%')
      .height(46)
      .backgroundColor(Color.White)
      .onClick(() => {
        this.openInference(this.dj().wave_project_id ?? this.selectedProjectId,
          this.selectedJobResult?.output_model?.id ?? '');
      })
    }
    .width('100%')
    .padding(18)
    .borderRadius(20)
    .linearGradient({ angle: 135, colors: [['#0E9F6E', 0], ['#12B76A', 0.6], ['#34D399', 1]] })
    .shadow({ radius: 18, color: '#3312B76A', offsetX: 0, offsetY: 6 })
  }

  @Builder
  private LogCard(): void {
    Column({ space: 10 }) {
      Row({ space: 8 }) {
        Circle()
          .width(8)
          .height(8)
          .fill(this.selectedJob !== null && WaveStatus.isActive(this.selectedJob.status) ? '#3DF5A6' : '#8C87A6')
        Text('实时日志')
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor(Color.White)
        Blank()
        Text(this.selectedJobLogs ? `${this.selectedJobLogs.log_count.toString()} 行` : '')
          .fontSize(12)
          .fontColor('#8C87A6')
      }
      .width('100%')
      if (!this.selectedJobLogs || this.selectedJobLogs.lines.length === 0) {
        Text('任务开始执行后，日志会实时显示在这里')
          .fontSize(12)
          .fontColor('#8C87A6')
          .width('100%')
      } else {
        Column({ space: 5 }) {
          ForEach(this.selectedJobLogs.lines.slice(-12), (line: string, index: number) => {
            Text(line)
              .width('100%')
              .fontSize(11)
              .lineHeight(16)
              .fontFamily('monospace')
              .fontColor(line.includes('[部署]') || line.includes('[评估]') ? '#7CF0C1' : WaveColors.TERMINAL_TEXT)
              .maxLines(2)
          }, (line: string, index: number) => `${index.toString()}-${line}`)
        }
        .width('100%')
      }
    }
    .width('100%')
    .padding(16)
    .borderRadius(20)
    .backgroundColor(WaveColors.TERMINAL)
  }

  @Builder
  private JobInfoCard(): void {
    Column({ space: 0 }) {
      this.SectionHeader('任务信息', '')
      Column() {
        ForEach(this.jobInfoRows(this.dj()), (row: DetailRow, index: number) => {
          Row() {
            Text(row.label)
              .fontSize(13)
              .fontColor(WaveColors.TEXT_3)
            Blank()
            Text(row.value)
              .fontSize(13)
              .fontColor(WaveColors.TEXT)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .textAlign(TextAlign.End)
              .constraintSize({ maxWidth: '64%' })
          }
          .width('100%')
          .padding({ top: 11, bottom: 11 })
          .border({ width: { bottom: index < this.jobInfoRows(this.dj()).length - 1 ? 0.5 : 0 }, color: WaveColors.DIVIDER })
        }, (row: DetailRow) => `${row.label}-${row.value}`)
      }
      .width('100%')
      .margin({ top: 6 })
      if (this.selectedJobCheckpoints !== null && this.selectedJobCheckpoints.checkpoints.length > 0) {
        Text('检查点')
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor(WaveColors.TEXT_2)
          .width('100%')
          .margin({ top: 10, bottom: 6 })
        ForEach(this.selectedJobCheckpoints.checkpoints.slice(0, 3), (checkpoint: JobCheckpointSummary) => {
          Row({ space: 8 }) {
            SymbolGlyph($r('sys.symbol.cube_and_arrow_down'))
              .fontSize(16)
              .fontColor([WaveColors.PRIMARY])
            Text(checkpoint.filename)
              .fontSize(13)
              .fontColor(WaveColors.TEXT)
              .layoutWeight(1)
            if (checkpoint.is_latest) {
              this.TagText('最新', WaveColors.PRIMARY, WaveColors.PRIMARY_PALE)
            }
            Text(this.formatBytes(checkpoint.size))
              .fontSize(12)
              .fontColor(WaveColors.TEXT_3)
          }
          .width('100%')
          .padding({ top: 6, bottom: 6 })
        }, (checkpoint: JobCheckpointSummary) => checkpoint.storage_key)
      }
    }
    .width('100%')
    .padding(16)
    .waveCard()
  }

  @Builder
  private JobControls(): void {
    Row({ space: 12 }) {
      if (this.dj().status === 'running') {
        Button('暂停训练')
          .waveSoft()
          .layoutWeight(1)
          .enabled(this.online && !this.usingCache)
          .onClick(() => {
            this.controlJob(this.dj().id, 'pause');
          })
      }
      if (this.dj().status === 'paused') {
        Button('继续训练')
          .waveSoft()
          .layoutWeight(1)
          .enabled(this.online && !this.usingCache)
          .onClick(() => {
            this.controlJob(this.dj().id, 'resume');
          })
      }
      if (this.dj().status === 'failed') {
        Button('重新训练')
          .waveSoft()
          .layoutWeight(1)
          .enabled(this.online && !this.usingCache)
          .onClick(() => {
            this.controlJob(this.dj().id, 'retry');
          })
      }
      if (this.dj().status === 'queued' || this.dj().status === 'running' || this.dj().status === 'paused') {
        Button(this.dj().status === 'queued' ? '取消任务' : '停止训练')
          .waveDanger()
          .layoutWeight(1)
          .enabled(this.online && !this.usingCache)
          .onClick(() => {
            if (this.dj().mode === 'cloud' && this.dj().remote_job_id && this.dj().status !== 'queued') {
              this.confirmStopRemote(this.dj().id);
            } else {
              this.confirmControl(this.dj().id, 'cancel', this.dj().status === 'queued' ? '取消任务' : '停止训练');
            }
          })
      }
    }
    .width('100%')
  }

  // ================================================================ 训练向导页

  @Builder
  private CreateFlowPage(): void {
    Stack({ alignContent: Alignment.Top }) {
      Column() {
        Stack({ alignContent: Alignment.Top }) {
          this.HeaderBackdrop(150)
          Column({ space: 18 }) {
            Row({ space: 12 }) {
              this.BackButton(() => {
                this.closeCreateFlow();
              })
              Column({ space: 2 }) {
                Text('新建云端训练')
                  .fontSize(20)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(Color.White)
                Text(`第 ${this.createStep.toString()} / 6 步 · ${this.createStepTitle()}`)
                  .fontSize(12)
                  .fontColor(WaveColors.TEXT_ON_DARK_2)
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)
            }
            .width('100%')
            Row() {
              ForEach([1, 2, 3, 4, 5, 6], (step: number) => {
                this.StepDot(step)
              }, (step: number) => `step-${step.toString()}`)
            }
            .width('100%')
          }
          .width('100%')
          .padding({ left: 18, right: 18, top: 10 + this.topInset })
        }
        .width('100%')
        .height(150 + this.topInset)
        Scroll() {
          Column({ space: 14 }) {
            if (this.createStep === 1) {
              this.CreateStepData()
            } else if (this.createStep === 2) {
              this.CreateStepTask()
            } else if (this.createStep === 3) {
              this.CreateStepModel()
            } else if (this.createStep === 4) {
              this.CreateStepParams()
            } else if (this.createStep === 5) {
              this.CreateStepCompute()
            } else {
              this.CreateStepConfirm()
            }
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 16, bottom: 24 })
        }
        .layoutWeight(1)
        .width('100%')
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
        Column() {
          Row({ space: 12 }) {
            if (this.createStep > 1) {
              Button('上一步')
                .waveSoft()
                .height(50)
                .layoutWeight(1)
                .enabled(!this.createSubmitting)
                .onClick(() => {
                  this.createStep -= 1;
                })
            }
            if (this.createStep < 6) {
              Button(this.createSubmitting ? '正在校验…' : '下一步')
                .wavePrimary()
                .layoutWeight(2)
                .enabled(this.online && !this.usingCache && !this.createSubmitting && !this.quoting)
                .onClick(() => {
                  this.nextCreateStep();
                })
            } else {
              Button(this.createSubmitting ? '正在提交…' : '提交到云端训练')
                .wavePrimary()
                .layoutWeight(2)
                .enabled(this.online && !this.usingCache && !this.createSubmitting && this.createPreview !== null)
                .onClick(() => {
                  this.confirmCreateTraining();
                })
            }
          }
          .width('100%')
          .height(74)
          .padding({ left: 16, right: 16 })
        }
        .width('100%')
        .padding({ bottom: this.bottomInset })
        .backgroundColor(Color.White)
        .border({ width: { top: 0.5 }, color: WaveColors.BORDER })
      }
      .width('100%')
      .height('100%')
      this.StatusBarStrip()
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  private StepDot(step: number): void {
    Column({ space: 6 }) {
      Stack() {
        if (step < this.createStep) {
          SymbolGlyph($r('sys.symbol.checkmark'))
            .fontSize(14)
            .fontColor([WaveColors.PRIMARY])
        } else {
          Text(step.toString())
            .fontSize(13)
            .fontWeight(FontWeight.Bold)
            .fontColor(step === this.createStep ? WaveColors.PRIMARY : '#B3FFFFFF')
        }
      }
      .width(28)
      .height(28)
      .borderRadius(14)
      .backgroundColor(step <= this.createStep ? Color.White : '#26FFFFFF')
      Text(this.stepShortLabel(step))
        .fontSize(11)
        .fontColor(step === this.createStep ? Color.White : WaveColors.TEXT_ON_DARK_2)
        .fontWeight(step === this.createStep ? FontWeight.Medium : FontWeight.Normal)
    }
    .layoutWeight(1)
  }

  @Builder
  private FieldLabel(label: string): void {
    Text(label)
      .fontSize(14)
      .fontWeight(FontWeight.Medium)
      .fontColor(WaveColors.TEXT_2)
      .width('100%')
  }

  @Builder
  private OptionCard(icon: Resource, title: string, subtitle: string, kind: string, id: string, badge: string,
    action: () => void): void {
    Row({ space: 12 }) {
      Stack() {
        SymbolGlyph(icon)
          .fontSize(20)
          .fontColor([this.isOptionSelected(kind, id) ? '#FFFFFF' : WaveColors.PRIMARY])
      }
      .width(40)
      .height(40)
      .borderRadius(13)
      .backgroundColor(this.isOptionSelected(kind, id) ? WaveColors.PRIMARY : WaveColors.PRIMARY_TINT)
      Column({ space: 3 }) {
        Row({ space: 6 }) {
          Text(title)
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor(WaveColors.TEXT)
          if (badge.length > 0) {
            this.TagText(badge, WaveColors.PRIMARY, WaveColors.PRIMARY_PALE)
          }
        }
        if (subtitle.length > 0) {
          Text(subtitle)
            .fontSize(12)
            .fontColor(WaveColors.TEXT_3)
            .maxLines(2)
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      SymbolGlyph(this.isOptionSelected(kind, id) ? $r('sys.symbol.checkmark_circle_fill') : $r('sys.symbol.checkmark'))
        .fontSize(20)
        .fontColor([this.isOptionSelected(kind, id) ? WaveColors.PRIMARY : '#D6D1EA'])
    }
    .width('100%')
    .padding(14)
    .borderRadius(16)
    .backgroundColor(this.isOptionSelected(kind, id) ? WaveColors.PRIMARY_TINT : Color.White)
    .border({ width: 1.5, color: this.isOptionSelected(kind, id) ? WaveColors.PRIMARY_LIGHT : WaveColors.BORDER })
    .onClick(() => {
      action();
    })
  }

  @Builder
  private CreateStepData(): void {
    Column({ space: 12 }) {
      this.FieldLabel('项目')
      Scroll() {
        Row({ space: 8 }) {
          ForEach(this.projects, (project: ProjectSummary) => {
            Text(project.name)
              .waveChipText(project.id === this.selectedProjectId)
              .onClick(() => {
                this.selectCreateProject(project);
              })
          }, (project: ProjectSummary) => `create-project-${project.id.toString()}`)
        }
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .width('100%')
      this.FieldLabel('数据集')
      if (this.projectDatasets.length === 0) {
        Text('当前项目暂无可用数据集，请先采集或上传图片')
          .fontSize(13)
          .fontColor(WaveColors.WARNING)
      } else {
        ForEach(this.projectDatasets, (dataset: DatasetSummary) => {
          this.OptionCard($r('sys.symbol.picture'), dataset.name,
            `${dataset.image_count.toLocaleString()} 张图片 · 更新于 ${this.relativeTime(dataset.updated_at)}`,
            'dataset', dataset.id, '', () => {
              this.createDatasetId = dataset.id;
            })
        }, (dataset: DatasetSummary) => dataset.id)
      }
      this.FieldLabel('数据集版本')
      if (this.projectVersions.length === 0) {
        Text('该项目暂无版本，将使用数据集全部图片自动划分')
          .fontSize(13)
          .fontColor(WaveColors.TEXT_3)
          .width('100%')
      } else {
        ForEach(this.projectVersions, (version: ProjectVersionSummary) => {
          this.VersionRow(version, true)
        }, (version: ProjectVersionSummary) => `create-${version.id}`)
      }
    }
    .width('100%')
    .padding(16)
    .waveCard()
  }

  @Builder
  private CreateStepTask(): void {
    Column({ space: 12 }) {
      this.FieldLabel('任务类型')
      ForEach(this.taskTemplates, (template: TaskTemplate) => {
        this.OptionCard(this.taskIcon(template.task_type), template.label, template.description,
          'task', template.task_type, '', () => {
            this.chooseTaskType(template.task_type);
          })
      }, (template: TaskTemplate) => template.task_type)
      this.FieldLabel('标注格式')
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(this.currentTemplateFormats(), (format: string) => {
          Text(format.toUpperCase())
            .waveChipText(format === this.createDatasetFormat)
            .margin({ right: 8, bottom: 8 })
            .onClick(() => {
              this.createDatasetFormat = format;
            })
        }, (format: string) => format)
      }
      .width('100%')
    }
    .width('100%')
    .padding(16)
    .waveCard()
  }

  @Builder
  private CreateStepModel(): void {
    Column({ space: 12 }) {
      this.FieldLabel('模型架构')
      ForEach(this.currentTemplateModels(), (model: TaskTemplateModel) => {
        this.OptionCard($r('sys.symbol.cube_and_arrow_down'), model.label, model.family,
          'model', model.name,
          model.name === (this.currentTemplate()?.default_model ?? '') ? '推荐' : '', () => {
            this.createModelName = model.name;
            this.createPretrained = model.pretrained;
            this.createCheckpoint = '';
          })
      }, (model: TaskTemplateModel) => model.name)
      Row() {
        Column({ space: 2 }) {
          Text('加载预训练权重')
            .fontSize(15)
            .fontColor(WaveColors.TEXT)
          Text('迁移学习，收敛更快、小样本效果更好')
            .fontSize(12)
            .fontColor(WaveColors.TEXT_3)
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        Toggle({ type: ToggleType.Switch, isOn: this.createPretrained })
          .selectedColor(WaveColors.PRIMARY)
          .onChange((enabled: boolean) => {
            this.createPretrained = enabled;
            if (!enabled) {
              this.createCheckpoint = '';
            }
          })
      }
      .width('100%')
      .padding(14)
      .borderRadius(16)
      .backgroundColor(WaveColors.SURFACE_MUTED)
      if (!DEMO_BUILD && this.supportedCheckpoint().length > 0 && this.createPretrained) {
        this.FieldLabel('初始权重')
        Row({ space: 8 }) {
          Text('自动选择')
            .waveChipText(this.createCheckpoint.length === 0)
            .onClick(() => {
              this.createCheckpoint = '';
            })
          Text(this.supportedCheckpoint())
            .waveChipText(this.createCheckpoint.length > 0)
            .onClick(() => {
              this.createCheckpoint = this.supportedCheckpoint();
            })
        }
        .width('100%')
      }
    }
    .width('100%')
    .padding(16)
    .waveCard()
  }

  @Builder
  private ParamChips(label: string, value: string, choices: Array<string>, kind: string): void {
    Column({ space: 10 }) {
      Row() {
        Text(label)
          .fontSize(14)
          .fontColor(WaveColors.TEXT_2)
        Blank()
        Text(this.paramDisplay(kind, this.paramValue(kind)))
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .fontColor(WaveColors.PRIMARY)
      }
      .width('100%')
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(choices, (choice: string) => {
          Text(this.paramDisplay(kind, choice))
            .waveChipText(choice === this.paramValue(kind))
            .margin({ right: 8, bottom: 8 })
            .onClick(() => {
              this.setParam(kind, choice);
            })
        }, (choice: string) => `${kind}-${choice}`)
      }
      .width('100%')
    }
    .width('100%')
  }

  @Builder
  private CreateStepParams(): void {
    Column({ space: 16 }) {
      this.ParamChips('训练轮次', this.createEpochsText, EPOCH_CHOICES, 'epochs')
      this.ParamChips('批大小', this.createBatchText, BATCH_CHOICES, 'batch')
      this.ParamChips('输入尺寸', this.createImageSizeText, IMGSZ_CHOICES, 'imgsz')
      this.ParamChips('优化器', this.createOptimizer, OPTIMIZER_CHOICES, 'optimizer')
      this.ParamChips('数据加载线程', this.createWorkersText, WORKER_CHOICES, 'workers')
      Column({ space: 10 }) {
        Text('初始学习率')
          .fontSize(14)
          .fontColor(WaveColors.TEXT_2)
          .width('100%')
        TextInput({ text: this.createLearningRateText, placeholder: '0 - 1' })
          .type(InputType.NUMBER_DECIMAL)
          .height(46)
          .fontSize(15)
          .borderRadius(14)
          .backgroundColor(WaveColors.SURFACE_MUTED)
          .onChange((value: string) => {
            this.createLearningRateText = value;
          })
      }
      .width('100%')
    }
    .width('100%')
    .padding(16)
    .waveCard()
  }

  @Builder
  private CreateStepCompute(): void {
    Column({ space: 12 }) {
      if (!DEMO_BUILD) {
        this.FieldLabel('执行通道')
        Flex({ wrap: FlexWrap.Wrap }) {
          Text('本地 GPU 节点')
            .waveChipText(this.createProvider === 'local_gpu_agent')
            .margin({ right: 8, bottom: 8 })
            .onClick(() => {
              this.createProvider = 'local_gpu_agent';
            })
          Text('本地 Docker')
            .waveChipText(this.createProvider === 'local_docker')
            .margin({ right: 8, bottom: 8 })
            .onClick(() => {
              this.createProvider = 'local_docker';
            })
          Text('华为云 ModelArts')
            .waveChipText(this.createProvider === 'huawei_modelarts')
            .margin({ right: 8, bottom: 8 })
            .onClick(() => {
              this.createProvider = 'huawei_modelarts';
            })
        }
        .width('100%')
        Text(this.creationProviderReadinessText())
          .fontSize(12)
          .fontColor(WaveColors.TEXT_3)
          .width('100%')
      }
      this.FieldLabel('算力规格')
      if (this.enabledSkuCount() === 0) {
        Text('暂无可用算力规格')
          .fontSize(13)
          .fontColor(WaveColors.TEXT_3)
      }
      ForEach(this.skus.filter((sku: ComputeSku) => sku.enabled), (sku: ComputeSku) => {
        this.SkuOption(sku)
      }, (sku: ComputeSku) => sku.id)
      this.FieldLabel('最长运行时长')
      Row({ space: 8 }) {
        ForEach(HOUR_CHOICES, (hours: string) => {
          Text(`${hours} 小时`)
            .waveChipText(hours === this.createMaxHoursText)
            .onClick(() => {
              this.createMaxHoursText = hours;
              this.quote = null;
              this.quoteCreationSku();
            })
        }, (hours: string) => `hours-${hours}`)
      }
      .width('100%')
      if (this.quoting) {
        Row({ space: 10 }) {
          LoadingProgress()
            .width(22)
            .height(22)
            .color(WaveColors.PRIMARY)
          Text('正在计算费用预估…')
            .fontSize(13)
            .fontColor(WaveColors.TEXT_2)
        }
        .width('100%')
        .padding(14)
        .borderRadius(16)
        .backgroundColor(WaveColors.PRIMARY_TINT)
      } else if (this.quote !== null) {
        this.QuoteCard(this.quote as ComputeQuote)
      }
    }
    .width('100%')
    .padding(16)
    .waveCard()
  }

  @Builder
  private SkuOption(sku: ComputeSku): void {
    Row({ space: 12 }) {
      Stack() {
        SymbolGlyph($r('sys.symbol.icloud_fill'))
          .fontSize(20)
          .fontColor([Color.White])
      }
      .width(42)
      .height(42)
      .borderRadius(14)
      .linearGradient({ angle: 135, colors: this.skuGradient(sku.provider) })
      Column({ space: 3 }) {
        Text(sku.chip)
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor(WaveColors.TEXT)
        Text(`${sku.provider_label} · ${sku.gpu_memory_gb.toString()} GB 显存`)
          .fontSize(12)
          .fontColor(WaveColors.TEXT_3)
          .maxLines(1)
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      Column({ space: 3 }) {
        Text(sku.price_cents_per_hour > 0 ? `¥${this.formatCents(sku.price_cents_per_hour)}/时` : '免费')
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .fontColor(WaveColors.PRIMARY)
        Text(`可用 ${sku.available_count.toString()}`)
          .fontSize(11)
          .fontColor(sku.available_count > 0 ? WaveColors.SUCCESS : WaveColors.TEXT_3)
      }
      .alignItems(HorizontalAlign.End)
    }
    .width('100%')
    .padding(14)
    .borderRadius(16)
    .backgroundColor(sku.id === this.createSkuId ? WaveColors.PRIMARY_TINT : Color.White)
    .border({ width: 1.5, color: sku.id === this.createSkuId ? WaveColors.PRIMARY_LIGHT : WaveColors.BORDER })
    .onClick(() => {
      this.chooseSku(sku);
    })
  }

  @Builder
  private QuoteCard(quote: ComputeQuote): void {
    Column({ space: 12 }) {
      Row() {
        Column({ space: 4 }) {
          Text('费用预估')
            .fontSize(13)
            .fontColor(WaveColors.TEXT_ON_DARK_2)
          Text(`¥ ${this.formatCents(quote.estimated_cost_cents)}`)
            .fontSize(28)
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)
        }
        .alignItems(HorizontalAlign.Start)
        Blank()
        Text(`上限 ${quote.max_hours.toFixed(0)} 小时`)
          .fontSize(12)
          .fontColor(Color.White)
          .padding({ left: 10, right: 10, top: 5, bottom: 5 })
          .borderRadius(12)
          .backgroundColor('#26FFFFFF')
      }
      .width('100%')
      Column({ space: 6 }) {
        if (quote.runtime_plan.reason.length > 0) {
          Text(quote.runtime_plan.reason[0])
            .fontSize(12)
            .fontColor(WaveColors.TEXT_ON_DARK_2)
            .width('100%')
        }
        Text(`推荐显存 ${quote.runtime_plan.recommended_vram_gb.toString()} GB · ${quote.runtime_plan.cpu_cores.toString()} 核 CPU · ${quote.runtime_plan.memory_gb.toString()} GB 内存`)
          .fontSize(12)
          .fontColor(WaveColors.TEXT_ON_DARK_2)
          .width('100%')
        Text(quote.enough_balance === false ? '账户余额不足，请先充值' : '账户余额充足，按实际用时计费')
          .fontSize(12)
          .fontColor(quote.enough_balance === false ? '#FFD0CC' : '#BFF5DC')
          .width('100%')
      }
    }
    .width('100%')
    .padding(16)
    .borderRadius(18)
    .linearGradient({ angle: 135, colors: BRAND_GRADIENT })
  }

  @Builder
  private CreateStepConfirm(): void {
    Column({ space: 14 }) {
      Column() {
        this.SectionHeader('训练配置', '')
        ForEach(this.createSummaryRows(), (row: DetailRow, index: number) => {
          Row() {
            Text(row.label)
              .fontSize(13)
              .fontColor(WaveColors.TEXT_3)
            Blank()
            Text(row.value)
              .fontSize(13)
              .fontColor(WaveColors.TEXT)
              .maxLines(1)
              .textAlign(TextAlign.End)
              .constraintSize({ maxWidth: '66%' })
          }
          .width('100%')
          .padding({ top: 11, bottom: 11 })
          .border({ width: { bottom: index < this.createSummaryRows().length - 1 ? 0.5 : 0 }, color: WaveColors.DIVIDER })
        }, (row: DetailRow) => `${row.label}-${row.value}`)
      }
      .width('100%')
      .padding(16)
      .waveCard()
      if (this.createPreview !== null) {
        Column({ space: 10 }) {
          this.SectionHeader('执行流水线', `${this.previewSteps().length.toString()} 个阶段`)
          ForEach(this.previewSteps(), (step: PipelineStepSummary, index: number) => {
            Row({ space: 12 }) {
              Text((index + 1).toString())
                .width(26)
                .height(26)
                .borderRadius(13)
                .textAlign(TextAlign.Center)
                .fontSize(12)
                .fontWeight(FontWeight.Bold)
                .fontColor(Color.White)
                .backgroundColor(WaveColors.PRIMARY)
              Text(step.name)
                .fontSize(14)
                .fontColor(WaveColors.TEXT)
                .layoutWeight(1)
            }
            .width('100%')
          }, (step: PipelineStepSummary) => step.id)
        }
        .width('100%')
        .padding(16)
        .waveCard()
      }
      if (this.createWarnings.length > 0) {
        Text(this.createWarnings.join('\n'))
          .width('100%')
          .fontSize(12)
          .lineHeight(18)
          .fontColor('#B54708')
          .padding(14)
          .borderRadius(14)
          .backgroundColor(WaveColors.WARNING_PALE)
      }
      Row({ space: 6 }) {
        SymbolGlyph($r('sys.symbol.clock'))
          .fontSize(14)
          .fontColor([WaveColors.TEXT_3])
        Text('提交后可在任务中心查看实时进度、曲线与日志')
          .fontSize(12)
          .fontColor(WaveColors.TEXT_3)
      }
    }
    .width('100%')
  }

  // ================================================================ 我的

  @Builder
  private ProfileTab(): void {
    Scroll() {
      Column() {
        Stack({ alignContent: Alignment.Top }) {
          this.HeaderBackdrop(250)
          Column({ space: 14 }) {
            Row({ space: 16 }) {
              this.Avatar(64)
              Column({ space: 4 }) {
                Text(this.session.user()?.display_name ?? this.session.user()?.username ?? 'WAVE 用户')
                  .fontSize(22)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(Color.White)
                Text(this.session.user()?.email ?? `@${this.session.user()?.username ?? ''}`)
                  .fontSize(13)
                  .fontColor(WaveColors.TEXT_ON_DARK_2)
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)
            }
            .width('100%')
            Row({ space: 8 }) {
              Text(this.currentWorkspaceName())
                .fontSize(12)
                .fontColor(Color.White)
                .padding({ left: 10, right: 10, top: 5, bottom: 5 })
                .borderRadius(12)
                .backgroundColor('#26FFFFFF')
              Text(this.currentWorkspaceRole())
                .fontSize(12)
                .fontColor(Color.White)
                .padding({ left: 10, right: 10, top: 5, bottom: 5 })
                .borderRadius(12)
                .backgroundColor('#26FFFFFF')
            }
            .width('100%')
          }
          .width('100%')
          .padding({ left: 20, right: 20, top: 22 + this.topInset })
        }
        Column({ space: 16 }) {
          this.AccountCard()
          Column({ space: 4 }) {
            this.SectionHeader('账单明细', '')
            if (this.ledger.length === 0) {
              Text('暂无账单记录')
                .fontSize(13)
                .fontColor(WaveColors.TEXT_3)
                .padding({ top: 12, bottom: 8 })
            } else {
              ForEach(this.ledger.slice(0, 5), (entry: BillingLedgerEntry, index: number) => {
                this.LedgerRow(entry, index === Math.min(this.ledger.length, 5) - 1)
              }, (entry: BillingLedgerEntry) => entry.id)
            }
          }
          .width('100%')
          .padding(16)
          .waveCard()
          Column({ space: 10 }) {
            this.SectionHeader('可用算力', `${this.enabledSkuCount().toString()} 种规格`)
            ForEach(this.skus, (sku: ComputeSku) => {
              Row({ space: 12 }) {
                Stack() {
                  SymbolGlyph($r('sys.symbol.icloud_fill'))
                    .fontSize(16)
                    .fontColor([Color.White])
                }
                .width(34)
                .height(34)
                .borderRadius(11)
                .linearGradient({ angle: 135, colors: this.skuGradient(sku.provider) })
                Column({ space: 2 }) {
                  Text(`${sku.chip} · ${sku.gpu_memory_gb.toString()} GB`)
                    .fontSize(14)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(WaveColors.TEXT)
                  Text(`${sku.provider_label} · ${sku.region}`)
                    .fontSize(12)
                    .fontColor(WaveColors.TEXT_3)
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
                Column({ space: 2 }) {
                  Text(sku.price_cents_per_hour > 0 ? `¥${this.formatCents(sku.price_cents_per_hour)}/时` : '免费')
                    .fontSize(13)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(WaveColors.PRIMARY)
                  if (sku.mock_price) {
                    Text('参考价')
                      .fontSize(11)
                      .fontColor(WaveColors.TEXT_3)
                  }
                }
                .alignItems(HorizontalAlign.End)
              }
              .width('100%')
              .padding({ top: 6, bottom: 6 })
            }, (sku: ComputeSku) => sku.id)
          }
          .width('100%')
          .padding(16)
          .waveCard()
          if (MOCK_GRANT_UI_ENABLED) {
            this.MockGrantCard()
          }
          if (INTERNAL_DIAGNOSTICS_ENABLED) {
            this.DiagnosticsCard()
          }
          Column() {
            this.SettingRow($r('sys.symbol.doc_text'), '隐私政策', '', false, 1)
            this.SettingRow($r('sys.symbol.doc_text'), '用户协议', '', false, 2)
            this.SettingRow($r('sys.symbol.eye'), '撤回隐私同意', '停止数据处理并清除本地凭据', false, 3)
            this.SettingRow($r('sys.symbol.trash'), '账号与数据删除申请', this.deletionSubtitle(), false, 4)
            this.SettingRow($r('sys.symbol.arrow_clockwise'), '查询删除申请进度', '', false, 5)
            this.SettingRow($r('sys.symbol.power'), '退出登录', '', true, 6)
          }
          .width('100%')
          .padding({ left: 16, right: 16 })
          .waveCard()
          Text('WAVE · Visual AI Platform · v1.0.0')
            .fontSize(12)
            .fontColor(WaveColors.TEXT_3)
            .margin({ top: 4 })
        }
        .width('100%')
        .padding({ left: 16, right: 16, bottom: 28 })
        .margin({ top: -64 })
      }
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
  }

  @Builder
  private AccountCard(): void {
    Column({ space: 14 }) {
      Row() {
        Text('算力账户 · 可用余额')
          .fontSize(13)
          .fontColor(WaveColors.TEXT_ON_DARK_2)
        Blank()
        if (this.account?.mock ?? false) {
          this.TagText('测试额度', '#B54708', WaveColors.WARNING_PALE)
        }
      }
      .width('100%')
      Text(this.account ? `¥ ${this.formatCents(this.account.available_cents)}` : '--')
        .fontSize(34)
        .fontWeight(FontWeight.Bold)
        .fontColor(Color.White)
        .width('100%')
      Row() {
        Column({ space: 2 }) {
          Text('冻结中')
            .fontSize(12)
            .fontColor(WaveColors.TEXT_ON_DARK_2)
          Text(this.account ? `¥ ${this.formatCents(this.account.frozen_cents)}` : '--')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(Color.White)
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        Column({ space: 2 }) {
          Text('账户总额')
            .fontSize(12)
            .fontColor(WaveColors.TEXT_ON_DARK_2)
          Text(this.account ? `¥ ${this.formatCents(this.account.balance_cents)}` : '--')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(Color.White)
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
      }
      .width('100%')
    }
    .width('100%')
    .padding(20)
    .borderRadius(22)
    .linearGradient({ angle: 135, colors: [['#341696', 0], ['#5B24E8', 0.6], ['#8B5CF6', 1]] })
    .shadow({ radius: 20, color: '#334D1BD6', offsetX: 0, offsetY: 8 })
  }

  @Builder
  private LedgerRow(entry: BillingLedgerEntry, last: boolean): void {
    Row({ space: 12 }) {
      this.IconTile(this.ledgerIcon(entry.entry_type), entry.amount_cents >= 0 ? WaveColors.SUCCESS : WaveColors.PRIMARY,
        entry.amount_cents >= 0 ? WaveColors.SUCCESS_PALE : WaveColors.PRIMARY_TINT, 36)
      Column({ space: 3 }) {
        Text(entry.description ?? this.ledgerLabel(entry.entry_type))
          .fontSize(14)
          .fontColor(WaveColors.TEXT)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(this.formatDateTime(entry.created_at))
          .fontSize(12)
          .fontColor(WaveColors.TEXT_3)
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      Text(`${entry.amount_cents >= 0 ? '+' : '-'}¥${this.formatCents(Math.abs(entry.amount_cents))}`)
        .fontSize(15)
        .fontWeight(FontWeight.Bold)
        .fontColor(entry.amount_cents >= 0 ? WaveColors.SUCCESS : WaveColors.TEXT)
    }
    .width('100%')
    .padding({ top: 12, bottom: 12 })
    .border({ width: { bottom: last ? 0 : 0.5 }, color: WaveColors.DIVIDER })
  }

  @Builder
  private SettingRow(icon: Resource, title: string, subtitle: string, danger: boolean, action: number): void {
    Row({ space: 12 }) {
      this.IconTile(icon, danger ? WaveColors.DANGER : WaveColors.PRIMARY,
        danger ? WaveColors.DANGER_PALE : WaveColors.PRIMARY_TINT, 34)
      Column({ space: 2 }) {
        Text(title)
          .fontSize(15)
          .fontColor(danger ? WaveColors.DANGER : WaveColors.TEXT)
        if (subtitle.length > 0 || action === 4) {
          Text(action === 4 ? this.deletionSubtitle() : subtitle)
            .fontSize(12)
            .fontColor(WaveColors.TEXT_3)
            .maxLines(1)
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      SymbolGlyph($r('sys.symbol.chevron_right'))
        .fontSize(16)
        .fontColor(['#C4BFD9'])
    }
    .width('100%')
    .padding({ top: 14, bottom: 14 })
    .border({ width: { bottom: action === 6 ? 0 : 0.5 }, color: WaveColors.DIVIDER })
    .onClick(() => {
      this.runSetting(action);
    })
  }

  @Builder
  private MockGrantCard(): void {
    Column({ space: 12 }) {
      this.SectionHeader('开发环境 · 测试额度', '')
      TextInput({ text: this.mockGrantCentsText, placeholder: '金额（整数分），例如 2500' })
        .type(InputType.Number)
        .height(46)
        .borderRadius(14)
        .backgroundColor(WaveColors.SURFACE_MUTED)
        .onChange((value: string) => {
          this.mockGrantCentsText = value;
        })
      Button('写入测试额度')
        .waveSoft()
        .width('100%')
        .enabled(this.online && !this.usingCache && this.mockGrantCentsText.length > 0)
        .onClick(() => {
          this.confirmMockGrant();
        })
      Text('需后端开启 COMPUTE_MOCK_GRANT_ENABLED；仅写入平台测试账本，不涉及真实支付。')
        .fontSize(12)
        .fontColor(WaveColors.TEXT_3)
      if (this.lastMockLedgerId.length > 0) {
        Text(`最近账变：${this.lastMockLedgerId}`)
          .fontSize(12)
          .fontColor(WaveColors.TEXT_3)
          .maxLines(2)
      }
    }
    .width('100%')
    .padding(16)
    .waveCard()
  }

  @Builder
  private DiagnosticsCard(): void {
    Column({ space: 10 }) {
      this.SectionHeader('开发诊断', '')
      if (this.providerStatus !== null) {
        Text(`服务端模式 ${this.providerStatus.mode} · live_execution=${this.providerStatus.live_execution_enabled.toString()}`)
          .fontSize(12)
          .fontColor(WaveColors.TEXT_2)
          .width('100%')
        this.ReadinessRow(this.providerStatus.providers.huawei_cloud)
        this.ReadinessRow(this.providerStatus.providers.autodl)
        this.ReadinessRow(this.providerStatus.providers.aliyun_cloud)
      } else {
        Text('云平台就绪状态未加载')
          .fontSize(12)
          .fontColor(WaveColors.TEXT_3)
      }
      if (this.trainingAgentStatus !== null) {
        Text(`Training Agent：${this.trainingAgentStatus.configured ? '已配置' : '未配置'} · ${this.trainingAgentStatus.online ? '在线' : '离线'} · ${this.trainingAgentStatus.runner_id ?? '无 runner'}`)
          .fontSize(12)
          .fontColor(this.trainingAgentStatus.online ? WaveColors.SUCCESS : WaveColors.WARNING)
          .width('100%')
      }
      Button('运行网络与会话诊断')
        .waveSoft()
        .width('100%')
        .onClick(() => {
          this.runNetworkDiagnostic();
        })
    }
    .width('100%')
    .padding(16)
    .waveCard()
  }

  @Builder
  private ReadinessRow(readiness: ProviderReadiness): void {
    Row({ space: 8 }) {
      Circle()
        .width(8)
        .height(8)
        .fill(readiness.configured ? WaveColors.SUCCESS : WaveColors.WARNING)
      Text(readiness.label)
        .fontSize(13)
        .fontColor(WaveColors.TEXT)
        .layoutWeight(1)
      Text(readiness.configured ? '配置齐全' : `缺 ${readiness.missing.length.toString()} 项`)
        .fontSize(12)
        .fontColor(readiness.configured ? WaveColors.SUCCESS : WaveColors.WARNING)
    }
    .width('100%')
  }

  // ================================================================ 交互逻辑

  private openLegalDocument(title: string, content: string): void {
    this.legalDocumentTitle = title;
    this.legalDocumentContent = content;
  }

  private switchTab(index: number): void {
    this.selectedTab = index;
    this.tabsController.changeIndex(index);
  }

  private runQuickAction(action: number): void {
    if (action === 0) {
      if (!this.online || this.usingCache || this.allDatasets.length === 0) {
        this.errorMessage = '当前无法连接数据集，请联网后重试';
        return;
      }
      this.pathStack.pushPathByName('DatasetCollector', null);
    } else if (action === 1) {
      this.prepareCreateFlow();
    } else if (action === 2) {
      if (!this.online || this.usingCache) {
        this.errorMessage = '实时识别需要联网使用';
        return;
      }
      this.openInference(this.selectedProjectId, '');
    } else {
      this.switchTab(2);
    }
  }

  private runSetting(action: number): void {
    if (action === 1) {
      this.openLegalDocument(PRIVACY_POLICY_TITLE, PRIVACY_POLICY_CONTENT);
    } else if (action === 2) {
      this.openLegalDocument(USER_AGREEMENT_TITLE, USER_AGREEMENT_CONTENT);
    } else if (action === 3) {
      this.confirmWithdrawPrivacyConsent();
    } else if (action === 4) {
      this.confirmAccountDeletionRequest();
    } else if (action === 5) {
      this.queryLatestDeletionRequest();
    } else {
      this.confirmLogout();
    }
  }

  // 以下取值函数供 @Builder 内部直接读取状态，保证轮询更新后界面同步刷新。

  private fj(): TrainingJobSummary {
    return this.featuredJob() ?? EMPTY_JOB;
  }

  private dj(): TrainingJobSummary {
    return this.selectedJob ?? EMPTY_JOB;
  }

  private heroValue(kind: string): string {
    if (kind === 'projects') {
      return this.projects.length.toString();
    }
    if (kind === 'images') {
      return this.compactNumber(this.totalImages());
    }
    if (kind === 'jobs') {
      return this.jobs.length.toString();
    }
    return this.activeJobCount().toString();
  }

  private miniValue(kind: string): string {
    if (kind === 'images') {
      return this.compactNumber(this.projectImageCount());
    }
    if (kind === 'models') {
      return this.projectModels.length.toString();
    }
    return this.projectJobs.length.toString();
  }

  private detailMetric(kind: string): string {
    const metrics: JobMetricsSummary | null = this.effectiveMetrics(this.dj());
    if (kind === 'map50') {
      return this.metricPercent(metrics?.map50);
    }
    if (kind === 'map50_95') {
      return this.metricPercent(metrics?.map50_95);
    }
    if (kind === 'loss') {
      return this.metricNumber(metrics?.loss);
    }
    if (kind === 'precision') {
      return this.metricPercent(metrics?.precision);
    }
    if (kind === 'recall') {
      return this.metricPercent(metrics?.recall);
    }
    return this.metricFpsLabel(this.dj());
  }

  private isOptionSelected(kind: string, id: string): boolean {
    if (kind === 'dataset') {
      return this.createDatasetId === id;
    }
    if (kind === 'task') {
      return this.createTaskType === id;
    }
    return this.createModelName === id;
  }

  private paramValue(kind: string): string {
    if (kind === 'epochs') {
      return this.createEpochsText;
    }
    if (kind === 'batch') {
      return this.createBatchText;
    }
    if (kind === 'imgsz') {
      return this.createImageSizeText;
    }
    if (kind === 'optimizer') {
      return this.createOptimizer;
    }
    return this.createWorkersText;
  }

  private deletionSubtitle(): string {
    if (this.deletionRequest !== null) {
      return `申请 ${this.deletionRequest.request_number} · ${this.deletionRequest.status}`;
    }
    return '提交后由人工审核处理';
  }

  private previewSteps(): Array<PipelineStepSummary> {
    return this.createPreview?.steps ?? [];
  }

  private openInference(projectId: number, modelId: string): void {
    this.inferenceProjectId = projectId;
    this.inferenceModelId = modelId;
    this.pathStack.pushPathByName('CameraInference', null);
  }

  private openJobPage(jobId: string): void {
    this.selectedJob = this.jobs.find((job: TrainingJobSummary) => job.id === jobId) ?? null;
    this.selectedJobLogs = null;
    this.selectedJobResult = null;
    this.selectedJobCheckpoints = null;
    this.pathStack.pushPathByName('JobDetail', null);
    this.openJobDetail(jobId);
  }

  private async startTrainingFromCollector(): Promise<void> {
    await this.refreshDatasets();
    this.prepareCreateFlow(true);
  }

  private async refreshDatasets(): Promise<void> {
    if (!this.session.isAuthenticated()) {
      return;
    }
    try {
      this.allDatasets = await this.consoleService.datasets(this.session.token());
      if (this.selectedProjectId > 0) {
        this.projectDatasets = this.allDatasets.filter((dataset: DatasetSummary) =>
          dataset.wave_project_id === this.selectedProjectId);
      }
      this.activities = await this.consoleService.activities(this.session.token());
    } catch (error) {
      // 数据集摘要刷新失败不影响当前页面。
    }
  }

  private async initializePrivacyGate(): Promise<void> {
    this.busy = true;
    const context: Context | null = this.hostContext();
    if (!context) {
      this.privacyGateLoaded = true;
      this.privacyConsented = false;
      this.busy = false;
      this.errorMessage = '无法读取本地隐私选择，请重新打开应用';
      return;
    }
    const record: PrivacyConsentRecord | null = await this.privacyConsentStore.load(context);
    this.privacyConsented = PrivacyConsentPolicy.isCurrent(record);
    this.privacyGateLoaded = true;
    if (this.privacyConsented) {
      await this.restoreSession();
      return;
    }
    this.busy = false;
  }

  private async acceptPrivacyConsent(): Promise<void> {
    const context: Context | null = this.hostContext();
    if (!context) {
      this.errorMessage = '无法保存隐私选择，请退出后重试';
      return;
    }
    this.busy = true;
    try {
      await this.privacyConsentStore.consent(context);
      this.privacyConsented = true;
      await this.restoreSession();
    } catch (error) {
      this.privacyConsented = false;
      this.errorMessage = '隐私选择保存失败，请重试';
      this.busy = false;
    }
  }

  private confirmWithdrawPrivacyConsent(): void {
    this.getUIContext().showAlertDialog({
      title: '撤回隐私同意',
      message: '撤回后将停止同步与网络请求，清除本机登录凭据和本地摘要，并回到初始页面。云端已有数据不会因此自动删除。',
      primaryButton: {
        value: '撤回并清理',
        action: () => {
          this.withdrawPrivacyConsent();
        },
        backgroundColor: WaveColors.DANGER,
        fontColor: '#FFFFFF'
      },
      secondaryButton: {
        value: '取消',
        fontColor: WaveColors.PRIMARY,
        action: () => {
        }
      },
      autoCancel: true
    });
  }

  private async withdrawPrivacyConsent(): Promise<void> {
    this.stopPolling();
    this.client.cancelAll();
    await this.logout();
    const context: Context | null = this.hostContext();
    if (context) {
      await this.privacyConsentStore.withdraw(context);
    }
    this.privacyConsented = false;
    this.legalDocumentTitle = '';
    this.legalDocumentContent = '';
  }

  private confirmAccountDeletionRequest(): void {
    this.getUIContext().showAlertDialog({
      title: '账号与数据删除申请',
      message: '提交后将创建一条可查询的删除申请，由工作人员核验身份与数据归属后处理，不会立即删除项目或数据。',
      primaryButton: {
        value: '提交申请',
        action: () => {
          this.submitAccountDeletionRequest();
        },
        backgroundColor: WaveColors.DANGER,
        fontColor: '#FFFFFF'
      },
      secondaryButton: {
        value: '取消',
        fontColor: WaveColors.PRIMARY,
        action: () => {
        }
      },
      autoCancel: true
    });
  }

  private async submitAccountDeletionRequest(): Promise<void> {
    if (!this.session.isAuthenticated() || !this.online || this.usingCache) {
      this.errorMessage = '需要联网并登录后才能提交删除申请';
      return;
    }
    try {
      this.deletionRequest = await this.auth.createDeletionRequest(this.session.token());
      this.infoMessage = `删除申请 ${this.deletionRequest.request_number} 已提交`;
    } catch (error) {
      this.errorMessage = this.errorText(error, '删除申请提交失败');
    }
  }

  private async queryLatestDeletionRequest(): Promise<void> {
    if (!this.session.isAuthenticated() || !this.online || this.usingCache) {
      this.errorMessage = '需要联网并登录后才能查询删除申请';
      return;
    }
    try {
      this.deletionRequest = await this.auth.latestDeletionRequest(this.session.token());
      this.infoMessage = this.deletionRequest ?
        `删除申请 ${this.deletionRequest.request_number} 当前状态：${this.deletionRequest.status}` :
        '当前账号尚未提交删除申请';
    } catch (error) {
      this.errorMessage = this.errorText(error, '删除申请查询失败');
    }
  }

  private async restoreSession(): Promise<void> {
    this.busy = true;
    const context: Context | null = this.hostContext();
    const cached: CachedSummary | null = context ? await this.summaryCache.load(context) : null;
    if (CUSTOM_API_ADDRESS_ENABLED && cached && cached.api_address.length > 0 &&
      cached.api_address !== LEGACY_LOCAL_API_ADDRESS) {
      this.apiAddress = cached.api_address;
      this.client.setApiBase(cached.api_address);
    }
    const token: string = await this.vault.load();
    if (token.length === 0) {
      this.busy = false;
      return;
    }
    this.online = await this.hasNetwork();
    if (!this.online && cached) {
      this.restoreCachedSession(token, cached);
      this.errorMessage = '当前离线，已显示最近一次同步的数据';
      this.busy = false;
      this.startPolling();
      return;
    }
    try {
      const user: WaveUser = await this.auth.me(token);
      this.session.setAuthenticated(token, user);
      this.displayName = user.display_name ?? user.username;
      this.authenticated = true;
      await this.loadAll();
      this.startPolling();
    } catch (error) {
      const message: string = this.errorText(error, '会话验证失败');
      if (message.includes('会话已失效')) {
        await this.vault.clear();
        this.session.clear();
        this.errorMessage = '登录已过期，请重新登录';
      } else if (cached) {
        this.restoreCachedSession(token, cached);
        this.errorMessage = '云端暂时不可用，已显示最近一次同步的数据';
        this.startPolling();
      } else {
        this.errorMessage = message;
      }
    } finally {
      this.busy = false;
    }
  }

  private async login(): Promise<void> {
    this.busy = true;
    this.errorMessage = '';
    try {
      this.client.setApiBase(this.apiAddress);
      const result: AuthResult = await this.auth.login(this.username.trim(), this.password);
      await this.vault.save(result.token);
      this.session.setAuthenticated(result.token, result.user);
      this.displayName = result.user.display_name ?? result.user.username;
      if (!DEMO_BUILD) {
        this.password = '';
      }
      this.authenticated = true;
      this.selectedTab = 0;
      await this.loadAll();
      this.startPolling();
    } catch (error) {
      this.errorMessage = this.errorText(error, '登录失败，请检查网络与账号');
    } finally {
      this.busy = false;
    }
  }

  private async logout(): Promise<void> {
    this.stopPolling();
    await this.vault.clear();
    const context: Context | null = this.hostContext();
    if (context) {
      await this.summaryCache.clear(context);
    }
    this.pathStack.clear();
    this.session.clear();
    this.authenticated = false;
    this.displayName = '';
    this.errorMessage = '';
    this.infoMessage = '';
    this.workspaces = [];
    this.projects = [];
    this.activities = [];
    this.allDatasets = [];
    this.projectDatasets = [];
    this.projectModels = [];
    this.projectJobs = [];
    this.projectVersions = [];
    this.selectedProjectId = 0;
    this.selectedProjectName = '';
    this.jobs = [];
    this.selectedJob = null;
    this.selectedJobLogs = null;
    this.selectedJobResult = null;
    this.selectedJobCheckpoints = null;
    this.account = null;
    this.skus = [];
    this.providerStatus = null;
    this.trainingAgentStatus = null;
    this.ledger = [];
    this.quote = null;
    this.lastMockLedgerId = '';
    this.taskTemplates = [];
    this.createFlowVisible = false;
    this.createPreview = null;
    this.createWarnings = [];
    this.createSubmitting = false;
    this.usingCache = false;
    this.cacheUpdatedAt = '';
    this.deletionRequest = null;
    this.knownJobStatus.clear();
    this.selectedTab = 0;
  }

  private async invalidateExpiredSession(): Promise<void> {
    if (!this.authenticated && !this.session.isAuthenticated()) {
      return;
    }
    this.stopPolling();
    this.client.cancelAll();
    await this.vault.clear();
    this.pathStack.clear();
    this.session.clear();
    this.authenticated = false;
    this.displayName = '';
    this.busy = false;
    this.infoMessage = '';
    this.errorMessage = '登录已过期，请重新登录';
  }

  private async loadAll(): Promise<void> {
    if (!this.session.isAuthenticated()) {
      return;
    }
    this.refreshing = true;
    const token: string = this.session.token();
    this.online = await this.hasNetwork();
    if (!this.online) {
      await this.restoreCacheOnly();
      this.errorMessage = '当前离线，已显示最近一次同步的数据';
      this.refreshing = false;
      return;
    }
    try {
      this.workspaces = await this.consoleService.workspaces(token);
      if (this.workspaces.length > 0) {
        if (this.selectedWorkspaceSlug.length === 0) {
          this.selectedWorkspaceSlug = this.workspaces[0].slug;
        }
        this.projects = await this.consoleService.projects(this.selectedWorkspaceSlug, token);
      } else {
        this.selectedWorkspaceSlug = '';
        this.projects = [];
      }
      this.jobs = await this.consoleService.jobs(token);
      this.rememberJobStatuses();
      // 辅助面板数据：单个接口失败不应把整个控制台降级为缓存，核心数据成功即视为在线。
      const auxFailures: Array<string> = [];
      try {
        this.trainingAgentStatus = INTERNAL_DIAGNOSTICS_ENABLED ?
          await this.consoleService.trainingAgentStatus(token) : null;
      } catch (error) {
        this.trainingAgentStatus = null;
        auxFailures.push('训练节点状态');
      }
      try {
        this.activities = await this.consoleService.activities(token);
      } catch (error) {
        this.activities = [];
        auxFailures.push('最近动态');
      }
      try {
        this.allDatasets = await this.consoleService.datasets(token);
      } catch (error) {
        this.allDatasets = [];
        auxFailures.push('数据集');
      }
      try {
        this.account = await this.consoleService.account(token);
      } catch (error) {
        this.account = null;
        auxFailures.push('算力账户');
      }
      try {
        this.skus = await this.consoleService.skus(token);
      } catch (error) {
        this.skus = [];
        auxFailures.push('算力规格');
      }
      try {
        this.providerStatus = INTERNAL_DIAGNOSTICS_ENABLED ?
          await this.consoleService.providerStatus(token) : null;
      } catch (error) {
        this.providerStatus = null;
        auxFailures.push('云平台状态');
      }
      try {
        this.ledger = await this.consoleService.ledger(token);
      } catch (error) {
        this.ledger = [];
        auxFailures.push('账单');
      }
      try {
        this.taskTemplates = await this.jobCreationService.templates(token);
      } catch (error) {
        this.taskTemplates = [];
        auxFailures.push('训练模板');
      }
      this.usingCache = false;
      if (auxFailures.length > 0) {
        this.infoMessage = `部分数据暂未加载：${auxFailures.join('、')}`;
      }
      if (this.projects.length > 0) {
        const selected: ProjectSummary = this.projects.find((project: ProjectSummary) =>
          project.id === this.selectedProjectId) ?? this.projects[0];
        try {
          await this.loadProjectResources(selected);
        } catch (error) {
          this.infoMessage = '项目资源暂未加载完整';
        }
      } else {
        this.clearProjectSelection();
      }
      await this.saveCurrentSummary();
    } catch (error) {
      this.errorMessage = this.errorText(error, '刷新失败，请稍后重试');
      await this.restoreCacheOnly();
      this.usingCache = true;
    } finally {
      this.refreshing = false;
    }
  }

  private rememberJobStatuses(): void {
    this.jobs.forEach((job: TrainingJobSummary) => {
      this.knownJobStatus.set(job.id, job.status);
    });
  }

  private async refreshJobs(showError: boolean): Promise<void> {
    if (!this.session.isAuthenticated()) {
      return;
    }
    const connected: boolean = await this.hasNetwork();
    if (!connected) {
      this.online = false;
      this.usingCache = true;
      if (showError) {
        this.errorMessage = '当前离线，任务列表为最近一次同步结果';
      }
      return;
    }
    try {
      this.jobs = await this.consoleService.jobs(this.session.token());
      this.online = true;
      this.usingCache = false;
      let finished: boolean = false;
      this.jobs.forEach((job: TrainingJobSummary) => {
        const previous: string | undefined = this.knownJobStatus.get(job.id);
        if (previous !== undefined && previous !== 'succeeded' && job.status === 'succeeded') {
          finished = true;
        }
        this.knownJobStatus.set(job.id, job.status);
      });
      if (this.selectedProjectId > 0) {
        this.projectJobs = this.jobs.filter((job: TrainingJobSummary) =>
          job.wave_project_id === this.selectedProjectId);
      }
      if (this.selectedJob) {
        await this.openJobDetail(this.selectedJob.id);
      }
      if (finished) {
        await this.refreshAfterCompletion();
      }
      await this.saveCurrentSummary();
    } catch (error) {
      this.usingCache = true;
      if (showError) {
        this.errorMessage = this.errorText(error, '任务同步失败');
      }
    }
  }

  private async refreshAfterCompletion(): Promise<void> {
    const token: string = this.session.token();
    this.infoMessage = '训练完成，新模型已可用于实时识别';
    try {
      this.account = await this.consoleService.account(token);
      this.ledger = await this.consoleService.ledger(token);
      this.activities = await this.consoleService.activities(token);
      if (this.selectedProjectId > 0) {
        this.projectModels = await this.consoleService.modelsForProject(this.selectedProjectId, token);
      }
    } catch (error) {
      // 训练完成后的摘要刷新失败时，下次轮询会再次尝试。
    }
  }

  private async refreshDashboardSummary(): Promise<void> {
    const token: string = this.session.token();
    try {
      this.activities = await this.consoleService.activities(token);
      this.account = await this.consoleService.account(token);
    } catch (error) {
      // 摘要刷新失败不打断用户操作。
    }
  }

  private async selectWorkspace(slug: string): Promise<void> {
    if (!this.online || this.usingCache) {
      this.errorMessage = '请联网后切换工作区';
      return;
    }
    this.selectedWorkspaceSlug = slug;
    try {
      this.projects = await this.consoleService.projects(slug, this.session.token());
      if (this.projects.length > 0) {
        await this.loadProjectResources(this.projects[0]);
      } else {
        this.clearProjectSelection();
      }
      await this.saveCurrentSummary();
    } catch (error) {
      this.errorMessage = this.errorText(error, '项目加载失败');
    }
  }

  private async selectProject(project: ProjectSummary): Promise<void> {
    if (!this.online || this.usingCache) {
      this.selectedProjectId = project.id;
      this.selectedProjectName = project.name;
      this.projectDatasets = [];
      this.projectModels = [];
      this.projectVersions = [];
      this.projectJobs = this.jobs.filter((job: TrainingJobSummary) =>
        job.wave_project_id === project.id);
      return;
    }
    try {
      await this.loadProjectResources(project);
    } catch (error) {
      this.errorMessage = this.errorText(error, '项目资源加载失败');
    }
  }

  private async loadProjectResources(project: ProjectSummary): Promise<void> {
    this.selectedProjectId = project.id;
    this.selectedProjectName = project.name;
    this.projectDatasets = this.allDatasets.filter((dataset: DatasetSummary) =>
      dataset.wave_project_id === project.id);
    this.projectModels = await this.consoleService.modelsForProject(project.id, this.session.token());
    this.projectJobs = await this.consoleService.jobsForProject(project.id, this.session.token());
    this.projectVersions = await this.consoleService.projectVersions(
      this.selectedWorkspaceSlug, project.slug, this.session.token());
  }

  private clearProjectSelection(): void {
    this.selectedProjectId = 0;
    this.selectedProjectName = '';
    this.projectDatasets = [];
    this.projectModels = [];
    this.projectJobs = [];
    this.projectVersions = [];
  }

  private async openJobDetail(jobId: string): Promise<void> {
    if (!this.online || this.usingCache) {
      this.selectedJob = this.jobs.find((job: TrainingJobSummary) => job.id === jobId) ?? null;
      this.selectedJobLogs = null;
      this.selectedJobResult = null;
      this.selectedJobCheckpoints = null;
      return;
    }
    try {
      const token: string = this.session.token();
      const job: TrainingJobSummary = await this.consoleService.job(jobId, token);
      const logs: JobLogData = await this.consoleService.jobLogs(jobId, token);
      const result: JobResultData = await this.consoleService.jobResult(jobId, token);
      const checkpoints: JobCheckpointsData = await this.consoleService.jobCheckpoints(jobId, token);
      if (this.selectedJob === null || this.selectedJob.id !== jobId) {
        return;
      }
      this.selectedJob = job;
      this.selectedJobLogs = logs;
      this.selectedJobResult = result;
      this.selectedJobCheckpoints = checkpoints;
    } catch (error) {
      this.errorMessage = this.errorText(error, '任务详情加载失败');
    }
  }

  // ---------------------------------------------------------------- 指标与展示辅助

  private effectiveMetrics(job: TrainingJobSummary): JobMetricsSummary | null {
    const metrics: JobMetricsSummary | null | undefined = job.metrics_summary;
    return metrics?.latest_metrics ?? metrics ?? null;
  }

  private historyPoints(job: TrainingJobSummary): Array<JobMetricPoint> {
    return job.metrics_summary?.metric_history ?? [];
  }

  private lastHistoryEpoch(job: TrainingJobSummary): number {
    const history: Array<JobMetricPoint> = this.historyPoints(job);
    return history.length > 0 ? (history[history.length - 1].epoch ?? history.length) : 0;
  }

  private chartLine(job: TrainingJobSummary, kind: string): Array<Array<number>> {
    const history: Array<JobMetricPoint> = this.historyPoints(job);
    const height: number = 150;
    const width: number = Math.max(this.chartWidth, 10);
    if (history.length < 2) {
      return [];
    }
    let minimum: number = Number.MAX_VALUE;
    let maximum: number = 0;
    history.forEach((point: JobMetricPoint) => {
      const loss: number = point.loss ?? 0;
      minimum = Math.min(minimum, loss);
      maximum = Math.max(maximum, loss);
    });
    const range: number = maximum - minimum;
    return history.map((point: JobMetricPoint, index: number) => {
      const x: number = index * width / (history.length - 1);
      let y: number = height / 2;
      if (kind === 'map') {
        const raw: number = point.map50 ?? 0;
        const value: number = raw > 1 ? raw / 100 : raw;
        y = 6 + (1 - value) * (height - 12);
      } else {
        const loss: number = point.loss ?? 0;
        y = range === 0 ? height / 2 : 6 + (maximum - loss) / range * (height - 12);
      }
      return [x, y];
    });
  }

  private chartArea(job: TrainingJobSummary): Array<Array<number>> {
    const line: Array<Array<number>> = this.chartLine(job, 'map');
    if (line.length < 2) {
      return [];
    }
    const width: number = Math.max(this.chartWidth, 10);
    return line.concat([[width, 150], [0, 150]]);
  }

  private metricEpoch(job: TrainingJobSummary): string {
    const metrics: JobMetricsSummary | null = this.effectiveMetrics(job);
    if (!metrics || metrics.epoch === undefined) {
      return '--';
    }
    return `${metrics.epoch.toString()}/${metrics.total_epochs?.toString() ?? '?'}`;
  }

  private metricEpochLabel(job: TrainingJobSummary): string {
    const metrics: JobMetricsSummary | null = this.effectiveMetrics(job);
    if (!metrics || metrics.epoch === undefined || metrics.epoch <= 0) {
      return job.status === 'succeeded' ? '训练完成' : '准备中';
    }
    return `第 ${metrics.epoch.toString()}/${metrics.total_epochs?.toString() ?? '?'} 轮`;
  }

  private metricFps(job: TrainingJobSummary): number | undefined {
    const metrics: JobMetricsSummary | null = this.effectiveMetrics(job);
    return metrics?.fps ?? metrics?.speed_fps;
  }

  private metricFpsLabel(job: TrainingJobSummary): string {
    const fps: number | undefined = this.metricFps(job);
    return fps === undefined ? '--' : fps.toFixed(0);
  }

  private metricNumber(value: number | undefined): string {
    return value === undefined ? '--' : value.toFixed(3);
  }

  private metricPercent(value: number | undefined): string {
    if (value === undefined) {
      return '--';
    }
    const normalized: number = value <= 1 ? value * 100 : value;
    return `${normalized.toFixed(1)}%`;
  }

  private jobProgress(job: TrainingJobSummary): number {
    if (job.status === 'succeeded') {
      return 100;
    }
    const metrics: JobMetricsSummary | null = this.effectiveMetrics(job);
    if (!metrics) {
      return 0;
    }
    if (metrics.progress !== undefined) {
      return metrics.progress <= 1 ? metrics.progress * 100 : metrics.progress;
    }
    if (metrics.epoch !== undefined && metrics.total_epochs !== undefined && metrics.total_epochs > 0) {
      return metrics.epoch / metrics.total_epochs * 100;
    }
    return 0;
  }

  private jobStageText(job: TrainingJobSummary): string {
    const metrics: JobMetricsSummary | null = this.effectiveMetrics(job);
    const stage: string = job.metrics_summary?.agent_state ?? '';
    if (job.status === 'failed') {
      return metrics?.error ?? metrics?.failure_reason ?? '训练失败';
    }
    if (job.status === 'stopped') {
      return '已停止';
    }
    if (job.status === 'paused') {
      return '已暂停，可随时继续';
    }
    if (job.status === 'succeeded') {
      return stage.length > 0 ? stage : '训练完成';
    }
    if (stage === '训练中' || (stage.length === 0 && job.status === 'running')) {
      return `训练中 · ${this.metricEpochLabel(job)}`;
    }
    if (stage.length > 0) {
      return stage;
    }
    return job.status === 'queued' ? '等待算力调度' : WaveStatus.label(job.status);
  }

  private pipelineStages(job: TrainingJobSummary): Array<PipelineStageView> {
    const titles: Array<string> = ['排队调度', '分配算力', '同步数据', '模型训练', '精度评估', '导出与发布'];
    const stage: string = job.metrics_summary?.agent_state ?? '';
    const epoch: number = this.effectiveMetrics(job)?.epoch ?? 0;
    let active: number = 0;
    if (job.status === 'succeeded') {
      active = titles.length;
    } else if (job.status === 'queued') {
      active = 0;
    } else if (stage.includes('分配')) {
      active = 1;
    } else if (stage.includes('同步') || stage.includes('加载')) {
      active = 2;
    } else if (stage.includes('评估')) {
      active = 4;
    } else if (stage.includes('导出') || stage.includes('发布')) {
      active = 5;
    } else {
      active = epoch > 0 ? 3 : 1;
    }
    const halted: boolean = job.status === 'stopped' || job.status === 'failed' || job.status === 'paused';
    return titles.map((title: string, index: number) => {
      let state: string = index < active ? 'done' : (index === active ? 'active' : 'todo');
      if (halted && index === active) {
        state = 'todo';
      }
      let detail: string = '';
      if (index === 0 && state !== 'todo') {
        detail = state === 'done' ? '已进入云端调度队列' : '等待算力调度';
      } else if (index === 1 && state !== 'todo') {
        detail = job.accelerator ?? '正在匹配算力节点';
      } else if (index === 2 && state !== 'todo') {
        detail = '数据集与预训练权重';
      } else if (index === 3) {
        if (state === 'done') {
          detail = `${this.effectiveMetrics(job)?.total_epochs?.toString() ?? ''} 轮训练完成`;
        } else if (state === 'active' || halted) {
          detail = this.metricEpochLabel(job);
        }
      } else if (index === 4 && state === 'done') {
        detail = `mAP50 ${this.metricPercent(this.effectiveMetrics(job)?.map50)}`;
      } else if (index === 5 && state === 'done') {
        detail = this.outputModelName();
      } else if (state === 'active') {
        detail = stage;
      }
      if (halted && index === active) {
        detail = job.status === 'paused' ? '已暂停' : (job.status === 'failed' ? '执行失败' : '已停止');
      }
      const view: PipelineStageView = { title: title, detail: detail, state: state };
      return view;
    });
  }

  private jobInfoRows(job: TrainingJobSummary): Array<DetailRow> {
    const rows: Array<DetailRow> = [
      { label: '任务编号', value: job.id },
      { label: '执行平台', value: this.providerLabel(job.hyperparams?.task_spec?.compute?.provider ?? job.mode) },
      { label: '算力', value: job.accelerator ?? '等待分配' },
      { label: '模型', value: this.modelDisplayName(job.hyperparams?.task_spec?.model?.name ?? '') },
      {
        label: '训练参数',
        value: `${job.hyperparams?.task_spec?.train?.epochs?.toString() ?? '--'} 轮 · ${job.hyperparams?.task_spec?.train?.imgsz?.toString() ?? '--'}px`
      },
      { label: '创建时间', value: this.formatDateTime(job.created_at) },
      { label: '最近更新', value: this.formatDateTime(job.updated_at) }
    ];
    if (job.remote_job_id) {
      rows.splice(2, 0, { label: '云端作业', value: job.remote_job_id });
    }
    return rows;
  }

  private jobControlsVisible(job: TrainingJobSummary): boolean {
    return job.status === 'queued' || job.status === 'running' || job.status === 'paused' ||
      job.status === 'failed';
  }

  private outputModelName(): string {
    return this.selectedJobResult?.output_model?.filename ?? 'best.onnx';
  }

  private selectedProjectUpdatedAt(): string {
    return this.projects.find((project: ProjectSummary) =>
      project.id === this.selectedProjectId)?.updated_at ?? '';
  }

  private activeJobCount(): number {
    return this.jobs.filter((job: TrainingJobSummary) => WaveStatus.isActive(job.status)).length;
  }

  private featuredJob(): TrainingJobSummary | null {
    const running: TrainingJobSummary | undefined = this.jobs.find((job: TrainingJobSummary) =>
      job.status === 'running');
    if (running) {
      return running;
    }
    const active: TrainingJobSummary | undefined = this.jobs.find((job: TrainingJobSummary) =>
      WaveStatus.isActive(job.status));
    if (active) {
      return active;
    }
    return this.jobs.length > 0 ? this.jobs[0] : null;
  }

  private jobStatusOptions(): Array<string> {
    return ['all', 'running', 'queued', 'paused', 'succeeded', 'failed', 'stopped'];
  }

  private visibleJobs(): Array<TrainingJobSummary> {
    return this.jobs.filter((job: TrainingJobSummary) => {
      const projectMatches: boolean = this.jobProjectFilterId === 0 ||
        job.wave_project_id === this.jobProjectFilterId;
      const statusMatches: boolean = this.jobStatusFilter === 'all' ||
        job.status === this.jobStatusFilter;
      return projectMatches && statusMatches;
    });
  }

  // ---------------------------------------------------------------- 训练向导

  private prepareCreateFlow(replaceTop: boolean = false): void {
    if (!this.online || this.usingCache) {
      this.errorMessage = '当前离线，暂时无法创建训练';
      return;
    }
    if (this.projectDatasets.length === 0) {
      this.errorMessage = '请先在项目页选择一个包含数据集的项目';
      return;
    }
    this.createFlowVisible = true;
    this.createStep = 1;
    this.createDatasetId = this.projectDatasets[0].id;
    this.createVersionId = this.projectVersions[0]?.id ?? '';
    this.createTaskType = 'detect';
    this.applyTemplateDefaults(this.currentTemplate());
    const enabledSkus: Array<ComputeSku> = this.skus.filter((sku: ComputeSku) => sku.enabled);
    this.createSkuId = enabledSkus.length > 0 ? enabledSkus[0].id : '';
    this.createProvider = DEMO_BUILD && enabledSkus.length > 0 ? enabledSkus[0].provider : 'local_gpu_agent';
    this.createMaxHoursText = '1';
    this.createPreview = null;
    this.createWarnings = [];
    this.quote = null;
    this.errorMessage = '';
    if (replaceTop) {
      this.pathStack.replacePathByName('CreateTraining', null);
    } else {
      this.pathStack.pushPathByName('CreateTraining', null);
    }
  }

  private closeCreateFlow(): void {
    if (this.createSubmitting) {
      return;
    }
    this.createFlowVisible = false;
    this.createStep = 1;
    this.createPreview = null;
    this.createWarnings = [];
    this.quote = null;
    this.pathStack.pop();
  }

  private createStepTitle(): string {
    if (this.createStep === 1) {
      return '选择数据';
    }
    if (this.createStep === 2) {
      return '任务类型';
    }
    if (this.createStep === 3) {
      return '模型架构';
    }
    if (this.createStep === 4) {
      return '训练参数';
    }
    if (this.createStep === 5) {
      return '云端算力';
    }
    return '确认提交';
  }

  private stepShortLabel(step: number): string {
    const labels: Array<string> = ['数据', '任务', '模型', '参数', '算力', '确认'];
    return labels[step - 1] ?? '';
  }

  private currentTemplate(): TaskTemplate | null {
    return this.taskTemplates.find((template: TaskTemplate) =>
      template.task_type === this.createTaskType) ?? null;
  }

  private currentTemplateFormats(): Array<string> {
    return this.currentTemplate()?.dataset_formats ?? [];
  }

  private currentTemplateModels(): Array<TaskTemplateModel> {
    return this.currentTemplate()?.recommended_models ?? [];
  }

  private chooseTaskType(taskType: string): void {
    this.createTaskType = taskType;
    this.applyTemplateDefaults(this.currentTemplate());
    this.createPreview = null;
    this.createWarnings = [];
  }

  private applyTemplateDefaults(template: TaskTemplate | null): void {
    if (!template) {
      return;
    }
    this.createDatasetFormat = template.dataset_formats[0] ?? '';
    this.createModelName = template.default_model;
    const defaultModel: TaskTemplateModel | undefined = template.recommended_models.find(
      (model: TaskTemplateModel) => model.name === template.default_model);
    this.createPretrained = defaultModel?.pretrained ?? true;
    this.createCheckpoint = '';
    this.createEpochsText = template.default_train.epochs.toString();
    this.createBatchText = template.default_train.batch.toString();
    this.createImageSizeText = template.default_train.imgsz.toString();
    this.createOptimizer = template.default_train.optimizer;
    this.createLearningRateText = template.default_train.lr.toString();
    this.createWorkersText = template.default_train.workers.toString();
  }

  private paramDisplay(kind: string, value: string): string {
    if (kind === 'epochs') {
      return `${value} 轮`;
    }
    if (kind === 'batch') {
      return value === 'auto' ? '自动' : value;
    }
    if (kind === 'imgsz') {
      return `${value}px`;
    }
    if (kind === 'optimizer') {
      return value === 'adamw' ? 'AdamW' : value.toUpperCase();
    }
    return value;
  }

  private setParam(kind: string, value: string): void {
    if (kind === 'epochs') {
      this.createEpochsText = value;
    } else if (kind === 'batch') {
      this.createBatchText = value;
    } else if (kind === 'imgsz') {
      this.createImageSizeText = value;
    } else if (kind === 'optimizer') {
      this.createOptimizer = value;
    } else if (kind === 'workers') {
      this.createWorkersText = value;
    }
    this.quote = null;
  }

  private selectedCreateSku(): ComputeSku | null {
    return this.skus.find((sku: ComputeSku) => sku.id === this.createSkuId) ?? null;
  }

  private selectedCreateDataset(): DatasetSummary | null {
    return this.projectDatasets.find((dataset: DatasetSummary) =>
      dataset.id === this.createDatasetId) ?? null;
  }

  private async selectCreateProject(project: ProjectSummary): Promise<void> {
    if (this.createSubmitting) {
      return;
    }
    this.createSubmitting = true;
    try {
      await this.loadProjectResources(project);
      this.createDatasetId = this.projectDatasets[0]?.id ?? '';
      this.createVersionId = this.projectVersions[0]?.id ?? '';
      this.createPreview = null;
      this.createWarnings = [];
    } catch (error) {
      this.errorMessage = this.errorText(error, '项目资源加载失败');
    } finally {
      this.createSubmitting = false;
    }
  }

  private selectedCreateModelLabel(): string {
    return this.currentTemplateModels().find((model: TaskTemplateModel) =>
      model.name === this.createModelName)?.label ?? this.createModelName;
  }

  private supportedCheckpoint(): string {
    if (this.createModelName === 'yolov5') {
      return 'yolov5nu.pt';
    }
    if (this.createModelName === 'yolov8') {
      return 'yolov8n.pt';
    }
    if (this.createModelName === 'yolov11') {
      return 'yolo11n.pt';
    }
    if (this.createModelName === 'yolo26') {
      return 'yolo26n.pt';
    }
    return '';
  }

  private creationProviderReadinessText(): string {
    if (this.createProvider === 'local_gpu_agent') {
      if (!this.trainingAgentStatus) {
        return '提交后由本地 GPU 节点领取执行。';
      }
      return `本地训练节点${this.trainingAgentStatus.online ? '在线' : '离线'}；离线时任务会排队等待节点上线。`;
    }
    if (this.createProvider === 'local_docker') {
      return '提交后由本地 Docker 执行器领取执行。';
    }
    const readiness: ProviderReadiness | null =
      this.providerStatus?.providers.huawei_cloud ?? null;
    if (!this.providerStatus || !readiness) {
      return '提交后由华为云 ModelArts 调度执行。';
    }
    return readiness.configured ? 'ModelArts 已就绪。' : `ModelArts 尚缺配置：${readiness.missing.join(', ')}`;
  }

  private createSummaryRows(): Array<DetailRow> {
    const dataset: DatasetSummary | null = this.selectedCreateDataset();
    const sku: ComputeSku | null = this.selectedCreateSku();
    const version: ProjectVersionSummary | undefined = this.projectVersions.find(
      (item: ProjectVersionSummary) => item.id === this.createVersionId);
    const rows: Array<DetailRow> = [
      { label: '项目', value: this.selectedProjectName },
      { label: '数据集', value: dataset ? `${dataset.name} · ${dataset.image_count.toLocaleString()} 张` : this.createDatasetId },
      { label: '数据版本', value: version ? `v${version.version_num.toString()} ${version.name}` : '全部图片' },
      { label: '任务类型', value: `${this.currentTemplate()?.label ?? this.createTaskType} · ${this.createDatasetFormat.toUpperCase()}` },
      { label: '模型', value: `${this.selectedCreateModelLabel()}${this.createPretrained ? ' · 预训练' : ''}` },
      {
        label: '训练参数',
        value: `${this.createEpochsText} 轮 · ${this.paramDisplay('batch', this.createBatchText)} · ${this.createImageSizeText}px`
      },
      { label: '优化器', value: `${this.paramDisplay('optimizer', this.createOptimizer)} · lr ${this.createLearningRateText}` },
      { label: '算力', value: sku ? `${sku.provider_label} · ${sku.chip}` : '未选择' },
      {
        label: '费用预估',
        value: this.quote ? `¥ ${this.formatCents(this.quote.estimated_cost_cents)}（上限 ${this.createMaxHoursText} 小时）` : '--'
      }
    ];
    return rows;
  }

  private validateCreateStep(step: number): string {
    if (step === 1 && (!this.selectedCreateDataset() || this.selectedProjectId <= 0)) {
      return '请选择一个数据集';
    }
    if (step === 2 && (!this.currentTemplate() || this.createDatasetFormat.length === 0)) {
      return '请选择任务类型与标注格式';
    }
    if (step === 3 && this.createModelName.length === 0) {
      return '请选择模型架构';
    }
    if (step === 4) {
      const epochs: number = Number(this.createEpochsText);
      const imageSize: number = Number(this.createImageSizeText);
      const learningRate: number = Number(this.createLearningRateText);
      const workers: number = Number(this.createWorkersText);
      const batchNumber: number = Number(this.createBatchText);
      const validBatch: boolean = this.createBatchText.trim().toLowerCase() === 'auto' ||
        (Number.isInteger(batchNumber) && batchNumber > 0);
      if (!Number.isInteger(epochs) || epochs < 1 || epochs > 1000 ||
        !validBatch || !Number.isInteger(imageSize) || imageSize < 32 || imageSize > 4096 ||
        !Number.isFinite(learningRate) || learningRate <= 0 || learningRate > 1 ||
        !Number.isInteger(workers) || workers < 0 || workers > 128 ||
        this.createOptimizer.trim().length === 0) {
        return '训练参数有误，请检查学习率等取值';
      }
    }
    if (step === 5) {
      const maxHours: number = Number(this.createMaxHoursText);
      if (!Number.isFinite(maxHours) || maxHours <= 0 || !this.selectedCreateSku()) {
        return '请选择算力规格与运行时长';
      }
      if (!this.quote) {
        return '正在计算费用预估，请稍候';
      }
    }
    return '';
  }

  private async nextCreateStep(): Promise<void> {
    if (!this.online || this.usingCache) {
      this.errorMessage = '当前离线，暂时无法继续';
      return;
    }
    const validationError: string = this.validateCreateStep(this.createStep);
    if (validationError.length > 0) {
      this.errorMessage = validationError;
      if (this.createStep === 5 && !this.quote && this.selectedCreateSku()) {
        this.quoteCreationSku();
      }
      return;
    }
    if (this.createStep < 5) {
      this.createStep += 1;
      if (this.createStep === 5 && !this.quote && this.selectedCreateSku()) {
        this.quoteCreationSku();
      }
      return;
    }
    this.createSubmitting = true;
    try {
      const spec: MobileTaskSpec = this.buildTaskSpec();
      const validated = await this.jobCreationService.validate(spec, this.session.token());
      this.createWarnings = validated.warnings;
      this.createPreview = await this.jobCreationService.preview(
        validated.task_spec, this.session.token());
      this.createStep = 6;
    } catch (error) {
      this.errorMessage = this.errorText(error, '参数校验未通过');
    } finally {
      this.createSubmitting = false;
    }
  }

  private buildTaskSpec(): MobileTaskSpec {
    const batchText: string = this.createBatchText.trim().toLowerCase();
    const batchValue: number | string = batchText === 'auto' ? 'auto' : Number(batchText);
    const sku: ComputeSku | null = this.selectedCreateSku();
    const dataset: MobileDatasetSpec = {
      id: this.createDatasetId,
      version_id: this.createVersionId.length > 0 ? this.createVersionId : null,
      format: this.createDatasetFormat,
      local_path: null
    };
    const model: MobileModelSpec = {
      name: this.createModelName,
      pretrained: this.createPretrained,
      checkpoint: this.createCheckpoint.length > 0 ? this.createCheckpoint : null
    };
    const train: MobileTrainConfig = {
      epochs: Number(this.createEpochsText),
      batch: batchValue,
      imgsz: Number(this.createImageSizeText),
      optimizer: this.createOptimizer.trim().toLowerCase(),
      lr: Number(this.createLearningRateText),
      workers: Number(this.createWorkersText),
      seed: 42
    };
    const distill: MobileDistillConfig = {
      enabled: false,
      teacher_model: null,
      alpha: null,
      temperature: null
    };
    const prune: MobilePruneConfig = {
      enabled: false,
      method: 'magnitude',
      ratio: 0.2,
      finetune_epochs: 5
    };
    const quantize: MobileQuantizeConfig = {
      enabled: false,
      method: 'fp16',
      backend: 'torch'
    };
    const compression: MobileCompressionConfig = {
      distill: distill,
      prune: prune,
      quantize: quantize
    };
    const compute: MobileComputeConfig = {
      provider: this.createProvider,
      profile_id: null,
      max_budget: this.quote ? this.quote.estimated_cost_cents / 100 : null,
      max_hours: Number(this.createMaxHoursText),
      gpu_type: sku?.chip ?? null,
      image_id: null,
      image_label: null
    };
    const exportConfig: MobileExportConfig = {
      formats: ['onnx'],
      benchmark: true
    };
    const spec: MobileTaskSpec = {
      task_type: this.createTaskType,
      dataset: dataset,
      model: model,
      train: train,
      compression: compression,
      compute: compute,
      export: exportConfig
    };
    return spec;
  }

  private chooseSku(sku: ComputeSku): void {
    this.createSkuId = sku.id;
    if (DEMO_BUILD) {
      this.createProvider = sku.provider;
    }
    this.quote = null;
    this.quoteCreationSku();
  }

  private async quoteCreationSku(): Promise<void> {
    if (!this.online || this.usingCache) {
      return;
    }
    const sku: ComputeSku | null = this.selectedCreateSku();
    const maxHours: number = Number(this.createMaxHoursText);
    if (!sku || !Number.isFinite(maxHours) || maxHours <= 0) {
      return;
    }
    this.quoting = true;
    try {
      this.quote = await this.consoleService.quoteTask(sku, this.buildTaskSpec(), this.session.token());
    } catch (error) {
      this.errorMessage = this.errorText(error, '费用预估失败');
    } finally {
      this.quoting = false;
    }
  }

  private confirmCreateTraining(): void {
    const sku: ComputeSku | null = this.selectedCreateSku();
    const target: string = sku ? `${sku.provider_label} · ${sku.chip}` : '云端算力';
    const cost: string = this.quote ? `，费用预估 ¥${this.formatCents(this.quote.estimated_cost_cents)}` : '';
    this.getUIContext().showAlertDialog({
      title: '提交训练任务',
      message: `任务将提交到云端队列，由 ${target} 调度执行${cost}。提交后可在任务中心查看实时进度。`,
      primaryButton: {
        value: '确认提交',
        action: () => {
          this.submitTraining();
        },
        backgroundColor: WaveColors.PRIMARY,
        fontColor: '#FFFFFF'
      },
      secondaryButton: {
        value: '再检查一下',
        fontColor: WaveColors.PRIMARY,
        action: () => {
        }
      },
      autoCancel: true
    });
  }

  private async submitTraining(): Promise<void> {
    if (this.createSubmitting) {
      return;
    }
    if (!this.online || this.usingCache) {
      this.errorMessage = '当前离线，暂时无法提交';
      return;
    }
    this.createSubmitting = true;
    try {
      const spec: MobileTaskSpec = this.buildTaskSpec();
      const validated = await this.jobCreationService.validate(spec, this.session.token());
      const result: PipelineJobData = await this.jobCreationService.create(
        validated.task_spec, this.createIdempotencyKey, this.session.token());
      this.createWarnings = result.warnings;
      this.infoMessage = result.idempotent_replay ? '该任务已提交过，已为你打开原任务' : '训练任务已提交到云端';
      this.createFlowVisible = false;
      this.createStep = 1;
      this.createPreview = null;
      this.quote = null;
      this.createIdempotencyKey = this.newTrainingKey();
      this.knownJobStatus.set(result.job.id, result.job.status);
      this.selectedJob = result.job;
      this.selectedJobLogs = null;
      this.selectedJobResult = null;
      this.selectedJobCheckpoints = null;
      this.pathStack.replacePathByName('JobDetail', null);
      await this.refreshJobs(true);
      this.refreshDashboardSummary();
    } catch (error) {
      this.errorMessage = this.errorText(error, '训练任务提交失败');
    } finally {
      this.createSubmitting = false;
    }
  }

  private async controlJob(jobId: string, action: string): Promise<void> {
    if (!this.online || this.usingCache) {
      this.errorMessage = '当前离线，暂时无法操作任务';
      return;
    }
    try {
      await this.consoleService.controlJob(jobId, action, this.session.token());
      this.infoMessage = `已发送${this.controlLabel(action)}请求`;
      await this.refreshJobs(true);
    } catch (error) {
      this.errorMessage = this.errorText(error, '任务操作失败');
    }
  }

  private controlLabel(action: string): string {
    if (action === 'pause') {
      return '暂停';
    }
    if (action === 'resume') {
      return '继续训练';
    }
    if (action === 'retry') {
      return '重新训练';
    }
    return '停止';
  }

  private async stopRemoteJob(jobId: string): Promise<void> {
    if (!this.online || this.usingCache) {
      this.errorMessage = '当前离线，暂时无法停止任务';
      return;
    }
    try {
      await this.consoleService.stopRemoteJob(jobId, this.session.token());
      this.infoMessage = '已发送停止请求，任务状态将很快同步';
      await this.refreshJobs(true);
    } catch (error) {
      this.errorMessage = this.errorText(error, '停止任务失败');
    }
  }

  private confirmStopRemote(jobId: string): void {
    this.getUIContext().showAlertDialog({
      title: '停止训练',
      message: '停止后将释放云端算力节点，已保存的检查点会保留，费用按实际用时结算。',
      primaryButton: {
        value: '确认停止',
        action: () => {
          this.stopRemoteJob(jobId);
        },
        backgroundColor: WaveColors.DANGER,
        fontColor: '#FFFFFF'
      },
      secondaryButton: {
        value: '取消',
        fontColor: WaveColors.PRIMARY,
        action: () => {
        }
      },
      autoCancel: true
    });
  }

  private confirmControl(jobId: string, action: string, title: string): void {
    this.getUIContext().showAlertDialog({
      title: title,
      message: '确认后将向云端发送请求，任务状态会在几秒内同步更新。',
      primaryButton: {
        value: '确认',
        action: () => {
          this.controlJob(jobId, action);
        },
        backgroundColor: WaveColors.DANGER,
        fontColor: '#FFFFFF'
      },
      secondaryButton: {
        value: '返回',
        fontColor: WaveColors.PRIMARY,
        action: () => {
        }
      },
      autoCancel: true
    });
  }

  private async submitMockGrant(): Promise<void> {
    const cents: number = Number(this.mockGrantCentsText);
    if (!Number.isInteger(cents) || cents <= 0 || cents > 10000000) {
      this.errorMessage = '金额必须是 1 至 10,000,000 的整数分';
      return;
    }
    try {
      const result: MockGrantData = await this.consoleService.mockGrant(
        cents, this.mockGrantKey, this.session.token());
      this.account = result.account;
      this.lastMockLedgerId = result.ledger_id;
      this.ledger = await this.consoleService.ledger(this.session.token());
      this.infoMessage = result.idempotent_replay ? '该笔测试额度已写入过，未重复入账' : '测试额度已写入';
      this.mockGrantCentsText = '';
      this.mockGrantKey = this.newGrantKey();
    } catch (error) {
      this.errorMessage = this.errorText(error, '测试额度写入失败');
    }
  }

  private confirmMockGrant(): void {
    const cents: number = Number(this.mockGrantCentsText);
    if (!Number.isInteger(cents) || cents <= 0 || cents > 10000000) {
      this.errorMessage = '金额必须是 1 至 10,000,000 的整数分';
      return;
    }
    this.getUIContext().showAlertDialog({
      title: '写入测试额度',
      message: `将向开发环境测试账本写入 ${this.formatCents(cents)} 元，不涉及真实支付。`,
      primaryButton: {
        value: '确认写入',
        action: () => {
          this.submitMockGrant();
        },
        backgroundColor: WaveColors.PRIMARY,
        fontColor: '#FFFFFF'
      },
      secondaryButton: {
        value: '取消',
        fontColor: WaveColors.PRIMARY,
        action: () => {
        }
      },
      autoCancel: true
    });
  }

  private confirmLogout(): void {
    this.getUIContext().showAlertDialog({
      title: '退出登录',
      message: '退出后将清除本机登录凭据与本地缓存的数据摘要。',
      primaryButton: {
        value: '退出登录',
        action: () => {
          this.logout();
        },
        backgroundColor: WaveColors.DANGER,
        fontColor: '#FFFFFF'
      },
      secondaryButton: {
        value: '取消',
        fontColor: WaveColors.PRIMARY,
        action: () => {
        }
      },
      autoCancel: true
    });
  }

  private async runNetworkDiagnostic(): Promise<void> {
    const startedAt: number = Date.now();
    this.online = await this.hasNetwork();
    if (!this.online) {
      this.errorMessage = '系统网络不可用';
      return;
    }
    try {
      await this.auth.me(this.session.token());
      this.usingCache = false;
      this.infoMessage = `网络正常，WAVE 会话有效，往返 ${(Date.now() - startedAt).toString()} ms`;
    } catch (error) {
      this.errorMessage = this.errorText(error, '网络可用，但暂时无法连接 WAVE 云端');
    }
  }

  private hostContext(): Context | null {
    return this.getUIContext().getHostContext() ?? null;
  }

  private async hasNetwork(): Promise<boolean> {
    if (DEMO_BUILD) {
      return true;
    }
    try {
      return await connection.hasDefaultNet();
    } catch (error) {
      // 无法读取系统网络状态时交给实际请求判断，避免误判为离线。
      return true;
    }
  }

  private async saveCurrentSummary(): Promise<void> {
    const context: Context | null = this.hostContext();
    const user: WaveUser | null = this.session.user();
    if (context && user) {
      await this.summaryCache.save(
        context, this.apiAddress, user, this.workspaces, this.projects, this.jobs);
    }
  }

  private restoreCachedSession(token: string, cached: CachedSummary): void {
    this.session.setAuthenticated(token, cached.user);
    this.displayName = cached.user.display_name ?? cached.user.username;
    this.authenticated = true;
    this.applyCachedSummary(cached);
  }

  private applyCachedSummary(cached: CachedSummary): void {
    this.workspaces = cached.workspaces;
    this.projects = cached.projects;
    this.jobs = cached.jobs;
    this.activities = [];
    this.allDatasets = [];
    this.account = null;
    this.skus = [];
    this.providerStatus = null;
    this.trainingAgentStatus = null;
    this.ledger = [];
    this.usingCache = true;
    this.cacheUpdatedAt = cached.updated_at;
    this.selectedWorkspaceSlug = cached.workspaces[0]?.slug ?? '';
    if (cached.projects.length > 0) {
      const project: ProjectSummary = cached.projects.find((item: ProjectSummary) =>
        item.id === this.selectedProjectId) ?? cached.projects[0];
      this.selectedProjectId = project.id;
      this.selectedProjectName = project.name;
      this.projectDatasets = [];
      this.projectModels = [];
      this.projectVersions = [];
      this.projectJobs = cached.jobs.filter((job: TrainingJobSummary) =>
        job.wave_project_id === project.id);
    } else {
      this.clearProjectSelection();
    }
  }

  private async restoreCacheOnly(): Promise<void> {
    const context: Context | null = this.hostContext();
    if (!context) {
      return;
    }
    const cached: CachedSummary | null = await this.summaryCache.load(context);
    if (cached) {
      this.applyCachedSummary(cached);
    }
  }

  private newGrantKey(): string {
    try {
      return `harmony-${util.generateRandomUUID(true)}`;
    } catch (error) {
      return `harmony-${Date.now().toString()}-${Math.floor(Math.random() * 1000000).toString()}`;
    }
  }

  private newTrainingKey(): string {
    try {
      return `harmony-job-${util.generateRandomUUID(true)}`;
    } catch (error) {
      return `harmony-job-${Date.now().toString()}-${Math.floor(Math.random() * 1000000).toString()}`;
    }
  }

  private startPolling(): void {
    this.stopPolling();
    this.pollCycle();
    this.pollTimer = setInterval(() => {
      this.pollCycle();
    }, JOB_POLL_INTERVAL_MS);
  }

  private async pollCycle(): Promise<void> {
    if (this.pollInFlight || !this.authenticated) {
      return;
    }
    this.pollInFlight = true;
    this.pollCount += 1;
    try {
      const connected: boolean = await this.hasNetwork();
      if (!connected) {
        this.online = false;
        this.usingCache = true;
        return;
      }
      if (!this.online || this.usingCache) {
        this.online = true;
        await this.loadAll();
      } else {
        await this.refreshJobs(false);
        if (this.pollCount % 3 === 0) {
          await this.refreshDashboardSummary();
        }
      }
    } finally {
      this.pollInFlight = false;
    }
  }

  private stopPolling(): void {
    if (this.pollTimer >= 0) {
      clearInterval(this.pollTimer);
      this.pollTimer = -1;
    }
  }

  // ---------------------------------------------------------------- 格式化

  private formatCents(value: number): string {
    const fixed: string = (value / 100).toFixed(2);
    const parts: Array<string> = fixed.split('.');
    const integer: string = Number(parts[0]).toLocaleString();
    return `${integer}.${parts[1] ?? '00'}`;
  }

  private formatBytes(bytes: number): string {
    if (bytes >= 1024 * 1024) {
      return `${(bytes / 1024 / 1024).toFixed(1)} MB`;
    }
    if (bytes >= 1024) {
      return `${(bytes / 1024).toFixed(0)} KB`;
    }
    return `${bytes.toString()} B`;
  }

  private compactNumber(value: number): string {
    if (value >= 10000) {
      return `${(value / 10000).toFixed(1)}万`;
    }
    return value.toLocaleString();
  }

  private totalImages(): number {
    let total: number = 0;
    this.allDatasets.forEach((dataset: DatasetSummary) => {
      total += dataset.image_count;
    });
    return total;
  }

  private projectImageCount(): number {
    let total: number = 0;
    this.projectDatasets.forEach((dataset: DatasetSummary) => {
      total += dataset.image_count;
    });
    return total;
  }

  private enabledSkuCount(): number {
    return this.skus.filter((sku: ComputeSku) => sku.enabled).length;
  }

  private greeting(): string {
    const hour: number = new Date().getHours();
    if (hour < 6) {
      return '夜深了';
    }
    if (hour < 11) {
      return '早上好';
    }
    if (hour < 13) {
      return '中午好';
    }
    if (hour < 18) {
      return '下午好';
    }
    return '晚上好';
  }

  private avatarLetter(): string {
    const name: string = this.displayName.trim();
    return name.length > 0 ? name.substring(0, 1).toUpperCase() : 'W';
  }

  private currentWorkspaceName(): string {
    const workspace: WorkspaceSummary | undefined = this.workspaces.find((item: WorkspaceSummary) =>
      item.slug === this.selectedWorkspaceSlug);
    if (workspace) {
      return workspace.display_name;
    }
    return this.selectedWorkspaceSlug.length > 0 ? this.selectedWorkspaceSlug : '个人空间';
  }

  private currentWorkspaceRole(): string {
    const workspace: WorkspaceSummary | undefined = this.workspaces.find((item: WorkspaceSummary) =>
      item.slug === this.selectedWorkspaceSlug);
    const plan: string = workspace?.plan_tier ?? '';
    return `${this.permissionLabel(workspace?.my_role ?? 'member')}${plan.length > 0 ? ` · ${plan}` : ''}`;
  }

  private parseTime(value: string | null | undefined): number {
    if (!value) {
      return NaN;
    }
    return Date.parse(value);
  }

  private relativeTime(value: string | null | undefined): string {
    const time: number = this.parseTime(value);
    if (Number.isNaN(time)) {
      return value ?? '--';
    }
    const diff: number = (Date.now() - time) / 1000;
    if (diff < 60) {
      return '刚刚';
    }
    if (diff < 3600) {
      return `${Math.floor(diff / 60).toString()} 分钟前`;
    }
    if (diff < 86400) {
      return `${Math.floor(diff / 3600).toString()} 小时前`;
    }
    if (diff < 7 * 86400) {
      return `${Math.floor(diff / 86400).toString()} 天前`;
    }
    const date: Date = new Date(time);
    return `${(date.getMonth() + 1).toString()}月${date.getDate().toString()}日`;
  }

  private pad2(input: number): string {
    return input < 10 ? `0${input.toString()}` : input.toString();
  }

  private formatDateTime(value: string | null | undefined): string {
    const time: number = this.parseTime(value);
    if (Number.isNaN(time)) {
      return value ?? '--';
    }
    const date: Date = new Date(time);
    return `${this.pad2(date.getMonth() + 1)}-${this.pad2(date.getDate())} ${this.pad2(date.getHours())}:${this.pad2(date.getMinutes())}`;
  }

  private activityIcon(type: string): Resource {
    const lower: string = type.toLowerCase();
    if (lower.includes('annot')) {
      return $r('sys.symbol.wand_and_stars');
    }
    if (lower.includes('deploy') || lower.includes('model')) {
      return $r('sys.symbol.icloud_fill');
    }
    if (lower.includes('dataset') || lower.includes('version') || lower.includes('upload')) {
      return $r('sys.symbol.picture');
    }
    return $r('sys.symbol.bolt_fill');
  }

  private activityTint(type: string): string {
    const lower: string = type.toLowerCase();
    if (lower.includes('annot')) {
      return '#1A9FB8';
    }
    if (lower.includes('deploy') || lower.includes('model')) {
      return WaveColors.SUCCESS;
    }
    if (lower.includes('dataset') || lower.includes('version') || lower.includes('upload')) {
      return WaveColors.INFO;
    }
    return WaveColors.PRIMARY;
  }

  private activityBackground(type: string): string {
    const lower: string = type.toLowerCase();
    if (lower.includes('annot')) {
      return WaveColors.ACCENT_PALE;
    }
    if (lower.includes('deploy') || lower.includes('model')) {
      return WaveColors.SUCCESS_PALE;
    }
    if (lower.includes('dataset') || lower.includes('version') || lower.includes('upload')) {
      return WaveColors.INFO_PALE;
    }
    return WaveColors.PRIMARY_TINT;
  }

  private ledgerIcon(type: string): Resource {
    if (type === 'topup' || type === 'grant' || type === 'mock_grant') {
      return $r('sys.symbol.creditcard_fill');
    }
    if (type === 'inference') {
      return $r('sys.symbol.scope');
    }
    return $r('sys.symbol.bolt_fill');
  }

  private ledgerLabel(type: string): string {
    if (type === 'topup') {
      return '账户充值';
    }
    if (type === 'grant' || type === 'mock_grant') {
      return '测试额度';
    }
    if (type === 'inference') {
      return '推理服务';
    }
    if (type === 'charge') {
      return '训练消费';
    }
    if (type === 'freeze') {
      return '费用冻结';
    }
    return type;
  }

  private projectGradient(index: number): Array<[ResourceColor, number]> {
    if (index % 3 === 1) {
      return [['#1A9FB8', 0], ['#6C2FF4', 1]];
    }
    if (index % 3 === 2) {
      return [['#E0567B', 0], ['#8B5CF6', 1]];
    }
    return [['#4D1BD6', 0], ['#8B5CF6', 1]];
  }

  private skuGradient(provider: string): Array<[ResourceColor, number]> {
    if (provider === 'huawei_modelarts') {
      return [['#4D1BD6', 0], ['#8B5CF6', 1]];
    }
    if (provider === 'autodl') {
      return [['#1A9FB8', 0], ['#4FD1E8', 1]];
    }
    return [['#475467', 0], ['#98A2B3', 1]];
  }

  private taskIcon(taskType: string): Resource {
    if (taskType === 'segment') {
      return $r('sys.symbol.square_grid_2x2');
    }
    if (taskType === 'classify') {
      return $r('sys.symbol.rectangle_stack');
    }
    return $r('sys.symbol.scope');
  }

  private projectTypeLabel(type: string): string {
    if (type === 'detect' || type === 'detection') {
      return '目标检测';
    }
    if (type === 'segment' || type === 'segmentation') {
      return '实例分割';
    }
    if (type === 'classify' || type === 'classification') {
      return '图像分类';
    }
    return '视觉';
  }

  private permissionLabel(permission: string): string {
    if (permission === 'owner') {
      return '所有者';
    }
    if (permission === 'admin') {
      return '管理员';
    }
    if (permission === 'editor' || permission === 'write') {
      return '可编辑';
    }
    if (permission === 'member') {
      return '成员';
    }
    return '只读';
  }

  private providerLabel(provider: string): string {
    if (provider === 'huawei_modelarts' || provider === 'modelarts') {
      return '华为云 ModelArts';
    }
    if (provider === 'autodl') {
      return 'AutoDL';
    }
    if (provider === 'local_gpu_agent') {
      return '本地 GPU 节点';
    }
    if (provider === 'local_docker') {
      return '本地 Docker';
    }
    if (provider === 'cloud') {
      return '云端';
    }
    if (provider === 'local') {
      return '本地';
    }
    return provider;
  }

  private modelDisplayName(name: string): string {
    if (name === 'yolo26') {
      return 'YOLO26-S';
    }
    if (name === 'yolov11') {
      return 'YOLO11-M';
    }
    if (name === 'rtdetr') {
      return 'RT-DETR-L';
    }
    return name.length > 0 ? name : '--';
  }

  private errorText(error: Object, fallback: string): string {
    if (error instanceof Error && error.message.length > 0) {
      return error.message;
    }
    return fallback;
  }
}
