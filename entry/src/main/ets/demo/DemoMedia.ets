/**
 * 演示构建使用的图片素材索引。
 *
 * 图片来自 WAVE-client 本地 yolo26 无人机检测训练集（images/train），框坐标取自同名 YOLO 标签
 * （归一化 cx, cy, w, h），因此演示中的标注框与检测框能与画面中的目标对齐。
 * 仅 DEMO_BUILD 路径引用；正式构建不会读取这些素材。
 */
export interface DemoImage {
  key: string;
  width: number;
  height: number;
  boxes: Array<Array<number>>;
}

export const DEMO_IMAGES: Array<DemoImage> = [
  { key: 'demo_uav_01', width: 1280, height: 720, boxes: [[0.386719, 0.168056, 0.204687, 0.2]] },
  { key: 'demo_uav_02', width: 1280, height: 720, boxes: [[0.474609, 0.524306, 0.327344, 0.309722], [0.832031, 0.067361, 0.192188, 0.131944]] },
  { key: 'demo_uav_03', width: 1280, height: 720, boxes: [[0.664062, 0.548611, 0.279687, 0.25]] },
  { key: 'demo_uav_04', width: 1920, height: 1080, boxes: [[0.339583, 0.600463, 0.011458, 0.006481]] },
  { key: 'demo_uav_05', width: 1280, height: 720, boxes: [[0.4125, 0.395833, 0.346875, 0.205556]] },
  { key: 'demo_uav_06', width: 1280, height: 720, boxes: [[0.516016, 0.465972, 0.157031, 0.095833]] },
  { key: 'demo_uav_07', width: 1280, height: 720, boxes: [[0.667578, 0.415972, 0.366406, 0.476389]] },
  { key: 'demo_uav_08', width: 1280, height: 720, boxes: [[0.433594, 0.538194, 0.410938, 0.679167]] },
  { key: 'demo_uav_09', width: 1280, height: 720, boxes: [[0.558984, 0.591667, 0.175781, 0.175]] },
  { key: 'demo_uav_10', width: 1280, height: 720, boxes: [[0.419922, 0.547917, 0.132031, 0.220833]] },
  { key: 'demo_uav_11', width: 1280, height: 720, boxes: [[0.510547, 0.322222, 0.164844, 0.175]] },
  { key: 'demo_uav_12', width: 1280, height: 720, boxes: [[0.516797, 0.645833, 0.224219, 0.1]] },
  { key: 'demo_uav_13', width: 1280, height: 720, boxes: [[0.511719, 0.252083, 0.115625, 0.173611]] },
  { key: 'demo_uav_14', width: 1280, height: 720, boxes: [[0.735156, 0.365278, 0.126562, 0.083333]] },
  { key: 'demo_uav_15', width: 1280, height: 720, boxes: [[0.801562, 0.400694, 0.092188, 0.093056]] },
  { key: 'demo_uav_16', width: 1280, height: 720, boxes: [[0.671094, 0.547917, 0.107813, 0.0625]] },
  { key: 'demo_uav_17', width: 1280, height: 720, boxes: [[0.626563, 0.429861, 0.078125, 0.068056]] },
  { key: 'demo_uav_18', width: 1280, height: 720, boxes: [[0.627344, 0.227083, 0.071875, 0.073611]] },
  { key: 'demo_uav_19', width: 1920, height: 1080, boxes: [[0.644792, 0.52037, 0.073958, 0.061111]] },
  { key: 'demo_uav_20', width: 1920, height: 1080, boxes: [[0.61224, 0.459259, 0.073438, 0.059259]] },
  { key: 'demo_uav_21', width: 1920, height: 1080, boxes: [[0.370312, 0.151389, 0.06875, 0.060185]] },
  { key: 'demo_uav_22', width: 1280, height: 720, boxes: [[0.449219, 0.194444, 0.040625, 0.052778]] },
  { key: 'demo_uav_23', width: 1920, height: 1080, boxes: [[0.305469, 0.181944, 0.041146, 0.039815]] },
  { key: 'demo_uav_24', width: 1920, height: 1080, boxes: [[0.235156, 0.522222, 0.008854, 0.007407]] },
  { key: 'demo_uav_25', width: 1920, height: 1080, boxes: [[0.571875, 0.550926, 0.007292, 0.005556]] },
  { key: 'demo_uav_26', width: 1920, height: 1080, boxes: [[0.442708, 0.53287, 0.00625, 0.006481]] }
];

/** 实时识别取景画面（依次切换）：街景、双机、山地、园区远景小目标、电力线、围栏。 */
export const DEMO_SCENE_KEYS: Array<string> = [
  'demo_uav_01', 'demo_uav_02', 'demo_uav_04', 'demo_uav_03', 'demo_uav_05', 'demo_uav_06'
];

/** 数据集里已有的图片（浏览页展示）。 */
export const DEMO_LIBRARY_KEYS: Array<string> = [
  'demo_uav_07', 'demo_uav_08', 'demo_uav_09', 'demo_uav_10', 'demo_uav_11', 'demo_uav_12',
  'demo_uav_13', 'demo_uav_14', 'demo_uav_15', 'demo_uav_16', 'demo_uav_17', 'demo_uav_18',
  'demo_uav_01', 'demo_uav_02', 'demo_uav_03', 'demo_uav_05', 'demo_uav_06', 'demo_uav_22'
];

/** 采集面板中"相册"可选的现场照片（上传后由云端自动标注）。 */
export const DEMO_CAPTURE_KEYS: Array<string> = [
  'demo_uav_24', 'demo_uav_19', 'demo_uav_25', 'demo_uav_20', 'demo_uav_26', 'demo_uav_21',
  'demo_uav_23', 'demo_uav_04'
];

export function demoImage(key: string): DemoImage | null {
  return DEMO_IMAGES.find((item: DemoImage) => item.key === key) ?? null;
}

/** $r 只接受字面量，这里显式列出每个素材。 */
export function demoMedia(key: string): Resource {
  switch (key) {
    case 'demo_uav_01': return $r('app.media.demo_uav_01');
    case 'demo_uav_02': return $r('app.media.demo_uav_02');
    case 'demo_uav_03': return $r('app.media.demo_uav_03');
    case 'demo_uav_04': return $r('app.media.demo_uav_04');
    case 'demo_uav_05': return $r('app.media.demo_uav_05');
    case 'demo_uav_06': return $r('app.media.demo_uav_06');
    case 'demo_uav_07': return $r('app.media.demo_uav_07');
    case 'demo_uav_08': return $r('app.media.demo_uav_08');
    case 'demo_uav_09': return $r('app.media.demo_uav_09');
    case 'demo_uav_10': return $r('app.media.demo_uav_10');
    case 'demo_uav_11': return $r('app.media.demo_uav_11');
    case 'demo_uav_12': return $r('app.media.demo_uav_12');
    case 'demo_uav_13': return $r('app.media.demo_uav_13');
    case 'demo_uav_14': return $r('app.media.demo_uav_14');
    case 'demo_uav_15': return $r('app.media.demo_uav_15');
    case 'demo_uav_16': return $r('app.media.demo_uav_16');
    case 'demo_uav_17': return $r('app.media.demo_uav_17');
    case 'demo_uav_18': return $r('app.media.demo_uav_18');
    case 'demo_uav_19': return $r('app.media.demo_uav_19');
    case 'demo_uav_20': return $r('app.media.demo_uav_20');
    case 'demo_uav_21': return $r('app.media.demo_uav_21');
    case 'demo_uav_22': return $r('app.media.demo_uav_22');
    case 'demo_uav_23': return $r('app.media.demo_uav_23');
    case 'demo_uav_24': return $r('app.media.demo_uav_24');
    case 'demo_uav_25': return $r('app.media.demo_uav_25');
    default: return $r('app.media.demo_uav_26');
  }
}
