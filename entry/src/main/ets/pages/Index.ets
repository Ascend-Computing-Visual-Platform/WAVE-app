import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { image } from '@kit.ImageKit';
import { fileIo } from '@kit.CoreFileKit';
import { http } from '@kit.NetworkKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';

const TAG: string = 'WAVE';

@Entry
@Component
struct Index {
  @State token: string = '';
  @State userName: string = '';
  @State serverUrl: string = 'http://10.0.2.2:8000';
  @State loggedIn: boolean = false;
  @State datasets: string[] = [];
  @State datasetNames: string[] = [];
  @State datasetCounts: number[] = [];
  @State selectedIdx: number = 0;
  @State images: string[] = [];
  @State photoPath: string = '';
  @State photoMap: PixelMap | null = null;
  @State status: string = '';
  @State uploading: boolean = false;
  @State uid: string = 'wave_app';

  private ctx: common.UIAbilityContext = this.getUIContext().getHostContext() as common.UIAbilityContext;

  aboutToAppear(): void {
    this.loadSaved();
  }

  async loadSaved(): Promise<void> {
    try {
      let p: preferences.Preferences = await preferences.getPreferences(this.ctx, this.uid);
      this.serverUrl = (await p.get('server_url', 'http://10.0.2.2:8000')) as string;
      this.token = (await p.get('auth_token', '')) as string;
      this.userName = (await p.get('username', '')) as string;
    } catch (e) {
      hilog.warn(0x0000, TAG, 'prefs load fail');
    }
    if (this.token.length > 0) {
      await this.checkAuth();
    }
  }

  async savePref(key: string, val: string): Promise<void> {
    try {
      let p: preferences.Preferences = await preferences.getPreferences(this.ctx, this.uid);
      await p.put(key, val);
      await p.flush();
    } catch (e) {
      // silent
    }
  }

  async checkAuth(): Promise<void> {
    try {
      let req: http.HttpRequest = http.createHttp();
      let resp: http.HttpResponse = await req.request(this.serverUrl + '/api/auth/me', {
        method: http.RequestMethod.GET,
        header: { 'Authorization': 'Bearer ' + this.token },
        expectDataType: http.HttpDataType.OBJECT,
        connectTimeout: 5000,
        readTimeout: 5000,
      });
      req.destroy();
      if (resp.responseCode === 200) {
        let body: Record<string, Object> = resp.result as Record<string, Object>;
        if (body['ok'] === true) {
          let user: Record<string, Object> = body['data'] as Record<string, Object>;
          this.userName = (user['display_name'] as string) || (user['username'] as string) || '';
          this.loggedIn = true;
          await this.loadDatasets();
        }
      }
    } catch (e) {
      hilog.error(0x0000, TAG, 'auth fail');
    }
  }

  async loadDatasets(): Promise<void> {
    try {
      let req: http.HttpRequest = http.createHttp();
      let resp: http.HttpResponse = await req.request(this.serverUrl + '/api/datasets', {
        method: http.RequestMethod.GET,
        header: { 'Authorization': 'Bearer ' + this.token },
        expectDataType: http.HttpDataType.OBJECT,
        connectTimeout: 5000,
        readTimeout: 10000,
      });
      req.destroy();
      if (resp.responseCode === 200) {
        let body: Record<string, Object> = resp.result as Record<string, Object>;
        if (body['ok'] === true) {
          let arr: Object[] = body['data'] as Object[];
          let ids: string[] = [];
          let names: string[] = [];
          let counts: number[] = [];
          for (let i: number = 0; i < arr.length; i++) {
            let row: Record<string, Object> = arr[i] as Record<string, Object>;
            ids.push(row['id'] as string);
            names.push(row['name'] as string);
            counts.push(row['image_count'] as number);
          }
          this.datasets = ids;
          this.datasetNames = names;
          this.datasetCounts = counts;
          if (ids.length > 0) {
            this.selectedIdx = 0;
            await this.loadImages();
          }
        }
      }
    } catch (e) {
      hilog.error(0x0000, TAG, 'datasets fail');
    }
  }

  async loadImages(): Promise<void> {
    if (this.datasets.length === 0) {
      return;
    }
    let dsId: string = this.datasets[this.selectedIdx];
    try {
      let req: http.HttpRequest = http.createHttp();
      let resp: http.HttpResponse = await req.request(
        this.serverUrl + '/api/datasets/' + dsId + '/browse?page_size=24',
        {
          method: http.RequestMethod.GET,
          header: { 'Authorization': 'Bearer ' + this.token },
          expectDataType: http.HttpDataType.OBJECT,
          connectTimeout: 5000,
          readTimeout: 10000,
        },
      );
      req.destroy();
      if (resp.responseCode === 200) {
        let body: Record<string, Object> = resp.result as Record<string, Object>;
        if (body['ok'] === true) {
          let data: Record<string, Object> = body['data'] as Record<string, Object>;
          let arr: Object[] = data['images'] as Object[];
          let urls: string[] = [];
          for (let i: number = 0; i < arr.length; i++) {
            let img: Record<string, Object> = arr[i] as Record<string, Object>;
            let url: string = (img['presign_url'] as string) || '';
            if (url.length === 0) {
              url = (img['thumbnail_url'] as string) || '';
            }
            if (url.length > 0) {
              urls.push(url);
            }
          }
          this.images = urls;
        }
      }
    } catch (e) {
      hilog.error(0x0000, TAG, 'images fail');
    }
  }

  async doCapture(): Promise<void> {
    try {
      let picker: photoAccessHelper.PhotoViewPicker = new photoAccessHelper.PhotoViewPicker();
      let opts: photoAccessHelper.PhotoSelectOptions = new photoAccessHelper.PhotoSelectOptions();
      opts.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
      opts.maxSelectNumber = 1;
      let result: photoAccessHelper.PhotoSelectResult = await picker.select(opts);
      if (result.photoUris === undefined || result.photoUris.length === 0) {
        return;
      }
      let uri: string = result.photoUris[0];
      let fd: fileIo.File = fileIo.openSync(uri, fileIo.OpenMode.READ_ONLY);
      let stat: fileIo.Stat = fileIo.statSync(uri);
      let buf: ArrayBuffer = new ArrayBuffer(stat.size);
      fileIo.readSync(fd.fd, buf);
      fileIo.closeSync(fd);

      let src: image.ImageSource = image.createImageSource(buf);
      let pm: PixelMap = await src.createPixelMap({ desiredSize: { width: 1080, height: 1920 } });
      src.release();
      this.photoMap = pm;

      let path: string = this.ctx.tempDir + '/wave_' + Date.now() + '.jpg';
      let wf: fileIo.File = fileIo.openSync(path, fileIo.OpenMode.CREATE | fileIo.OpenMode.WRITE_ONLY);
      fileIo.writeSync(wf.fd, buf);
      fileIo.closeSync(wf);
      this.photoPath = path;
      this.status = 'Ready to send';
    } catch (e) {
      hilog.error(0x0000, TAG, 'capture fail');
    }
  }

  async doUpload(): Promise<void> {
    if (this.photoPath.length === 0 || this.datasets.length === 0) {
      return;
    }
    this.uploading = true;
    this.status = 'Uploading...';
    let dsId: string = this.datasets[this.selectedIdx];

    try {
      let fd: fileIo.File = fileIo.openSync(this.photoPath, fileIo.OpenMode.READ_ONLY);
      let stat: fileIo.Stat = fileIo.statSync(this.photoPath);
      let buf: ArrayBuffer = new ArrayBuffer(stat.size);
      fileIo.readSync(fd.fd, buf);
      fileIo.closeSync(fd);

      let req: http.HttpRequest = http.createHttp();
      let resp: http.HttpResponse = await req.request(
        this.serverUrl + '/api/datasets/' + dsId + '/images',
        {
          method: http.RequestMethod.POST,
          header: { 'Authorization': 'Bearer ' + this.token },
          multiFormDataList: [{
            name: 'file',
            remoteFileName: 'camera_' + Date.now() + '.jpg',
            contentType: 'image/jpeg',
            data: buf,
          }],
          expectDataType: http.HttpDataType.OBJECT,
          connectTimeout: 10000,
          readTimeout: 30000,
        },
      );
      req.destroy();

      if (resp.responseCode === 200) {
        let body: Record<string, Object> = resp.result as Record<string, Object>;
        if (body['ok'] === true) {
          let d: Record<string, Object> = body['data'] as Record<string, Object>;
          this.status = 'Sent! #' + (d['image_id'] as number).toString();
          this.photoMap = null;
          this.photoPath = '';
          await this.loadImages();
        } else {
          this.status = 'Upload failed';
        }
      } else {
        this.status = 'HTTP ' + resp.responseCode.toString();
      }
    } catch (e) {
      this.status = 'Connection error';
    }
    this.uploading = false;
  }

  build() {
    Column() {
      // Topbar
      Row() {
        Text('WAVE Camera')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor('#D0BCFF')
        Blank()
        if (this.loggedIn) {
          Text(this.userName)
            .fontSize(13)
            .fontColor('#CAC4D0')
        }
      }
      .width('100%')
      .height(56)
      .padding({ left: 16, right: 16 })
      .backgroundColor('#1D1B20')

      Divider().color('#49454F').width('100%')

      if (!this.loggedIn) {
        // Auth prompt
        Column() {
          Text('WAVE')
            .fontSize(36)
            .fontWeight(FontWeight.Bold)
            .fontColor('#D0BCFF')
          Text('Camera & Cloud')
            .fontSize(14)
            .fontColor('#CAC4D0')
            .margin({ top: 8 })
          Text('Open Settings to connect.')
            .fontSize(13)
            .fontColor('#938F99')
            .margin({ top: 16 })
          Button('Settings')
            .width('70%')
            .height(48)
            .fontSize(16)
            .backgroundColor('#6706CE')
            .fontColor(Color.White)
            .borderRadius(24)
            .margin({ top: 24 })
            .onClick(() => {
              this.getUIContext().getRouter().pushUrl({ url: 'pages/Settings' });
            })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        // Dataset selector
        if (this.datasets.length > 0) {
          Row() {
            Text('Dataset:')
              .fontSize(13)
              .fontColor('#CAC4D0')
              .width(70)
            Select(this.datasetNames.map((n: string, i: number): SelectOption => {
              return { value: n + ' (' + this.datasetCounts[i].toString() + ')' };
            }))
              .layoutWeight(1)
              .height(36)
              .fontColor('#E6E0E9')
              .backgroundColor('#2B2930')
              .selected(this.selectedIdx)
              .onSelect((idx: number, _: string) => {
                this.selectedIdx = idx;
                this.loadImages();
              })
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 8, bottom: 8 })
        }

        // Camera area
        Stack() {
          if (this.photoMap !== null) {
            Image(this.photoMap)
              .width('100%')
              .height('100%')
              .objectFit(ImageFit.Contain)
          } else {
            Column() {
              Text('📷').fontSize(40).opacity(0.3)
              Text('Tap "Take Photo"')
                .fontSize(14)
                .fontColor('#938F99')
                .margin({ top: 8 })
            }
            .width('100%')
            .height('100%')
            .justifyContent(FlexAlign.Center)
            .backgroundColor('#1D1B20')
            .border({ width: 2, color: '#49454F', style: BorderStyle.Dashed })
            .borderRadius(16)
          }
        }
        .width('100%')
        .height(200)
        .padding(12)

        // Status
        if (this.status.length > 0) {
          Row() {
            if (this.uploading) {
              LoadingProgress().width(16).height(16)
            }
            Text(this.status)
              .fontSize(13)
              .fontColor(this.status.startsWith('Sent') ? '#A5D6A7' :
                this.status.startsWith('Uploading') ? '#FFCC80' : '#F2B8B5')
          }
          .width('100%')
          .justifyContent(FlexAlign.Center)
          .padding({ top: 4, bottom: 4 })
        }

        // Buttons
        Row() {
          if (this.photoMap !== null) {
            Button('Discard')
              .width('30%')
              .height(44)
              .fontSize(14)
              .backgroundColor('#2B2930')
              .fontColor('#E6E0E9')
              .borderRadius(22)
              .onClick(() => {
                this.photoMap = null;
                this.photoPath = '';
                this.status = '';
              })
          }
          Button(this.photoMap !== null ? 'Send to Cloud' : 'Take Photo')
            .width(this.photoMap !== null ? '55%' : '80%')
            .height(44)
            .fontSize(15)
            .backgroundColor(this.photoMap !== null ? '#6706CE' : '#2B2930')
            .fontColor(Color.White)
            .borderRadius(22)
            .onClick(() => {
              if (this.photoMap !== null) {
                this.doUpload();
              } else {
                this.doCapture();
              }
            })
        }
        .width('100%')
        .justifyContent(FlexAlign.SpaceEvenly)
        .padding({ top: 8, bottom: 8 })

        Divider().color('#49454F').width('100%')

        // Image grid
        if (this.images.length > 0) {
          Scroll() {
            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(this.images, (url: string) => {
                Image(url)
                  .width('31%')
                  .aspectRatio(1)
                  .objectFit(ImageFit.Cover)
                  .borderRadius(8)
                  .margin(4)
              })
            }
          }
          .layoutWeight(1)
          .padding(8)
          .scrollBar(BarState.Off)
        } else {
          Column() {
            Text('No images yet')
              .fontSize(14)
              .fontColor('#938F99')
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
        }
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#141218')
  }
}
