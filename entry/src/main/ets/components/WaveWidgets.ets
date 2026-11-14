import { BUTTON_GRADIENT, WaveColors, WaveStatus } from '../theme/WaveTheme';

/**
 * 需要随状态刷新的小部件做成 @Component + @Prop，避免 @Builder 按值传参导致的界面不刷新。
 */
@Component
export struct StatusChip {
  @Prop status: string = 'queued';

  build(): void {
    Row({ space: 5 }) {
      Circle()
        .width(6)
        .height(6)
        .fill(WaveStatus.color(this.status))
      Text(WaveStatus.label(this.status))
        .fontSize(12)
        .fontWeight(FontWeight.Medium)
        .fontColor(WaveStatus.color(this.status))
    }
    .padding({ left: 9, right: 10, top: 4, bottom: 4 })
    .borderRadius(12)
    .backgroundColor(WaveStatus.background(this.status))
  }
}

@Component
export struct ProgressLine {
  @Prop value: number = 0;

  build(): void {
    Stack({ alignContent: Alignment.Start }) {
      Row()
        .width('100%')
        .height(8)
        .borderRadius(4)
        .backgroundColor(WaveColors.PRIMARY_PALE)
      Row()
        .width(`${Math.max(2, Math.min(100, this.value)).toFixed(1)}%`)
        .height(8)
        .borderRadius(4)
        .backgroundColor(WaveColors.PRIMARY)
        .linearGradient({ angle: 90, colors: BUTTON_GRADIENT })
        .animation({ duration: 600, curve: Curve.EaseOut })
    }
    .width('100%')
  }
}
