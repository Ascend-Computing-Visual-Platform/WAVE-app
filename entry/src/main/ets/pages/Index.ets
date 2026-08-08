import { Context } from '@kit.AbilityKit';
import { util } from '@kit.ArkTS';
import { connection } from '@kit.NetworkKit';
import { InferencePanel } from '../components/InferencePanel';
import { DatasetCollectorPanel } from '../components/DatasetCollectorPanel';
import {
  CUSTOM_API_ADDRESS_ENABLED,
  DEFAULT_API_ADDRESS,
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

const JOB_POLL_INTERVAL_MS: number = 5000;
const LEGACY_LOCAL_API_ADDRESS: string = 'http://127.0.0.1:5000/api/v1';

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
  private pollTimer: number = -1;
  private pollInFlight: boolean = false;

  @State private apiAddress: string = DEFAULT_API_ADDRESS;
  @State private username: string = '';
  @State private password: string = '';
  @State private busy: boolean = true;
  @State private refreshing: boolean = false;
  @State private authenticated: boolean = false;
  @State private displayName: string = '';
  @State private errorMessage: string = '';
  @State private infoMessage: string = '';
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
  @State private newJobName: string = '';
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
  @State private createEpochsText: string = '50';
  @State private createBatchText: string = 'auto';
  @State private createImageSizeText: string = '640';
  @State private createOptimizer: string = 'adamw';
  @State private createLearningRateText: string = '0.001';
  @State private createWorkersText: string = '4';
  @State private createProvider: string = 'local_gpu_agent';
  @State private createSkuId: string = '';
  @State private createMaxHoursText: string = '1';
  @State private createSubmitting: boolean = false;
  @State private createIdempotencyKey: string = '';
  @State private createWarnings: Array<string> = [];
  @State private createPreview: PipelinePreviewSummary | null = null;
  @State private privacyGateLoaded: boolean = false;
  @State private privacyConsented: boolean = false;
  @State private legalDocumentTitle: string = '';
  @State private legalDocumentContent: string = '';
  @State private deletionRequest: AccountDeletionRequest | null = null;

  aboutToAppear(): void {
    this.client.setUnauthorizedHandler(() => {
      this.invalidateExpiredSession();
    });
    this.mockGrantKey = this.newGrantKey();
    this.createIdempotencyKey = this.newTrainingKey();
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

  build(): void {
    Stack() {
      Navigation(this.pathStack) {
        Column() {
          if (!this.privacyGateLoaded || this.busy) {
            this.LoadingPanel()
          } else if (!this.privacyConsented) {
            this.PrivacyConsentPanel()
          } else if (this.authenticated) {
            this.HomePanel()
          } else {
            this.LoginScreen()
          }
        }
        .width('100%')
        .height('100%')
        .backgroundColor($r('app.color.page_background'))
      }
      .title('WAVE')
      .hideTitleBar(true)
      .mode(NavigationMode.Stack)
      .navDestination(this.pathMap)
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
      if (this.legalDocumentContent.length > 0) {
        this.LegalDocumentOverlay()
      }
    }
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
        initialProjectId: this.selectedProjectId,
        onUnauthorized: () => {
          this.invalidateExpiredSession();
        }
      })
    } else if (routeName === 'DatasetCollector') {
      DatasetCollectorPanel({
        apiAddress: this.apiAddress,
        token: this.session.token(),
        datasets: this.allDatasets,
        initialDatasetId: this.projectDatasets[0]?.id ?? '',
        onUnauthorized: () => {
          this.invalidateExpiredSession();
        }
      })
    }
  }

  @Builder
  private LoadingPanel(): void {
    Column({ space: 14 }) {
      LoadingProgress()
        .width(48)
        .height(48)
        .color('#0284C7')
      Text(this.privacyGateLoaded ? '正在恢复安全会话…' : '正在读取本地隐私选择…')
        .fontSize(13)
        .fontColor($r('app.color.text_muted'))
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  private PrivacyConsentPanel(): void {
    Scroll() {
      Column({ space: 18 }) {
        Text('欢迎使用 WAVE')
          .fontSize(30)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        Text('请在使用账号、项目同步和摄像头云推理前阅读以下说明。')
          .fontSize(14)
          .fontColor($r('app.color.text_secondary'))
          .textAlign(TextAlign.Center)
        Column({ space: 12 }) {
          Text('WAVE 会在你同意后访问所配置的 WAVE-cloud 服务。摄像头权限只在你进入云推理页面、阅读上传用途并主动操作时申请。压缩图片会上传服务器推理，不进行端侧离线推理。')
            .fontSize(13)
            .fontColor($r('app.color.text_secondary'))
          Row({ space: 10 }) {
            Button('查看隐私政策')
              .layoutWeight(1)
              .onClick(() => {
                this.openLegalDocument(PRIVACY_POLICY_TITLE, PRIVACY_POLICY_CONTENT);
              })
            Button('查看用户协议')
              .layoutWeight(1)
              .onClick(() => {
                this.openLegalDocument(USER_AGREEMENT_TITLE, USER_AGREEMENT_CONTENT);
              })
          }
          Button('同意并继续')
            .width('100%')
            .height(46)
            .backgroundColor('#0284C7')
            .onClick(() => {
              this.acceptPrivacyConsent();
            })
          Text('暂不同意')
            .width('100%')
            .fontSize(14)
            .fontColor($r('app.color.text_muted'))
            .textAlign(TextAlign.Center)
          Text('暂不同意时不会恢复登录、同步业务数据、申请摄像头权限或上传图片。你仍可在本页查看本地政策与协议，并可直接退出应用。')
            .fontSize(11)
            .fontColor($r('app.color.text_muted'))
            .textAlign(TextAlign.Center)
        }
        .width('100%')
        .padding(18)
        .backgroundColor($r('app.color.surface_background'))
        .borderRadius(18)
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .padding(28)
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  private LegalDocumentOverlay(): void {
    Column() {
      Row() {
        Text(this.legalDocumentTitle)
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        Blank()
        Button('关闭')
          .fontSize(12)
          .onClick(() => {
            this.legalDocumentTitle = '';
            this.legalDocumentContent = '';
          })
      }
      .width('100%')
      .padding(16)
      Scroll() {
        Text(this.legalDocumentContent)
          .width('100%')
          .fontSize(13)
          .fontColor($r('app.color.text_secondary'))
          .lineHeight(22)
          .padding({ left: 18, right: 18, bottom: 28 })
      }
      .layoutWeight(1)
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.page_background'))
  }

  @Builder
  private LoginScreen(): void {
    Scroll() {
      Column({ space: 18 }) {
        Text('WAVE')
          .fontSize(42)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        Text('HarmonyOS 原生 Phone 移动控制端')
          .fontSize(18)
          .fontColor($r('app.color.text_secondary'))
        Text('WAVE API · 安全会话 · 训练控制面 · 摄像头云推理')
          .fontSize(14)
          .fontColor($r('app.color.text_muted'))
          .textAlign(TextAlign.Center)
        Column({ space: 12 }) {
          if (CUSTOM_API_ADDRESS_ENABLED) {
            Text('开发模式：可切换调试服务地址；正式构建会移除此入口并固定 HTTPS 地址。')
              .fontSize(11)
              .fontColor('#B45309')
            TextInput({ text: this.apiAddress, placeholder: '手机可达的调试后端地址，需包含 /api/v1' })
              .type(InputType.Normal)
              .onChange((value: string) => {
                this.apiAddress = value;
              })
          } else {
            Text('服务连接由正式构建固定，仅允许 HTTPS。')
              .fontSize(11)
              .fontColor($r('app.color.text_muted'))
          }
          TextInput({ text: this.username, placeholder: 'WAVE 用户名' })
            .type(InputType.Normal)
            .onChange((value: string) => {
              this.username = value;
            })
          TextInput({ text: this.password, placeholder: '密码' })
            .type(InputType.Password)
            .onChange((value: string) => {
              this.password = value;
            })
          if (this.errorMessage.length > 0) {
            this.MessageBox(this.errorMessage, true)
          }
          Button('登录真实 WAVE 后端')
            .width('100%')
            .height(46)
            .enabled(this.username.trim().length > 0 && this.password.length > 0)
            .backgroundColor('#0284C7')
            .onClick(() => {
              this.login();
            })
          Text('访问令牌只写入 HarmonyOS Asset Store Kit；密码不落盘、不写日志。')
            .fontSize(12)
            .fontColor($r('app.color.text_muted'))
        }
        .width('100%')
        .padding(18)
        .backgroundColor($r('app.color.surface_background'))
        .borderRadius(18)
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .padding(28)
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  private HomePanel(): void {
    Column() {
      Row({ space: 12 }) {
        Column({ space: 2 }) {
          Text('WAVE')
            .fontSize(24)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
        Text(this.displayName)
            .fontSize(12)
            .fontColor($r('app.color.text_muted'))
        }
        .alignItems(HorizontalAlign.Start)
        Text(this.online ? (this.usingCache ? '缓存' : '在线') : '离线')
          .fontSize(10)
          .fontColor(this.online && !this.usingCache ? '#15803D' : '#B45309')
          .padding({ left: 8, right: 8, top: 3, bottom: 3 })
          .backgroundColor(this.online && !this.usingCache ?
            $r('app.color.soft_green') : $r('app.color.soft_yellow'))
          .borderRadius(10)
        Blank()
        if (this.refreshing) {
          LoadingProgress()
            .width(24)
            .height(24)
            .color('#0284C7')
        }
        Button('刷新')
          .fontSize(12)
          .height(34)
          .backgroundColor('#0284C7')
          .onClick(() => {
            this.loadAll();
          })
        Button('退出')
          .fontSize(12)
          .height(34)
          .backgroundColor('#334155')
          .onClick(() => {
            this.logout();
          })
      }
      .width('100%')
      .padding({ left: 18, right: 18, top: 14, bottom: 10 })
      if (this.errorMessage.length > 0) {
        this.MessageBox(this.errorMessage, true)
      }
      if (this.infoMessage.length > 0) {
        this.MessageBox(this.infoMessage, false)
      }
      Tabs({ barPosition: BarPosition.End, index: this.selectedTab }) {
        TabContent() {
          this.DashboardTab()
        }
        .tabBar('首页')
        TabContent() {
          this.ProjectsTab()
        }
        .tabBar('项目')
        TabContent() {
          this.JobsTab()
        }
        .tabBar('任务')
        TabContent() {
          this.ProfileTab()
        }
        .tabBar('我的')
      }
      .barMode(BarMode.Fixed)
      .layoutWeight(1)
      .onChange((index: number) => {
        this.selectedTab = index;
      })
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  private DashboardTab(): void {
    Scroll() {
      Column({ space: 14 }) {
        if (this.usingCache) {
          Text(`当前为缓存数据 · ${this.cacheUpdatedAt.length > 0 ? this.cacheUpdatedAt : '更新时间未知'}；联网操作已禁用。`)
            .width('100%')
            .fontSize(11)
            .fontColor('#92400E')
            .padding(12)
            .backgroundColor($r('app.color.soft_yellow'))
            .borderRadius(12)
        }
        Text('移动控制台')
          .width('100%')
          .fontSize(22)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        Row({ space: 10 }) {
          Column({ space: 4 }) {
            Text(this.selectedWorkspaceSlug.length > 0 ? this.selectedWorkspaceSlug : '无工作区')
              .fontSize(17)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_primary'))
            Text('当前工作区')
              .fontSize(10)
              .fontColor($r('app.color.text_muted'))
          }
          .layoutWeight(1)
          .padding(14)
          .backgroundColor($r('app.color.surface_background'))
          .borderRadius(14)
          Column({ space: 4 }) {
            Text(this.account ? `${this.formatCents(this.account.available_cents)} ${this.account.currency}` : '--')
              .fontSize(17)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_primary'))
            Text('Mock 可用余额')
              .fontSize(10)
              .fontColor('#B45309')
          }
          .layoutWeight(1)
          .padding(14)
          .backgroundColor($r('app.color.soft_yellow'))
          .borderRadius(14)
        }
        .width('100%')
        Button('打开数据集图片采集')
          .width('100%')
          .height(42)
          .enabled(this.online && !this.usingCache && this.allDatasets.length > 0)
          .backgroundColor('#6706CE')
          .onClick(() => {
            this.pathStack.pushPathByName('DatasetCollector', null);
          })
        Row({ space: 10 }) {
          this.CountCard('运行/排队', this.activeJobCount(), $r('app.color.soft_blue'))
          this.CountCard('失败/停止', this.failedJobCount(), $r('app.color.soft_red'))
          this.CountCard('根级项目', this.projects.length, $r('app.color.soft_green'))
        }
        .width('100%')
        Row({ space: 10 }) {
          Button('快速创建任务')
            .layoutWeight(1)
            .height(42)
            .enabled(this.online && !this.usingCache)
            .backgroundColor('#0284C7')
            .onClick(() => {
              this.selectedTab = 2;
            })
          Button('打开摄像头推理')
            .layoutWeight(1)
            .height(42)
            .enabled(this.online && !this.usingCache)
            .backgroundColor('#7C3AED')
            .onClick(() => {
              this.pathStack.pushPathByName('CameraInference', null);
            })
        }
        .width('100%')
        Text('需要处理的任务')
          .width('100%')
          .fontSize(17)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
        if (this.attentionJobs().length === 0) {
          this.EmptyCard('当前没有失败、停止或等待执行的任务')
        } else {
          ForEach(this.attentionJobs().slice(0, 4), (job: TrainingJobSummary) => {
            Row() {
              Column({ space: 3 }) {
                Text(job.name)
                  .fontSize(13)
                  .fontColor($r('app.color.text_primary'))
                  .maxLines(2)
                Text(`${job.status} · ${job.updated_at ?? '时间未知'}`)
                  .fontSize(9)
                  .fontColor($r('app.color.text_muted'))
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)
              Button('查看')
                .fontSize(10)
                .height(30)
                .backgroundColor('#334155')
                .onClick(() => {
                  this.openJobDetail(job.id);
                  this.selectedTab = 2;
                })
            }
            .width('100%')
            .padding(12)
            .backgroundColor($r('app.color.surface_background'))
            .borderRadius(12)
          }, (job: TrainingJobSummary) => job.id)
        }
        Text('最近活动')
          .width('100%')
          .fontSize(17)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
        if (this.activities.length === 0) {
          this.EmptyCard(this.usingCache ? '离线缓存不包含活动流' : '暂无最近活动')
        } else {
          ForEach(this.activities.slice(0, 5), (activity: ActivitySummary) => {
            Row() {
              Column({ space: 3 }) {
                Text(activity.title)
                  .fontSize(13)
                  .fontColor($r('app.color.text_primary'))
                  .maxLines(2)
                Text(`${activity.type} · ${activity.subtitle} · ${activity.updated_at ?? '时间未知'}`)
                  .fontSize(9)
                  .fontColor($r('app.color.text_muted'))
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)
              Text(activity.status)
                .fontSize(10)
                .fontColor(this.statusColor(activity.status))
            }
            .width('100%')
            .padding(12)
            .backgroundColor($r('app.color.surface_background'))
            .borderRadius(12)
          }, (activity: ActivitySummary) => `${activity.type}-${activity.id}`)
        }
      }
      .width('100%')
      .padding(18)
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  private CountCard(label: string, value: number, background: ResourceColor): void {
    Column({ space: 4 }) {
      Text(value.toString())
        .fontSize(22)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
      Text(label)
        .fontSize(9)
        .fontColor($r('app.color.text_muted'))
    }
    .layoutWeight(1)
    .padding(12)
    .backgroundColor(background)
    .borderRadius(12)
  }

  @Builder
  private ProjectsTab(): void {
    Scroll() {
      Column({ space: 14 }) {
        Text('工作区')
          .width('100%')
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        if (this.workspaces.length === 0) {
          this.EmptyCard('暂无可访问工作区')
        } else {
          ForEach(this.workspaces, (workspace: WorkspaceSummary) => {
            Row() {
              Column({ space: 4 }) {
                Text(workspace.display_name)
                  .fontSize(16)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_primary'))
                Text(`${workspace.slug} · ${workspace.my_role ?? 'member'} · ${workspace.plan_tier}`)
                  .fontSize(12)
                  .fontColor($r('app.color.text_muted'))
              }
              .alignItems(HorizontalAlign.Start)
              Blank()
              Text(`${workspace.project_count ?? 0} 项目`)
                .fontSize(12)
                .fontColor('#0369A1')
            }
            .width('100%')
            .padding(14)
            .backgroundColor(workspace.slug === this.selectedWorkspaceSlug ?
              $r('app.color.soft_blue') : $r('app.color.surface_background'))
            .borderRadius(14)
            .onClick(() => {
              this.selectWorkspace(workspace.slug);
            })
          }, (workspace: WorkspaceSummary) => workspace.slug)
        }
        Text('根级项目')
          .width('100%')
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        Text('现有接口默认只返回未归入文件夹的项目；文件夹递归浏览列为后续能力。')
          .fontSize(12)
          .fontColor('#92400E')
        if (this.projects.length === 0) {
          this.EmptyCard('当前工作区暂无根级项目')
        } else {
          ForEach(this.projects, (project: ProjectSummary) => {
            Column({ space: 6 }) {
              Row() {
                Text(project.name)
                  .fontSize(16)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_primary'))
                Blank()
                Text(project.permission ?? 'read')
                  .fontSize(11)
                  .fontColor('#15803D')
              }
              .width('100%')
              Text(`${project.slug} · ${project.project_type ?? 'vision'} · ${project.visibility}`)
                .width('100%')
                .fontSize(12)
                .fontColor($r('app.color.text_muted'))
            }
            .width('100%')
            .padding(14)
            .backgroundColor(project.id === this.selectedProjectId ?
              $r('app.color.soft_blue') : $r('app.color.surface_background'))
            .borderRadius(14)
            .onClick(() => {
              this.selectProject(project);
            })
          }, (project: ProjectSummary) => project.id.toString())
        }
        if (this.selectedProjectId > 0) {
          this.ProjectDetailPanel()
        }
      }
      .width('100%')
      .padding(18)
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  private ProjectDetailPanel(): void {
    Column({ space: 12 }) {
      Row() {
        Column({ space: 3 }) {
          Text(this.selectedProjectName)
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
          Text(`项目 ID ${this.selectedProjectId.toString()} · ${this.selectedProjectUpdatedAt()}`)
            .fontSize(9)
            .fontColor($r('app.color.text_muted'))
        }
        .alignItems(HorizontalAlign.Start)
        Blank()
        Text('资源摘要')
          .fontSize(10)
          .fontColor('#0369A1')
      }
      .width('100%')
      Row({ space: 8 }) {
        this.CountCard('数据集', this.projectDatasets.length, $r('app.color.soft_blue'))
        this.CountCard('模型', this.projectModels.length, $r('app.color.soft_green'))
        this.CountCard('最近任务', this.projectJobs.length, $r('app.color.soft_yellow'))
      }
      .width('100%')
      Button('数据集图片采集')
        .width('100%')
        .fontSize(10)
        .height(34)
        .enabled(this.online && !this.usingCache && this.projectDatasets.length > 0)
        .backgroundColor('#6706CE')
        .onClick(() => {
          this.pathStack.pushPathByName('DatasetCollector', null);
        })
      Text('数据集概况')
        .width('100%')
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_primary'))
      if (this.projectDatasets.length === 0) {
        Text('该项目没有可读数据集')
          .fontSize(11)
          .fontColor($r('app.color.text_muted'))
      } else {
        ForEach(this.projectDatasets.slice(0, 4), (dataset: DatasetSummary) => {
          Text(`${dataset.name} · ${dataset.image_count} 图片 · ${dataset.updated_at ?? '时间未知'}`)
            .width('100%')
            .fontSize(11)
            .fontColor($r('app.color.text_secondary'))
        }, (dataset: DatasetSummary) => dataset.id)
      }
      Text('数据集版本')
        .width('100%')
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_primary'))
      if (this.projectVersions.length === 0) {
        Text('该项目没有可读版本')
          .fontSize(11)
          .fontColor($r('app.color.text_muted'))
      } else {
        ForEach(this.projectVersions.slice(0, 4), (version: ProjectVersionSummary) => {
          Text(`v${version.version_num.toString()} ${version.name} · train ${version.train_count.toString()} / valid ${version.valid_count.toString()} / test ${version.test_count.toString()}`)
            .width('100%')
            .fontSize(11)
            .fontColor($r('app.color.text_secondary'))
        }, (version: ProjectVersionSummary) => version.id)
      }
      Text('模型')
        .width('100%')
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_primary'))
      if (this.projectModels.length === 0) {
        Text('该项目没有 owner 模型')
          .fontSize(11)
          .fontColor($r('app.color.text_muted'))
      } else {
        ForEach(this.projectModels.slice(0, 4), (model: ModelSummary) => {
          Text(`${model.filename} · ${(model.size_bytes / 1024 / 1024).toFixed(2)} MB`)
            .width('100%')
            .fontSize(11)
            .fontColor($r('app.color.text_secondary'))
        }, (model: ModelSummary) => model.id)
      }
      Text('最近训练/测试结果')
        .width('100%')
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_primary'))
      if (this.projectJobs.length === 0) {
        Text('该项目没有关联任务')
          .fontSize(11)
          .fontColor($r('app.color.text_muted'))
      } else {
        ForEach(this.projectJobs.slice(0, 4), (job: TrainingJobSummary) => {
          Row() {
            Text(job.name)
              .fontSize(11)
              .fontColor($r('app.color.text_secondary'))
              .maxLines(1)
              .layoutWeight(1)
            Text(job.status)
              .fontSize(9)
              .fontColor(this.statusColor(job.status))
          }
          .width('100%')
        }, (job: TrainingJobSummary) => job.id)
      }
      Row({ space: 8 }) {
        Button('开始训练')
          .layoutWeight(1)
          .fontSize(10)
          .height(34)
          .enabled(this.online && !this.usingCache && this.projectDatasets.length > 0)
          .backgroundColor('#0284C7')
          .onClick(() => {
            this.prepareCreateFlow('train');
          })
        Button('开始测试')
          .layoutWeight(1)
          .fontSize(10)
          .height(34)
          .enabled(false)
          .backgroundColor('#94A3B8')
          .onClick(() => {
            this.prepareCreateFlow('test');
          })
        Button('摄像头推理')
          .layoutWeight(1)
          .fontSize(10)
          .height(34)
          .enabled(this.online && !this.usingCache && this.projectModels.length > 0)
          .backgroundColor('#7C3AED')
          .onClick(() => {
            this.pathStack.pushPathByName('CameraInference', null);
          })
      }
      .width('100%')
      Text('训练提交只创建服务端 queued Job；真实执行仍等待 Training Agent。当前后端无真实测试任务契约，因此测试入口已禁用。')
        .fontSize(9)
        .fontColor('#92400E')
    }
    .width('100%')
    .padding(14)
    .backgroundColor($r('app.color.surface_background'))
    .borderRadius(16)
  }

  @Builder
  private JobsTab(): void {
    Scroll() {
      Column({ space: 14 }) {
        Text('训练任务')
          .width('100%')
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        Text('项目筛选')
          .width('100%')
          .fontSize(11)
          .fontColor($r('app.color.text_secondary'))
        Button('所有项目')
          .width('100%')
          .fontSize(10)
          .height(30)
          .backgroundColor(this.jobProjectFilterId === 0 ? '#0284C7' : '#64748B')
          .onClick(() => {
            this.jobProjectFilterId = 0;
          })
        ForEach(this.projects, (project: ProjectSummary) => {
          Button(project.name)
            .width('100%')
            .fontSize(10)
            .height(30)
            .backgroundColor(this.jobProjectFilterId === project.id ? '#0284C7' : '#64748B')
            .onClick(() => {
              this.jobProjectFilterId = project.id;
            })
        }, (project: ProjectSummary) => `job-filter-${project.id.toString()}`)
        Text('状态筛选')
          .width('100%')
          .fontSize(11)
          .fontColor($r('app.color.text_secondary'))
        Flex({ direction: FlexDirection.Row, wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
          ForEach(this.jobStatusOptions(), (status: string) => {
            Button(this.jobStatusLabel(status))
              .fontSize(9)
              .height(28)
              .margin({ right: 6, bottom: 6 })
              .backgroundColor(this.jobStatusFilter === status ? '#0284C7' : '#64748B')
              .onClick(() => {
                this.jobStatusFilter = status;
              })
          }, (status: string) => `status-filter-${status}`)
        }
        .width('100%')
        if (this.selectedJob) {
          this.JobDetailPanel()
        }
        if (this.createFlowVisible) {
          this.CreateFlowPanel()
        } else {
          Column({ space: 10 }) {
            Button('启动六步 TaskSpec 训练向导')
              .width('100%')
              .enabled(this.online && !this.usingCache && this.projectDatasets.length > 0)
              .backgroundColor('#0284C7')
              .onClick(() => {
                this.prepareCreateFlow('train');
              })
            Text('向导会调用真实参数校验、流水线预览和幂等任务创建接口。成功后状态为 queued；只有认证 Training Agent 领取后才会真实训练。')
              .fontSize(11)
              .fontColor('#92400E')
          }
          .width('100%')
          .padding(14)
          .backgroundColor($r('app.color.soft_yellow'))
          .borderRadius(14)
        }
        if (this.visibleJobs().length === 0) {
          this.EmptyCard('当前筛选条件下暂无训练任务')
        } else {
          ForEach(this.visibleJobs(), (job: TrainingJobSummary) => {
            this.JobCard(job)
          }, (job: TrainingJobSummary) => job.id)
        }
      }
      .width('100%')
      .padding(18)
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  private CreateFlowPanel(): void {
    Column({ space: 12 }) {
      Row() {
        Column({ space: 2 }) {
          Text('创建训练任务')
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
          Text(`步骤 ${this.createStep.toString()}/6 · ${this.createStepTitle()}`)
            .fontSize(10)
            .fontColor('#0369A1')
        }
        .alignItems(HorizontalAlign.Start)
        Blank()
        Button('取消')
          .fontSize(10)
          .height(30)
          .backgroundColor('#64748B')
          .onClick(() => {
            this.cancelCreateFlow();
          })
      }
      .width('100%')
      Progress({ value: this.createStep, total: 6, type: ProgressType.Linear })
        .width('100%')
        .height(6)
        .color('#0284C7')

      if (this.createStep === 1) {
        Text('项目与数据集')
          .width('100%')
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
        ForEach(this.projects, (project: ProjectSummary) => {
          Button(`${project.name} · ${project.project_type ?? 'vision'}`)
            .width('100%')
            .fontSize(10)
            .enabled(this.online && !this.usingCache && !this.createSubmitting)
            .backgroundColor(project.id === this.selectedProjectId ? '#0284C7' : '#475569')
            .onClick(() => {
              this.selectCreateProject(project);
            })
        }, (project: ProjectSummary) => `create-project-${project.id.toString()}`)
        Text(`当前项目：${this.selectedProjectName.length > 0 ? this.selectedProjectName : '未选择'}`)
          .width('100%')
          .fontSize(11)
          .fontColor($r('app.color.text_secondary'))
        if (this.projectDatasets.length === 0) {
          this.EmptyCard('当前项目没有 owner 可读数据集，无法创建训练。')
        } else {
          ForEach(this.projectDatasets, (dataset: DatasetSummary) => {
            Button(`${dataset.name} · ${dataset.image_count.toString()} 图片`)
              .width('100%')
              .fontSize(11)
              .backgroundColor(dataset.id === this.createDatasetId ? '#0284C7' : '#475569')
              .onClick(() => {
                this.createDatasetId = dataset.id;
              })
          }, (dataset: DatasetSummary) => dataset.id)
        }
        Text('数据集版本（包含训练/验证/测试集拆分）')
          .width('100%')
          .fontSize(11)
          .fontColor($r('app.color.text_secondary'))
        if (this.projectVersions.length === 0) {
          Text('该项目没有 ready 版本；TaskSpec 将不携带 version_id，执行器必须按数据集 ID 物化输入。')
            .width('100%')
            .fontSize(10)
            .fontColor('#92400E')
        } else {
          ForEach(this.projectVersions, (version: ProjectVersionSummary) => {
            Button(`v${version.version_num.toString()} ${version.name} · ${version.train_count.toString()}/${version.valid_count.toString()}/${version.test_count.toString()}`)
              .width('100%')
              .fontSize(10)
              .backgroundColor(version.id === this.createVersionId ? '#059669' : '#64748B')
              .onClick(() => {
                this.createVersionId = version.id;
              })
          }, (version: ProjectVersionSummary) => version.id)
        }
      } else if (this.createStep === 2) {
        Text('任务类型与数据格式')
          .width('100%')
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
        ForEach(this.taskTemplates, (template: TaskTemplate) => {
          Button(`${template.label} · ${template.task_type}`)
            .width('100%')
            .fontSize(11)
            .backgroundColor(template.task_type === this.createTaskType ? '#0284C7' : '#475569')
            .onClick(() => {
              this.chooseTaskType(template.task_type);
            })
        }, (template: TaskTemplate) => template.task_type)
        Text('数据格式')
          .width('100%')
          .fontSize(12)
          .fontColor($r('app.color.text_secondary'))
        ForEach(this.currentTemplateFormats(), (format: string) => {
          Button(format)
            .width('100%')
            .fontSize(11)
            .backgroundColor(format === this.createDatasetFormat ? '#059669' : '#64748B')
            .onClick(() => {
              this.createDatasetFormat = format;
            })
        }, (format: string) => format)
      } else if (this.createStep === 3) {
        Text('模型模板')
          .width('100%')
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
        ForEach(this.currentTemplateModels(), (model: TaskTemplateModel) => {
          Button(`${model.label} · ${model.family}`)
            .width('100%')
            .fontSize(11)
            .backgroundColor(model.name === this.createModelName ? '#0284C7' : '#475569')
            .onClick(() => {
              this.createModelName = model.name;
              this.createPretrained = model.pretrained;
              this.createCheckpoint = '';
            })
        }, (model: TaskTemplateModel) => model.name)
        Row() {
          Text('使用预训练权重（仅记录 TaskSpec）')
            .fontSize(11)
            .fontColor($r('app.color.text_secondary'))
            .layoutWeight(1)
          Toggle({ type: ToggleType.Switch, isOn: this.createPretrained })
            .onChange((enabled: boolean) => {
              this.createPretrained = enabled;
              if (!enabled) {
                this.createCheckpoint = '';
              }
            })
        }
        .width('100%')
        if (this.supportedCheckpoint().length > 0 && this.createPretrained) {
          Text('可选 checkpoint（仅显示服务端白名单）')
            .width('100%')
            .fontSize(11)
            .fontColor($r('app.color.text_secondary'))
          Button('不指定 checkpoint，由 runner 解析 pretrained')
            .width('100%')
            .fontSize(10)
            .backgroundColor(this.createCheckpoint.length === 0 ? '#059669' : '#64748B')
            .onClick(() => {
              this.createCheckpoint = '';
            })
          Button(this.supportedCheckpoint())
            .width('100%')
            .fontSize(10)
            .backgroundColor(this.createCheckpoint.length > 0 ? '#0284C7' : '#64748B')
            .onClick(() => {
              this.createCheckpoint = this.supportedCheckpoint();
            })
        }
      } else if (this.createStep === 4) {
        Text('核心训练参数')
          .width('100%')
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
        TextInput({ text: this.createEpochsText, placeholder: 'epochs 1-1000' })
          .type(InputType.Number)
          .onChange((value: string) => {
            this.createEpochsText = value;
          })
        TextInput({ text: this.createBatchText, placeholder: 'batch：auto 或正整数' })
          .type(InputType.Normal)
          .onChange((value: string) => {
            this.createBatchText = value;
          })
        TextInput({ text: this.createImageSizeText, placeholder: 'imgsz 32-4096' })
          .type(InputType.Number)
          .onChange((value: string) => {
            this.createImageSizeText = value;
          })
        TextInput({ text: this.createOptimizer, placeholder: 'optimizer' })
          .type(InputType.Normal)
          .onChange((value: string) => {
            this.createOptimizer = value;
          })
        TextInput({ text: this.createLearningRateText, placeholder: 'learning rate 0-1' })
          .type(InputType.NUMBER_DECIMAL)
          .onChange((value: string) => {
            this.createLearningRateText = value;
          })
        TextInput({ text: this.createWorkersText, placeholder: 'workers 0-128' })
          .type(InputType.Number)
          .onChange((value: string) => {
            this.createWorkersText = value;
          })
      } else if (this.createStep === 5) {
        Text('执行提供方与计价参考')
          .width('100%')
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
        Button('本机 GPU Training Agent')
          .width('100%')
          .fontSize(11)
          .backgroundColor(this.createProvider === 'local_gpu_agent' ? '#0284C7' : '#475569')
          .onClick(() => {
            this.createProvider = 'local_gpu_agent';
            this.quote = null;
          })
        Button('本地 Docker Runner')
          .width('100%')
          .fontSize(11)
          .backgroundColor(this.createProvider === 'local_docker' ? '#0284C7' : '#475569')
          .onClick(() => {
            this.createProvider = 'local_docker';
            this.quote = null;
          })
        Button('华为 ModelArts 控制面契约')
          .width('100%')
          .fontSize(11)
          .backgroundColor(this.createProvider === 'huawei_modelarts' ? '#B45309' : '#64748B')
          .onClick(() => {
            this.createProvider = 'huawei_modelarts';
            this.quote = null;
          })
        Text(this.creationProviderReadinessText())
          .width('100%')
          .fontSize(10)
          .fontColor('#92400E')
          .padding(10)
          .backgroundColor($r('app.color.soft_yellow'))
          .borderRadius(10)
        TextInput({ text: this.createMaxHoursText, placeholder: '最长小时' })
          .type(InputType.NUMBER_DECIMAL)
          .onChange((value: string) => {
            this.createMaxHoursText = value;
            this.quote = null;
          })
        Text('选择 SKU 仅用于平台报价试算，不会创建 Provider 资源：')
          .width('100%')
          .fontSize(10)
          .fontColor('#92400E')
        ForEach(this.skus.filter((sku: ComputeSku) => sku.enabled), (sku: ComputeSku) => {
          Button(`${sku.provider_label} · ${sku.chip} · ${this.formatCents(sku.price_cents_per_hour)}/h`)
            .width('100%')
            .fontSize(10)
            .backgroundColor(sku.id === this.createSkuId ? '#059669' : '#64748B')
            .onClick(() => {
              this.createSkuId = sku.id;
              this.quote = null;
            })
        }, (sku: ComputeSku) => sku.id)
        Button(this.quote ? '重新试算' : '执行真实只读试算')
          .width('100%')
          .enabled(this.online && !this.usingCache &&
            this.selectedCreateSku() !== null && !this.createSubmitting)
          .backgroundColor('#0369A1')
          .onClick(() => {
            this.quoteCreationSku();
          })
        if (this.quote) {
          Text(`预估 ${this.formatCents(this.quote.estimated_cost_cents)} ${this.quote.currency} · 建议显存 ${this.quote.runtime_plan.recommended_vram_gb.toString()} GB`)
            .width('100%')
            .fontSize(11)
            .fontColor('#075985')
        }
      } else {
        Text('校验、流水线预览与最终确认')
          .width('100%')
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
        Text(this.createSummaryText())
          .width('100%')
          .fontSize(11)
          .fontColor($r('app.color.text_secondary'))
        if (this.createPreview) {
          Text(`预览 ${this.createPreview.id} · ${this.createPreview.steps.length.toString()} 步`)
            .width('100%')
            .fontSize(11)
            .fontColor('#0369A1')
          ForEach(this.createPreview.steps, (step: PipelineStepSummary) => {
            Text(`${step.name} · ${step.status}`)
              .width('100%')
              .fontSize(10)
              .fontColor('#475569')
          }, (step: PipelineStepSummary) => step.id)
        }
        if (this.createWarnings.length > 0) {
          Text(this.createWarnings.join('\n'))
            .width('100%')
            .fontSize(10)
            .fontColor('#92400E')
            .padding(10)
            .backgroundColor($r('app.color.soft_yellow'))
            .borderRadius(10)
        }
        Text('提交只写入 queued TrainingJob，不自动创建 ComputeSession、不扣费、不宣称 Provider 已执行。')
          .width('100%')
          .fontSize(10)
          .fontColor('#B91C1C')
      }

      Row({ space: 10 }) {
        if (this.createStep > 1) {
          Button('上一步')
            .layoutWeight(1)
            .enabled(this.online && !this.usingCache && !this.createSubmitting)
            .backgroundColor('#475569')
            .onClick(() => {
              this.createStep -= 1;
            })
        }
        if (this.createStep < 6) {
          Button('下一步')
            .layoutWeight(1)
            .enabled(this.online && !this.usingCache && !this.createSubmitting)
            .backgroundColor('#0284C7')
            .onClick(() => {
              this.nextCreateStep();
            })
        } else {
          Button(this.createSubmitting ? '正在幂等提交…' : '确认创建 queued 训练')
            .layoutWeight(1)
            .enabled(this.online && !this.usingCache &&
              !this.createSubmitting && this.createPreview !== null)
            .backgroundColor('#B45309')
            .onClick(() => {
              this.confirmCreateTraining();
            })
        }
      }
      .width('100%')
    }
    .width('100%')
    .padding(14)
    .backgroundColor($r('app.color.surface_background'))
    .borderRadius(14)
  }

  @Builder
  private JobCard(job: TrainingJobSummary): void {
    Column({ space: 9 }) {
      Row() {
        Text(job.name)
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
          .maxLines(2)
        Blank()
        Text(job.status)
          .fontSize(11)
          .fontColor(this.statusColor(job.status))
          .padding({ left: 9, right: 9, top: 4, bottom: 4 })
          .backgroundColor(this.statusBackground(job.status))
          .borderRadius(12)
      }
      .width('100%')
      Text(`${job.mode} · ${job.accelerator ?? '未分配加速器'} · ${job.id}`)
        .width('100%')
        .fontSize(11)
        .fontColor($r('app.color.text_muted'))
        .maxLines(2)
      if (job.metrics_summary) {
        Text(`epoch ${job.metrics_summary.epoch ?? '-'} · loss ${job.metrics_summary.loss ?? '-'} · ${job.metrics_summary.agent_state ?? '无 Agent 状态'}`)
          .width('100%')
          .fontSize(12)
          .fontColor('#0369A1')
      }
      Row({ space: 8 }) {
        Button('详情')
          .fontSize(11)
          .height(32)
          .backgroundColor('#334155')
          .onClick(() => {
            this.openJobDetail(job.id);
          })
        if (job.status === 'queued') {
          Button('取消排队')
            .fontSize(11)
            .height(32)
            .enabled(this.online && !this.usingCache)
            .backgroundColor('#B91C1C')
            .onClick(() => {
              this.confirmControl(job.id, 'cancel', '取消 queued 任务');
            })
        }
        if (job.status === 'running') {
          Button('暂停状态')
            .fontSize(11)
            .height(32)
            .enabled(this.online && !this.usingCache)
            .backgroundColor('#D97706')
            .onClick(() => {
              this.controlJob(job.id, 'pause');
            })
        }
        if (job.status === 'paused') {
          Button('恢复排队')
            .fontSize(11)
            .height(32)
            .enabled(this.online && !this.usingCache)
            .backgroundColor('#0284C7')
            .onClick(() => {
              this.controlJob(job.id, 'resume');
            })
        }
        if (job.status === 'failed') {
          Button('重试排队')
            .fontSize(11)
            .height(32)
            .enabled(this.online && !this.usingCache)
            .backgroundColor('#0284C7')
            .onClick(() => {
              this.controlJob(job.id, 'retry');
            })
        }
        if (job.mode === 'cloud' && job.remote_job_id && !this.isFinalStatus(job.status)) {
          Button('停止远程作业')
            .fontSize(11)
            .height(32)
            .enabled(this.online && !this.usingCache)
            .backgroundColor('#B91C1C')
            .onClick(() => {
              this.confirmStopRemote(job.id);
            })
        }
      }
      .width('100%')
      if (job.status === 'queued' || job.status === 'running' || job.status === 'paused' || job.status === 'failed') {
        Text('取消排队、暂停、恢复和重试只改变控制面状态；不会直接控制本地训练进程。')
          .fontSize(10)
          .fontColor('#92400E')
      }
    }
    .width('100%')
    .padding(14)
    .backgroundColor($r('app.color.surface_background'))
    .borderRadius(14)
  }

  @Builder
  private JobDetailPanel(): void {
    Column({ space: 10 }) {
      Row() {
        Column({ space: 3 }) {
          Text(this.selectedJob ? this.selectedJob.name : '')
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
          Text(this.selectedJob ? `${this.selectedJob.status} · ${this.selectedJob.mode} · ${this.selectedJob.id}` : '')
            .fontSize(9)
            .fontColor($r('app.color.text_muted'))
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        Button('关闭')
          .fontSize(10)
          .height(30)
          .backgroundColor('#64748B')
          .onClick(() => {
            this.selectedJob = null;
            this.selectedJobLogs = null;
            this.selectedJobResult = null;
            this.selectedJobCheckpoints = null;
          })
      }
      .width('100%')
      if (this.selectedJob) {
        Row({ space: 8 }) {
          this.MetricCard('epoch', this.metricEpoch(this.selectedJob), $r('app.color.soft_blue'))
          this.MetricCard('loss', this.metricNumber(this.effectiveMetrics(this.selectedJob)?.loss), $r('app.color.soft_yellow'))
          this.MetricCard('progress', this.metricPercent(this.effectiveMetrics(this.selectedJob)?.progress), $r('app.color.soft_green'))
        }
        .width('100%')
        Row({ space: 8 }) {
          this.MetricCard('mAP50', this.metricPercent(this.effectiveMetrics(this.selectedJob)?.map50), $r('app.color.soft_blue'))
          this.MetricCard('mAP50-95', this.metricPercent(this.effectiveMetrics(this.selectedJob)?.map50_95), $r('app.color.soft_blue'))
          this.MetricCard('FPS', this.metricNumber(this.metricFps(this.selectedJob)), $r('app.color.soft_green'))
        }
        .width('100%')
        Row({ space: 8 }) {
          this.MetricCard('Precision', this.metricPercent(this.effectiveMetrics(this.selectedJob)?.precision), $r('app.color.soft_purple'))
          this.MetricCard('Recall', this.metricPercent(this.effectiveMetrics(this.selectedJob)?.recall), $r('app.color.soft_purple'))
        }
        .width('100%')
        Text('Loss 曲线（服务端最近 100 个 metric snapshot）')
          .width('100%')
          .fontSize(12)
          .fontColor($r('app.color.text_secondary'))
        if (this.lossPoints(this.selectedJob).length > 1) {
          Polyline({ width: 300, height: 80 })
            .points(this.lossPoints(this.selectedJob))
            .fillOpacity(0)
            .stroke('#0284C7')
            .strokeWidth(2)
        } else {
          Text('尚无足够历史点；不会用固定数据生成曲线。')
            .fontSize(10)
            .fontColor('#92400E')
        }
        Text(`创建 ${this.selectedJob.created_at ?? '未知'} · 更新 ${this.selectedJob.updated_at ?? '未知'}`)
          .width('100%')
          .fontSize(9)
          .fontColor($r('app.color.text_muted'))
        Text(`模型 ${this.selectedJob.hyperparams?.task_spec?.model?.name ?? '未知'} · 数据集 ${this.selectedJob.hyperparams?.task_spec?.dataset?.id ?? '未知'} · 算力 ${this.selectedJob.accelerator ?? this.selectedJob.hyperparams?.task_spec?.compute?.gpu_type ?? '未分配'}`)
          .width('100%')
          .fontSize(9)
          .fontColor($r('app.color.text_muted'))
        Text(`Provider ${this.selectedJob.hyperparams?.task_spec?.compute?.provider ?? '未知'} · 费用：TrainingJob 当前未提供可核对的预计/实际费用字段`)
          .width('100%')
          .fontSize(9)
          .fontColor($r('app.color.text_muted'))
        if (this.effectiveMetrics(this.selectedJob)?.error || this.effectiveMetrics(this.selectedJob)?.failure_reason) {
          Text(`失败原因：${this.effectiveMetrics(this.selectedJob)?.error ?? this.effectiveMetrics(this.selectedJob)?.failure_reason}`)
            .width('100%')
            .fontSize(10)
            .fontColor('#B91C1C')
        }
      }
      Text('最近日志')
        .width('100%')
        .fontSize(12)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_primary'))
      if (!this.selectedJobLogs || this.selectedJobLogs.lines.length === 0) {
        Text('没有持久化日志尾部；实时 Socket.IO 未接入。')
          .fontSize(10)
          .fontColor($r('app.color.text_muted'))
      } else {
        ForEach(this.selectedJobLogs.lines, (line: string, index: number) => {
          Text(line)
            .width('100%')
            .fontSize(9)
            .fontColor($r('app.color.text_secondary'))
            .maxLines(3)
        }, (line: string, index: number) => `${index.toString()}-${line}`)
        Text(`${this.selectedJobLogs.log_count} 总行数 · 本地尾部 ${this.selectedJobLogs.retained_count} · ${this.selectedJobLogs.summary_only ? '摘要' : '完整'}`)
          .fontSize(8)
          .fontColor($r('app.color.text_faint'))
      }
      Text('评估结果与 artifact')
        .width('100%')
        .fontSize(12)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_primary'))
      if (!this.selectedJobResult) {
        Text('离线缓存不包含结果详情。')
          .fontSize(10)
          .fontColor($r('app.color.text_muted'))
      } else {
        Text(`结果状态 ${this.selectedJobResult.status} · ${this.selectedJobResult.deployment_ready ? '存在可部署 ONNX' : '未达到部署 ready'}`)
          .width('100%')
          .fontSize(10)
          .fontColor(this.selectedJobResult.deployment_ready ? '#15803D' : '#92400E')
        Text(`评估 Precision ${this.metricPercent(this.selectedJobResult.test_results.precision)} · Recall ${this.metricPercent(this.selectedJobResult.test_results.recall)} · mAP50 ${this.metricPercent(this.selectedJobResult.test_results.mAP50 ?? this.selectedJobResult.test_results.map50)}`)
          .width('100%')
          .fontSize(9)
          .fontColor($r('app.color.text_muted'))
        if (this.selectedJobResult.artifacts.length === 0) {
          Text('服务端未返回 artifact。')
            .fontSize(9)
            .fontColor($r('app.color.text_muted'))
        } else {
          ForEach(this.selectedJobResult.artifacts, (artifact: JobArtifactSummary) => {
            Text(`${artifact.kind} · ${artifact.name} · ${artifact.size_bytes?.toString() ?? '大小未知'}`)
              .width('100%')
              .fontSize(9)
              .fontColor($r('app.color.text_secondary'))
          }, (artifact: JobArtifactSummary) => `${artifact.kind}-${artifact.name}`)
        }
      }
      Text('Checkpoints')
        .width('100%')
        .fontSize(12)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_primary'))
      if (!this.selectedJobCheckpoints || this.selectedJobCheckpoints.checkpoints.length === 0) {
        Text('当前没有可读 checkpoint 元数据。')
          .fontSize(9)
          .fontColor($r('app.color.text_muted'))
      } else {
        ForEach(this.selectedJobCheckpoints.checkpoints, (checkpoint: JobCheckpointSummary) => {
          Text(`${checkpoint.is_latest ? 'latest · ' : ''}${checkpoint.filename} · ${(checkpoint.size / 1024 / 1024).toFixed(2)} MB · ${this.selectedJobCheckpoints?.storage ?? '未知存储'}`)
            .width('100%')
            .fontSize(9)
            .fontColor($r('app.color.text_secondary'))
        }, (checkpoint: JobCheckpointSummary) => checkpoint.storage_key)
        Text('当前 Phone MVP 只展示受权元数据，不默认下载大型权重。')
          .fontSize(9)
          .fontColor('#92400E')
      }
    }
    .width('100%')
    .padding(14)
    .backgroundColor($r('app.color.surface_background'))
    .borderRadius(14)
  }

  @Builder
  private MetricCard(label: string, value: string, background: ResourceColor): void {
    Column({ space: 3 }) {
      Text(value)
        .fontSize(15)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
      Text(label)
        .fontSize(8)
        .fontColor($r('app.color.text_muted'))
    }
    .layoutWeight(1)
    .padding(9)
    .backgroundColor(background)
    .borderRadius(10)
  }

  @Builder
  private ProviderReadinessCard(readiness: ProviderReadiness): void {
    Column({ space: 3 }) {
      Text(`${readiness.label} · ${readiness.configured ? '配置齐全' : '配置未完整'}`)
        .width('100%')
        .fontSize(11)
        .fontWeight(FontWeight.Medium)
        .fontColor(readiness.configured ? '#15803D' : '#B45309')
      Text(readiness.missing.length > 0 ?
        `缺失配置名：${readiness.missing.join(', ')}` :
        '该结果只代表 readiness，不代表作业已创建或已成功。')
        .width('100%')
        .fontSize(9)
        .fontColor($r('app.color.text_muted'))
        .maxLines(4)
    }
    .width('100%')
    .padding(10)
    .backgroundColor($r('app.color.surface_background'))
    .borderRadius(10)
  }

  @Builder
  private ProfileTab(): void {
    Scroll() {
      Column({ space: 14 }) {
        Text('我的')
          .width('100%')
          .fontSize(22)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        Column({ space: 6 }) {
          Text(this.session.user()?.display_name ?? this.session.user()?.username ?? 'WAVE 用户')
            .width('100%')
            .fontSize(18)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
          Text(`账号 ${this.session.user()?.username ?? '-'} · ${this.session.user()?.email ?? '未提供邮箱'}`)
            .width('100%')
            .fontSize(10)
            .fontColor($r('app.color.text_muted'))
          Text(`工作区 ${this.selectedWorkspaceSlug.length > 0 ? this.selectedWorkspaceSlug : '-'} · API ${this.apiAddress}`)
            .width('100%')
            .fontSize(10)
            .fontColor($r('app.color.text_muted'))
            .maxLines(3)
        }
        .width('100%')
        .padding(16)
        .backgroundColor($r('app.color.surface_background'))
        .borderRadius(14)
        Text('算力账户')
          .width('100%')
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        if (this.account) {
          Column({ space: 10 }) {
            Text(`${this.formatCents(this.account.available_cents)} ${this.account.currency} 可用`)
              .fontSize(30)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
            Text(`账面 ${this.formatCents(this.account.balance_cents)} · 冻结 ${this.formatCents(this.account.frozen_cents)}`)
              .fontSize(13)
              .fontColor($r('app.color.text_muted'))
            Text(this.account.mock ? '当前为平台测试余额，不代表真实支付或可提现资产。' : '账户接口标记为真实')
              .fontSize(13)
              .fontColor(this.account.mock ? '#B45309' : '#15803D')
          }
          .width('100%')
          .padding(20)
          .backgroundColor(this.account.mock ? $r('app.color.soft_yellow') : $r('app.color.soft_green'))
          .borderRadius(16)
        } else {
          this.EmptyCard('余额尚未加载')
        }
        if (INTERNAL_DIAGNOSTICS_ENABLED) {
          Text('开发诊断：执行 Provider readiness')
            .width('100%')
            .fontSize(17)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
          if (this.providerStatus) {
            Text(`服务端模式 ${this.providerStatus.mode} · live_execution_enabled=${this.providerStatus.live_execution_enabled}`)
              .width('100%')
              .fontSize(10)
              .fontColor('#92400E')
            this.ProviderReadinessCard(this.providerStatus.providers.autodl)
            this.ProviderReadinessCard(this.providerStatus.providers.huawei_cloud)
            this.ProviderReadinessCard(this.providerStatus.providers.aliyun_cloud)
          } else {
            this.EmptyCard('Provider readiness 尚未加载')
          }
          if (this.trainingAgentStatus) {
            Text(`本机 Training Agent：${this.trainingAgentStatus.configured ? '已配置' : '未配置'} · ${this.trainingAgentStatus.online ? '在线' : '离线'} · ${this.trainingAgentStatus.runner_id ?? '无 runner'}`)
              .width('100%')
              .fontSize(10)
              .fontColor(this.trainingAgentStatus.online ? '#15803D' : '#B45309')
          }
        }
        if (MOCK_GRANT_UI_ENABLED) {
          Column({ space: 10 }) {
            Text('开发模式：模拟账变')
              .width('100%')
              .fontSize(17)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_primary'))
            TextInput({ text: this.mockGrantCentsText, placeholder: '金额（整数分），例如 2500' })
              .type(InputType.Number)
              .onChange((value: string) => {
                this.mockGrantCentsText = value;
              })
            Button('写入模拟账本')
              .width('100%')
              .enabled(this.online && !this.usingCache && this.mockGrantCentsText.length > 0)
              .backgroundColor('#B45309')
              .onClick(() => {
                this.confirmMockGrant();
              })
            Text('必须由后端 COMPUTE_MOCK_GRANT_ENABLED 显式开启；此操作不代表真实支付或 Provider 充值。')
              .fontSize(11)
              .fontColor('#92400E')
            if (this.lastMockLedgerId.length > 0) {
              Text(`服务端 Mock 账变编号：${this.lastMockLedgerId}`)
                .width('100%')
                .fontSize(10)
                .fontColor('#B45309')
                .maxLines(3)
            }
          }
          .width('100%')
          .padding(14)
          .backgroundColor($r('app.color.soft_yellow'))
          .borderRadius(14)
        }
        Text('算力 SKU 与一小时试算')
          .width('100%')
          .fontSize(17)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
        Text('试算为只读规划，不创建 ComputeSession、不提交远程作业。价格以 mock_price 字段为准。')
          .fontSize(11)
          .fontColor($r('app.color.text_muted'))
        ForEach(this.skus, (sku: ComputeSku) => {
          Row({ space: 10 }) {
            Column({ space: 4 }) {
              Text(`${sku.provider_label} · ${sku.chip}`)
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_primary'))
              Text(`${sku.gpu_memory_gb} GB VRAM · ${this.formatCents(sku.price_cents_per_hour)} ${sku.currency}/h · 库存 ${sku.available_count}`)
                .fontSize(10)
                .fontColor($r('app.color.text_muted'))
              Text(sku.mock_price ? '模拟/参考价格' : '接口标记为真实价格')
                .fontSize(10)
                .fontColor(sku.mock_price ? '#B45309' : '#15803D')
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)
            Button('试算')
              .fontSize(11)
              .height(32)
              .enabled(this.online && !this.usingCache && sku.enabled)
              .backgroundColor('#0284C7')
              .onClick(() => {
                this.quoteSku(sku);
              })
          }
          .width('100%')
          .padding(12)
          .backgroundColor($r('app.color.surface_background'))
          .borderRadius(12)
        }, (sku: ComputeSku) => sku.id)
        if (this.quote) {
          Column({ space: 6 }) {
            Text('最新试算')
              .fontSize(16)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_primary'))
            Text(`${this.formatCents(this.quote.estimated_cost_cents)} ${this.quote.currency} / ${this.quote.max_hours.toFixed(1)} h`)
              .fontSize(24)
              .fontWeight(FontWeight.Bold)
              .fontColor('#0369A1')
            Text(`建议显存 ${this.quote.runtime_plan.recommended_vram_gb} GB · ${this.quote.enough_balance === false ? '余额不足' : '余额检查通过或由 Provider 判定'}`)
              .fontSize(11)
              .fontColor(this.quote.enough_balance === false ? '#B91C1C' : $r('app.color.text_muted'))
            if (this.quote.warnings.length > 0) {
              Text(this.quote.warnings.join('\n'))
                .fontSize(10)
                .fontColor('#92400E')
            }
          }
          .width('100%')
          .padding(14)
          .backgroundColor($r('app.color.soft_blue'))
          .borderRadius(14)
        }
        Text('最近账本')
          .width('100%')
          .fontSize(17)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
        if (this.ledger.length === 0) {
          this.EmptyCard('暂无账变记录')
        } else {
          ForEach(this.ledger, (entry: BillingLedgerEntry) => {
            Row() {
              Column({ space: 3 }) {
                Text(`${entry.entry_type}${entry.mock ? ' · MOCK' : ''}`)
                  .fontSize(12)
                  .fontColor(entry.mock ? '#B45309' : $r('app.color.text_secondary'))
                Text(entry.created_at ?? '时间未知')
                  .fontSize(9)
                  .fontColor($r('app.color.text_faint'))
              }
              .alignItems(HorizontalAlign.Start)
              Blank()
              Text(`${entry.amount_cents >= 0 ? '+' : ''}${this.formatCents(entry.amount_cents)}`)
                .fontSize(13)
                .fontColor(entry.amount_cents >= 0 ? '#15803D' : '#B91C1C')
            }
            .width('100%')
            .padding(11)
            .backgroundColor($r('app.color.surface_background'))
            .borderRadius(10)
          }, (entry: BillingLedgerEntry) => entry.id)
        }
        Column({ space: 10 }) {
          Text('网络与隐私')
            .width('100%')
            .fontSize(17)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
          if (INTERNAL_DIAGNOSTICS_ENABLED) {
            Button('开发诊断：运行网络/会话诊断')
              .width('100%')
              .height(36)
              .backgroundColor('#0284C7')
              .onClick(() => {
                this.runNetworkDiagnostic();
              })
          }
          Row({ space: 8 }) {
            Button('隐私政策')
              .layoutWeight(1)
              .onClick(() => {
                this.openLegalDocument(PRIVACY_POLICY_TITLE, PRIVACY_POLICY_CONTENT);
              })
            Button('用户协议')
              .layoutWeight(1)
              .onClick(() => {
                this.openLegalDocument(USER_AGREEMENT_TITLE, USER_AGREEMENT_CONTENT);
              })
          }
          Button('撤回隐私同意并停止本地数据处理')
            .width('100%')
            .backgroundColor('#B45309')
            .onClick(() => {
              this.confirmWithdrawPrivacyConsent();
            })
          Button('账号与数据删除申请')
            .width('100%')
            .backgroundColor('#B91C1C')
            .onClick(() => {
              this.confirmAccountDeletionRequest();
            })
          Button('查询删除申请状态')
            .width('100%')
            .onClick(() => {
              this.queryLatestDeletionRequest();
            })
          if (this.deletionRequest) {
            Text(`删除申请 ${this.deletionRequest.request_number} · ${this.deletionRequest.status} · ${this.deletionRequest.created_at ?? '时间未知'}`)
              .width('100%')
              .fontSize(10)
              .fontColor('#B45309')
          }
          Text('摄像头 JPEG 只上传到上方配置的 WAVE-cloud 推理接口，用于当前请求；客户端不默认保存原图。Token 位于 Asset Store，密码不落盘。')
            .fontSize(10)
            .fontColor($r('app.color.text_muted'))
          Text(`WAVE HarmonyOS Phone · com.wavecloud.mobile · 1.0.0 · API 24 · ${INTERNAL_DIAGNOSTICS_ENABLED ? 'debug' : 'release candidate'}`)
            .fontSize(9)
            .fontColor($r('app.color.text_faint'))
          Button('退出登录并清除本地会话/摘要缓存')
            .width('100%')
            .height(38)
            .backgroundColor('#B91C1C')
            .onClick(() => {
              this.confirmLogout();
            })
        }
        .width('100%')
        .padding(14)
        .backgroundColor($r('app.color.surface_background'))
        .borderRadius(14)
      }
      .width('100%')
      .padding(18)
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  private EmptyCard(message: string): void {
    Text(message)
      .width('100%')
      .fontSize(13)
      .fontColor($r('app.color.text_muted'))
      .padding(18)
      .backgroundColor($r('app.color.surface_background'))
      .borderRadius(14)
      .textAlign(TextAlign.Center)
  }

  @Builder
  private MessageBox(message: string, isError: boolean): void {
    Text(message)
      .width('100%')
      .fontSize(12)
      .fontColor(isError ? '#B91C1C' : '#075985')
      .padding({ left: 18, right: 18, top: 9, bottom: 9 })
      .backgroundColor(isError ? $r('app.color.soft_red') : $r('app.color.soft_blue'))
  }

  private openLegalDocument(title: string, content: string): void {
    this.legalDocumentTitle = title;
    this.legalDocumentContent = content;
  }

  private async initializePrivacyGate(): Promise<void> {
    this.busy = true;
    const context: Context | null = this.hostContext();
    if (!context) {
      this.privacyGateLoaded = true;
      this.privacyConsented = false;
      this.busy = false;
      this.errorMessage = '无法读取本地隐私选择；应用不会联网或恢复会话。';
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
      this.errorMessage = '无法保存隐私选择，请退出后重试。';
      return;
    }
    this.busy = true;
    try {
      await this.privacyConsentStore.consent(context);
      this.privacyConsented = true;
      await this.restoreSession();
    } catch (error) {
      this.privacyConsented = false;
      this.errorMessage = '隐私选择保存失败；应用不会联网或恢复会话。';
      this.busy = false;
    }
  }

  private confirmWithdrawPrivacyConsent(): void {
    this.getUIContext().showAlertDialog({
      title: '撤回隐私同意',
      message: '撤回后将停止轮询和网络请求，清除 Asset Store 令牌、内存会话与本地业务摘要，并回到最低限度页面。服务器端已有数据不会在此步骤中自动删除。',
      primaryButton: {
        value: '撤回并清理',
        action: () => {
          this.withdrawPrivacyConsent();
        },
        backgroundColor: '#B91C1C',
        fontColor: '#FFFFFF'
      },
      secondaryButton: {
        value: '取消',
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
      title: '提交账号与数据删除申请',
      message: '提交后只会创建可查询的人工审核请求，不会立即级联删除项目、任务或上传数据。处理人员仍需核验身份、保留义务和业务归属。',
      primaryButton: {
        value: '确认提交申请',
        action: () => {
          this.submitAccountDeletionRequest();
        },
        backgroundColor: '#B91C1C',
        fontColor: '#FFFFFF'
      },
      secondaryButton: {
        value: '取消',
        action: () => {
        }
      },
      autoCancel: true
    });
  }

  private async submitAccountDeletionRequest(): Promise<void> {
    if (!this.session.isAuthenticated() || !this.online || this.usingCache) {
      this.errorMessage = '需要联网并登录后才能提交账号与数据删除申请。';
      return;
    }
    try {
      this.deletionRequest = await this.auth.createDeletionRequest(this.session.token());
      this.infoMessage = `删除申请 ${this.deletionRequest.request_number} 已提交；当前状态 ${this.deletionRequest.status}。`;
    } catch (error) {
      this.errorMessage = this.errorText(error, '账号与数据删除申请提交失败');
    }
  }

  private async queryLatestDeletionRequest(): Promise<void> {
    if (!this.session.isAuthenticated() || !this.online || this.usingCache) {
      this.errorMessage = '需要联网并登录后才能查询删除申请。';
      return;
    }
    try {
      this.deletionRequest = await this.auth.latestDeletionRequest(this.session.token());
      this.infoMessage = this.deletionRequest ?
        `删除申请 ${this.deletionRequest.request_number} 当前状态 ${this.deletionRequest.status}。` :
        '当前账号尚未提交删除申请。';
    } catch (error) {
      this.errorMessage = this.errorText(error, '账号与数据删除申请查询失败');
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
      this.errorMessage = '当前离线，已恢复最近一次成功摘要；创建、控制、充值和推理已禁用。';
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
        this.errorMessage = '安全会话已过期，请重新登录。';
      } else if (cached) {
        this.restoreCachedSession(token, cached);
        this.errorMessage = '服务端暂时不可用，已恢复缓存摘要；联网操作已禁用。';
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
    this.client.setApiBase(this.apiAddress);
    try {
      const result: AuthResult = await this.auth.login(this.username.trim(), this.password);
      await this.vault.save(result.token);
      this.session.setAuthenticated(result.token, result.user);
      this.displayName = result.user.display_name ?? result.user.username;
      this.password = '';
      this.authenticated = true;
      await this.loadAll();
      this.startPolling();
    } catch (error) {
      this.errorMessage = this.errorText(error, '登录失败，请检查网络、API 地址和账号。');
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
  }

  private async invalidateExpiredSession(): Promise<void> {
    if (!this.authenticated && !this.session.isAuthenticated()) {
      return;
    }
    this.stopPolling();
    this.client.cancelAll();
    await this.vault.clear();
    this.session.clear();
    this.authenticated = false;
    this.displayName = '';
    this.busy = false;
    this.infoMessage = '';
    this.errorMessage = '安全会话已失效，请重新登录。';
  }

  private async loadAll(): Promise<void> {
    if (!this.session.isAuthenticated()) {
      return;
    }
    this.refreshing = true;
    this.errorMessage = '';
    const token: string = this.session.token();
    this.online = await this.hasNetwork();
    if (!this.online) {
      await this.restoreCacheOnly();
      this.errorMessage = '当前离线，显示最近一次成功缓存；联网操作已禁用。';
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
      this.trainingAgentStatus = INTERNAL_DIAGNOSTICS_ENABLED ?
        await this.consoleService.trainingAgentStatus(token) : null;
      this.activities = await this.consoleService.activities(token);
      this.allDatasets = await this.consoleService.datasets(token);
      this.account = await this.consoleService.account(token);
      this.skus = await this.consoleService.skus(token);
      this.providerStatus = INTERNAL_DIAGNOSTICS_ENABLED ?
        await this.consoleService.providerStatus(token) : null;
      this.ledger = await this.consoleService.ledger(token);
      this.taskTemplates = await this.jobCreationService.templates(token);
      this.usingCache = false;
      if (this.projects.length > 0) {
        const selected: ProjectSummary = this.projects.find((project: ProjectSummary) =>
          project.id === this.selectedProjectId) ?? this.projects[0];
        await this.loadProjectResources(selected);
      } else {
        this.clearProjectSelection();
      }
      await this.saveCurrentSummary();
    } catch (error) {
      this.errorMessage = this.errorText(error, '刷新控制台失败');
      await this.restoreCacheOnly();
      this.usingCache = true;
    } finally {
      this.refreshing = false;
    }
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
        this.errorMessage = '当前离线，任务列表保留最近成功数据。';
      }
      return;
    }
    try {
      this.jobs = await this.consoleService.jobs(this.session.token());
      this.online = true;
      this.usingCache = false;
      if (this.selectedProjectId > 0) {
        this.projectJobs = this.jobs.filter((job: TrainingJobSummary) =>
          job.wave_project_id === this.selectedProjectId);
      }
      if (this.selectedJob) {
        await this.openJobDetail(this.selectedJob.id);
      }
      await this.saveCurrentSummary();
    } catch (error) {
      this.usingCache = true;
      if (showError) {
        this.errorMessage = this.errorText(error, '任务轮询失败');
      }
    }
  }

  private async selectWorkspace(slug: string): Promise<void> {
    if (!this.online || this.usingCache) {
      this.errorMessage = '离线缓存不包含其他工作区的项目；请联网后切换。';
      return;
    }
    this.selectedWorkspaceSlug = slug;
    this.errorMessage = '';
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
    this.errorMessage = '';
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
      this.errorMessage = this.errorText(error, '项目资源摘要加载失败');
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
    this.errorMessage = '';
    if (!this.online || this.usingCache) {
      this.selectedJob = this.jobs.find((job: TrainingJobSummary) => job.id === jobId) ?? null;
      this.selectedJobLogs = null;
      this.selectedJobResult = null;
      this.selectedJobCheckpoints = null;
      return;
    }
    try {
      this.selectedJob = await this.consoleService.job(jobId, this.session.token());
      this.selectedJobLogs = await this.consoleService.jobLogs(jobId, this.session.token());
      this.selectedJobResult = await this.consoleService.jobResult(jobId, this.session.token());
      this.selectedJobCheckpoints = await this.consoleService.jobCheckpoints(
        jobId, this.session.token());
    } catch (error) {
      this.errorMessage = this.errorText(error, '任务详情加载失败');
    }
  }

  private effectiveMetrics(job: TrainingJobSummary): JobMetricsSummary | null {
    const metrics: JobMetricsSummary | null | undefined = job.metrics_summary;
    return metrics?.latest_metrics ?? metrics ?? null;
  }

  private lossPoints(job: TrainingJobSummary): Array<Array<number>> {
    const history = job.metrics_summary?.metric_history ?? [];
    const losses: Array<number> = [];
    history.forEach((point) => {
      if (point.loss !== undefined) {
        losses.push(point.loss);
      }
    });
    if (losses.length < 2) {
      return [];
    }
    const minimum: number = Math.min(...losses);
    const maximum: number = Math.max(...losses);
    const range: number = maximum - minimum;
    return losses.map((loss: number, index: number) => {
      const x: number = 10 + index * 280 / Math.max(losses.length - 1, 1);
      const y: number = range === 0 ? 40 : 70 - (loss - minimum) * 60 / range;
      return [x, y];
    });
  }

  private metricEpoch(job: TrainingJobSummary): string {
    const metrics: JobMetricsSummary | null = this.effectiveMetrics(job);
    if (!metrics || metrics.epoch === undefined) {
      return '--';
    }
    return `${metrics.epoch.toString()}/${metrics.total_epochs?.toString() ?? '?'}`;
  }

  private metricFps(job: TrainingJobSummary): number | undefined {
    const metrics: JobMetricsSummary | null = this.effectiveMetrics(job);
    return metrics?.fps ?? metrics?.speed_fps;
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

  private selectedProjectUpdatedAt(): string {
    return this.projects.find((project: ProjectSummary) =>
      project.id === this.selectedProjectId)?.updated_at ?? '更新时间未知';
  }

  private activeJobCount(): number {
    return this.jobs.filter((job: TrainingJobSummary) =>
      job.status === 'queued' || job.status === 'running' || job.status === 'paused').length;
  }

  private failedJobCount(): number {
    return this.jobs.filter((job: TrainingJobSummary) =>
      job.status === 'failed' || job.status === 'stopped').length;
  }

  private attentionJobs(): Array<TrainingJobSummary> {
    return this.jobs.filter((job: TrainingJobSummary) =>
      job.status === 'failed' || job.status === 'stopped' || job.status === 'queued');
  }

  private jobStatusOptions(): Array<string> {
    return ['all', 'queued', 'running', 'paused', 'succeeded', 'failed', 'stopped'];
  }

  private jobStatusLabel(status: string): string {
    if (status === 'all') {
      return '全部';
    }
    if (status === 'succeeded') {
      return '已完成';
    }
    if (status === 'stopped') {
      return '已取消/停止';
    }
    return status;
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

  private prepareCreateFlow(kind: string): void {
    if (kind === 'test') {
      this.errorMessage = '当前 WAVE 执行层没有可验证的测试任务契约，客户端不会伪造测试结果。';
      return;
    }
    if (!this.online || this.usingCache) {
      this.errorMessage = '当前离线或正在使用缓存，无法创建训练。';
      return;
    }
    if (this.projectDatasets.length === 0) {
      this.errorMessage = '请先在项目页选择一个具有可读数据集的项目。';
      return;
    }
    this.selectedTab = 2;
    this.createFlowVisible = true;
    this.createStep = 1;
    this.createDatasetId = this.projectDatasets[0].id;
    this.createVersionId = this.projectVersions[0]?.id ?? '';
    this.createTaskType = 'detect';
    this.applyTemplateDefaults(this.currentTemplate());
    const enabledSkus: Array<ComputeSku> = this.skus.filter((sku: ComputeSku) => sku.enabled);
    this.createSkuId = enabledSkus.length > 0 ? enabledSkus[0].id : '';
    this.createProvider = 'local_gpu_agent';
    this.createMaxHoursText = '1';
    this.createPreview = null;
    this.createWarnings = [];
    this.quote = null;
    this.errorMessage = '';
    this.infoMessage = '六步向导使用真实 TaskSpec 契约；最终提交前会显示控制面边界。';
  }

  private cancelCreateFlow(): void {
    if (this.createSubmitting) {
      return;
    }
    this.createFlowVisible = false;
    this.createStep = 1;
    this.createPreview = null;
    this.createWarnings = [];
    this.quote = null;
  }

  private createStepTitle(): string {
    if (this.createStep === 1) {
      return '项目与数据集';
    }
    if (this.createStep === 2) {
      return '任务类型';
    }
    if (this.createStep === 3) {
      return '模型模板';
    }
    if (this.createStep === 4) {
      return '训练参数';
    }
    if (this.createStep === 5) {
      return '算力与试算';
    }
    return '预览与确认';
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
    this.errorMessage = '';
    try {
      await this.loadProjectResources(project);
      this.createDatasetId = this.projectDatasets[0]?.id ?? '';
      this.createVersionId = this.projectVersions[0]?.id ?? '';
      this.createPreview = null;
      this.createWarnings = [];
    } catch (error) {
      this.errorMessage = this.errorText(error, '训练项目资源加载失败');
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
        return '本机 Training Agent readiness 未加载；创建后只会排队。';
      }
      return `Training Agent ${this.trainingAgentStatus.configured ? '已配置' : '未配置'} / ` +
        `${this.trainingAgentStatus.online ? '在线' : '离线'}；离线时 queued Job 会等待 Agent，不代表已开始训练。`;
    }
    if (this.createProvider === 'local_docker') {
      return 'local Docker 只是 TaskSpec 执行契约；当前 API 不提供 runner 在线校验，创建后只会排队。';
    }
    const readiness: ProviderReadiness | null =
      this.providerStatus?.providers.huawei_cloud ?? null;
    if (!this.providerStatus || !readiness) {
      return 'ModelArts readiness 未加载；不会将未知状态显示为真实可用。';
    }
    return `${readiness.label} · mode=${this.providerStatus.mode} · ` +
      `${readiness.configured ? '配置齐全' : `缺失 ${readiness.missing.join(', ')}`}；` +
      'readiness/preview 不代表真实云作业已创建。';
  }

  private createSummaryText(): string {
    const dataset: DatasetSummary | null = this.selectedCreateDataset();
    const sku: ComputeSku | null = this.selectedCreateSku();
    return [
      `项目：${this.selectedProjectName}`,
      `数据集：${dataset?.name ?? this.createDatasetId} (${this.createDatasetFormat}) · 版本 ${this.createVersionId.length > 0 ? this.createVersionId : '无'}`,
      `任务/模型：${this.createTaskType} / ${this.selectedCreateModelLabel()} · checkpoint=${this.createCheckpoint.length > 0 ? this.createCheckpoint : '无'}`,
      `参数：epochs=${this.createEpochsText}, batch=${this.createBatchText}, imgsz=${this.createImageSizeText}, lr=${this.createLearningRateText}`,
      `执行契约：${this.createProvider}`,
      `计价参考：${sku ? `${sku.provider_label} ${sku.chip}` : '未选 SKU'} / ${this.createMaxHoursText}h`,
      `幂等键：${this.createIdempotencyKey}`
    ].join('\n');
  }

  private validateCreateStep(step: number): string {
    if (step === 1 && (!this.selectedCreateDataset() || this.selectedProjectId <= 0)) {
      return '请选择当前项目中的数据集。';
    }
    if (step === 2 && (!this.currentTemplate() || this.createDatasetFormat.length === 0)) {
      return '请选择有效任务类型和数据格式。';
    }
    if (step === 3 && this.createModelName.length === 0) {
      return '请选择模型模板。';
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
        return '训练参数不合法：请检查 epochs、batch、imgsz、optimizer、lr 和 workers。';
      }
    }
    if (step === 5) {
      const maxHours: number = Number(this.createMaxHoursText);
      if (!Number.isFinite(maxHours) || maxHours <= 0 || !this.selectedCreateSku()) {
        return '请选择计价 SKU，填写正的最长时间，并完成只读试算。';
      }
      if (!this.quote) {
        return '请先执行只读报价试算；试算不会创建云资源。';
      }
    }
    return '';
  }

  private async nextCreateStep(): Promise<void> {
    if (!this.online || this.usingCache) {
      this.errorMessage = '当前离线或使用缓存，训练向导的联网校验已禁用。';
      return;
    }
    const validationError: string = this.validateCreateStep(this.createStep);
    if (validationError.length > 0) {
      this.errorMessage = validationError;
      return;
    }
    this.errorMessage = '';
    if (this.createStep < 5) {
      this.createStep += 1;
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
      this.errorMessage = this.errorText(error, '参数校验或流水线预览失败');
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

  private async quoteCreationSku(): Promise<void> {
    if (!this.online || this.usingCache) {
      this.errorMessage = '当前离线或使用缓存，报价试算已禁用。';
      return;
    }
    const sku: ComputeSku | null = this.selectedCreateSku();
    if (!sku) {
      this.errorMessage = '请先选择计价 SKU。';
      return;
    }
    const maxHours: number = Number(this.createMaxHoursText);
    if (!Number.isFinite(maxHours) || maxHours <= 0) {
      this.errorMessage = '最长时间必须是正数。';
      return;
    }
    this.createSubmitting = true;
    this.errorMessage = '';
    try {
      this.quote = await this.consoleService.quoteTask(
        sku, this.buildTaskSpec(), this.session.token());
      this.infoMessage = '已完成基于当前 TaskSpec 的只读试算；未创建 Provider 资源。';
    } catch (error) {
      this.errorMessage = this.errorText(error, '算力试算失败');
    } finally {
      this.createSubmitting = false;
    }
  }

  private confirmCreateTraining(): void {
    this.getUIContext().showAlertDialog({
      title: '确认创建 queued 训练',
      message: '将使用当前 TaskSpec 写入服务端 TrainingJob。该步不创建 ComputeSession、不进行真实支付、不保证远端已训练。同一幂等键重试不会创建重复记录。',
      primaryButton: {
        value: '确认提交',
        action: () => {
          this.submitTraining();
        },
        backgroundColor: '#B45309',
        fontColor: '#FFFFFF'
      },
      secondaryButton: {
        value: '返回检查',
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
      this.errorMessage = '当前离线或使用缓存，不能创建训练任务。';
      return;
    }
    this.createSubmitting = true;
    this.errorMessage = '';
    try {
      const spec: MobileTaskSpec = this.buildTaskSpec();
      const validated = await this.jobCreationService.validate(spec, this.session.token());
      const result: PipelineJobData = await this.jobCreationService.create(
        validated.task_spec, this.createIdempotencyKey, this.session.token());
      this.createWarnings = result.warnings;
      this.selectedJob = result.job;
      this.selectedJobLogs = null;
      this.infoMessage = result.idempotent_replay ?
        '幂等重试命中原 queued 任务；未创建重复记录。' :
        '已创建 queued 训练任务；等待认证 Training Agent 或明确的执行层领取。';
      this.createFlowVisible = false;
      this.createStep = 1;
      this.createPreview = null;
      this.quote = null;
      this.createIdempotencyKey = this.newTrainingKey();
      await this.refreshJobs(true);
    } catch (error) {
      this.errorMessage = this.errorText(error, '训练任务创建失败');
    } finally {
      this.createSubmitting = false;
    }
  }

  private async controlJob(jobId: string, action: string): Promise<void> {
    if (!this.online || this.usingCache) {
      this.errorMessage = '当前离线或使用缓存，任务控制已禁用。';
      return;
    }
    this.errorMessage = '';
    try {
      await this.consoleService.controlJob(jobId, action, this.session.token());
      this.infoMessage = `任务控制面动作 ${action} 已完成；未直接控制训练进程。`;
      await this.refreshJobs(true);
    } catch (error) {
      this.errorMessage = this.errorText(error, '任务状态更新失败');
    }
  }

  private async stopRemoteJob(jobId: string): Promise<void> {
    if (!this.online || this.usingCache) {
      this.errorMessage = '当前离线或使用缓存，远端停止已禁用。';
      return;
    }
    this.errorMessage = '';
    try {
      await this.consoleService.stopRemoteJob(jobId, this.session.token());
      this.infoMessage = '远程停止请求已由后端转发；以随后 Provider/任务状态为准。';
      await this.refreshJobs(true);
    } catch (error) {
      this.errorMessage = this.errorText(error, '远程停止失败');
    }
  }

  private confirmStopRemote(jobId: string): void {
    this.getUIContext().showAlertDialog({
      title: '二次确认远端停止',
      message: '后端将向已关联的 Provider 转发停止请求。该操作可能终止正在运行的训练并影响计费；最终状态以 Provider 同步结果为准。',
      primaryButton: {
        value: '确认停止',
        action: () => {
          this.stopRemoteJob(jobId);
        },
        backgroundColor: '#B91C1C',
        fontColor: '#FFFFFF'
      },
      secondaryButton: {
        value: '取消',
        action: () => {
        }
      },
      autoCancel: true
    });
  }

  private async submitMockGrant(): Promise<void> {
    const cents: number = Number(this.mockGrantCentsText);
    if (!Number.isInteger(cents) || cents <= 0 || cents > 10000000) {
      this.errorMessage = '模拟充值金额必须是 1 至 10,000,000 的整数分。';
      return;
    }
    this.errorMessage = '';
    try {
      const result: MockGrantData = await this.consoleService.mockGrant(
        cents, this.mockGrantKey, this.session.token());
      this.account = result.account;
      this.lastMockLedgerId = result.ledger_id;
      this.ledger = await this.consoleService.ledger(this.session.token());
      this.infoMessage = result.idempotent_replay ?
        `幂等重试命中原 Mock 账变 ${result.ledger_id}；未重复入账。` :
        `Mock 账变 ${result.ledger_id} 已写入；这不是实际支付或 Provider 充值。`;
      this.mockGrantCentsText = '';
      this.mockGrantKey = this.newGrantKey();
    } catch (error) {
      this.errorMessage = this.errorText(error, '模拟充值失败');
    }
  }

  private async quoteSku(sku: ComputeSku): Promise<void> {
    if (!this.online || this.usingCache) {
      this.errorMessage = '当前离线或使用缓存，报价请求已禁用。';
      return;
    }
    this.errorMessage = '';
    try {
      this.quote = await this.consoleService.quote(sku, this.session.token());
      this.infoMessage = '已完成只读试算；未创建云资源或提交训练。';
    } catch (error) {
      this.errorMessage = this.errorText(error, '算力试算失败');
    }
  }

  private confirmControl(jobId: string, action: string, title: string): void {
    this.getUIContext().showAlertDialog({
      title: title,
      message: '此操作会改变服务端控制面状态。取消 queued 任务可阻止后续领取；对运行中进程不作未验证承诺。',
      primaryButton: {
        value: '确认',
        action: () => {
          this.controlJob(jobId, action);
        },
        backgroundColor: '#B91C1C',
        fontColor: '#FFFFFF'
      },
      secondaryButton: {
        value: '返回',
        action: () => {
        }
      },
      autoCancel: true
    });
  }

  private confirmMockGrant(): void {
    const cents: number = Number(this.mockGrantCentsText);
    if (!Number.isInteger(cents) || cents <= 0 || cents > 10000000) {
      this.errorMessage = '模拟充值金额必须是 1 至 10,000,000 的整数分。';
      return;
    }
    this.getUIContext().showAlertDialog({
      title: '确认写入 Mock 账本',
      message: `将向当前用户的平台测试余额增加 ${this.formatCents(cents)} CNY。该操作不是支付或 Provider 充值。`,
      primaryButton: {
        value: '确认写入',
        action: () => {
          this.submitMockGrant();
        },
        backgroundColor: '#B45309',
        fontColor: '#FFFFFF'
      },
      secondaryButton: {
        value: '取消',
        action: () => {
        }
      },
      autoCancel: true
    });
  }

  private confirmLogout(): void {
    this.getUIContext().showAlertDialog({
      title: '退出登录',
      message: '将清除 Asset Store 中的 access token、内存状态和本地项目/任务摘要缓存。',
      primaryButton: {
        value: '退出并清除',
        action: () => {
          this.logout();
        },
        backgroundColor: '#B91C1C',
        fontColor: '#FFFFFF'
      },
      secondaryButton: {
        value: '取消',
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
      this.infoMessage = '';
      this.errorMessage = '系统默认数据网络不可用。';
      return;
    }
    try {
      await this.auth.me(this.session.token());
      this.usingCache = false;
      this.errorMessage = '';
      this.infoMessage = `默认网络可用；WAVE 会话验证成功，往返 ${Date.now() - startedAt} ms。`;
    } catch (error) {
      this.infoMessage = '';
      this.errorMessage = this.errorText(error, '默认网络可用，但 WAVE 服务不可达。');
    }
  }

  private hostContext(): Context | null {
    return this.getUIContext().getHostContext() ?? null;
  }

  private async hasNetwork(): Promise<boolean> {
    try {
      return await connection.hasDefaultNet();
    } catch (error) {
      // If network introspection is unavailable, let the authenticated API
      // request decide rather than incorrectly forcing offline mode.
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

  private formatCents(value: number): string {
    return (value / 100).toFixed(2);
  }

  private isFinalStatus(status: string): boolean {
    return status === 'succeeded' || status === 'failed' || status === 'stopped';
  }

  private statusColor(status: string): string {
    if (status === 'running') {
      return '#166534';
    }
    if (status === 'failed' || status === 'stopped') {
      return '#991B1B';
    }
    if (status === 'paused') {
      return '#92400E';
    }
    return '#075985';
  }

  private statusBackground(status: string): ResourceColor {
    if (status === 'running') {
      return $r('app.color.soft_green');
    }
    if (status === 'failed' || status === 'stopped') {
      return $r('app.color.soft_red');
    }
    if (status === 'paused') {
      return $r('app.color.soft_yellow');
    }
    return $r('app.color.soft_blue');
  }

  private errorText(error: Object, fallback: string): string {
    if (error instanceof Error && error.message.length > 0) {
      return error.message;
    }
    return fallback;
  }
}
