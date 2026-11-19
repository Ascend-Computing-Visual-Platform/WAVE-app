import { hvigor } from '@ohos/hvigor';
import { hapTasks, OhosHapContext, OhosPluginId } from '@ohos/hvigor-ohos-plugin';

// buildProfileFields are literals: Hvigor does not resolve @param: strings here.
// Apply overrides through the build API so IDE, wrapper and CI share the same path.
hvigor.afterNodeEvaluate((node) => {
  const context = node.getContext(OhosPluginId.OHOS_HAP_PLUGIN) as OhosHapContext;
  if (!context || context.getBuildMode() !== 'release') {
    return;
  }
  const profile = context.getBuildProfileOpt();
  const release = profile.buildOptionSet?.find((option) => option.name === 'release');
  const fields = release?.arkOptions?.buildProfileFields as Record<string, unknown> | undefined;
  if (!fields) {
    throw new Error('Release buildProfileFields are missing');
  }
  const value = hvigor.getParameter().getExtParam('waveReleaseApiBaseUrl') ??
    process.env.WAVE_RELEASE_API_BASE_URL ?? fields.API_BASE_URL;
  if (typeof value !== 'string' || value !== value.trim()) {
    throw new Error('Release API URL must be a non-empty HTTPS URL');
  }
  const url = new URL(value);
  if (url.protocol !== 'https:' || url.username || url.password ||
    value.includes('@') || value.includes('?') || value.includes('#') ||
    !url.pathname.replace(/\/$/, '').endsWith('/api/v1')) {
    throw new Error('Release API URL must use HTTPS, end in /api/v1 and contain no credentials, query or fragment');
  }
  for (const flag of ['ALLOW_CUSTOM_API_ADDRESS', 'ENABLE_MOCK_GRANT_UI',
    'ENABLE_INTERNAL_DIAGNOSTICS', 'DEMO_MODE']) {
    if (fields[flag] !== false) {
      throw new Error(`Release flag ${flag} must be false`);
    }
  }
  fields.API_BASE_URL = value.replace(/\/$/, '');
  context.setBuildProfileOpt(profile);
});

export default {
  system: hapTasks,
  plugins: []
}
