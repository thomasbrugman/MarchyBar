"""Run bin/install.sh with stand-ins for every command that would change the system."""
import hashlib
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).parents[1]
SCRIPT = (ROOT / 'bin/install.sh').read_text()
SNAPSHOT = re.search(r'^SNAPSHOT=(.*)$', SCRIPT, re.M)[1]
HELPER_SHA256 = re.search(r'^HELPER_SHA256=(.*)$', SCRIPT, re.M)[1]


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
        self.command('git', f'''case "$*" in
  "rev-parse FETCH_HEAD") echo "$FETCHED" ;;
  "rev-parse HEAD") echo "$CHECKED_OUT" ;;
  *checkout*) mkdir packaging; cp "$PAYLOAD" packaging/setup-helper ;;
esac''')
        (self.root / 'bin/marchybar').write_text('echo "marchybar $*" >> "$LOG"\n')

    def command(self, name, body):
        file = self.root / 'stubs' / name
        file.write_text(f'#!/bin/bash\necho "{name} $*" >> "$LOG"\n{body}\n')
        file.chmod(0o755)

    def install(self, *args, model='MacBookPro16,1', kernel='6.15.4-arch1-1-t2', fetched=SNAPSHOT, checked_out=SNAPSHOT, payload=None, installed=False):
        (self.root / 'model').write_text(model + '\n')
        if installed:
            shutil.copy(ROOT / 'packaging/setup-helper', self.root / 'helper')
        script = SCRIPT.replace('/sys/devices/virtual/dmi/id/product_name', str(self.root / 'model'))
        script = script.replace('/usr/lib/marchybar-system/setup-helper', str(self.root / 'helper'))
        # The suite may run as root in a container; the refusal has its own test.
        script = script.replace('(( EUID != 0 ))', '(( ${TEST_UID:-1000} != 0 ))')
        (self.root / 'bin/install.sh').write_text(script)
        result = subprocess.run(
            ['/bin/bash', str(self.root / 'bin/install.sh'), *args], capture_output=True, text=True, timeout=20,
            env={'HOME': str(self.root / 'home'), 'PATH': f'{self.root}/stubs:/usr/bin:/bin', 'LOG': str(self.log), 'KERNEL': kernel, 'FETCHED': fetched, 'CHECKED_OUT': checked_out,
                 'TMPDIR': str(self.root / 'tmp'), 'PAYLOAD': str(payload or ROOT / 'packaging/setup-helper'), **self.env})
        self.assertEqual(list((self.root / 'tmp').iterdir()), [], 'the build folder is removed')
        return result, self.log.read_text().splitlines()

    env = {}

    def test_pin_matches_the_helper_this_version_expects(self):
        self.assertRegex(SNAPSHOT, r'^[0-9a-f]{40}$')
        actual = hashlib.sha256((ROOT / 'packaging/setup-helper').read_bytes()).hexdigest()
        self.assertEqual(HELPER_SHA256, actual, 'packaging/ changed: pin bin/install.sh to the commit with that change')
        self.assertIn(actual, (ROOT / 'bin/system-action.py').read_text())

    def test_whole_setup_in_order(self):
        result, log = self.install()
        self.assertEqual(result.returncode, 0, result.stderr)
        wanted = ['omarchy pkg add', f'git fetch -q --depth 1 https://github.com/thomasbrugman/MarchyBar.git {SNAPSHOT}',
                  'git rev-parse', 'makepkg --syncdeps --install', 'marchybar setup', 'marchybar status', 'marchybar enable']
        places = [next(i for i, line in enumerate(log) if line.startswith(start)) for start in wanted]
        self.assertEqual(places, sorted(places))

    def test_installed_package_is_not_built_again(self):
        result, log = self.install(installed=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertFalse([line for line in log if line.startswith(('git', 'makepkg'))])
        self.assertIn('marchybar setup', log)

    def refused(self, log):
        self.assertFalse([line for line in log if line.startswith(('makepkg', 'marchybar'))])

    def test_another_commit_is_refused(self):
        for wrong in ['fetched', 'checked_out']:
            with self.subTest(wrong):
                result, log = self.install(**{wrong: '0' * 40})
                self.assertNotEqual(result.returncode, 0)
                self.assertIn('Nothing was installed', result.stderr)
                self.refused(log)

    def test_changed_helper_is_refused(self):
        changed = self.root / 'changed'
        changed.write_text('#!/bin/sh\n')
        result, log = self.install(payload=changed)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('Nothing was installed', result.stderr)
        self.refused(log)

    def test_failed_build_stops_setup(self):
        self.command('makepkg', 'exit 1')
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
        self.assertEqual(len(log), 1)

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
