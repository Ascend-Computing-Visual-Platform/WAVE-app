import {
  ALLOW_CUSTOM_API_ADDRESS,
  API_BASE_URL,
  ENABLE_INTERNAL_DIAGNOSTICS,
  ENABLE_MOCK_GRANT_UI
} from 'BuildProfile';

export const DEFAULT_API_ADDRESS: string = API_BASE_URL;
export const CUSTOM_API_ADDRESS_ENABLED: boolean = ALLOW_CUSTOM_API_ADDRESS;
export const MOCK_GRANT_UI_ENABLED: boolean = ENABLE_MOCK_GRANT_UI;
export const INTERNAL_DIAGNOSTICS_ENABLED: boolean = ENABLE_INTERNAL_DIAGNOSTICS;
export const RELEASE_API_PLACEHOLDER: string = '@param:waveReleaseApiBaseUrl';

// Compatibility alias for components refreshed on the PR branch.
export const DEFAULT_DEV_API_ADDRESS: string = DEFAULT_API_ADDRESS;
