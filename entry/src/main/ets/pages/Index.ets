import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { image } from '@kit.ImageKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { http } from '@kit.NetworkKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { common } from '@kit.AbilityKit';
import { promptAction, router } from '@kit.ArkUI';

const TAG = 'WAVE_CAMERA';

// ── WAVE-cloud Design Tokens (matches frontend) ──
const WAVE_COLORS = {
  brand: '#6706CE',
  brandLight: '#D0BCFF',
  surfaceLowest: '#141218',
  surfaceLow: '#1D1B20',
  surface: '#211F26',
  surfaceHigh: '#2B2930',
  text: '#E6E0E9',
  textMuted: '#CAC4D0',
  textDim: '#938F99',
  outline: '#49454F',
  danger: '#F2B8B5',
  success: '#A5D6A7',
  warning: '#FFCC80',
};

const DEFAULT_SERVER_URL = 'http://10.0.2.2:8000'; // emulator → host

// Preference keys
const PREF_SERVER_URL = 'wave_server_url';
const PREF_DATASET_ID = 'wave_dataset_id';
const PREF_AUTH_TOKEN = 'wave_auth_token';
const PREF_USERNAME   = 'wave_username';

// ── Data types ──
interface DatasetInfo {
  id: string;
  name: string;
  image_count: number;
  updated_at: string;
}

interface DatasetImageInfo {
  id: string;
  filename: string;
  presign_url: string;
  thumbnail_url: string;
}

@Entry
@Component
struct Index {
  // Auth / connection
  @State authToken: string = '';
  @State userName: string = '';
  @State serverUrl: string = DEFAULT_SERVER_URL;
  @State isAuthenticated: boolean = false;

  // Datasets from cloud
  @State datasets: DatasetInfo[] = [];
  @State currentDatasetId: string = '';
  @State currentImages: DatasetImageInfo[] = [];
  @State isLoadingDatasets: boolean = false;

  // Camera
  @State capturedImage: PixelMap | null = null;
  @State imagePath: string = '';
  @State cameraActive: boolean = false;

  // Upload
  @State uploadState: string = '';  // '' | 'uploading' | 'success' | 'error'
  @State uploadMessage: string = '';

  private context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;

  aboutToAppear(): void {
    this.loadPreferences();
    this.checkAuth();
  }

  async loadPreferences(): Promise<void> {
    try {
      let prefs = await this.context.getPreferences('wave_preferences');
      this.serverUrl = await prefs.get(PREF_SERVER_URL, DEFAULT_SERVER_URL) as string;
      this.currentDatasetId = await prefs.get(PREF_DATASET_ID, '') as string;
      this.authToken = await prefs.get(PREF_AUTH_TOKEN, '') as string;
      this.userName = await prefs.get(PREF_USERNAME, '') as string;
    } catch (e) {
      hilog.warn(0x0000, TAG, 'preferences load: %{public}s', JSON.stringify(e));
    }
  }

  async checkAuth(): Promise<void> {
    if (!this.authToken) return;

    let res = await this.apiGet('/auth/me');
    if (res.ok) {
      this.isAuthenticated = true;
      this.userName = res.data?.['data']?.['display_name'] ?? res.data?.['data']?.['username'] ?? '';
      await this.loadDatasets();
    } else {
      this.isAuthenticated = false;
    }
  }

  // ── API helpers ────────────────────────────────
  async apiGet(path: string): Promise<ResponseResult> {
    try {
      let req = http.createHttp();
      let resp = await req.request(`${this.serverUrl}/api${path}`, {
        method: http.RequestMethod.GET,
        header: { 'Authorization': `Bearer ${this.authToken}` },
        expectDataType: http.HttpDataType.OBJECT,
        connectTimeout: 8000,
        readTimeout: 15000,
      });
      req.destroy();
      return { ok: resp.responseCode === 200, status: resp.responseCode, data: resp.result };
    } catch (e) {
      hilog.error(0x0000, TAG, 'GET %{public}s error: %{public}s', path, JSON.stringify(e));
      return { ok: false, status: 0, data: {} };
    }
  }

  async apiPostMultipart(path: string, filePath: string): Promise<ResponseResult> {
    try {
      let buf = await this.readFileAsArrayBuffer(filePath);
      let req = http.createHttp();
      let resp = await req.request(`${this.serverUrl}/api${path}`, {
        method: http.RequestMethod.POST,
        header: {
          'Authorization': `Bearer ${this.authToken}`,
          'Content-Type': 'multipart/form-data',
        },
        multiFormDataList: [{
          name: 'file',
          remoteFileName: `camera_${Date.now()}.jpg`,
          type: 'image/jpeg',
          data: buf,
        }],
        expectDataType: http.HttpDataType.OBJECT,
        connectTimeout: 10000,
        readTimeout: 30000,
      });
      req.destroy();
      return { ok: resp.responseCode === 200, status: resp.responseCode, data: resp.result };
    } catch (e) {
      hilog.error(0x0000, TAG, 'POST %{public}s error: %{public}s', path, JSON.stringify(e));
      return { ok: false, status: 0, data: {} };
    }
  }

  // ── Datasets ───────────────────────────────────
  async loadDatasets(): Promise<void> {
    this.isLoadingDatasets = true;
    let res = await this.apiGet('/datasets');
    if (res.ok && res.data?.['ok']) {
      this.datasets = (res.data?.['data'] ?? []) as DatasetInfo[];
      if (this.datasets.length > 0) {
        let found = this.datasets.find(d => d.id === this.currentDatasetId);
        if (!found) this.currentDatasetId = this.datasets[0].id;
        await this.loadImages();
      }
    }
    this.isLoadingDatasets = false;
  }

  async loadImages(): Promise<void> {
    if (!this.currentDatasetId) return;
    let res = await this.apiGet(`/datasets/${this.currentDatasetId}/browse?page_size=30`);
    if (res.ok && res.data?.['ok']) {
      this.currentImages = (res.data?.['data']?.['images'] ?? []) as DatasetImageInfo[];
    }
  }

  async onDatasetChange(datasetId: string): Promise<void> {
    this.currentDatasetId = datasetId;
    let prefs = await this.context.getPreferences('wave_preferences');
    await prefs.put(PREF_DATASET_ID, datasetId);
    await prefs.flush();
    this.capturedImage = null;
    this.imagePath = '';
    await this.loadImages();
  }

  // ── Camera ─────────────────────────────────────
  async takePhoto(): Promise<void> {
    try {
      let picker = new photoAccessHelper.PhotoViewPicker();
      let opts = new photoAccessHelper.PhotoSelectOptions();
      opts.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
      opts.maxSelectNumber = 1;

      let uris = await picker.select(opts);
      if (!uris || uris.length === 0) return;

      let uri = uris[0];
      hilog.info(0x0000, TAG, 'Photo URI: %{public}s', uri);

      let file = fs.openSync(uri, fs.OpenMode.READ_ONLY);
      let stats = fs.statSync(uri);
      let buf = new ArrayBuffer(stats.size);
      fs.readSync(file.fd, buf);
      fs.closeSync(file);

      // Decode for display
      let src = image.createImageSource(buf);
      let pm = await src.createPixelMap({
        desiredSize: { width: 1080, height: 1920 },
        desiredPixelFormat: image.PixelMapFormat.RGBA_8888,
      });
      src.release((e: BusinessError) => { if (e) hilog.error(0x0000, TAG, 'release: %{public}s', JSON.stringify(e)); });

      this.capturedImage = pm;

      // Save temp file for upload
      let tempPath = `${this.context.tempDir}/wave_${Date.now()}.jpg`;
      let wf = fs.openSync(tempPath, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
      fs.writeSync(wf.fd, buf);
      fs.closeSync(wf);
      this.imagePath = tempPath;

    } catch (err) {
      hilog.error(0x0000, TAG, 'takePhoto: %{public}s', JSON.stringify(err));
      promptAction.showToast({ message: 'Camera error' });
    }
  }

  // ── Upload ─────────────────────────────────────
  async uploadPhoto(): Promise<void> {
    if (!this.imagePath || !this.capturedImage || !this.currentDatasetId) {
      promptAction.showToast({ message: 'Take a photo first' });
      return;
    }

    this.uploadState = 'uploading';
    this.uploadMessage = 'Uploading...';

    let res = await this.apiPostMultipart(
      `/datasets/${this.currentDatasetId}/images`,
      this.imagePath
    );

    if (res.ok && res.data?.['ok']) {
      let id = res.data?.['data']?.['image_id'] ?? '';
      this.uploadState = 'success';
      this.uploadMessage = `Sent! Image #${id}`;
      this.capturedImage = null;
      this.imagePath = '';
      await this.loadImages();
      promptAction.showToast({ message: 'Photo sent to WAVE-cloud!' });
    } else {
      this.uploadState = 'error';
      this.uploadMessage = res.data?.['error'] ?? 'Upload failed';
      promptAction.showToast({ message: 'Upload failed' });
    }

    setTimeout(() => { this.uploadState = ''; }, 4000);
  }

  // ── Helpers ────────────────────────────────────
  private async readFileAsArrayBuffer(filePath: string): Promise<ArrayBuffer> {
    let file = fs.openSync(filePath, fs.OpenMode.READ_ONLY);
    let stats = fs.statSync(filePath);
    let buf = new ArrayBuffer(stats.size);
    fs.readSync(file.fd, buf);
    fs.closeSync(file);
    return buf;
  }

  // ── Build ──────────────────────────────────────
  build() {
    if (!this.isAuthenticated) {
      return this.buildAuthPrompt();
    }
    return this.buildMain();
  }

  buildAuthPrompt() {
    Column() {
      Column() {
        Text('WAVE')
          .fontSize(36).fontWeight(FontWeight.Bold).fontColor(WAVE_COLORS.brandLight)
        Text('Camera & Cloud')
          .fontSize(14).fontColor(WAVE_COLORS.textMuted).margin({ top: 8 })
        Text('Set your server URL and JWT token in Settings to connect to WAVE-cloud.')
          .fontSize(13).fontColor(WAVE_COLORS.textDim).textAlign(TextAlign.Center)
          .margin({ top: 16 }).padding({ left: 32, right: 32 })
      }
      .width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)

      Button('Settings')
        .width('70%').height(48).fontSize(16)
        .backgroundColor(WAVE_COLORS.brand).fontColor(Color.White)
        .borderRadius(24)
        .onClick(() => router.pushUrl({ url: 'pages/Settings' }))
        .margin({ bottom: 48 })
    }
    .width('100%').height('100%').backgroundColor(WAVE_COLORS.surfaceLowest)
  }

  buildMain() {
    Column() {
      // ── Topbar ──
      Row() {
        Text() { Span('WAVE').fontColor(WAVE_COLORS.brandLight).fontWeight(FontWeight.Bold); Span(' Camera') }
          .fontSize(18).fontColor(WAVE_COLORS.text)
        Blank()
        Button(this.userName)
          .fontSize(13).fontColor(WAVE_COLORS.brandLight)
          .backgroundColor('transparent')
          .onClick(() => router.pushUrl({ url: 'pages/Settings' }))
      }
      .width('100%').height(56).padding({ left: 16, right: 16 })
      .backgroundColor(WAVE_COLORS.surfaceLow)

      Divider().color(WAVE_COLORS.outline).width('100%')

      // ── Dataset selector ──
      if (this.datasets.length > 0) {
        Row() {
          Text('Dataset:').fontSize(13).fontColor(WAVE_COLORS.textMuted).width(60)
          Select(this.datasets.map(d => ({ value: d.id, label: `${d.name} (${d.image_count})` })))
            .layoutWeight(1)
            .height(36)
            .fontSize(14)
            .fontColor(WAVE_COLORS.text)
            .backgroundColor(WAVE_COLORS.surfaceHigh)
            .value(this.currentDatasetId)
            .onChange((value: string) => { this.onDatasetChange(value); })
        }
        .width('100%').padding({ left: 16, right: 16, top: 8, bottom: 8 })
      }

      // ── Camera preview area ──
      Stack() {
        if (this.capturedImage) {
          Image(this.capturedImage)
            .width('100%').height('100%').objectFit(ImageFit.Contain)
        } else {
          Column() {
            Text('📷').fontSize(40).opacity(0.3)
            Text('Tap "Take Photo" to capture')
              .fontSize(14).fontColor(WAVE_COLORS.textDim).margin({ top: 8 })
          }
          .width('100%').height('100%').justifyContent(FlexAlign.Center)
          .backgroundColor(WAVE_COLORS.surfaceLow)
          .border({ width: 2, color: WAVE_COLORS.outline, style: BorderStyle.Dashed })
          .borderRadius(16)
        }
      }
      .width('100%').height(200).padding(12)

      // ── Upload status ──
      if (this.uploadState) {
        Row() {
          if (this.uploadState === 'uploading') LoadingProgress().width(16).height(16)
          Text(this.uploadMessage)
            .fontSize(13)
            .fontColor(this.uploadState === 'success' ? WAVE_COLORS.success :
                       this.uploadState === 'error' ? WAVE_COLORS.danger : WAVE_COLORS.warning)
        }
        .width('100%').justifyContent(FlexAlign.Center).padding({ top: 4, bottom: 4 })
      }

      // ── Action buttons ──
      Row() {
        if (this.capturedImage) {
          Button('Discard')
            .width('30%').height(44).fontSize(14)
            .backgroundColor(WAVE_COLORS.surfaceHigh).fontColor(WAVE_COLORS.text)
            .borderRadius(22)
            .onClick(() => { this.capturedImage = null; this.imagePath = ''; })
        }
        Button(this.capturedImage ? 'Send to Cloud ↑' : 'Take Photo')
          .width(this.capturedImage ? '55%' : '80%').height(44).fontSize(15)
          .backgroundColor(this.capturedImage ? WAVE_COLORS.brand : WAVE_COLORS.surfaceHigh)
          .fontColor(this.capturedImage ? Color.White : WAVE_COLORS.textMuted)
          .borderRadius(22)
          .onClick(() => { if (this.capturedImage) this.uploadPhoto(); else this.takePhoto(); })
      }
      .width('100%').justifyContent(FlexAlign.SpaceEvenly).padding({ top: 8, bottom: 8 })

      Divider().color(WAVE_COLORS.outline).width('100%')

      // ── Image grid ──
      if (this.currentImages.length > 0) {
        Grid() {
          ForEach(this.currentImages, (img: DatasetImageInfo) => {
            GridItem() {
              Image(img.thumbnail_url || img.presign_url || '')
                .width('100%').aspectRatio(1).objectFit(ImageFit.Cover)
                .borderRadius(8)
            }
          })
        }
        .columnsTemplate('1fr 1fr 1fr')
        .columnsGap(6).rowsGap(6)
        .padding(12)
        .layoutWeight(1)
      } else {
        Column() {
          Text('🖼').fontSize(32).opacity(0.3)
          Text('No images yet').fontSize(14).fontColor(WAVE_COLORS.textDim)
          Text('Capture and send your first photo!').fontSize(12).fontColor(WAVE_COLORS.textDim)
        }
        .width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
      }
    }
    .width('100%').height('100%').backgroundColor(WAVE_COLORS.surfaceLowest)
  }
}

// ── Types ──
interface ResponseResult {
  ok: boolean;
  status: number;
  data: object | undefined;
}
