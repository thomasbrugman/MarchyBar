"""Run `marchybar prepare` with stand-ins for the download, the signature check and the compiler."""
import hashlib
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).parents[1]
SCRIPT = (ROOT / 'bin/marchybar').read_text()
SHA256 = re.search(r'^RENDERER_SHA256=(.*)$', SCRIPT, re.M)[1]


class RendererTest(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        self.log = self.root / 'log'
        self.log.touch()
        self.plugin = self.root / 'plugin'
        (self.plugin / 'bin').mkdir(parents=True)
        (self.root / 'stubs').mkdir()
        shutil.copytree(ROOT / 'native', self.plugin / 'native')
        for name in ['binding.gyp', 'package.json', 'package-lock.json', 'manifest.json', 'bin/release-file.sh']:
            shutil.copy(ROOT / name, self.plugin / name)
        (self.plugin / 'bin/marchybar').write_text(SCRIPT.replace(SHA256, hashlib.sha256(b'ready-made').hexdigest()))
        self.command('uname', 'echo "${MACHINE:-x86_64}"')
        self.command('curl', '''while [[ $1 != -o ]]; do shift; done
[[ -z ${OFFLINE:-} ]] || exit 6
printf %s "${CONTENT:-ready-made}" > "$2"''')
        self.command('gh', 'exit "${SIGNATURE:-0}"')
        self.command('node', 'exit "${LOADS:-0}"')
        self.command('npm', '[[ $1 != run ]] || { mkdir -p build/Release; printf built > build/Release/drm_backend.node; }')
        for name in ['make', 'c++', 'pkg-config']:
            self.command(name, '[[ -z ${NO_TOOLS:-} ]]')

    def command(self, name, body):
        file = self.root / 'stubs' / name
        file.write_text(f'#!/bin/bash\necho "{name} $*" >> "$LOG"\n{body}\n')
        file.chmod(0o755)

    def run_marchybar(self, action='prepare', **env):
        self.log.write_text('')
        result = subprocess.run(['/bin/bash', str(self.plugin / 'bin/marchybar'), action], capture_output=True, text=True, timeout=20,
                                env={'PATH': f'{self.root}/stubs:/usr/bin:/bin', 'HOME': str(self.root), 'LOG': str(self.log), **env})
        return result, [line.split()[0] for line in self.log.read_text().splitlines()]

    def renderer(self):
        found = list(self.root.glob('.cache/marchybar/native/*/build/Release/drm_backend.node'))
        return found[0].read_text() if found else None

    def test_ready_made_renderer_is_used_without_compiling(self):
        result, log = self.run_marchybar()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.renderer(), 'ready-made')
        self.assertNotIn('npm', log)
        _, log = self.run_marchybar()
        self.assertEqual(log, [], 'the cached renderer is reused')

    def test_anything_wrong_with_it_builds_from_source(self):
        for env in [{'OFFLINE': '1'}, {'CONTENT': 'other'}, {'SIGNATURE': '1'}, {'LOADS': '1'}, {'MACHINE': 'aarch64'}]:
            with self.subTest(env):
                shutil.rmtree(self.root / '.cache', ignore_errors=True)
                result, _ = self.run_marchybar(**env)
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual(self.renderer(), 'built')
                # Service.qml shows such a line as an error, and this is not one.
                self.assertNotRegex(result.stderr, 'Error|failed|Missing')

    def test_changed_sources_are_always_built(self):
        with (self.plugin / 'native/src/binding.cpp').open('a') as file:
            file.write('// changed')
        _, log = self.run_marchybar()
        self.assertEqual(self.renderer(), 'built')
        self.assertNotIn('curl', log)

    def test_same_sources_in_every_language(self):
        for locale in subprocess.run(['locale', '-a'], capture_output=True, text=True).stdout.split():
            with self.subTest(locale):
                shutil.rmtree(self.root / '.cache', ignore_errors=True)
                self.run_marchybar(LC_ALL=locale)
                self.assertEqual(self.renderer(), 'ready-made')

    def test_without_build_tools_it_asks_for_setup_and_does_not_keep_downloading(self):
        broken = {'OFFLINE': '1', 'NO_TOOLS': '1'}
        (self.root / 'stubs/npm').unlink()
        for action, downloads in [('daemon', True), ('daemon', False), ('prepare', True)]:
            with self.subTest(action, downloads=downloads):
                result, log = self.run_marchybar(action, **broken)
                self.assertEqual(result.returncode, 3)
                self.assertIn('Missing packages', result.stderr)
                self.assertEqual('curl' in log, downloads)


if __name__ == '__main__':
    unittest.main()
