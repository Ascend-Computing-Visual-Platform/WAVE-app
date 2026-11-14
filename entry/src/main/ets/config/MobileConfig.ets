import {
  ALLOW_CUSTOM_API_ADDRESS,
  API_BASE_URL,
  DEMO_MODE,
  ENABLE_INTERNAL_DIAGNOSTICS,
  ENABLE_MOCK_GRANT_UI
} from 'BuildProfile';

export const DEFAULT_API_ADDRESS: string = API_BASE_URL;
export const CUSTOM_API_ADDRESS_ENABLED: boolean = ALLOW_CUSTOM_API_ADDRESS;
export const MOCK_GRANT_UI_ENABLED: boolean = ENABLE_MOCK_GRANT_UI;
export const INTERNAL_DIAGNOSTICS_ENABLED: boolean = ENABLE_INTERNAL_DIAGNOSTICS;
export const RELEASE_API_PLACEHOLDER: string = '@param:waveReleaseApiBaseUrl';

// 演示构建（buildMode=demo）开启：ApiClient 不发起网络请求，改由 demo/DemoCloud 应答。
// 只用于录制功能展示视频；debug/release 构建恒为 false。
export const DEMO_BUILD: boolean = DEMO_MODE;

// Compatibility alias for components refreshed on the PR branch.
export const DEFAULT_DEV_API_ADDRESS: string = DEFAULT_API_ADDRESS;
