#!/usr/bin/env python3
"""Check release configuration and the actual (possibly nested/signed) ZIP payload.

This does not verify signatures or replace device/AGC testing.
"""
import argparse
import hashlib
import io
import json
from pathlib import Path
import re
import zipfile
from urllib.parse import urlsplit


def check_url(value):
    url = urlsplit(value)
    if (not value or value != value.strip() or url.scheme != 'https' or
            not url.hostname or any(c in value for c in '@?#') or
            not url.path.rstrip('/').endswith('/api/v1')):
        raise ValueError('Release API must be HTTPS, end in /api/v1, with no credentials/query/fragment')
    return value.rstrip('/')


def check_profile(file, expected_api):
    text = Path(file).read_text(encoding='utf-8')
    for flag in ['DEBUG', 'ALLOW_CUSTOM_API_ADDRESS', 'ENABLE_MOCK_GRANT_UI',
                 'ENABLE_INTERNAL_DIAGNOSTICS', 'DEMO_MODE']:
        if not re.search(r'export const ' + flag + r' = false;', text):
            raise ValueError(f'Generated BuildProfile: {flag} must be false')
    match = re.search(r"export const API_BASE_URL = ['\"]([^'\"]+)['\"];", text)
    if not match or check_url(match[1]) != expected_api:
        raise ValueError('Generated BuildProfile API does not match the expected release API')


def check_device_declarations(value, label):
    if isinstance(value, dict):
        for key, child in value.items():
            if key in ('deviceType', 'deviceTypes') and child != ['phone']:
                raise ValueError(f'{label}: {key} must be ["phone"], got {child!r}')
            check_device_declarations(child, label)
    elif isinstance(value, list):
        for child in value:
            check_device_declarations(child, label)


def check_hap(data, label, expected_api):
    with zipfile.ZipFile(io.BytesIO(data)) as archive:
        manifest = json.loads(archive.read('module.json'))
        app = manifest['app']
        if app.get('bundleName') != 'com.wavecloud.mobile':
            raise ValueError(f'{label}: unexpected bundle name')
        if app.get('debug') is not False or app.get('buildMode') != 'release':
            raise ValueError(f'{label}: not a release build')
        if manifest['module'].get('deviceTypes') != ['phone']:
            raise ValueError(f'{label}: module.deviceTypes must be ["phone"]')
        check_device_declarations(manifest, label)
        if 'pack.info' in archive.namelist():
            check_device_declarations(json.loads(archive.read('pack.info')), label + '/pack.info')
        bytecode = [archive.read(n) for n in archive.namelist() if n.endswith('.abc')]
        if any(b'@param:waveReleaseApiBaseUrl' in b for b in bytecode):
            raise ValueError(f'{label}: unresolved API placeholder in compiled ABC')
        if not bytecode or not any(expected_api.encode() in b for b in bytecode):
            raise ValueError(f'{label}: expected API URL missing from compiled ABC')
        return {'hap': label, 'versionCode': app['versionCode'],
                'deviceTypes': manifest['module']['deviceTypes'],
                'compileSdkType': app.get('compileSdkType')}


def check_package(file, expected_api):
    expected_api = check_url(expected_api)
    file = Path(file)
    data = file.read_bytes()
    if file.suffix == '.hap':
        results = [check_hap(data, file.name, expected_api)]
    elif file.suffix == '.app':
        with zipfile.ZipFile(io.BytesIO(data)) as archive:
            check_device_declarations(json.loads(archive.read('pack.info')), 'APP/pack.info')
            haps = [n for n in archive.namelist() if n.endswith('.hap')]
            if not haps:
                raise ValueError('APP has no inner HAP')
            results = [check_hap(archive.read(n), n, expected_api) for n in haps]
    else:
        raise ValueError('Expected .app or .hap')
    return {'package': str(file), 'sha256': hashlib.sha256(data).hexdigest(), 'modules': results}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('package', type=Path)
    parser.add_argument('--build-profile', type=Path)
    parser.add_argument('--expected-api', default='https://wave-acvp-cloud.site/api/v1')
    args = parser.parse_args()
    try:
        expected = check_url(args.expected_api)
        if args.build_profile:
            check_profile(args.build_profile, expected)
        result = check_package(args.package, expected)
    except (ValueError, KeyError, OSError, zipfile.BadZipFile) as error:
        parser.exit(1, f'APPGALLERY_PACKAGE_CHECK=FAIL: {error}\n')
    print(json.dumps(result, indent=2))
    print('APPGALLERY_PACKAGE_CHECK=PASS (configuration only; signatures and device tests are separate)')


if __name__ == '__main__':
    main()
