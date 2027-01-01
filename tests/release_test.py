"""Run scripts/verify-release.sh against small repositories with a main and a release branch."""
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).parents[1]


class ReleaseTest(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.repo = Path(directory.name)
        for folder in ['scripts', 'packaging', 'bin']:
            (self.repo / folder).mkdir()
        for name in ['verify-release.sh', 'version.mjs']:
            shutil.copy(ROOT / 'scripts' / name, self.repo / 'scripts' / name)
        self.git('init', '-q', '-b', 'main')
        self.write('bin/install.sh', '')
        self.first = self.commit()
        self.write('bin/install.sh', f'SNAPSHOT={self.first}\n')
        self.version('1.0.0')
        self.released = self.commit('v1.0.0')
        self.git('update-ref', 'refs/remotes/origin/release', self.released)

    def git(self, *args):
        return subprocess.run(['git', '-c', 'user.name=Test', '-c', 'user.email=test@example.com', '-c', 'commit.gpgsign=false', *args],
                              cwd=self.repo, check=True, capture_output=True, text=True).stdout.strip()

    def write(self, name, text):
        (self.repo / name).write_text(text)

    def version(self, version, changelog=True):
        for name in ['package.json', 'manifest.json']:
            self.write(name, json.dumps({'version': version}))
        self.write('packaging/PKGBUILD', f'pkgver={version}\n')
        if changelog:
            self.write('CHANGELOG.md', f'## {version} — 2027-01-01\n')

    def commit(self, tag=None, on_main=True):
        self.git('add', '-A')
        self.git('commit', '-q', '--allow-empty', '-m', 'change')
        if tag:
            self.git('tag', tag)
        if on_main:
            self.git('update-ref', 'refs/remotes/origin/main', 'HEAD')
        return self.git('rev-parse', 'HEAD')

    def verify(self, tag):
        return subprocess.run(['/bin/bash', str(self.repo / 'scripts/verify-release.sh'), tag], capture_output=True, text=True)

    def refused(self, tag, reason):
        result = self.verify(tag)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(reason, result.stderr)

    def test_next_version_is_accepted(self):
        self.version('1.1.0')
        commit = self.commit('v1.1.0')
        result = self.verify('v1.1.0')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn(commit, result.stdout)

    def test_first_release_needs_no_release_branch(self):
        self.git('update-ref', '-d', 'refs/remotes/origin/release')
        self.assertEqual(self.verify('v1.0.0').returncode, 0)

    def test_only_plain_version_tags(self):
        for tag in ['', 'main', 'v1.1', 'v1.1.0-beta.1']:
            self.refused(tag, 'is not a release tag')
        self.refused('v9.9.9', 'does not exist')

    def test_tag_outside_main(self):
        self.version('1.1.0')
        self.commit('v1.1.0', on_main=False)
        self.refused('v1.1.0', 'is not on main')

    def test_version_and_changelog_must_match(self):
        self.commit('v1.1.0')
        self.refused('v1.1.0', 'does not match the version')
        self.version('1.2.0', changelog=False)
        self.commit('v1.2.0')
        self.refused('v1.2.0', 'no section for 1.2.0')

    def test_release_never_goes_back(self):
        self.version('1.1.0')
        self.git('update-ref', 'refs/remotes/origin/release', self.commit('v1.1.0'))
        self.git('checkout', '-q', 'v1.0.0')
        self.refused('v1.0.0', 'older than the current release')

    def test_pin_must_be_in_the_history(self):
        self.git('checkout', '-q', '--orphan', 'elsewhere')
        other = self.commit(on_main=False)
        self.git('checkout', '-q', 'main')
        self.version('1.1.0')
        self.write('bin/install.sh', f'SNAPSHOT={other}\n')
        self.commit('v1.1.0')
        self.refused('v1.1.0', 'pinned to a commit outside')


if __name__ == '__main__':
    unittest.main()
