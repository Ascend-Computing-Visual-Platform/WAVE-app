#!/usr/bin/env node
/**
 * Rewrite the release build profile for the public OpenHarmony 6.1 SDK.
 *
 * The repository targets a HarmonyOS 6.1.1(24) SDK that is only available
 * through DevEco Studio. CI builds against the public OpenHarmony 6.1-LTS SDK
 * instead: same ArkTS sources, OpenHarmony runtime, API 23, signed with the
 * AppGallery release certificate.
 *
 * Required environment:
 *   SIGNING_P12, SIGNING_P7B, SIGNING_CHAIN_PEM
 *   SIGNING_STORE_PASSWORD, SIGNING_KEY_ALIAS, SIGNING_KEY_PASSWORD
 */
import { readFileSync, writeFileSync, existsSync } from 'node:fs';
import path from 'node:path';
import process from 'node:process';

const root = process.env.GITHUB_WORKSPACE || process.cwd();

function requireEnv(name) {
  const value = process.env[name];
  if (!value) throw new Error(`${name} is required`);
  return value;
}

function readJson(file) {
  return JSON.parse(readFileSync(file, 'utf8'));
}

function writeJson(file, value) {
  writeFileSync(file, `${JSON.stringify(value, null, 2)}\n`);
}

const p12 = requireEnv('SIGNING_P12');
const p7b = requireEnv('SIGNING_P7B');
const chain = requireEnv('SIGNING_CHAIN_PEM');
for (const file of [p12, p7b, chain]) {
  if (!existsSync(file)) throw new Error(`signing file not found: ${file}`);
}

const buildProfilePath = path.join(root, 'build-profile.json5');
const profile = readJson(buildProfilePath);
const product = profile?.app?.products?.[0];
if (!product) throw new Error('build-profile.json5 has no default product');

profile.app.signingConfigs = [{
  name: 'release',
  type: 'HarmonyOS',
  material: {
    certpath: path.resolve(chain),
    storePassword: requireEnv('SIGNING_STORE_PASSWORD'),
    keyAlias: requireEnv('SIGNING_KEY_ALIAS'),
    keyPassword: requireEnv('SIGNING_KEY_PASSWORD'),
    profile: path.resolve(p7b),
    signAlg: 'SHA256withECDSA',
    storeFile: path.resolve(p12),
  },
}];
product.signingConfig = 'release';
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

console.log(`OpenHarmony build prepared: target 6.1.0(23), runtime OpenHarmony, signing key ${path.basename(p12)}`);
