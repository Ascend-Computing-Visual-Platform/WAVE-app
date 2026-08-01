import { router } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const TAG = 'WAVE_SETTINGS';

// ── WAVE Design Tokens ──
const C = {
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
};

@Entry
@Component
struct Settings {
  @State serverUrl: string = 'http://10.0.2.2:8000';
  @State datasetId: string = '';
  @State authToken: string = '';
  @State username: string = '';
  @State showToken: boolean = false;

  private context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;

  aboutToAppear(): void { this.load(); }

  async load(): Promise<void> {
    try {
      let p = await this.context.getPreferences('wave_preferences');
      this.serverUrl = await p.get('wave_server_url', 'http://10.0.2.2:8000') as string;
      this.datasetId = await p.get('wave_dataset_id', '') as string;
      this.authToken = await p.get('wave_auth_token', '') as string;
      this.username = await p.get('wave_username', '') as string;
    } catch (e) {
      hilog.warn(0x0000, TAG, 'load: %{public}s', JSON.stringify(e));
    }
  }

  async save(): Promise<void> {
    try {
      let p = await this.context.getPreferences('wave_preferences');
      await p.put('wave_server_url', this.serverUrl);
      await p.put('wave_dataset_id', this.datasetId);
      await p.put('wave_auth_token', this.authToken);
      await p.put('wave_username', this.username);
      await p.flush();
      hilog.info(0x0000, TAG, 'preferences saved');
    } catch (e) {
      hilog.error(0x0000, TAG, 'save: %{public}s', JSON.stringify(e));
    }
  }

  async testConnection(): Promise<void> {
    try {
      import { http } from '@kit.NetworkKit';
      let req = http.createHttp();
      let resp = await req.request(`${this.serverUrl}/api/auth/me`, {
        method: http.RequestMethod.GET,
        header: { 'Authorization': `Bearer ${this.authToken}` },
        expectDataType: http.HttpDataType.OBJECT,
        connectTimeout: 5000,
        readTimeout: 5000,
      });
      req.destroy();
      if (resp.responseCode === 200) {
        AlertDialog.show({ message: 'Connection successful!' });
      } else {
        AlertDialog.show({ message: `Failed: HTTP ${resp.responseCode}` });
      }
    } catch (e) {
      hilog.error(0x0000, TAG, 'test: %{public}s', JSON.stringify(e));
      AlertDialog.show({ message: 'Connection failed. Check server URL.' });
    }
  }

  build() {
    Column() {
      // ── Header ──
      Row() {
        Button('←')
          .fontSize(20).fontColor(C.text).backgroundColor('transparent')
          .width(40).height(40)
          .onClick(() => { this.save(); router.back(); })

        Text('Settings')
          .fontSize(20).fontWeight(FontWeight.Medium).fontColor(C.text)
          .layoutWeight(1).textAlign(TextAlign.Center)

        Button('Test')
          .fontSize(13).fontColor(C.brandLight).backgroundColor('transparent')
          .height(40)
          .onClick(() => { this.save(); this.testConnection(); })
      }
      .width('100%').height(56).padding({ left: 8, right: 8 })
      .backgroundColor(C.surfaceLow)

      Divider().color(C.outline).width('100%')

      // ── Form ──
      List({ space: 16 }) {
        ListItem() {
          Column() {
            Text('Server URL').fontSize(12).fontColor(C.textMuted).width('100%').padding({ bottom: 4 })
            TextInput({ text: this.serverUrl, placeholder: 'http://your-server:8000' })
              .width('100%').height(48).backgroundColor(C.surfaceHigh)
              .borderRadius(8).fontColor(C.text).placeholderColor(C.textDim)
              .border({ width: 1, color: C.outline })
              .onChange((v: string) => this.serverUrl = v)
          }
        }

        ListItem() {
          Column() {
            Text('Username').fontSize(12).fontColor(C.textMuted).width('100%').padding({ bottom: 4 })
            TextInput({ text: this.username, placeholder: 'Your username' })
              .width('100%').height(48).backgroundColor(C.surfaceHigh)
              .borderRadius(8).fontColor(C.text).placeholderColor(C.textDim)
              .border({ width: 1, color: C.outline })
              .onChange((v: string) => this.username = v)
          }
        }

        ListItem() {
          Column() {
            Text('Dataset ID').fontSize(12).fontColor(C.textMuted).width('100%').padding({ bottom: 4 })
            TextInput({ text: this.datasetId, placeholder: 'Auto-detected from cloud' })
              .width('100%').height(48).backgroundColor(C.surfaceHigh)
              .borderRadius(8).fontColor(C.text).placeholderColor(C.textDim)
              .border({ width: 1, color: C.outline })
              .onChange((v: string) => this.datasetId = v)
          }
        }

        ListItem() {
          Column() {
            Text('JWT Auth Token').fontSize(12).fontColor(C.textMuted).width('100%').padding({ bottom: 4 })
            Row() {
              TextInput({ text: this.authToken, placeholder: 'Paste your JWT token here' })
                .layoutWeight(1).height(48).backgroundColor(C.surfaceHigh)
                .borderRadius(8).fontColor(C.text).placeholderColor(C.textDim)
                .border({ width: 1, color: C.outline })
                .type(this.showToken ? InputType.Normal : InputType.Password)
                .onChange((v: string) => this.authToken = v)
              Button(this.showToken ? 'Hide' : 'Show')
                .fontSize(12).fontColor(C.textDim).backgroundColor('transparent')
                .margin({ left: 8 })
                .onClick(() => this.showToken = !this.showToken)
            }
            .width('100%')
          }
        }

        ListItem() {
          Button('Save & Connect')
            .width('100%').height(48).fontSize(16).fontColor(Color.White)
            .backgroundColor(C.brand).borderRadius(24)
            .onClick(() => { this.save(); router.back(); })
        }

        ListItem() {
          Text('WAVE Camera v1.0.0')
            .fontSize(12).fontColor(C.textDim).width('100%').textAlign(TextAlign.Center)
        }
      }
      .width('100%').layoutWeight(1).padding(20)
    }
    .width('100%').height('100%').backgroundColor(C.surfaceLowest)
  }
}
