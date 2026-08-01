import { describe, expect, it } from '@ohos/hypium';
import { OverlayMapper, OverlayMappingOptions } from '../main/ets/inference/OverlayMapper';
import { InferencePrediction, OverlayBox } from '../main/ets/models/InferenceModels';

export default function overlayMapperTest(): void {
  describe('OverlayMapper', () => {
    it('mapsEqualAspectCoordinates', 0, () => {
      const predictions: Array<InferencePrediction> = [{
        class_id: 0,
        class_name: 'box',
        confidence: 0.9,
        bbox: { x: 10, y: 20, width: 30, height: 40 }
      }];
      const mapped: Array<OverlayBox> = OverlayMapper.cover(predictions, 100, 100, 200, 200);
      expect(mapped.length).assertEqual(1);
      expect(mapped[0].x).assertEqual(20);
      expect(mapped[0].y).assertEqual(40);
      expect(mapped[0].width).assertEqual(60);
      expect(mapped[0].height).assertEqual(80);
    });

    it('clampsCenterCropCoordinates', 0, () => {
      const predictions: Array<InferencePrediction> = [{
        class_id: 1,
        class_name: 'wide',
        confidence: 0.8,
        bbox: { x: 0, y: 0, width: 200, height: 100 }
      }];
      const mapped: Array<OverlayBox> = OverlayMapper.cover(predictions, 200, 100, 100, 100);
      expect(mapped.length).assertEqual(1);
      expect(mapped[0].x).assertEqual(0);
      expect(mapped[0].y).assertEqual(0);
      expect(mapped[0].width).assertEqual(100);
      expect(mapped[0].height).assertEqual(100);
    });

    it('skipsPredictionsWithoutBoxes', 0, () => {
      const predictions: Array<InferencePrediction> = [{
        class_id: 2,
        class_name: 'classification',
        confidence: 0.7,
        bbox: null
      }];
      const mapped: Array<OverlayBox> = OverlayMapper.cover(predictions, 10, 10, 10, 10);
      expect(mapped.length).assertEqual(0);
    });

    it('mapsContainLetterboxCoordinates', 0, () => {
      const predictions: Array<InferencePrediction> = [{
        class_id: 3,
        class_name: 'full',
        confidence: 1,
        bbox: { x: 0, y: 0, width: 200, height: 100 }
      }];
      const options: OverlayMappingOptions = {
        fit: 'contain',
        rotation_degrees: 0,
        mirror_x: false
      };
      const mapped: Array<OverlayBox> = OverlayMapper.map(
        predictions, 200, 100, 100, 100, options);
      expect(mapped[0].x).assertEqual(0);
      expect(mapped[0].y).assertEqual(25);
      expect(mapped[0].width).assertEqual(100);
      expect(mapped[0].height).assertEqual(50);
    });

    it('mapsHorizontalMirrorCoordinates', 0, () => {
      const predictions: Array<InferencePrediction> = [{
        class_id: 4,
        class_name: 'mirror',
        confidence: 0.8,
        bbox: { x: 10, y: 20, width: 20, height: 30 }
      }];
      const options: OverlayMappingOptions = {
        fit: 'cover',
        rotation_degrees: 0,
        mirror_x: true
      };
      const mapped: Array<OverlayBox> = OverlayMapper.map(
        predictions, 100, 100, 100, 100, options);
      expect(mapped[0].x).assertEqual(70);
      expect(mapped[0].y).assertEqual(20);
      expect(mapped[0].width).assertEqual(20);
      expect(mapped[0].height).assertEqual(30);
    });

    it('mapsClockwiseRotationCoordinates', 0, () => {
      const predictions: Array<InferencePrediction> = [{
        class_id: 5,
        class_name: 'rotated',
        confidence: 0.8,
        bbox: { x: 10, y: 5, width: 20, height: 10 }
      }];
      const options: OverlayMappingOptions = {
        fit: 'cover',
        rotation_degrees: 90,
        mirror_x: false
      };
      const mapped: Array<OverlayBox> = OverlayMapper.map(
        predictions, 100, 50, 50, 100, options);
      expect(mapped[0].x).assertEqual(35);
      expect(mapped[0].y).assertEqual(10);
      expect(mapped[0].width).assertEqual(10);
      expect(mapped[0].height).assertEqual(20);
    });
  });
}
