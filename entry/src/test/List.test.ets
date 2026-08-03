import overlayMapperTest from './OverlayMapper.test';
import datasetCollectionServiceTest from './DatasetCollectionService.test';
import privacyConsentTest from './PrivacyConsent.test';
import sessionSecurityTest from './SessionSecurity.test';

export default function testsuite(): void {
  overlayMapperTest();
  datasetCollectionServiceTest();
  privacyConsentTest();
  sessionSecurityTest();
}
