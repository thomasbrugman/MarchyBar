import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { parseDesktopEntry, appPatternFor, listApplications, runningApplications, appCatalog, desktopDirs } from '../backend/apps.mjs';

test('desktop entries read only the Desktop Entry group and ignore localized keys', () => {
  const entry = parseDesktopEntry([
    '# comment', '[Desktop Entry]', 'Type=Application', 'Name=Files', 'Name[de]=Dateien',
    'Exec=nautilus --new-window %U', 'Icon=system-file-manager', 'StartupWMClass=org.gnome.Nautilus',
    'NoDisplay=false', '[Desktop Action new-window]', 'Name=New Window', 'Exec=nautilus',
  ].join('\n'));
  assert.equal(entry.name, 'Files');
  assert.equal(entry.type, 'Application');
  assert.equal(entry.startupWMClass, 'org.gnome.Nautilus');
  assert.equal(entry.noDisplay, false);
  assert.equal(parseDesktopEntry('[Desktop Entry]\nType=Application\nName=Hidden\nHidden=true\n').hidden, true);
});

test('app patterns use StartupWMClass and fall back to the last meaningful ID segment', () => {
  assert.equal(appPatternFor('firefox', 'firefox'), '*firefox*');
  assert.equal(appPatternFor('google-chrome'), '*google-chrome*');
  assert.equal(appPatternFor('org.mozilla.firefox'), '*firefox*');
  assert.equal(appPatternFor('com.spotify.Client'), '*spotify*');
  assert.equal(appPatternFor('md.obsidian.Obsidian'), '*Obsidian*');
  assert.equal(appPatternFor(''), '');
});

test('installed applications honour XDG dirs, overrides and hidden entries', t => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'marchybar-apps-'));
  t.after(() => fs.rmSync(dir, { recursive: true, force: true }));
  const user = path.join(dir, 'home/.local/share/applications'), sys = path.join(dir, 'sys/applications');
  fs.mkdirSync(path.join(user, 'nested'), { recursive: true }); fs.mkdirSync(sys, { recursive: true });
  fs.writeFileSync(path.join(sys, 'firefox.desktop'), '[Desktop Entry]\nType=Application\nName=Firefox\nExec=firefox\n');
  fs.writeFileSync(path.join(sys, 'org.gnome.Nautilus.desktop'), '[Desktop Entry]\nType=Application\nName=Files\nExec=nautilus\n');
  fs.writeFileSync(path.join(sys, 'hidden.desktop'), '[Desktop Entry]\nType=Application\nName=Hidden\nNoDisplay=true\nExec=hidden\n');
  fs.writeFileSync(path.join(sys, 'link.desktop'), '[Desktop Entry]\nType=Link\nName=Link\n');
  fs.writeFileSync(path.join(user, 'firefox.desktop'), '[Desktop Entry]\nType=Application\nName=Firefox Nightly\nExec=firefox\n');
  fs.writeFileSync(path.join(user, 'nested', 'com.spotify.Client.desktop'), '[Desktop Entry]\nType=Application\nName=Spotify\nExec=spotify\n');
  const env = { HOME: path.join(dir, 'home'), XDG_DATA_HOME: path.join(dir, 'home/.local/share'), XDG_DATA_DIRS: path.join(dir, 'sys') };
  assert.deepEqual(desktopDirs(env).slice(0, 2), [user, sys]);
  const apps = listApplications(env);
  assert.deepEqual(apps.map(a => [a.name, a.pattern]), [
    ['Files', '*Nautilus*'],
    ['Firefox Nightly', '*firefox*'],
    ['Spotify', '*spotify*'],
  ]);
});

test('running windows fold into installed apps and unknown classes stay pickable', () => {
  const installed = [
    { id: 'firefox', name: 'Firefox', pattern: '*firefox*', icon: 'firefox' },
    { id: 'spotify', name: 'Spotify', pattern: '*spotify*', icon: 'spotify' },
  ];
  const running = runningApplications([
    { class: 'firefox', title: 'Docs' }, { class: 'firefox', title: 'News' },
    { class: 'org.quickshell', title: 'MarchyBar' }, { class: 'com.spotify.Client', title: 'Playlist' },
    { class: 'kitty', title: '~/src' }, { class: 'kitty', title: '~/tmp' },
  ], installed);
  assert.deepEqual(running.map(a => [a.name, a.pattern, a.running]), [
    ['Firefox', '*firefox*', true],
    ['Spotify', '*spotify*', true],
    ['kitty', 'kitty', true],
  ]);
  const catalog = appCatalog(installed, running);
  assert.deepEqual(catalog.map(a => [a.name, a.running]), [['Firefox', true], ['kitty', true], ['Spotify', true]]);
});
