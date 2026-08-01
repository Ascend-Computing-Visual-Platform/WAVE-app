import { describe, expect, it } from '@ohos/hypium';
import { ApiClient } from '../main/ets/services/ApiClient';
import { DatasetCollectionService } from '../main/ets/services/DatasetCollectionService';

export default function datasetCollectionServiceTest(): void {
  describe('DatasetCollectionService', () => {
    it('resolvesCurrentBackendPreviewPath', 0, () => {
      const client: ApiClient = new ApiClient('https://wave.example.com/api/v1');
      const service: DatasetCollectionService = new DatasetCollectionService(client);
      expect(service.previewUrl('/api/media/dataset-image?tk=signed'))
        .assertEqual('https://wave.example.com/api/media/dataset-image?tk=signed');
    });

    it('resolvesPreviewPathWithoutLeadingSlash', 0, () => {
      const client: ApiClient = new ApiClient('https://wave.example.com/api/v1');
      const service: DatasetCollectionService = new DatasetCollectionService(client);
      expect(service.previewUrl('api/media/dataset-image?tk=signed'))
        .assertEqual('https://wave.example.com/api/media/dataset-image?tk=signed');
    });

    it('keepsAbsolutePreviewUrl', 0, () => {
      const client: ApiClient = new ApiClient('https://wave.example.com/api/v1');
      const service: DatasetCollectionService = new DatasetCollectionService(client);
      expect(service.previewUrl('https://obs.example.com/image.jpg'))
        .assertEqual('https://obs.example.com/image.jpg');
    });
  });
}
