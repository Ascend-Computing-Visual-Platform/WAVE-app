/**
 * WAVE 移动端设计系统。
 *
 * 颜色取自 WAVE Logo 实采像素：主紫 #6C2FF4、深紫 #4D1BD6 / #341696、
 * 浅薰衣草 #C0A1F9 / #DAC3FD，字标深海军蓝 #16123A。
 * 页面、卡片、按钮、标签与状态色统一从这里取值，避免各页面自行混用颜色。
 */
export class WaveColors {
  // 品牌
  static readonly PRIMARY: string = '#6C2FF4';
  static readonly PRIMARY_DEEP: string = '#4D1BD6';
  static readonly PRIMARY_DARK: string = '#2A1180';
  static readonly PRIMARY_NIGHT: string = '#170B4A';
  static readonly PRIMARY_LIGHT: string = '#C0A1F9';
  static readonly PRIMARY_PALE: string = '#EFE8FF';
  static readonly PRIMARY_TINT: string = '#F6F2FF';
  static readonly ACCENT: string = '#1FC8E3';
  static readonly ACCENT_PALE: string = '#E3F8FC';

  // 中性
  static readonly PAGE: string = '#F5F3FC';
  static readonly SURFACE: string = '#FFFFFF';
  static readonly SURFACE_MUTED: string = '#F3F0FB';
  static readonly BORDER: string = '#E8E3F6';
  static readonly DIVIDER: string = '#EFECF7';
  static readonly TEXT: string = '#16123A';
  static readonly TEXT_2: string = '#4F4A6B';
  static readonly TEXT_3: string = '#8C87A6';
  static readonly TEXT_ON_DARK: string = '#FFFFFF';
  static readonly TEXT_ON_DARK_2: string = '#D9CCFF';

  // 语义
  static readonly SUCCESS: string = '#12B76A';
  static readonly SUCCESS_PALE: string = '#E3F8EE';
  static readonly WARNING: string = '#F79009';
  static readonly WARNING_PALE: string = '#FEF2E2';
  static readonly DANGER: string = '#F04438';
  static readonly DANGER_PALE: string = '#FEE9E7';
  static readonly INFO: string = '#2E90FA';
  static readonly INFO_PALE: string = '#E6F1FE';

  // 取景器 / 终端
  static readonly VIEWFINDER: string = '#0B0820';
  static readonly TERMINAL: string = '#120E2C';
  static readonly TERMINAL_TEXT: string = '#C9BEFF';
  static readonly DETECTION: string = '#2BE3A2';
}

export class WaveFont {
  static readonly DISPLAY: number = 30;
  static readonly TITLE: number = 22;
  static readonly HEADLINE: number = 18;
  static readonly SUBHEAD: number = 16;
  static readonly BODY: number = 14;
  static readonly CAPTION: number = 12;
  static readonly MICRO: number = 11;
}

export class WaveRadius {
  static readonly CARD: number = 20;
  static readonly INNER: number = 14;
  static readonly CHIP: number = 16;
  static readonly BUTTON: number = 24;
}

/** 品牌渐变（深紫 → 主紫 → 浅紫），用于头部、主按钮与强调卡片。 */
export const BRAND_GRADIENT: Array<[ResourceColor, number]> = [
  ['#2A1180', 0.0], ['#4D1BD6', 0.55], ['#7B45F7', 1.0]
];
export const BUTTON_GRADIENT: Array<[ResourceColor, number]> = [
  ['#5A22E8', 0.0], ['#7B45F7', 1.0]
];
export const ACCENT_GRADIENT: Array<[ResourceColor, number]> = [
  ['#6C2FF4', 0.0], ['#1FC8E3', 1.0]
];

export class WaveStatus {
  static label(status: string): string {
    if (status === 'queued' || status === 'pending') {
      return '排队中';
    }
    if (status === 'running') {
      return '训练中';
    }
    if (status === 'paused') {
      return '已暂停';
    }
    if (status === 'succeeded' || status === 'completed' || status === 'success') {
      return '已完成';
    }
    if (status === 'failed') {
      return '失败';
    }
    if (status === 'stopped' || status === 'cancelled' || status === 'canceled') {
      return '已停止';
    }
    if (status === 'all') {
      return '全部';
    }
    return status;
  }

  static color(status: string): string {
    if (status === 'running') {
      return WaveColors.PRIMARY;
    }
    if (status === 'succeeded' || status === 'completed' || status === 'success') {
      return WaveColors.SUCCESS;
    }
    if (status === 'failed' || status === 'stopped' || status === 'cancelled' || status === 'canceled') {
      return WaveColors.DANGER;
    }
    if (status === 'paused') {
      return WaveColors.WARNING;
    }
    return WaveColors.INFO;
  }

  static background(status: string): string {
    if (status === 'running') {
      return WaveColors.PRIMARY_PALE;
    }
    if (status === 'succeeded' || status === 'completed' || status === 'success') {
      return WaveColors.SUCCESS_PALE;
    }
    if (status === 'failed' || status === 'stopped' || status === 'cancelled' || status === 'canceled') {
      return WaveColors.DANGER_PALE;
    }
    if (status === 'paused') {
      return WaveColors.WARNING_PALE;
    }
    return WaveColors.INFO_PALE;
  }

  static isActive(status: string): boolean {
    return status === 'queued' || status === 'pending' || status === 'running' || status === 'paused';
  }
}
