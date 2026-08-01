import { camera } from '@kit.CameraKit';
import { image } from '@kit.ImageKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { http } from '@kit.NetworkKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { common } from '@kit.AbilityKit';
import { promptAction } from '@kit.ArkUI';

const TAG = 'WAVE_CAMERA';

// Default cloud endpoint — configurable via Settings page
const DEFAULT_SERVER_URL = 'http://10.0.2.2:8000'; // Android emulator host loopback
const DEFAULT_DATASET_ID = 'wave-camera-uploads';

// Storage keys for preferences
const PREF_SERVER_URL = 'wave_server_url';
const PREF_DATASET_ID = 'wave_dataset_id';
const PREF_AUTH_TOKEN = 'wave_auth_token';

@Entry
@Component
struct Index {
  @State message: string = 'Ready';
  @State capturedImage: PixelMap | null = null;
  @State imagePath: string = '';
  @State isUploading: boolean = false;
  @State serverUrl: string = DEFAULT_SERVER_URL;
  @State datasetId: string = DEFAULT_DATASET_ID;
  @State authToken: string = '';

  private cameraManager: camera.CameraManager | null = null;
  private cameraInput: camera.CameraInput | null = null;
  private previewOutput: camera.PreviewOutput | null = null;
  private photoOutput: camera.PhotoOutput | null = null;
  private cameraSession: camera.Session | null = null;
  private context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;

  aboutToAppear(): void {
    this.loadPreferences();
  }

  async loadPreferences(): Promise<void> {
    try {
      let prefs = await this.context.getPreferences('wave_preferences');
      this.serverUrl = await prefs.get(PREF_SERVER_URL, DEFAULT_SERVER_URL) as string;
      this.datasetId = await prefs.get(PREF_DATASET_ID, DEFAULT_DATASET_ID) as string;
      this.authToken = await prefs.get(PREF_AUTH_TOKEN, '') as string;
    } catch (e) {
      hilog.warn(0x0000, TAG, 'Failed to load preferences: %{public}s', JSON.stringify(e));
    }
  }

  build() {
    Column() {
      // Header
      Row() {
        Text('WAVE Camera')
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
          .fontColor(Color.White)
      }
      .width('100%')
      .height(56)
      .backgroundColor('#1A1A2E')
      .justifyContent(FlexAlign.Center)

      // Camera preview / captured image area
      Stack() {
        if (this.capturedImage) {
          Image(this.capturedImage)
            .width('100%')
            .height('100%')
            .objectFit(ImageFit.Contain)
        } else {
          // Placeholder for camera preview
          // XComponent would go here once camera session is started
          Column() {
            Text('Camera Preview')
              .fontSize(18)
              .fontColor('#999')
            Text('Tap "Take Photo" to capture')
              .fontSize(14)
              .fontColor('#666')
              .margin({ top: 8 })
          }
          .width('100%')
          .height('100%')
          .justifyContent(FlexAlign.Center)
          .backgroundColor('#0D0D1A')
          .border({ width: 2, color: '#333', style: BorderStyle.Dashed })
          .borderRadius(12)
        }
      }
      .width('100%')
      .height(0)
      .layoutWeight(1)
      .padding(16)

      // Status
      Text(this.message)
        .fontSize(14)
        .fontColor(this.isUploading ? '#FFD700' : '#888')
        .padding({ top: 8, bottom: 4 })
        .width('100%')
        .textAlign(TextAlign.Center)

      // Action buttons
      Row() {
        // Take Photo button
        Button() {
          Text($r('app.string.take_photo'))
            .fontSize(18)
            .fontColor(Color.White)
        }
        .width('45%')
        .height(52)
        .backgroundColor('#4A90D9')
        .borderRadius(26)
        .onClick(() => {
          this.takePhoto();
        })

        // Send to Cloud button
        Button() {
          if (this.isUploading) {
            LoadingProgress()
              .width(24)
              .height(24)
              .color(Color.White)
          } else {
            Text($r('app.string.send_to_cloud'))
              .fontSize(18)
              .fontColor(Color.White)
          }
        }
        .width('45%')
        .height(52)
        .backgroundColor(this.capturedImage ? '#E8734A' : '#555')
        .borderRadius(26)
        .enabled(this.capturedImage !== null && !this.isUploading)
        .onClick(() => {
          this.uploadPhoto();
        })
      }
      .width('100%')
      .justifyContent(FlexAlign.SpaceEvenly)
      .padding({ bottom: 24, top: 8 })

      // Settings link
      Row() {
        Text($r('app.string.settings'))
          .fontSize(14)
          .fontColor('#4A90D9')
          .onClick(() => {
            router.pushUrl({ url: 'pages/Settings' });
          })
      }
      .width('100%')
      .justifyContent(FlexAlign.Center)
      .padding({ bottom: 16 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#12122A')
  }

  /**
   * Take a photo using the camera.
   * Currently uses photoAccessHelper to invoke the system camera picker.
   */
  async takePhoto(): Promise<void> {
    try {
      this.message = 'Opening camera...';

      let photoPicker = photoAccessHelper.getPhotoPicker(this.context);
      // On HarmonyOS, we use the camera picker to take a photo
      let photoSelectOptions = new photoAccessHelper.PhotoSelectOptions();
      photoSelectOptions.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
      photoSelectOptions.maxSelectNumber = 1;

      let photoViewPicker = new photoAccessHelper.PhotoViewPicker();
      let uris = await photoViewPicker.select(photoSelectOptions);

      if (uris.length === 0) {
        this.message = 'No photo selected';
        return;
      }

      let uri = uris[0];
      hilog.info(0x0000, TAG, 'Photo URI: %{public}s', uri);

      // Read the image from the URI
      let file = fs.openSync(uri, fs.OpenMode.READ_ONLY);
      let fileStats = fs.statSync(uri);
      let buf = new ArrayBuffer(fileStats.size);
      fs.readSync(file.fd, buf);
      fs.closeSync(file);

      // Decode to PixelMap for display
      let imageSource = image.createImageSource(buf);
      let decodeOptions: image.DecodingOptions = {
        desiredSize: { width: 1080, height: 1920 },
        desiredPixelFormat: image.PixelMapFormat.RGBA_8888
      };
      let pixelMap = await imageSource.createPixelMap(decodeOptions);
      imageSource.release((err: BusinessError) => {
        if (err) hilog.error(0x0000, TAG, 'release error: %{public}s', JSON.stringify(err));
      });

      this.capturedImage = pixelMap;

      // Save buffer path for upload
      let tempDir = this.context.tempDir;
      let tempFileName = `wave_photo_${Date.now()}.jpg`;
      let tempPath = `${tempDir}/${tempFileName}`;
      let writeFile = fs.openSync(tempPath, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
      fs.writeSync(writeFile.fd, buf);
      fs.closeSync(writeFile);
      this.imagePath = tempPath;

      this.message = 'Photo captured! Ready to send.';
      hilog.info(0x0000, TAG, 'Photo saved to: %{public}s', tempPath);
    } catch (err) {
      let error = err as BusinessError;
      hilog.error(0x0000, TAG, 'takePhoto failed: %{public}s', JSON.stringify(error));
      this.message = `Camera error: ${error.message}`;
    }
  }

  /**
   * Upload the captured photo to the WAVE-cloud backend.
   */
  async uploadPhoto(): Promise<void> {
    if (!this.imagePath || !this.capturedImage) {
      this.message = 'No photo to upload';
      return;
    }

    this.isUploading = true;
    this.message = 'Uploading...';

    try {
      let uploadUrl = `${this.serverUrl}/api/datasets/${this.datasetId}/images`;

      let httpRequest = http.createHttp();
      let response = await httpRequest.request(uploadUrl, {
        method: http.RequestMethod.POST,
        header: {
          'Authorization': `Bearer ${this.authToken}`,
          'Content-Type': 'multipart/form-data'
        },
        extraData: null,
        multiFormDataList: [
          {
            name: 'file',
            remoteFileName: 'camera_capture.jpg',
            type: 'image/jpeg',
            data: await this.readFileAsArrayBuffer(this.imagePath)
          }
        ],
        expectDataType: http.HttpDataType.OBJECT,
        connectTimeout: 10000,
        readTimeout: 30000
      });

      httpRequest.destroy();

      if (response.responseCode === 200) {
        let result = response.result as Record<string, Object>;
        if (result['ok'] === true) {
          let data = result['data'] as Record<string, Object>;
          this.message = `Upload successful! Image ID: ${data['image_id']}`;
          promptAction.showToast({ message: 'Photo sent to WAVE-cloud!' });
        } else {
          this.message = `Upload failed: ${result['error']}`;
        }
      } else {
        this.message = `Upload failed: HTTP ${response.responseCode}`;
      }
    } catch (err) {
      let error = err as BusinessError;
      hilog.error(0x0000, TAG, 'uploadPhoto failed: %{public}s', JSON.stringify(error));
      this.message = `Upload error: ${error.message}`;
    } finally {
      this.isUploading = false;
    }
  }

  /**
   * Read file as ArrayBuffer for multipart upload.
   */
  private async readFileAsArrayBuffer(filePath: string): Promise<ArrayBuffer> {
    let file = fs.openSync(filePath, fs.OpenMode.READ_ONLY);
    let stats = fs.statSync(filePath);
    let buf = new ArrayBuffer(stats.size);
    fs.readSync(file.fd, buf);
    fs.closeSync(file);
    return buf;
  }
}
