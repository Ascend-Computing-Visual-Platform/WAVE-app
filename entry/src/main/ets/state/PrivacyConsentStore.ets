import { Context } from '@kit.AbilityKit';
import { JSON } from '@kit.ArkTS';
import { preferences } from '@kit.ArkData';
import { PRIVACY_POLICY_VERSION } from '../legal/LegalContent';

const STORE_NAME: string = 'wave.mobile.privacy-consent';
const CONSENT_KEY: string = 'consent-record';

export interface PrivacyConsentRecord {
  policy_version: string;
  consented_at: string;
}

export class PrivacyConsentPolicy {
  static isCurrent(record: PrivacyConsentRecord | null): boolean {
    return record !== null && record.policy_version === PRIVACY_POLICY_VERSION &&
      record.consented_at.length > 0;
  }
}

export class PrivacyConsentStore {
  async load(context: Context): Promise<PrivacyConsentRecord | null> {
    try {
      const store: preferences.Preferences = await preferences.getPreferences(context, STORE_NAME);
      const value: preferences.ValueType = await store.get(CONSENT_KEY, '');
      if (typeof value !== 'string' || value.length === 0) {
        return null;
      }
      return JSON.parse(value) as PrivacyConsentRecord;
    } catch (error) {
      return null;
    }
  }

  async consent(context: Context): Promise<PrivacyConsentRecord> {
    const record: PrivacyConsentRecord = {
      policy_version: PRIVACY_POLICY_VERSION,
      consented_at: new Date().toISOString()
    };
    try {
      const store: preferences.Preferences = await preferences.getPreferences(context, STORE_NAME);
      await store.put(CONSENT_KEY, JSON.stringify(record));
      await store.flush();
      return record;
    } catch (error) {
      throw new Error('无法保存隐私同意记录');
    }
  }

  async withdraw(context: Context): Promise<void> {
    try {
      const store: preferences.Preferences = await preferences.getPreferences(context, STORE_NAME);
      await store.delete(CONSENT_KEY);
      await store.flush();
    } catch (error) {
    }
  }
}
