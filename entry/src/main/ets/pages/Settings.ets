import { router } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BusinessError } from '@kit.BasicServicesKit';

const TAG = 'WAVE_SETTINGS';
const PREF_SERVER_URL = 'wave_server_url';
const PREF_DATASET_ID = 'wave_dataset_id';
const PREF_AUTH_TOKEN = 'wave_auth_token';

@Entry
@Component
struct Settings {
  @State serverUrl: string = 'http://10.0.2.2:8000';
  @State datasetId: string = 'wave-camera-uploads';
  @State authToken: string = '';

  private context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;

  aboutToAppear(): void {
    this.loadPreferences();
  }

  async loadPreferences(): Promise<void> {
    try {
      let prefs = await this.context.getPreferences('wave_preferences');
      let url = await prefs.get(PREF_SERVER_URL, 'http://10.0.2.2:8000') as string;
      let ds = await prefs.get(PREF_DATASET_ID, 'wave-camera-uploads') as string;
      let token = await prefs.get(PREF_AUTH_TOKEN, '') as string;
      this.serverUrl = url;
      this.datasetId = ds;
      this.authToken = token;
    } catch (e) {
      hilog.warn(0x0000, TAG, 'Failed to load preferences: %{public}s', JSON.stringify(e));
    }
  }

  async savePreferences(): Promise<void> {
    try {
      let prefs = await this.context.getPreferences('wave_preferences');
      await prefs.put(PREF_SERVER_URL, this.serverUrl);
      await prefs.put(PREF_DATASET_ID, this.datasetId);
      await prefs.put(PREF_AUTH_TOKEN, this.authToken);
      await prefs.flush();
      hilog.info(0x0000, TAG, 'Preferences saved');
    } catch (e) {
      hilog.error(0x0000, TAG, 'Failed to save preferences: %{public}s', JSON.stringify(e));
    }
  }

  build() {
    Column() {
      // Header
      Row() {
        Button() {
          Text('←')
            .fontSize(20)
            .fontColor(Color.White)
        }
        .width(40)
        .height(40)
        .backgroundColor('transparent')
        .onClick(() => {
          router.back();
        })

        Text('Settings')
          .fontSize(22)
          .fontWeight(FontWeight.Bold)
          .fontColor(Color.White)
          .layoutWeight(1)
          .textAlign(TextAlign.Center)

        // Spacer to balance the back button
        Row().width(40).height(40)
      }
      .width('100%')
      .height(56)
      .backgroundColor('#1A1A2E')
      .padding({ left: 8, right: 8 })

      // Settings form
      Column() {
        // Server URL
        Column() {
          Text('Server URL')
            .fontSize(14)
            .fontColor('#888')
            .width('100%')
            .padding({ bottom: 4 })

          TextInput({ text: this.serverUrl, placeholder: 'http://your-server:8000' })
            .width('100%')
            .height(48)
            .backgroundColor('#1E1E3A')
            .borderRadius(8)
            .fontColor(Color.White)
            .placeholderColor('#555')
            .onChange((value: string) => {
              this.serverUrl = value;
            })
        }
        .width('100%')
        .padding({ bottom: 16 })

        // Dataset ID
        Column() {
          Text('Dataset ID')
            .fontSize(14)
            .fontColor('#888')
            .width('100%')
            .padding({ bottom: 4 })

          TextInput({ text: this.datasetId, placeholder: 'wave-camera-uploads' })
            .width('100%')
            .height(48)
            .backgroundColor('#1E1E3A')
            .borderRadius(8)
            .fontColor(Color.White)
            .placeholderColor('#555')
            .onChange((value: string) => {
              this.datasetId = value;
            })
        }
        .width('100%')
        .padding({ bottom: 16 })

        // Auth Token
        Column() {
          Text('Auth Token (JWT)')
            .fontSize(14)
            .fontColor('#888')
            .width('100%')
            .padding({ bottom: 4 })

          TextInput({ text: this.authToken, placeholder: 'your-jwt-token' })
            .width('100%')
            .height(48)
            .backgroundColor('#1E1E3A')
            .borderRadius(8)
            .fontColor(Color.White)
            .placeholderColor('#555')
            .type(InputType.Password)
            .onChange((value: string) => {
              this.authToken = value;
            })
        }
        .width('100%')
        .padding({ bottom: 24 })

        // Save button
        Button() {
          Text('Save')
            .fontSize(18)
            .fontColor(Color.White)
        }
        .width('100%')
        .height(48)
        .backgroundColor('#4A90D9')
        .borderRadius(24)
        .onClick(() => {
          this.savePreferences();
        })

        // Info
        Text('WAVE Camera v1.0.0')
          .fontSize(12)
          .fontColor('#555')
          .width('100%')
          .textAlign(TextAlign.Center)
          .padding({ top: 32 })
      }
      .width('100%')
      .layoutWeight(1)
      .padding(20)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#12122A')
  }
}
