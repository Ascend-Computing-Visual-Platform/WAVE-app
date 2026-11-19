#!/usr/bin/env python3
"""Exercise launch/resume on an already-installed, logged-out WAVE test device.

Does not install, clear data, accept privacy consent or log in. HDC target is
explicit. This smoke test covers launch/UI regressions, not all app features.
"""
import argparse
import json
from pathlib import Path
import re
import subprocess
import time


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--hdc', required=True)
    parser.add_argument('--target', required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)

    def hdc(*command):
        result = subprocess.run([args.hdc, '-t', args.target, *command],
                                capture_output=True, encoding='utf-8', errors='replace', timeout=30)
        if result.returncode or '[Fail]' in result.stdout:
            raise RuntimeError(result.stderr + result.stdout)
        return result.stdout

    def start():
        result = hdc('shell', 'aa', 'start', '-a', 'EntryAbility', '-b', 'com.wavecloud.mobile')
        if 'start ability successfully' not in result:
            raise RuntimeError(result)

    def texts(node):
        if isinstance(node, dict):
            value = node.get('attributes', {}).get('text')
            if value:
                yield value
            for key, child in node.items():
                if key != 'attributes':
                    yield from texts(child)
        elif isinstance(node, list):
            for child in node:
                yield from texts(child)

    def verify(label):
        time.sleep(2)
        pid = hdc('shell', 'pidof', 'com.wavecloud.mobile').strip()
        if not pid.isdigit():
            raise RuntimeError(f'{label}: application process missing: {pid}')
        remote = '/data/local/tmp/wave-smoke.json'
        local = args.output / f'{label}.json'
        hdc('shell', 'uitest', 'dumpLayout', '-b', 'com.wavecloud.mobile', '-p', remote)
        hdc('file', 'recv', remote, str(local))
        layout = json.loads(local.read_text(encoding='utf-8'))
        visible = set(texts(layout))
        if not visible.intersection({'登录', '使用前请阅读', '首页', '项目', '任务', '我的'}):
            raise RuntimeError(f'{label}: expected login/privacy/dashboard UI missing')
        if visible.intersection({'首页', '项目', '任务', '我的'}):
            for tab, x in [('首页', 160), ('项目', 500), ('任务', 820), ('我的', 1155)]:
                hdc('shell', 'uitest', 'uiInput', 'click', str(x), '2640')
                time.sleep(1)
                check_remote = '/data/local/tmp/wave-smoke-nav.json'
                check_local = args.output / f'{label}-{tab}.json'
                hdc('shell', 'uitest', 'dumpLayout', '-b', 'com.wavecloud.mobile', '-p', check_remote)
                hdc('file', 'recv', check_remote, str(check_local))
                check_visible = set(texts(json.loads(check_local.read_text(encoding='utf-8'))))
                if tab not in check_visible:
                    raise RuntimeError(f'{label}: navigation to {tab} failed')
        logs = hdc('shell', 'hilog', '-x', '-P', pid)
        (args.output / f'{label}.log').write_text(logs, encoding='utf-8')
        if re.search(r'normalizeBase|JsCrash|JsError|loadContent failed|unrecognized option', logs):
            raise RuntimeError(f'{label}: failure found in process log')
        print(f'{label}: PASS pid={pid}, WAVE UI visible', flush=True)
        return pid

    for index in range(1, 4):
        hdc('shell', 'aa', 'force-stop', 'com.wavecloud.mobile')
        start()
        cold_pid = verify(f'cold-{index}')
        hdc('shell', 'uitest', 'uiInput', 'keyEvent', 'Home')
        time.sleep(1)
        start()
        resumed_pid = verify(f'resume-{index}')
        if resumed_pid != cold_pid:
            raise RuntimeError('Process restarted during background/resume')
    print('EMULATOR_STARTUP_SMOKE=PASS (3 cold starts + 3 resumes)')


if __name__ == '__main__':
    main()
