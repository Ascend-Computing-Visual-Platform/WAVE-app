#!/usr/bin/env node
/**
 * Publish a signed HarmonyOS .app to AppGallery Connect.
 *
 * Required environment:
 *   SIGNED_APP                    Absolute path to the signed .app
 *   AGC_SERVICE_ACCOUNT_JSON_FILE Path to the AGC service-account JSON
 *   AGC_APP_ID                    Numeric AGC app ID
 *   RELEASE_NOTES                 What's new text (defaults to a release-tag note)
 *   RELEASE_TAG                   Release tag, used only for the default note
 *
 * The upload/registration APIs, 2-minute parse wait, and review submission
 * follow the documented AGC Connect API flow. The service-account JSON is
 * never printed.
 */
import { createHash, sign, constants } from 'node:crypto';
import { readFileSync, statSync } from 'node:fs';
import path from 'node:path';
import process from 'node:process';

const API = 'https://connect-api.cloud.huawei.com';
const TOKEN_AUDIENCE = 'https://oauth-login.cloud.huawei.com/oauth2/v3/token';
const UPLOAD_URL = `${API}/api/publish/v2/upload-url/for-obs`;
const PACKAGE_INFO_URL = `${API}/api/publish/v3/app-package-info`;
const COMPILE_STATUS_URL = `${API}/api/publish/v3/package/compile/status`;
const APP_INFO_URL = `${API}/api/publish/v3/app-info`;
const LANGUAGE_INFO_URL = `${API}/api/publish/v3/app-language-info`;
const SUBMIT_URL = `${API}/api/publish/v3/app-submit`;

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

function fail(message) {
  throw new Error(message);
}

function base64url(value) {
  return Buffer.from(JSON.stringify(value)).toString('base64url');
}

function serviceAccountToken(serviceAccount) {
  const now = Math.floor(Date.now() / 1000);
  const header = base64url({ alg: 'PS256', kid: serviceAccount.key_id, typ: 'JWT' });
  const payload = base64url({
    aud: serviceAccount.token_uri || TOKEN_AUDIENCE,
    iss: serviceAccount.sub_account,
    iat: now,
    exp: now + 3600,
  });
  const input = `${header}.${payload}`;
  const signature = sign('sha256', Buffer.from(input), {
    key: serviceAccount.private_key,
    padding: constants.RSA_PKCS1_PSS_PADDING,
    saltLength: 32,
  });
  return `${input}.${signature.toString('base64url')}`;
}

function apiUrl(endpoint, params) {
  const url = new URL(endpoint);
  url.search = new URLSearchParams(params).toString();
  return url.toString();
}

async function api(token, appId, method, endpoint, params, body, label) {
  const headers = new Headers();
  headers.set('Authorization', `Bearer ${token}`);
  headers.set('appId', appId);
  if (body !== undefined) headers.set('Content-Type', 'application/json');
  const response = await fetch(apiUrl(endpoint, params), {
    method,
    headers,
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const text = await response.text();
  let result;
  try {
    result = JSON.parse(text);
  } catch {
    result = { raw: text };
  }
  if (!response.ok) {
    fail(`${label}: HTTP ${response.status} ${text.slice(0, 500)}`);
  }
  if (result.ret && result.ret.code !== 0) {
    fail(`${label}: AGC ${result.ret.code} ${result.ret.msg}`);
  }
  return result;
}

async function uploadPackage({ file, appId, token }) {
  const metadata = statSync(file);
  if (!metadata.isFile() || metadata.size === 0) fail(`not a non-empty file: ${file}`);
  const data = readFileSync(file);
  const fileName = path.basename(file);
  const sha256 = createHash('sha256').update(data).digest('hex');

  const info = await api(token, appId, 'GET', UPLOAD_URL, {
    appId,
    fileName,
    sha256,
    contentLength: String(data.length),
    releaseType: '1',
  }, undefined, 'upload-url');
  if (!info.urlInfo || !info.urlInfo.url || !info.urlInfo.objectId) {
    fail('upload-url: AGC returned no url/objectId');
  }

  const headers = new Headers(info.urlInfo.headers || {});
  if (!headers.has('content-length')) headers.set('content-length', String(data.length));
  if (!headers.has('content-type')) headers.set('content-type', 'application/octet-stream');
  const put = await fetch(info.urlInfo.url, { method: 'PUT', headers, body: data });
  if (!put.ok) {
    fail(`OBS PUT: HTTP ${put.status} ${(await put.text()).slice(0, 300)}`);
  }

  const registration = await api(token, appId, 'PUT', PACKAGE_INFO_URL, { appId }, {
    fileName,
    objectId: info.urlInfo.objectId,
  }, 'package-register');
  if (!registration.packageId) fail('package-register: AGC returned no packageId');
  console.log(`uploaded ${fileName} (${data.length} bytes, sha256 ${sha256})`);
  console.log(`packageId ${registration.packageId}`);
  return { packageId: registration.packageId, fileName, sha256, size: data.length };
}

async function waitForPackage({ appId, packageId, token }) {
  // Huawei requires a two-minute wait after registration before review submission.
  await sleep(120_000);
  for (let attempt = 0; attempt < 17; attempt += 1) {
    const result = await api(token, appId, 'GET', COMPILE_STATUS_URL, {
      appId,
      pkgIds: packageId,
    }, undefined, 'compile-status');
    const entry = (result.pkgStateList || []).find((item) => item.pkgId === packageId);
    if (!entry) fail(`compile-status: no status for package ${packageId}`);
    const status = Number(entry.successStatus);
    if (status === 0) {
      console.log('package parsed successfully');
      return;
    }
    if (status === 2) fail(`compile-status: package ${packageId} failed to parse`);
    if (![0, 1, 2].includes(status)) {
      fail(`compile-status: unexpected status ${entry.successStatus}`);
    }
    if (attempt < 16) await sleep(30_000);
  }
  fail(`compile-status: timed out waiting for package ${packageId}`);
}

async function updateReleaseNotes({ appId, token, notes }) {
  const appInfo = await api(token, appId, 'GET', APP_INFO_URL, {
    appId,
    releaseType: '1',
  }, undefined, 'app-info');
  const lang = appInfo.appInfo && appInfo.appInfo.defaultLang;
  if (!lang) fail('app-info: no default language');
  const before = (appInfo.languages || []).find((item) => item.lang === lang);
  if (!before) fail(`app-info: no ${lang} language entry`);

  await api(token, appId, 'PUT', LANGUAGE_INFO_URL, {
    appId,
    releaseType: '1',
    releasePhase: '0',
  }, { lang, newFeatures: notes }, 'release-notes');

  const verified = await api(token, appId, 'GET', APP_INFO_URL, {
    appId,
    releaseType: '1',
  }, undefined, 'release-notes-verify');
  const after = (verified.languages || []).find((item) => item.lang === lang);
  if (!after || after.newFeatures !== notes) fail('release-notes: AGC did not confirm the update');
  for (const field of ['appName', 'appDesc', 'briefInfo']) {
    if (after[field] !== before[field]) fail(`release-notes: ${field} changed unexpectedly`);
  }
  console.log(`release notes updated for ${lang}`);
}

async function submitReview({ appId, token }) {
  await api(token, appId, 'POST', SUBMIT_URL, { appId }, {
    releaseType: 1,
    releasePhase: 0,
  }, 'submit-review');
  console.log('submitted for AppGallery review');
}

async function main() {
  const preflight = process.argv.includes('--preflight');
  const appId = process.env.AGC_APP_ID || '6917612654119139787';
  const serviceAccountPath = process.env.AGC_SERVICE_ACCOUNT_JSON_FILE;
  if (!serviceAccountPath) fail('AGC_SERVICE_ACCOUNT_JSON_FILE is required');

  const serviceAccount = JSON.parse(readFileSync(serviceAccountPath, 'utf8'));
  for (const field of ['key_id', 'sub_account', 'private_key']) {
    if (!serviceAccount[field]) fail(`service account is missing ${field}`);
  }

  const token = serviceAccountToken(serviceAccount);
  if (preflight) {
    const appInfo = await api(token, appId, 'GET', APP_INFO_URL, {
      appId,
      releaseType: '1',
    }, undefined, 'app-info');
    const info = appInfo.appInfo || {};
    console.log(`preflight ok: version ${info.versionNumber} (${info.versionCode}), releaseState ${info.releaseState}, reviewState ${info.reviewState}`);
    return;
  }

  const file = process.env.SIGNED_APP;
  if (!file) fail('SIGNED_APP is required');
  if (path.extname(file).toLowerCase() !== '.app') fail('SIGNED_APP must be a .app package');

  const notes = (process.env.RELEASE_NOTES || '').trim()
    || `WAVE ${process.env.RELEASE_TAG || ''} 版本更新`.trim();

  const uploaded = await uploadPackage({ file, appId, token });
  await waitForPackage({ appId, packageId: uploaded.packageId, token });
  await updateReleaseNotes({ appId, token, notes });
  await submitReview({ appId, token });

  console.log(`AGC publish complete: version ${process.env.RELEASE_TAG || 'unknown'}, packageId ${uploaded.packageId}`);
}

main().catch((error) => {
  console.error(`AGC publish failed: ${error.message}`);
  process.exitCode = 1;
});
