import { image } from '@kit.ImageKit';

export interface CompressedFrame {
  data: ArrayBuffer;
  original_width: number;
  original_height: number;
  output_width: number;
  output_height: number;
  quality: number;
}

export class FrameCompressor {
  async jpeg(sourceData: ArrayBuffer, maxLongEdge: number = 640,
    quality: number = 72): Promise<CompressedFrame> {
    const source: image.ImageSource = image.createImageSource(sourceData);
    const packer: image.ImagePacker = image.createImagePacker();
    let pixelMap: image.PixelMap | null = null;
    try {
      const info: image.ImageInfo = await source.getImageInfo();
      const originalWidth: number = info.size.width;
      const originalHeight: number = info.size.height;
      if (originalWidth <= 0 || originalHeight <= 0) {
        throw new Error('摄像头 JPEG 尺寸无效');
      }
      const longEdge: number = Math.max(originalWidth, originalHeight);
      const scale: number = Math.min(1, maxLongEdge / longEdge);
      const outputWidth: number = Math.max(1, Math.round(originalWidth * scale));
      const outputHeight: number = Math.max(1, Math.round(originalHeight * scale));
      const desiredSize: image.Size = {
        width: outputWidth,
        height: outputHeight
      };
      const decodeOptions: image.DecodingOptions = {
        desiredSize: desiredSize,
        editable: false
      };
      pixelMap = await source.createPixelMap(decodeOptions);
      const packingOptions: image.PackingOption = {
        format: 'image/jpeg',
        quality: quality,
        bufferSize: 2 * 1024 * 1024,
        needsPackProperties: false
      };
      let output: ArrayBuffer;
      try {
        output = await packer.packToData(pixelMap, packingOptions);
      } catch (error) {
        if (error instanceof Error) {
          throw new Error(`JPEG 压缩失败：${error.message}`);
        }
        throw new Error('JPEG 压缩失败');
      }
      const frame: CompressedFrame = {
        data: output,
        original_width: originalWidth,
        original_height: originalHeight,
        output_width: outputWidth,
        output_height: outputHeight,
        quality: quality
      };
      return frame;
    } finally {
      if (pixelMap) {
        try {
          await pixelMap.release();
        } catch (error) {
        }
      }
      try {
        await source.release();
      } catch (error) {
      }
      try {
        await packer.release();
      } catch (error) {
      }
    }
  }
}
