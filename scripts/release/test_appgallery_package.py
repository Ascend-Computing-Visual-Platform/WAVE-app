"""Regression fixtures for the defects that escaped source-only checks."""
import importlib.util
import io
import json
import os
from pathlib import Path
import tempfile
import subprocess
import unittest
import zipfile

spec = importlib.util.spec_from_file_location('checker', Path(__file__).with_name('check-appgallery-package.py'))
checker = importlib.util.module_from_spec(spec)
spec.loader.exec_module(checker)
API = 'https://wave-acvp-cloud.site/api/v1'


def archive(files):
    buffer = io.BytesIO()
    with zipfile.ZipFile(buffer, 'w', zipfile.ZIP_DEFLATED) as output:
        for name, data in files.items():
            output.writestr(name, data)
    return buffer.getvalue()


def hap(device='phone', placeholder=False, debug=False):
    manifest = {'app': {'bundleName': 'com.wavecloud.mobile', 'debug': debug,
                        'buildMode': 'debug' if debug else 'release', 'versionCode': 2000000},
                'module': {'deviceTypes': [device]}}
    return archive({'module.json': json.dumps(manifest),
                    'ets/modules.abc': API.encode() + (b'@param:waveReleaseApiBaseUrl' if placeholder else b'')})


class ReleasePackageChecks(unittest.TestCase):
    def test_ci_preparation_preserves_phone(self):
        root = Path(__file__).resolve().parents[2]
        with tempfile.TemporaryDirectory() as folder:
            work = Path(folder)
            (work / 'entry/src/main').mkdir(parents=True)
            (work / 'build-profile.json5').write_bytes((root / 'build-profile.json5').read_bytes())
            module = work / 'entry/src/main/module.json5'
            module.write_bytes((root / 'entry/src/main/module.json5').read_bytes())
            result = subprocess.run(['node', str(root / 'scripts/release/prepare-openharmony-build.mjs')],
                                    env={**os.environ, 'GITHUB_WORKSPACE': str(work)},
                                    capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(json.loads(module.read_text())['module']['deviceTypes'], ['phone'])

    def check_app(self, inner, device='phone'):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / 'release.app'
            path.write_bytes(archive({'entry.hap': inner, 'pack.info': json.dumps({
                'packages': [{'deviceType': [device]}]})}))
            return checker.check_package(path, API)

    def test_compressed_inner_hap_is_inspected(self):
        with self.assertRaisesRegex(ValueError, 'unresolved API placeholder'):
            self.check_app(hap(placeholder=True))

    def test_inner_device_type_cannot_be_hidden_by_correct_outer_manifest(self):
        with self.assertRaisesRegex(ValueError, 'deviceTypes'):
            self.check_app(hap(device='default'))

    def test_outer_pack_info_must_also_match(self):
        with self.assertRaisesRegex(ValueError, 'deviceType'):
            self.check_app(hap(), device='default')

    def test_debug_package_is_rejected(self):
        with self.assertRaisesRegex(ValueError, 'not a release build'):
            self.check_app(hap(debug=True))

    def test_release_package_passes(self):
        self.assertEqual(self.check_app(hap())['modules'][0]['deviceTypes'], ['phone'])

    def test_unresolved_generated_config_is_rejected_even_with_valid_url_elsewhere(self):
        with tempfile.TemporaryDirectory() as folder:
            profile = Path(folder) / 'BuildProfile.ets'
            flags = ['DEBUG', 'ALLOW_CUSTOM_API_ADDRESS', 'ENABLE_MOCK_GRANT_UI',
                     'ENABLE_INTERNAL_DIAGNOSTICS', 'DEMO_MODE']
            profile.write_text('\n'.join(f'export const {f} = false;' for f in flags) +
                               "\nexport const API_BASE_URL = '@param:waveReleaseApiBaseUrl';")
            with self.assertRaises(ValueError):
                checker.check_profile(profile, API)


if __name__ == '__main__':
    unittest.main()
