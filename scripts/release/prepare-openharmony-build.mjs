#!/usr/bin/env node
/**
 * Rewrite the release build profile for the public OpenHarmony 6.1 SDK.
 *
 * The repository targets a HarmonyOS 6.1.1(24) SDK that is only available
 * through DevEco Studio. CI builds against the public OpenHarmony 6.1-LTS SDK
 * instead: same ArkTS sources, OpenHarmony runtime, API 23.
 *
 * The APP is built unsigned here and signed afterwards by
 * scripts/release/sign-openharmony.sh. Do not add a signingConfig to the
 * profile: Hvigor's in-build SignHap task expects DevEco's encrypted
 * "material" directory, which CI does not have.
 */
import { readFileSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import process from 'node:process';

const root = process.env.GITHUB_WORKSPACE || process.cwd();

function readJson(file) {
  return JSON.parse(readFileSync(file, 'utf8'));
}

function writeJson(file, value) {
  writeFileSync(file, `${JSON.stringify(value, null, 2)}\n`);
}

const buildProfilePath = path.join(root, 'build-profile.json5');
const profile = readJson(buildProfilePath);
const product = profile?.app?.products?.[0];
if (!product) throw new Error('build-profile.json5 has no default product');

profile.app.signingConfigs = [];
delete product.signingConfig;
product.targetSdkVersion = '6.1.0(23)';
product.compatibleSdkVersion = '6.0.0(20)';
product.compileSdkVersion = '6.1.0(23)';
product.runtimeOS = 'OpenHarmony';
writeJson(buildProfilePath, profile);

const modulePath = path.join(root, 'entry/src/main/module.json5');
const moduleConfig = readJson(modulePath);
if (!moduleConfig?.module) throw new Error('module.json5 has no module block');
moduleConfig.module.deviceTypes = ['default'];
writeJson(modulePath, moduleConfig);

console.log('OpenHarmony build prepared: target 6.1.0(23), runtime OpenHarmony, unsigned output');
