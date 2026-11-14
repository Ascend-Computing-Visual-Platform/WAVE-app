import { AbilityConstant, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { display, window } from '@kit.ArkUI';

const DOMAIN: number = 0x0000;

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(DOMAIN, 'WAVE', '%{public}s', 'EntryAbility created');
    try {
      // 视觉规范按浅色主题设计；深色系统下保持品牌页一致。
      this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT);
    } catch (error) {
      hilog.warn(DOMAIN, 'WAVE', '%{public}s', 'setColorMode unavailable');
    }
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.loadContent('pages/Index', (error) => {
      if (error.code) {
        hilog.error(DOMAIN, 'WAVE', 'loadContent failed: %{public}d %{public}s', error.code, error.message);
        return;
      }
      hilog.info(DOMAIN, 'WAVE', '%{public}s', 'WAVE page loaded');
      this.applyImmersiveBars(windowStage);
    });
  }

  private async applyImmersiveBars(windowStage: window.WindowStage): Promise<void> {
    try {
      const mainWindow: window.Window = windowStage.getMainWindowSync();
      await mainWindow.setWindowLayoutFullScreen(true);
      await mainWindow.setWindowSystemBarProperties({
        statusBarContentColor: '#FFFFFF',
        statusBarColor: '#00000000'
      });
      this.publishInsets(mainWindow);
      mainWindow.on('avoidAreaChange', () => {
        this.publishInsets(mainWindow);
      });
    } catch (error) {
      hilog.warn(DOMAIN, 'WAVE', '%{public}s', 'immersive system bar setup skipped');
    }
  }

  /** 页面头部与底栏按系统状态栏、导航条高度留白（px 转 vp 后写入 AppStorage）。 */
  private publishInsets(mainWindow: window.Window): void {
    try {
      const density: number = display.getDefaultDisplaySync().densityPixels;
      const system: window.AvoidArea = mainWindow.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
      const indicator: window.AvoidArea =
        mainWindow.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
      const top: number = density > 0 ? system.topRect.height / density : 36;
      const bottom: number = density > 0 ? indicator.bottomRect.height / density : 20;
      AppStorage.setOrCreate<number>('waveTopInset', Math.round(top));
      AppStorage.setOrCreate<number>('waveBottomInset', Math.round(bottom));
    } catch (error) {
      hilog.warn(DOMAIN, 'WAVE', '%{public}s', 'avoid area unavailable, using defaults');
    }
  }
}
