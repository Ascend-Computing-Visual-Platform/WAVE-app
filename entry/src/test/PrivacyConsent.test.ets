import { describe, expect, it } from '@ohos/hypium';
import {
  PrivacyConsentPolicy,
  PrivacyConsentRecord
} from '../main/ets/state/PrivacyConsentStore';
import { PRIVACY_POLICY_VERSION } from '../main/ets/legal/LegalContent';

export default function privacyConsentTest(): void {
  describe('PrivacyConsentPolicy', () => {
    it('acceptsOnlyCurrentPolicyWithTimestamp', 0, () => {
      const current: PrivacyConsentRecord = {
        policy_version: PRIVACY_POLICY_VERSION,
        consented_at: '2026-08-03T00:00:00.000Z'
      };
      const stale: PrivacyConsentRecord = {
        policy_version: 'old-version',
        consented_at: current.consented_at
      };
      expect(PrivacyConsentPolicy.isCurrent(current)).assertTrue();
      expect(PrivacyConsentPolicy.isCurrent(stale)).assertFalse();
      expect(PrivacyConsentPolicy.isCurrent(null)).assertFalse();
    });
  });
}
