import { fileIo } from '@kit.CoreFileKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { CompressedFrame, FrameCompressor } from '../camera/FrameCompressor';
import { DEFAULT_DEV_API_ADDRESS, DEMO_BUILD } from '../config/MobileConfig';
import { DEMO_CAPTURE_KEYS, DemoImage, demoImage, demoMedia } from '../demo/DemoMedia';
import { OverlayMapper } from '../inference/OverlayMapper';
import { DatasetSummary, ProjectSummary } from '../models/ConsoleModels';
import {
  AutoAnnotateBox,
  AutoAnnotateData,
  AutoAnnotateImage,
  DatasetBrowseData,
  DatasetImageSummary,
  DatasetUploadData
} from '../models/DatasetCollectionModels';
import { InferencePrediction, OverlayBox } from '../models/InferenceModels';
import { ApiClient } from '../services/ApiClient';
import { DatasetCollectionService } from '../services/DatasetCollectionService';
import { BRAND_GRADIENT, BUTTON_GRADIENT, WaveColors } from '../theme/WaveTheme';

interface PendingImage {
  id: string;
  uri: string;
  key: string;
  bytes: number;
  status: string;
  imageId: string;
}

@Styles
function collectorCard() {
  .backgroundColor(Color.White)
  .borderRadius(20)
  .shadow({ radius: 18, color: '#144D1BD6', offsetX: 0, offsetY: 6 })
}

@Extend(Button)
function collectorPrimary() {
  .height(50)
  .fontSize(16)
  .fontWeight(FontWeight.Medium)
  .fontColor(Color.White)
  .borderRadius(25)
  .backgroundColor(WaveColors.PRIMARY)
  .linearGradient({ angle: 90, colors: BUTTON_GRADIENT })
}

@Extend(Button)
function collectorSoft() {
  .height(50)
  .fontSize(15)
  .fontWeight(FontWeight.Medium)
  .fontColor(WaveColors.PRIMARY)
  .borderRadius(25)
  .backgroundColor(WaveColors.PRIMARY_PALE)
}

@Component
export struct DatasetCollectorPanel {
  @Prop apiAddress: string = '';
  @Prop token: string = '';
  @Prop datasets: Array<DatasetSummary> = [];
  @Prop projects: Array<ProjectSummary> = [];
  @Prop workspaceSlug: string = '';
  @Prop initialDatasetId: string = '';
  onUnauthorized: () => void = () => {
  };
  onStartTraining: () => void = () => {
  };
  onDataChanged: () => void = () => {
  };

  @Consume('pathStack') pathStack: NavPathStack;
  @StorageProp('waveTopInset') private topInset: number = 36;
  @StorageProp('waveBottomInset') private bottomInset: number = 20;

  private readonly client: ApiClient = new ApiClient(DEFAULT_DEV_API_ADDRESS);
  private readonly service: DatasetCollectionService = new DatasetCollectionService(this.client);
  private readonly compressor: FrameCompressor = new FrameCompressor();
  private buffers: Map<string, ArrayBuffer> = new Map<string, ArrayBuffer>();
  private shimmerTimer: number = -1;

  @State private selectedDatasetId: string = '';
  @State private images: Array<DatasetImageSummary> = [];
  @State private datasetTotal: number = 0;
  @State private pending: Array<PendingImage> = [];
  @State private phase: string = 'idle';
  @State private loading: boolean = false;
  @State private errorMessage: string = '';
  @State private annotation: AutoAnnotateData | null = null;
  @State private pickerVisible: boolean = false;
  @State private pickerSelection: Array<string> = [];
  @State private shimmerOffset: number = 0;
  @State private thumbSize: number = 104;

  aboutToAppear(): void {
    this.client.setApiBase(this.apiAddress);
    this.client.setUnauthorizedHandler(() => {
      this.onUnauthorized();
    });
    this.selectedDatasetId = this.initialDatasetId.length > 0 ?
      this.initialDatasetId : (this.datasets[0]?.id ?? '');
    this.loadImages();
  }

  aboutToDisappear(): void {
    this.client.cancelAll();
    this.buffers.clear();
    this.stopShimmer();
  }

  build(): void {
    NavDestination() {
      Stack({ alignContent: Alignment.Top }) {
        Scroll() {
          Column() {
            Stack({ alignContent: Alignment.Top }) {
              Column()
                .width('100%')
                .height(200 + this.topInset)
                .linearGradient({ direction: GradientDirection.Bottom, colors: BRAND_GRADIENT })
              Column({ space: 6 }) {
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
                    Text('现场采集')
                      .fontSize(22)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(Color.White)
                    Text('拍摄或选择图片 · 上传云端 · AI 自动标注')
                      .fontSize(12)
                      .fontColor(WaveColors.TEXT_ON_DARK_2)
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)
                }
                .width('100%')
              }
              .width('100%')
              .padding({ left: 18, right: 18, top: 12 + this.topInset })
            }
            Column({ space: 16 }) {
              this.DatasetCard()
              if (this.phase === 'idle') {
                this.CaptureCard()
              } else if (this.phase === 'picked' || this.phase === 'uploading') {
                this.UploadCard()
              } else if (this.phase === 'annotating') {
                this.AnnotatingCard()
              } else {
                this.ResultCard()
              }
              if (this.errorMessage.length > 0) {
                Text(this.errorMessage)
                  .width('100%')
                  .fontSize(13)
                  .fontColor(WaveColors.DANGER)
                  .padding(14)
                  .borderRadius(14)
                  .backgroundColor(WaveColors.DANGER_PALE)
              }
              this.GalleryCard()
            }
            .width('100%')
            .padding({ left: 16, right: 16, bottom: 32 + this.bottomInset })
            .margin({ top: -110 })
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
      .bindSheet(this.pickerVisible, this.PickerSheet(), {
        height: SheetSize.LARGE,
        dragBar: true,
        showClose: false,
        onDisappear: () => {
          this.pickerVisible = false;
        }
      })
    }
    .hideTitleBar(true)
    .onBackPressed((): boolean => {
      this.client.cancelAll();
      return false;
    })
  }

  @Builder
  private DatasetCard(): void {
    Column({ space: 12 }) {
      Row() {
        Text('目标数据集')
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor(WaveColors.TEXT_2)
        Blank()
        Text(`${this.datasetTotal.toLocaleString()} 张`)
          .fontSize(13)
          .fontColor(WaveColors.PRIMARY)
      }
      .width('100%')
      if (this.datasets.length === 0) {
        Text('当前账号暂无可写数据集')
          .fontSize(13)
          .fontColor(WaveColors.TEXT_3)
      } else {
        Scroll() {
          Row({ space: 8 }) {
            ForEach(this.datasets, (dataset: DatasetSummary) => {
              Text(dataset.name)
                .fontSize(13)
                .fontWeight(dataset.id === this.selectedDatasetId ? FontWeight.Medium : FontWeight.Normal)
                .fontColor(dataset.id === this.selectedDatasetId ? Color.White : WaveColors.TEXT_2)
                .padding({ left: 14, right: 14, top: 8, bottom: 8 })
                .borderRadius(16)
                .backgroundColor(dataset.id === this.selectedDatasetId ? WaveColors.PRIMARY : WaveColors.SURFACE_MUTED)
                .onClick(() => {
                  if (this.phase === 'uploading' || this.phase === 'annotating') {
                    return;
                  }
                  this.selectedDatasetId = dataset.id;
                  this.resetFlow();
                  this.loadImages();
                })
            }, (dataset: DatasetSummary) => dataset.id)
          }
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .width('100%')
        Text(this.projectNameForDataset())
          .fontSize(12)
          .fontColor(WaveColors.TEXT_3)
          .width('100%')
      }
    }
    .width('100%')
    .padding(16)
    .collectorCard()
  }

  @Builder
  private CaptureCard(): void {
    Column({ space: 16 }) {
      Column({ space: 12 }) {
        Stack() {
          SymbolGlyph($r('sys.symbol.camera_fill'))
            .fontSize(32)
            .fontColor([Color.White])
        }
        .width(72)
        .height(72)
        .borderRadius(24)
        .linearGradient({ angle: 135, colors: BRAND_GRADIENT })
        .shadow({ radius: 18, color: '#406C2FF4', offsetX: 0, offsetY: 8 })
        Text('采集现场图片')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor(WaveColors.TEXT)
        Text('一次最多 9 张，自动压缩后上传，云端模型会为新图片生成标注')
          .fontSize(13)
          .fontColor(WaveColors.TEXT_3)
          .textAlign(TextAlign.Center)
      }
      .width('100%')
      .padding({ top: 24, bottom: 24, left: 16, right: 16 })
      .borderRadius(18)
      .backgroundColor(WaveColors.PRIMARY_TINT)
      .border({ width: 1.5, color: WaveColors.PRIMARY_LIGHT, style: BorderStyle.Dashed })
      .onClick(() => {
        this.chooseImages();
      })
      Button('从相册选择')
        .collectorPrimary()
        .width('100%')
        .enabled(this.selectedDatasetId.length > 0)
        .onClick(() => {
          this.chooseImages();
        })
    }
    .width('100%')
    .padding(16)
    .collectorCard()
  }

  @Builder
  private UploadCard(): void {
    Column({ space: 14 }) {
      Row() {
        Column({ space: 3 }) {
          Text(this.phase === 'uploading' ? '正在上传到云端' : `已选择 ${this.pending.length.toString()} 张图片`)
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .fontColor(WaveColors.TEXT)
          Text(`${this.doneCount().toString()} / ${this.pending.length.toString()} · ${this.formatKb(this.totalBytes())}`)
            .fontSize(12)
            .fontColor(WaveColors.TEXT_3)
        }
        .alignItems(HorizontalAlign.Start)
        Blank()
        if (this.phase === 'uploading') {
          LoadingProgress()
            .width(26)
            .height(26)
            .color(WaveColors.PRIMARY)
        }
      }
      .width('100%')
      Stack({ alignContent: Alignment.Start }) {
        Row()
          .width('100%')
          .height(8)
          .borderRadius(4)
          .backgroundColor(WaveColors.PRIMARY_PALE)
        Row()
          .width(`${Math.max(2, this.uploadPercent()).toFixed(0)}%`)
          .height(8)
          .borderRadius(4)
          .linearGradient({ angle: 90, colors: BUTTON_GRADIENT })
          .animation({ duration: 400, curve: Curve.EaseOut })
      }
      .width('100%')
      Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
        ForEach(this.pending, (item: PendingImage) => {
          Stack({ alignContent: Alignment.BottomEnd }) {
            Image(this.pendingSource(item))
              .width('100%')
              .height('100%')
              .objectFit(ImageFit.Cover)
              .borderRadius(12)
            if (item.status === 'uploading') {
              Column() {
                LoadingProgress()
                  .width(26)
                  .height(26)
                  .color(Color.White)
              }
              .width('100%')
              .height('100%')
              .justifyContent(FlexAlign.Center)
              .borderRadius(12)
              .backgroundColor('#73170B4A')
            }
            if (item.status === 'done') {
              Stack() {
                SymbolGlyph($r('sys.symbol.checkmark'))
                  .fontSize(12)
                  .fontColor([Color.White])
              }
              .width(22)
              .height(22)
              .borderRadius(11)
              .backgroundColor(WaveColors.SUCCESS)
              .margin(6)
            }
            if (item.status === 'failed') {
              Stack() {
                SymbolGlyph($r('sys.symbol.xmark'))
                  .fontSize(12)
                  .fontColor([Color.White])
              }
              .width(22)
              .height(22)
              .borderRadius(11)
              .backgroundColor(WaveColors.DANGER)
              .margin(6)
            }
          }
          .width(this.thumbSize)
          .height(this.thumbSize)
          .margin({ right: 8, bottom: 8 })
        }, (item: PendingImage) => `${item.id}-${item.status}`)
      }
      .width('100%')
      .onAreaChange((oldValue: Area, newValue: Area) => {
        this.updateThumbSize(Number(newValue.width));
      })
      if (this.phase === 'picked') {
        Row({ space: 12 }) {
          Button('重新选择')
            .collectorSoft()
            .layoutWeight(1)
            .onClick(() => {
              this.resetFlow();
            })
          Button(`上传 ${this.pending.length.toString()} 张`)
            .collectorPrimary()
            .layoutWeight(2)
            .onClick(() => {
              this.uploadAll();
            })
        }
        .width('100%')
      }
    }
    .width('100%')
    .padding(16)
    .collectorCard()
  }

  @Builder
  private AnnotatingCard(): void {
    Column({ space: 16 }) {
      Row({ space: 12 }) {
        Stack() {
          SymbolGlyph($r('sys.symbol.wand_and_stars'))
            .fontSize(22)
            .fontColor([Color.White])
        }
        .width(46)
        .height(46)
        .borderRadius(15)
        .linearGradient({ angle: 135, colors: [['#1A9FB8', 0], ['#6C2FF4', 1]] })
        Column({ space: 3 }) {
          Text('云端 AI 自动标注中')
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .fontColor(WaveColors.TEXT)
          Text(`WAVE 标注模型正在识别 ${this.pending.length.toString()} 张图片中的目标`)
            .fontSize(12)
            .fontColor(WaveColors.TEXT_3)
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
      }
      .width('100%')
      Stack({ alignContent: Alignment.Start }) {
        Row()
          .width('100%')
          .height(8)
          .borderRadius(4)
          .backgroundColor(WaveColors.ACCENT_PALE)
        Row()
          .width('36%')
          .height(8)
          .borderRadius(4)
          .linearGradient({ angle: 90, colors: [['#1A9FB8', 0], ['#6C2FF4', 1]] })
          .translate({ x: `${this.shimmerOffset.toFixed(0)}%` })
      }
      .width('100%')
      .clip(true)
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(this.pending, (item: PendingImage) => {
          Image(this.pendingSource(item))
            .width(this.thumbSize)
            .height(this.thumbSize)
            .objectFit(ImageFit.Cover)
            .borderRadius(12)
            .opacity(0.85)
            .margin({ right: 8, bottom: 8 })
        }, (item: PendingImage) => `annotating-${item.id}`)
      }
      .width('100%')
      .onAreaChange((oldValue: Area, newValue: Area) => {
        this.updateThumbSize(Number(newValue.width));
      })
    }
    .width('100%')
    .padding(16)
    .collectorCard()
  }

  @Builder
  private ResultCard(): void {
    Column({ space: 16 }) {
      Row({ space: 12 }) {
        Stack() {
          SymbolGlyph($r('sys.symbol.checkmark_circle_fill'))
            .fontSize(24)
            .fontColor([Color.White])
        }
        .width(46)
        .height(46)
        .borderRadius(15)
        .backgroundColor(WaveColors.SUCCESS)
        Column({ space: 3 }) {
          Text(this.annotation ? '自动标注完成' : '上传完成')
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor(WaveColors.TEXT)
          Text(this.annotation ?
            `${this.annotation.annotated_count.toString()} 张图片 · 识别 ${this.annotation.annotation_total.toString()} 个目标 · 已写入数据集` :
            `${this.doneCount().toString()} 张图片已加入数据集`)
            .fontSize(12)
            .fontColor(WaveColors.TEXT_3)
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
      }
      .width('100%')
      if (this.annotation) {
        Row({ space: 10 }) {
          this.ResultStat(this.annotation.annotated_count.toString(), '标注图片')
          this.ResultStat(this.annotation.annotation_total.toString(), '识别目标')
          this.ResultStat(this.averageConfidence(), '平均置信度')
        }
        .width('100%')
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(this.annotation.images, (image: AutoAnnotateImage) => {
            Stack({ alignContent: Alignment.TopStart }) {
              Image(this.annotatedSource(image.image_id))
                .width(this.thumbSize)
                .height(this.thumbSize)
                .objectFit(ImageFit.Cover)
                .borderRadius(12)
              ForEach(this.thumbBoxes(image), (box: OverlayBox, index: number) => {
                Column()
                  .width(box.width)
                  .height(box.height)
                  .border({ width: 2, color: WaveColors.DETECTION, radius: 3 })
                  .position({ x: box.x, y: box.y })
              }, (box: OverlayBox, index: number) => `${image.image_id}-${index.toString()}`)
              Text(`${image.annotations.length.toString()} 个目标`)
                .fontSize(10)
                .fontColor(Color.White)
                .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                .borderRadius(8)
                .backgroundColor('#99170B4A')
                .position({ x: 6, y: this.thumbSize - 24 })
            }
            .width(this.thumbSize)
            .height(this.thumbSize)
            .clip(true)
            .borderRadius(12)
            .margin({ right: 8, bottom: 8 })
          }, (image: AutoAnnotateImage) => `result-${image.image_id}`)
        }
        .width('100%')
        .onAreaChange((oldValue: Area, newValue: Area) => {
          this.updateThumbSize(Number(newValue.width));
        })
      }
      Button('用新数据训练模型')
        .collectorPrimary()
        .width('100%')
        .onClick(() => {
          this.onStartTraining();
        })
      Button('继续采集')
        .collectorSoft()
        .width('100%')
        .onClick(() => {
          this.resetFlow();
        })
    }
    .width('100%')
    .padding(16)
    .collectorCard()
  }

  @Builder
  private ResultStat(value: string, label: string): void {
    Column({ space: 3 }) {
      Text(value)
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor(WaveColors.PRIMARY)
      Text(label)
        .fontSize(11)
        .fontColor(WaveColors.TEXT_3)
    }
    .layoutWeight(1)
    .padding({ top: 10, bottom: 10 })
    .borderRadius(14)
    .backgroundColor(WaveColors.PRIMARY_TINT)
  }

  @Builder
  private GalleryCard(): void {
    Column({ space: 12 }) {
      Row() {
        Text('数据集图片')
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(WaveColors.TEXT)
        Blank()
        if (this.loading) {
          LoadingProgress()
            .width(20)
            .height(20)
            .color(WaveColors.PRIMARY)
        } else {
          Text('刷新')
            .fontSize(13)
            .fontColor(WaveColors.PRIMARY)
            .onClick(() => {
              this.loadImages();
            })
        }
      }
      .width('100%')
      if (this.images.length === 0 && !this.loading) {
        Text('该数据集暂无可显示图片')
          .fontSize(13)
          .fontColor(WaveColors.TEXT_3)
          .padding({ top: 12, bottom: 12 })
      } else {
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(this.images, (item: DatasetImageSummary) => {
            Stack({ alignContent: Alignment.TopEnd }) {
              Image(this.imageSource(item.preview_url))
                .width(this.thumbSize)
                .height(this.thumbSize)
                .objectFit(ImageFit.Cover)
                .borderRadius(12)
              if (item.annotated) {
                Text('已标注')
                  .fontSize(10)
                  .fontColor(Color.White)
                  .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                  .borderRadius(8)
                  .backgroundColor('#B312B76A')
                  .margin(6)
              }
            }
            .width(this.thumbSize)
            .height(this.thumbSize)
            .margin({ right: 8, bottom: 8 })
          }, (item: DatasetImageSummary) => item.id)
        }
        .width('100%')
        .onAreaChange((oldValue: Area, newValue: Area) => {
          this.updateThumbSize(Number(newValue.width));
        })
      }
    }
    .width('100%')
    .padding(16)
    .collectorCard()
  }

  @Builder
  private PickerSheet(): void {
    Column({ space: 14 }) {
      Row() {
        Column({ space: 2 }) {
          Text('选择图片')
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor(WaveColors.TEXT)
          Text('相册 · 最近拍摄')
            .fontSize(12)
            .fontColor(WaveColors.TEXT_3)
        }
        .alignItems(HorizontalAlign.Start)
        Blank()
        Text(this.pickerSelection.length === DEMO_CAPTURE_KEYS.length ? '取消全选' : '全选')
          .fontSize(14)
          .fontColor(WaveColors.PRIMARY)
          .onClick(() => {
            this.pickerSelection = this.pickerSelection.length === DEMO_CAPTURE_KEYS.length ?
              [] : DEMO_CAPTURE_KEYS.slice();
          })
      }
      .width('100%')
      Grid() {
        ForEach(DEMO_CAPTURE_KEYS, (key: string) => {
          GridItem() {
            Stack({ alignContent: Alignment.TopEnd }) {
              Image(demoMedia(key))
                .width('100%')
                .height('100%')
                .objectFit(ImageFit.Cover)
                .borderRadius(10)
              Stack() {
                if (this.pickerSelection.includes(key)) {
                  Text((this.pickerSelection.indexOf(key) + 1).toString())
                    .fontSize(12)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(Color.White)
                }
              }
              .width(24)
              .height(24)
              .borderRadius(12)
              .backgroundColor(this.pickerSelection.includes(key) ? WaveColors.PRIMARY : '#66000000')
              .border({ width: 1.5, color: Color.White })
              .margin(6)
            }
            .width('100%')
            .aspectRatio(1)
            .border({
              width: this.pickerSelection.includes(key) ? 3 : 0,
              color: WaveColors.PRIMARY,
              radius: 12
            })
            .onClick(() => {
              this.togglePick(key);
            })
          }
        }, (key: string) => key)
      }
      .columnsTemplate('1fr 1fr 1fr')
      .columnsGap(8)
      .rowsGap(8)
      .layoutWeight(1)
      Button(this.pickerSelection.length > 0 ? `添加 ${this.pickerSelection.length.toString()} 张` : '请选择图片')
        .collectorPrimary()
        .width('100%')
        .enabled(this.pickerSelection.length > 0)
        .onClick(() => {
          this.confirmDemoPick();
        })
    }
    .width('100%')
    .height('100%')
    .padding({ left: 16, right: 16, top: 8, bottom: 24 })
  }

  // ---------------------------------------------------------------- 逻辑

  private updateThumbSize(width: number): void {
    if (width <= 0) {
      return;
    }
    const size: number = Math.floor((width - 26) / 3);
    if (size > 40 && Math.abs(size - this.thumbSize) > 1) {
      this.thumbSize = size;
    }
  }

  private projectNameForDataset(): string {
    const dataset: DatasetSummary | undefined = this.datasets.find((item: DatasetSummary) =>
      item.id === this.selectedDatasetId);
    const project: ProjectSummary | undefined = this.projects.find((item: ProjectSummary) =>
      item.id === (dataset?.wave_project_id ?? -1));
    return project ? `所属项目：${project.name}` : '';
  }

  private imageSource(url: string): ResourceStr {
    if (url.startsWith('demo://')) {
      return demoMedia(url.substring(7));
    }
    return this.service.previewUrl(url);
  }

  private pendingSource(item: PendingImage): ResourceStr {
    if (item.key.length > 0) {
      return demoMedia(item.key);
    }
    return item.uri;
  }

  private annotatedSource(imageId: string): ResourceStr {
    const item: PendingImage | undefined = this.pending.find((entry: PendingImage) => entry.imageId === imageId);
    return item ? this.pendingSource(item) : '';
  }

  private thumbBoxes(image: AutoAnnotateImage): Array<OverlayBox> {
    const predictions: Array<InferencePrediction> = image.annotations.map((box: AutoAnnotateBox) => {
      const prediction: InferencePrediction = {
        class_id: 0,
        class_name: box.class,
        confidence: box.confidence,
        bbox: { x: box.x, y: box.y, width: box.w, height: box.h }
      };
      return prediction;
    });
    const mapped: Array<OverlayBox> = OverlayMapper.cover(predictions, image.width, image.height,
      this.thumbSize, this.thumbSize);
    return mapped.map((box: OverlayBox) => {
      const minimum: number = 16;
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

  private averageConfidence(): string {
    if (!this.annotation) {
      return '--';
    }
    let total: number = 0;
    let count: number = 0;
    this.annotation.images.forEach((image: AutoAnnotateImage) => {
      image.annotations.forEach((box: AutoAnnotateBox) => {
        total += box.confidence;
        count += 1;
      });
    });
    return count > 0 ? `${(total / count * 100).toFixed(1)}%` : '--';
  }

  private doneCount(): number {
    return this.pending.filter((item: PendingImage) => item.status === 'done').length;
  }

  private totalBytes(): number {
    let total: number = 0;
    this.pending.forEach((item: PendingImage) => {
      total += item.bytes;
    });
    return total;
  }

  private uploadPercent(): number {
    return this.pending.length > 0 ? this.doneCount() / this.pending.length * 100 : 0;
  }

  private formatKb(bytes: number): string {
    if (bytes >= 1024 * 1024) {
      return `${(bytes / 1024 / 1024).toFixed(1)} MB`;
    }
    return `${(bytes / 1024).toFixed(0)} KB`;
  }

  private resetFlow(): void {
    this.pending = [];
    this.buffers.clear();
    this.annotation = null;
    this.phase = 'idle';
    this.errorMessage = '';
    this.stopShimmer();
  }

  private async loadImages(): Promise<void> {
    if (this.selectedDatasetId.length === 0 || this.token.length === 0) {
      this.images = [];
      return;
    }
    this.loading = true;
    try {
      const data: DatasetBrowseData = await this.service.browse(this.selectedDatasetId, this.token);
      this.images = data.images;
      this.datasetTotal = data.pagination.total;
    } catch (error) {
      this.errorMessage = this.errorText(error, '数据集图片加载失败');
    } finally {
      this.loading = false;
    }
  }

  private chooseImages(): void {
    this.errorMessage = '';
    if (DEMO_BUILD) {
      this.pickerSelection = DEMO_CAPTURE_KEYS.slice();
      this.pickerVisible = true;
      return;
    }
    this.chooseFromSystemPicker();
  }

  private togglePick(key: string): void {
    if (this.pickerSelection.includes(key)) {
      this.pickerSelection = this.pickerSelection.filter((item: string) => item !== key);
    } else if (this.pickerSelection.length < 9) {
      this.pickerSelection = this.pickerSelection.concat([key]);
    }
  }

  private confirmDemoPick(): void {
    this.pending = this.pickerSelection.map((key: string, index: number) => {
      const image: DemoImage | null = demoImage(key);
      const item: PendingImage = {
        id: `pick-${index.toString()}-${key}`,
        uri: '',
        key: key,
        bytes: image ? Math.round(image.width * image.height * 0.19) : 180000,
        status: 'ready',
        imageId: ''
      };
      return item;
    });
    this.pickerVisible = false;
    this.phase = 'picked';
  }

  private async chooseFromSystemPicker(): Promise<void> {
    try {
      const picker: photoAccessHelper.PhotoViewPicker = new photoAccessHelper.PhotoViewPicker();
      const options: photoAccessHelper.PhotoSelectOptions = new photoAccessHelper.PhotoSelectOptions();
      options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
      options.maxSelectNumber = 9;
      const result: photoAccessHelper.PhotoSelectResult = await picker.select(options);
      if (result.photoUris.length === 0) {
        return;
      }
      const items: Array<PendingImage> = [];
      for (let index = 0; index < result.photoUris.length; index++) {
        const uri: string = result.photoUris[index];
        const file: fileIo.File = fileIo.openSync(uri, fileIo.OpenMode.READ_ONLY);
        try {
          const stat: fileIo.Stat = fileIo.statSync(file.fd);
          if (stat.size <= 0 || stat.size > 20 * 1024 * 1024) {
            continue;
          }
          const source: ArrayBuffer = new ArrayBuffer(stat.size);
          fileIo.readSync(file.fd, source);
          const compressed: CompressedFrame = await this.compressor.jpeg(source, 1920, 85);
          const id: string = `pick-${index.toString()}-${Date.now().toString()}`;
          this.buffers.set(id, compressed.data);
          items.push({
            id: id,
            uri: uri,
            key: '',
            bytes: compressed.data.byteLength,
            status: 'ready',
            imageId: ''
          });
        } finally {
          fileIo.closeSync(file);
        }
      }
      if (items.length === 0) {
        this.errorMessage = '请选择 20 MB 以内的有效图片';
        return;
      }
      this.pending = items;
      this.phase = 'picked';
    } catch (error) {
      this.errorMessage = this.errorText(error, '图片选择失败');
    }
  }

  private setPendingStatus(id: string, status: string, imageId: string): void {
    this.pending = this.pending.map((item: PendingImage) => {
      if (item.id !== id) {
        return item;
      }
      const updated: PendingImage = {
        id: item.id,
        uri: item.uri,
        key: item.key,
        bytes: item.bytes,
        status: status,
        imageId: imageId.length > 0 ? imageId : item.imageId
      };
      return updated;
    });
  }

  private async uploadAll(): Promise<void> {
    if (this.selectedDatasetId.length === 0 || this.pending.length === 0) {
      return;
    }
    this.phase = 'uploading';
    this.errorMessage = '';
    const queue: Array<PendingImage> = this.pending.slice();
    for (let index = 0; index < queue.length; index++) {
      const item: PendingImage = queue[index];
      this.setPendingStatus(item.id, 'uploading', '');
      try {
        // DemoCloud uses the filename only and never sends this buffer to the network.
        const jpeg: ArrayBuffer | undefined = DEMO_BUILD ? new ArrayBuffer(1) : this.buffers.get(item.id);
        if (!jpeg || jpeg.byteLength === 0) {
          throw new Error('图片缓存已失效，请重新选择图片');
        }
        const filename: string = item.key.length > 0 ?
          `IMG_${Date.now().toString()}_${item.key}.jpg` : `wave-dataset-${Date.now().toString()}.jpg`;
        const uploaded: DatasetUploadData = await this.service.upload(
          this.selectedDatasetId, jpeg, filename, this.token);
        this.setPendingStatus(item.id, 'done', uploaded.image_id);
      } catch (error) {
        this.setPendingStatus(item.id, 'failed', '');
        this.errorMessage = this.errorText(error, '部分图片上传失败');
      }
    }
    this.buffers.clear();
    this.onDataChanged();
    const uploadedIds: Array<string> = this.pending
      .filter((item: PendingImage) => item.status === 'done')
      .map((item: PendingImage) => item.imageId);
    if (uploadedIds.length === 0) {
      this.phase = 'picked';
      return;
    }
    await this.annotate(uploadedIds);
  }

  private async annotate(imageIds: Array<string>): Promise<void> {
    const dataset: DatasetSummary | undefined = this.datasets.find((item: DatasetSummary) =>
      item.id === this.selectedDatasetId);
    const project: ProjectSummary | undefined = this.projects.find((item: ProjectSummary) =>
      item.id === (dataset?.wave_project_id ?? -1));
    if (!project || this.workspaceSlug.length === 0) {
      this.phase = 'done';
      await this.loadImages();
      return;
    }
    this.phase = 'annotating';
    this.startShimmer();
    try {
      this.annotation = await this.service.autoAnnotate(this.workspaceSlug, project.slug, imageIds, this.token);
    } catch (error) {
      this.annotation = null;
      this.errorMessage = `图片已上传；${this.errorText(error, '自动标注暂不可用')}`;
    } finally {
      this.stopShimmer();
      this.phase = 'done';
      this.onDataChanged();
      await this.loadImages();
    }
  }

  private startShimmer(): void {
    this.stopShimmer();
    this.shimmerOffset = -40;
    this.shimmerTimer = setInterval(() => {
      this.shimmerOffset = this.shimmerOffset >= 180 ? -40 : this.shimmerOffset + 8;
    }, 40);
  }

  private stopShimmer(): void {
    if (this.shimmerTimer >= 0) {
      clearInterval(this.shimmerTimer);
      this.shimmerTimer = -1;
    }
  }

  private errorText(error: Error | Object, fallback: string): string {
    if (error instanceof Error && error.message.length > 0) {
      return error.message;
    }
    return fallback;
  }
}
