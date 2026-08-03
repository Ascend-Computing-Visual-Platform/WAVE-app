import { describe, expect, it } from '@ohos/hypium';
import { SensitiveDataRedactor } from '../main/ets/security/SensitiveDataRedactor';
import { AppSession } from '../main/ets/state/AppSession';

export default function sessionSecurityTest(): void {
  describe('SessionSecurity', () => {
    it('clearsTokenFromMemory', 0, () => {
      const session: AppSession = AppSession.shared();
      session.setAuthenticated('secret-token', {
        id: 1,
        username: 'tester'
      });
      session.clear();
      expect(session.token()).assertEqual('');
      expect(session.isAuthenticated()).assertFalse();
    });

    it('redactsSensitiveServerMessages', 0, () => {
      const value: string = SensitiveDataRedactor.redact(
        'Authorization: Bearer abc.def token=plain password:guess');
      expect(value.includes('abc.def')).assertFalse();
      expect(value.includes('plain')).assertFalse();
      expect(value.includes('guess')).assertFalse();
    });
  });
}
