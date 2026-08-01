import {
  InferenceBoundingBox,
  InferencePrediction,
  OverlayBox
} from '../models/InferenceModels';

export interface OverlayMappingOptions {
  fit: 'cover' | 'contain';
  rotation_degrees: number;
  mirror_x: boolean;
}

interface MappingPoint {
  x: number;
  y: number;
}

interface RotatedSize {
  width: number;
  height: number;
}

export class OverlayMapper {
  static cover(predictions: Array<InferencePrediction>, imageWidth: number, imageHeight: number,
    viewWidth: number, viewHeight: number): Array<OverlayBox> {
    const options: OverlayMappingOptions = {
      fit: 'cover',
      rotation_degrees: 0,
      mirror_x: false
    };
    return OverlayMapper.map(
      predictions, imageWidth, imageHeight, viewWidth, viewHeight, options);
  }

  static map(predictions: Array<InferencePrediction>, imageWidth: number, imageHeight: number,
    viewWidth: number, viewHeight: number, options: OverlayMappingOptions): Array<OverlayBox> {
    const mapped: Array<OverlayBox> = [];
    if (imageWidth <= 0 || imageHeight <= 0 || viewWidth <= 0 || viewHeight <= 0) {
      return mapped;
    }
    const rotation: number = OverlayMapper.normalizedRotation(options.rotation_degrees);
    const rotatedSize: RotatedSize = OverlayMapper.rotatedSize(imageWidth, imageHeight, rotation);
    const fitScale: number = options.fit === 'contain' ?
      Math.min(viewWidth / rotatedSize.width, viewHeight / rotatedSize.height) :
      Math.max(viewWidth / rotatedSize.width, viewHeight / rotatedSize.height);
    const offsetX: number = (viewWidth - rotatedSize.width * fitScale) / 2;
    const offsetY: number = (viewHeight - rotatedSize.height * fitScale) / 2;

    predictions.forEach((prediction: InferencePrediction) => {
      const source: InferenceBoundingBox | null | undefined = prediction.bbox;
      if (!source || source.width <= 0 || source.height <= 0) {
        return;
      }
      const corners: Array<MappingPoint> = [
        OverlayMapper.transformPoint(source.x, source.y, imageWidth, imageHeight, rotation),
        OverlayMapper.transformPoint(
          source.x + source.width, source.y, imageWidth, imageHeight, rotation),
        OverlayMapper.transformPoint(
          source.x, source.y + source.height, imageWidth, imageHeight, rotation),
        OverlayMapper.transformPoint(
          source.x + source.width, source.y + source.height, imageWidth, imageHeight, rotation)
      ];
      let minimumX: number = rotatedSize.width;
      let maximumX: number = 0;
      let minimumY: number = rotatedSize.height;
      let maximumY: number = 0;
      corners.forEach((corner: MappingPoint) => {
        const transformedX: number = options.mirror_x ? rotatedSize.width - corner.x : corner.x;
        minimumX = Math.min(minimumX, transformedX);
        maximumX = Math.max(maximumX, transformedX);
        minimumY = Math.min(minimumY, corner.y);
        maximumY = Math.max(maximumY, corner.y);
      });
      const left: number = OverlayMapper.clamp(minimumX * fitScale + offsetX, 0, viewWidth);
      const top: number = OverlayMapper.clamp(minimumY * fitScale + offsetY, 0, viewHeight);
      const right: number = OverlayMapper.clamp(maximumX * fitScale + offsetX, 0, viewWidth);
      const bottom: number = OverlayMapper.clamp(maximumY * fitScale + offsetY, 0, viewHeight);
      if (right <= left || bottom <= top) {
        return;
      }
      const overlay: OverlayBox = {
        x: left,
        y: top,
        width: right - left,
        height: bottom - top,
        label: prediction.class_name,
        confidence: prediction.confidence
      };
      mapped.push(overlay);
    });
    return mapped;
  }

  private static normalizedRotation(value: number): number {
    const normalized: number = ((Math.round(value / 90) * 90) % 360 + 360) % 360;
    return normalized;
  }

  private static rotatedSize(width: number, height: number, rotation: number): RotatedSize {
    const size: RotatedSize = rotation === 90 || rotation === 270 ? {
      width: height,
      height: width
    } : {
      width: width,
      height: height
    };
    return size;
  }

  private static transformPoint(x: number, y: number, width: number,
    height: number, rotation: number): MappingPoint {
    if (rotation === 90) {
      const point: MappingPoint = { x: height - y, y: x };
      return point;
    }
    if (rotation === 180) {
      const point: MappingPoint = { x: width - x, y: height - y };
      return point;
    }
    if (rotation === 270) {
      const point: MappingPoint = { x: y, y: width - x };
      return point;
    }
    const point: MappingPoint = { x: x, y: y };
    return point;
  }

  private static clamp(value: number, minimum: number, maximum: number): number {
    return Math.min(Math.max(value, minimum), maximum);
  }
}
