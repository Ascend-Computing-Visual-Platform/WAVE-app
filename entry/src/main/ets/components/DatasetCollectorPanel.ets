import { fileIo } from '@kit.CoreFileKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { CompressedFrame, FrameCompressor } from '../camera/FrameCompressor';
import { DEFAULT_DEV_API_ADDRESS } from '../config/MobileConfig';
import { DatasetSummary } from '../models/ConsoleModels';
import { DatasetBrowseData, DatasetImageSummary, DatasetUploadData } from '../models/DatasetCollectionModels';
import { ApiClient } from '../services/ApiClient';
import { DatasetCollectionService } from '../services/DatasetCollectionService';

@Component
export struct DatasetCollectorPanel {
  @Prop apiAddress: string = '';
  @Prop token: string = '';
  @Prop datasets: Array<DatasetSummary> = [];
  @Prop initialDatasetId: string = '';
  onUnauthorized: () => void = () => {
  };

  private readonly client: ApiClient = new ApiClient(DEFAULT_DEV_API_ADDRESS);
  private readonly service: DatasetCollectionService = new DatasetCollectionService(this.client);
  private readonly compressor: FrameCompressor = new FrameCompressor();
  private selectedJpeg: ArrayBuffer | null = null;

  @State private selectedDatasetId: string = '';
  @State private images: Array<DatasetImageSummary> = [];
  @State private selectedUri: string = '';
  @State private selectedBytes: number = 0;
  @State private loading: boolean = false;
  @State private uploading: boolean = false;
  @State private infoMessage: string = '';
  @State private errorMessage: string = '';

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
    this.selectedJpeg = null;
  }

  build(): void {
    NavDestination() {
      Scroll() {
        Column({ space: 14 }) {
          Row() {
            Column({ space: 3 }) {
              Text('数据集图片采集')
                .fontSize(20)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary'))
              Text('系统图片选择器 → JPEG 压缩 → 用户可写数据集')
                .fontSize(11)
                .fontColor($r('app.color.text_muted'))
            }
            .alignItems(HorizontalAlign.Start)
            Blank()
            if (this.loading) {
              LoadingProgress()
                .width(22)
                .height(22)
                .color($r('app.color.brand_primary'))
            }
          }
          .width('100%')

          if (this.datasets.length === 0) {
            this.EmptyCard('当前账号没有可读数据集。')
          } else {
            Text('目标数据集')
              .width('100%')
              .fontSize(12)
              .fontColor($r('app.color.text_muted'))
            Select(this.datasets.map((dataset: DatasetSummary): SelectOption => {
              return { value: `${dataset.name} (${dataset.image_count.toString()})` };
            }))
              .width('100%')
              .selected(this.selectedDatasetIndex())
              .onSelect((index: number, value: string) => {
                this.selectedDatasetId = this.datasets[index].id;
                this.clearSelection();
                this.loadImages();
              })

            if (this.selectedUri.length > 0) {
              Image(this.selectedUri)
                .width('100%')
                .height(240)
                .objectFit(ImageFit.Contain)
                .backgroundColor('#0F172A')
                .borderRadius(14)
              Text(`已转换为 JPEG · ${(this.selectedBytes / 1024).toFixed(1)} KB`)
                .fontSize(11)
                .fontColor($r('app.color.text_muted'))
              Row({ space: 10 }) {
                Button('放弃')
                  .layoutWeight(1)
                  .height(42)
                  .backgroundColor('#64748B')
                  .borderRadius(21)
                  .onClick(() => {
                    this.clearSelection();
                  })
                Button(this.uploading ? '上传中…' : '上传到数据集')
                  .layoutWeight(2)
                  .height(42)
                  .enabled(!this.uploading)
                  .backgroundColor($r('app.color.brand_primary'))
                  .borderRadius(21)
                  .onClick(() => {
                    this.uploadSelected();
                  })
              }
              .width('100%')
            } else {
              Button('选择一张图片')
                .width('100%')
                .height(46)
                .enabled(!this.uploading)
                .backgroundColor($r('app.color.brand_primary'))
                .borderRadius(23)
                .onClick(() => {
                  this.chooseImage();
                })
            }

            Text('用途说明：所选图片会在本机内存中转换为最长边不超过 1920 的 JPEG，仅在确认后上传到选定数据集；客户端不保存新的相册副本。')
              .fontSize(10)
              .fontColor('#92400E')

            if (this.infoMessage.length > 0) {
              Text(this.infoMessage)
                .width('100%')
                .fontSize(11)
                .fontColor('#166534')
            }
            if (this.errorMessage.length > 0) {
              Text(this.errorMessage)
                .width('100%')
                .fontSize(11)
                .fontColor('#B91C1C')
            }

            Row() {
              Text(`最近图片 · ${this.images.length.toString()}`)
                .fontSize(16)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_primary'))
              Blank()
              Button('刷新')
                .height(32)
                .fontSize(11)
                .backgroundColor('#475569')
                .borderRadius(16)
                .onClick(() => {
                  this.loadImages();
                })
            }
            .width('100%')
            if (this.images.length === 0 && !this.loading) {
              this.EmptyCard('该数据集暂无可显示图片。')
            } else {
              Flex({ wrap: FlexWrap.Wrap }) {
                ForEach(this.images, (item: DatasetImageSummary) => {
                  Column({ space: 4 }) {
                    Image(this.service.previewUrl(item.preview_url))
                      .width('100%')
                      .aspectRatio(1)
                      .objectFit(ImageFit.Cover)
                      .borderRadius(8)
                    Text(item.filename)
                      .fontSize(9)
                      .fontColor($r('app.color.text_muted'))
                      .maxLines(1)
                  }
                  .width('31%')
                  .margin(3)
                }, (item: DatasetImageSummary) => item.id)
              }
              .width('100%')
            }
          }
        }
        .width('100%')
        .padding(16)
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.page_background'))
    }
    .title('数据集图片采集')
    .hideTitleBar(false)
    .onBackPressed((): boolean => {
      this.client.cancelAll();
      return false;
    })
  }

  @Builder
  private EmptyCard(message: string): void {
    Text(message)
      .width('100%')
      .fontSize(12)
      .fontColor($r('app.color.text_muted'))
      .padding(18)
      .backgroundColor($r('app.color.surface_background'))
      .borderRadius(12)
  }

  private selectedDatasetIndex(): number {
    const index: number = this.datasets.findIndex((dataset: DatasetSummary) =>
      dataset.id === this.selectedDatasetId);
    return index >= 0 ? index : 0;
  }

  private async loadImages(): Promise<void> {
    if (this.selectedDatasetId.length === 0 || this.token.length === 0) {
      this.images = [];
      return;
    }
    this.loading = true;
    this.errorMessage = '';
    try {
      const data: DatasetBrowseData = await this.service.browse(this.selectedDatasetId, this.token);
      this.images = data.images;
    } catch (error) {
      this.errorMessage = this.errorText(error, '数据集图片加载失败');
    } finally {
      this.loading = false;
    }
  }

  private async chooseImage(): Promise<void> {
    this.errorMessage = '';
    this.infoMessage = '';
    try {
      const picker: photoAccessHelper.PhotoViewPicker = new photoAccessHelper.PhotoViewPicker();
      const options: photoAccessHelper.PhotoSelectOptions = new photoAccessHelper.PhotoSelectOptions();
      options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
      options.maxSelectNumber = 1;
      const result: photoAccessHelper.PhotoSelectResult = await picker.select(options);
      if (result.photoUris.length === 0) {
        return;
      }
      const uri: string = result.photoUris[0];
      const file: fileIo.File = fileIo.openSync(uri, fileIo.OpenMode.READ_ONLY);
      try {
        const stat: fileIo.Stat = fileIo.statSync(uri);
        if (stat.size <= 0 || stat.size > 20 * 1024 * 1024) {
          throw new Error('请选择 20 MB 以内的有效图片');
        }
        const source: ArrayBuffer = new ArrayBuffer(stat.size);
        fileIo.readSync(file.fd, source);
        const compressed: CompressedFrame = await this.compressor.jpeg(source, 1920, 85);
        this.selectedJpeg = compressed.data;
        this.selectedBytes = compressed.data.byteLength;
        this.selectedUri = uri;
      } finally {
        fileIo.closeSync(file);
      }
    } catch (error) {
      this.clearSelection();
      this.errorMessage = this.errorText(error, '图片选择失败');
    }
  }

  private async uploadSelected(): Promise<void> {
    if (!this.selectedJpeg || this.selectedDatasetId.length === 0) {
      return;
    }
    this.uploading = true;
    this.errorMessage = '';
    this.infoMessage = '';
    try {
      const filename: string = `wave-dataset-${Date.now().toString()}.jpg`;
      const uploaded: DatasetUploadData = await this.service.upload(
        this.selectedDatasetId, this.selectedJpeg, filename, this.token);
      this.infoMessage = `上传成功 · 图片 ${uploaded.image_id} · 标注任务 ${uploaded.task_id}`;
      this.clearSelection(false);
      await this.loadImages();
    } catch (error) {
      this.errorMessage = this.errorText(error, '图片上传失败');
    } finally {
      this.uploading = false;
    }
  }

  private clearSelection(clearMessages: boolean = true): void {
    this.selectedJpeg = null;
    this.selectedUri = '';
    this.selectedBytes = 0;
    if (clearMessages) {
      this.infoMessage = '';
      this.errorMessage = '';
    }
  }

  private errorText(error: Error | Object, fallback: string): string {
    if (error instanceof Error && error.message.length > 0) {
      return error.message;
    }
    return fallback;
  }
}
