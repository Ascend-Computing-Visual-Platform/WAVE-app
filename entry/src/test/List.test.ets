import overlayMapperTest from './OverlayMapper.test';
import datasetCollectionServiceTest from './DatasetCollectionService.test';

export default function testsuite(): void {
  overlayMapperTest();
  datasetCollectionServiceTest();
}
