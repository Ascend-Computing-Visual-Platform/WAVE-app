import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { http } from '@kit.NetworkKit';
import { preferences } from '@kit.ArkData';

const TAG: string = 'WAVE_SET';

@Entry
@Component
struct Settings {
  @State serverUrl: string = 'http://10.0.2.2:8000';
  @State authToken: string = '';
  @State username: string = '';
  @State showToken: boolean = false;
  @State testMsg: string = '';
  @State uid: string = 'wave_app';

  private ctx: common.UIAbilityContext = this.getUIContext().getHostContext() as common.UIAbilityContext;

  aboutToAppear(): void {
    this.load();
  }

  async load(): Promise<void> {
    try {
      let p: preferences.Preferences = await preferences.getPreferences(this.ctx, this.uid);
      this.serverUrl = (await p.get('server_url', 'http://10.0.2.2:8000')) as string;
      this.authToken = (await p.get('auth_token', '')) as string;
      this.username = (await p.get('username', '')) as string;
    } catch (e) {
      hilog.warn(0x0000, TAG, 'load fail');
    }
  }

  async saveAll(): Promise<void> {
    try {
      let p: preferences.Preferences = await preferences.getPreferences(this.ctx, this.uid);
      await p.put('server_url', this.serverUrl);
      await p.put('auth_token', this.authToken);
      await p.put('username', this.username);
      await p.flush();
    } catch (e) {
      hilog.error(0x0000, TAG, 'save fail');
    }
  }

  async doTest(): Promise<void> {
    this.testMsg = 'Testing...';
    try {
      let req: http.HttpRequest = http.createHttp();
      let resp: http.HttpResponse = await req.request(this.serverUrl + '/api/auth/me', {
        method: http.RequestMethod.GET,
        header: { 'Authorization': 'Bearer ' + this.authToken },
        expectDataType: http.HttpDataType.OBJECT,
        connectTimeout: 5000,
        readTimeout: 5000,
      });
      req.destroy();
      if (resp.responseCode === 200) {
        this.testMsg = 'Connected!';
      } else {
        this.testMsg = 'HTTP ' + resp.responseCode.toString();
      }
    } catch (e) {
      this.testMsg = 'Connection failed';
    }
  }

  build() {
    Column() {
      // Header
      Row() {
        Button('←')
          .fontSize(20)
          .fontColor('#E6E0E9')
          .backgroundColor('transparent')
          .width(40)
          .height(40)
          .onClick(() => {
            this.saveAll();
            this.getUIContext().getRouter().back();
          })
        Text('Settings')
          .fontSize(20)
          .fontWeight(FontWeight.Medium)
          .fontColor('#E6E0E9')
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
        Button('Test')
          .fontSize(13)
          .fontColor('#D0BCFF')
          .backgroundColor('transparent')
          .height(40)
          .onClick(() => {
            this.saveAll();
            this.doTest();
          })
      }
      .width('100%')
      .height(56)
      .padding({ left: 8, right: 8 })
      .backgroundColor('#1D1B20')

      Divider().color('#49454F').width('100%')

      Scroll() {
        Column() {
          // Server URL
          Text('Server URL')
            .fontSize(12)
            .fontColor('#CAC4D0')
            .width('100%')
            .padding({ bottom: 4 })
          TextInput({ text: this.serverUrl, placeholder: 'http://your-server:8000' })
            .width('100%')
            .height(48)
            .backgroundColor('#2B2930')
            .borderRadius(8)
            .fontColor('#E6E0E9')
            .placeholderColor('#938F99')
            .border({ width: 1, color: '#49454F' })
            .onChange((value: string) => {
              this.serverUrl = value;
            })

          // Username
          Text('Username')
            .fontSize(12)
            .fontColor('#CAC4D0')
            .width('100%')
            .padding({ top: 16, bottom: 4 })
          TextInput({ text: this.username, placeholder: 'Your username' })
            .width('100%')
            .height(48)
            .backgroundColor('#2B2930')
            .borderRadius(8)
            .fontColor('#E6E0E9')
            .placeholderColor('#938F99')
            .border({ width: 1, color: '#49454F' })
            .onChange((value: string) => {
              this.username = value;
            })

          // Auth Token
          Text('JWT Auth Token')
            .fontSize(12)
            .fontColor('#CAC4D0')
            .width('100%')
            .padding({ top: 16, bottom: 4 })
          Row() {
            TextInput({ text: this.authToken, placeholder: 'Paste your JWT token' })
              .layoutWeight(1)
              .height(48)
              .backgroundColor('#2B2930')
              .borderRadius(8)
              .fontColor('#E6E0E9')
              .placeholderColor('#938F99')
              .border({ width: 1, color: '#49454F' })
              .type(this.showToken ? InputType.Normal : InputType.Password)
              .onChange((value: string) => {
                this.authToken = value;
              })
            Button(this.showToken ? 'Hide' : 'Show')
              .fontSize(12)
              .fontColor('#938F99')
              .backgroundColor('transparent')
              .margin({ left: 8 })
              .onClick(() => {
                this.showToken = !this.showToken;
              })
          }
          .width('100%')

          // Save button
          Button('Save & Connect')
            .width('100%')
            .height(48)
            .fontSize(16)
            .fontColor(Color.White)
            .backgroundColor('#6706CE')
            .borderRadius(24)
            .margin({ top: 24 })
            .onClick(() => {
              this.saveAll();
              this.getUIContext().getRouter().back();
            })

          // Test result
          if (this.testMsg.length > 0) {
            Text(this.testMsg)
              .fontSize(14)
              .fontColor(this.testMsg === 'Connected!' ? '#A5D6A7' : '#F2B8B5')
              .width('100%')
              .textAlign(TextAlign.Center)
              .margin({ top: 16 })
          }

          Text('WAVE Camera v1.0.0')
            .fontSize(12)
            .fontColor('#938F99')
            .width('100%')
            .textAlign(TextAlign.Center)
            .margin({ top: 32 })
        }
        .width('100%')
        .padding(20)
      }
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#141218')
  }
}
