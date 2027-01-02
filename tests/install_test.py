"""Run bin/install.sh with stand-ins for every command that would change the system."""
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).parents[1]
SCRIPT = (ROOT / 'bin/install.sh').read_text()
PIN = dict(re.findall(r'^(SNAPSHOT|PACKAGE|PACKAGE_SHA256|HELPER_SHA256)=(.*)$', SCRIPT, re.M))
VERSION = json.loads((ROOT / 'manifest.json').read_text())['version']
CONTENT = b'a system package'


class InstallTest(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        self.log = self.root / 'log'
        self.log.touch()
        for name in ['bin', 'stubs', 'tmp']:
            (self.root / name).mkdir()
        self.command('omarchy', '')
        self.command('makepkg', '')
        self.command('sleep', '')
        self.command('uname', 'echo "${KERNEL}"')
        # Like curl -o FILE URL. The signature is whatever gh says about it.
        self.command('curl', '''while [[ $1 != -o ]]; do shift; done
[[ ${3##*.} != "${MISSING:-}" ]] || exit 22
cat "$PAYLOAD" > "$2"''')
        self.command('gh', 'exit "${SIGNATURE:-0}"')
        self.command('sudo', '[[ -n ${DECLINED:-} ]] || cp "$HELPER_FILE" "$HELPER"')
        shutil.copy(ROOT / 'manifest.json', self.root / 'manifest.json')
        shutil.copy(ROOT / 'bin/release-file.sh', self.root / 'bin/release-file.sh')
        # prepare fails like the real one until the build tools are there.
        (self.root / 'bin/marchybar').write_text('''echo "marchybar $*" >> "$LOG"
[[ $1 != prepare || -z ${NO_RENDERER:-} ]] || grep -q base-devel "$LOG" || exit "$NO_RENDERER"
''')

    def command(self, name, body):
        file = self.root / 'stubs' / name
        file.write_text(f'#!/bin/bash\necho "{name} $*" >> "$LOG"\n{body}\n')
        file.chmod(0o755)

    def install(self, *args, model='MacBookPro16,1', kernel='6.15.4-arch1-1-t2', payload=CONTENT, installed=False):
        (self.root / 'model').write_text(model + '\n')
        if installed:
            shutil.copy(ROOT / 'packaging/setup-helper', self.root / 'helper')
        (self.root / 'payload').write_bytes(payload)
        script = SCRIPT.replace(PIN['PACKAGE_SHA256'], hashlib.sha256(CONTENT).hexdigest())
        script = script.replace('/sys/devices/virtual/dmi/id/product_name', str(self.root / 'model'))
        script = script.replace('/usr/lib/marchybar-system/setup-helper', str(self.root / 'helper'))
        # The suite may run as root in a container; the refusal has its own test.
        script = script.replace('(( EUID != 0 ))', '(( ${TEST_UID:-1000} != 0 ))')
        (self.root / 'bin/install.sh').write_text(script)
        result = subprocess.run(
            ['/bin/bash', str(self.root / 'bin/install.sh'), *args], capture_output=True, text=True, timeout=20,
            env={'HOME': str(self.root / 'home'), 'PATH': f'{self.root}/stubs:/usr/bin:/bin', 'LOG': str(self.log), 'KERNEL': kernel, 'TMPDIR': str(self.root / 'tmp'), 'PAYLOAD': str(self.root / 'payload'),
                 'HELPER': str(self.root / 'helper'), 'HELPER_FILE': str(ROOT / 'packaging/setup-helper'), **self.env})
        self.assertEqual(list((self.root / 'tmp').iterdir()), [], 'the download folder is removed')
        return result, self.log.read_text().splitlines()

    env = {}

    def test_pins_match_the_helper_this_version_expects(self):
        self.assertRegex(PIN['SNAPSHOT'], r'^[0-9a-f]{40}$')
        self.assertRegex(PIN['PACKAGE_SHA256'], r'^[0-9a-f]{64}$')
        actual = hashlib.sha256((ROOT / 'packaging/setup-helper').read_bytes()).hexdigest()
        self.assertEqual(PIN['HELPER_SHA256'], actual, 'packaging/ changed: pin bin/install.sh to the commit with that change')
        self.assertIn(actual, (ROOT / 'bin/system-action.py').read_text())

    def test_whole_setup_in_order(self):
        result, log = self.install()
        self.assertEqual(result.returncode, 0, result.stderr)
        url = f"https://github.com/thomasbrugman/MarchyBar/releases/download/v{VERSION}/{PIN['PACKAGE']}"
        wanted = ['omarchy pkg add git', 'marchybar prepare', 'curl ', 'gh attestation verify', f"sudo pacman -U -- {PIN['PACKAGE']}",
                  'marchybar setup', 'marchybar status', 'marchybar enable']
        places = [next(i for i, line in enumerate(log) if line.startswith(start)) for start in wanted]
        self.assertEqual(places, sorted(places))
        self.assertNotIn('base-devel', '\n'.join(log), 'nothing is compiled, so no compiler is installed')
        self.assertEqual([line.split()[-1] for line in log if line.startswith('curl')], [url, f'{url}.sigstore.json'])

    def test_signature_must_come_from_the_release_workflow_for_this_release(self):
        _, log = self.install()
        check = next(line for line in log if line.startswith('gh '))
        for wanted in ['--repo thomasbrugman/MarchyBar ', '--signer-workflow thomasbrugman/MarchyBar/.github/workflows/release.yml ',
                       f'--source-ref refs/tags/v{VERSION} ', '--deny-self-hosted-runners', f"--bundle {PIN['PACKAGE']}.sigstore.json"]:
            self.assertIn(wanted, check)
        self.assertTrue((ROOT / '.github/workflows/release.yml').is_file())

    def test_installed_package_is_not_downloaded_again(self):
        result, log = self.install(installed=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertFalse([line for line in log if line.startswith(('curl', 'gh', 'sudo'))])
        self.assertIn('marchybar setup', log)

    def refused(self, log):
        self.assertFalse([line for line in log if line.startswith(('sudo', 'marchybar')) and line != 'marchybar prepare'])

    def test_bad_downloads_are_never_installed(self):
        for name, env, payload in [('no package', {'MISSING': 'zst'}, CONTENT), ('no signature', {'MISSING': 'json'}, CONTENT),
                                   ('other content', {}, b'something else'), ('bad signature', {'SIGNATURE': '1'}, CONTENT)]:
            with self.subTest(name):
                self.log.write_text('')
                self.env = env
                result, log = self.install(payload=payload)
                self.assertNotEqual(result.returncode, 0)
                self.assertIn('Nothing was installed', result.stderr)
                self.refused(log)

    def test_build_tools_only_when_the_ready_made_renderer_does_not_work(self):
        self.env = {'NO_RENDERER': '3'}
        result, log = self.install()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual([line for line in log if 'prepare' in line or 'base-devel' in line],
                         ['marchybar prepare', 'omarchy pkg add npm base-devel pkgconf', 'marchybar prepare'])

    def test_broken_renderer_stops_setup(self):
        self.env = {'NO_RENDERER': '1'}
        result, log = self.install()
        self.assertNotEqual(result.returncode, 0)
        self.refused(log)

    def test_declined_package_stops_setup(self):
        self.env = {'DECLINED': '1'}
        result, log = self.install()
        self.assertNotEqual(result.returncode, 0)
        self.assertNotIn('marchybar setup', log)

    def test_other_kernel_stops_before_the_system_package(self):
        result, log = self.install(kernel='6.15.4-arch1-1')
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('linux-t2', result.stderr)
        self.refused(log)

    def test_computer_without_touch_bar_only_gets_packages(self):
        result, log = self.install(model='Other')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual([line.split()[0] for line in log], ['omarchy', 'marchybar'])

    def test_marchybar_command_is_added_without_replacing_your_own(self):
        link, target = self.root / 'home/.local/bin/marchybar', str(self.root / 'bin/marchybar')
        self.install(model='Other')
        self.assertEqual(str(link.readlink()), target)
        link.unlink()
        link.symlink_to('/old/plugin/bin/marchybar')
        self.install(model='Other')
        self.assertEqual(str(link.readlink()), target)
        link.unlink()
        link.write_text('mine')
        result, _ = self.install(model='Other')
        self.assertEqual((result.returncode, link.read_text()), (0, 'mine'))

    def test_root_and_arguments_are_refused(self):
        result, log = self.install('--force')
        self.assertNotEqual(result.returncode, 0)
        self.env = {'TEST_UID': '0'}
        result, log = self.install()
        self.assertIn('not as root', result.stderr)
        self.assertEqual(log, [])


if __name__ == '__main__':
    unittest.main()
