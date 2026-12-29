import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { visibleWorkspaces, perMonitorStateFile, legacyPerMonitorStateFile, perMonitorStateFiles, readWorkspaceBlocks } from '../backend/workspaces.mjs';

const ws = (id, monitorID, name = String(id)) => ({ id, name, monitorID, windows: 1 });

test('Omarchy 4.0 keeps the global list unchanged', () => {
  const out = visibleWorkspaces([ws(2, 0), ws(1, 0), ws(12, 0), { id: -98, name: 'special', monitorID: 0 }], { id: 1, monitorID: 0 }, false);
  assert.deepEqual(out.map(w => [w.id, w.name]), [[1, 1], [2, 2], [12, 12]]);
});

test('per-monitor mode shows only the focused monitor, labelled 1-10', () => {
  const all = [ws(1, 0), ws(3, 0), ws(11, 1), ws(13, 1)];
  assert.deepEqual(visibleWorkspaces(all, { id: 13, monitorID: 1 }, true).map(w => [w.id, w.name]), [[11, 1], [13, 3]]);
  assert.deepEqual(visibleWorkspaces(all, { id: 1, monitorID: 0 }, true).map(w => [w.id, w.name]), [[1, 1], [3, 3]]);
});

test('per-monitor mode keeps guest workspaces on the focused monitor and named workspaces', () => {
  const all = [ws(2, 0), ws(15, 0), ws(4, 0, 'web'), ws(12, 1)];
  const out = visibleWorkspaces(all, { id: 2, monitorID: 0 }, true);
  assert.deepEqual(out.map(w => [w.id, w.name]), [[2, 2], [4, 'web'], [15, 15]]);
});

test('missing monitor ids fall back to the id block', () => {
  const all = [{ id: 2, name: '2' }, { id: 12, name: '12' }];
  assert.deepEqual(visibleWorkspaces(all, { id: 2 }, true).map(w => w.id), [2]);
});

test('state file paths honour XDG_STATE_HOME and cover Omarchy 4.6 and 4.5', () => {
  assert.equal(perMonitorStateFile({ XDG_STATE_HOME: '/x' }), '/x/omarchy/monitors/workspaces');
  assert.equal(perMonitorStateFile({ HOME: '/h' }), '/h/.local/state/omarchy/monitors/workspaces');
  assert.equal(legacyPerMonitorStateFile({ XDG_STATE_HOME: '/x' }), '/x/omarchy/monitor-workspaces');
  assert.equal(legacyPerMonitorStateFile({ HOME: '/h' }), '/h/.local/state/omarchy/monitor-workspaces');
  assert.deepEqual(perMonitorStateFiles({ XDG_STATE_HOME: '/x' }), ['/x/omarchy/monitors/workspaces', '/x/omarchy/monitor-workspaces']);
});

test('reads the Omarchy 4.6 file first and falls back to the Omarchy 4.5 file', t => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'marchybar-workspaces-'));
  t.after(() => fs.rmSync(dir, { recursive: true, force: true }));
  const current = path.join(dir, 'omarchy', 'monitors', 'workspaces');
  const legacy = path.join(dir, 'omarchy', 'monitor-workspaces');
  fs.mkdirSync(path.dirname(current), { recursive: true });
  fs.writeFileSync(legacy, '2\teDP-1\tBOE 0x0001\n');
  assert.equal(readWorkspaceBlocks([current, legacy]).get('eDP-1'), 2);
  fs.writeFileSync(current, '3\teDP-1\tBOE 0x0001\n1\tDP-1\tDell 0x1234\n');
  const blocks = readWorkspaceBlocks([current, legacy]);
  assert.equal(blocks.get('eDP-1'), 3);
  assert.equal(blocks.get('DP-1'), 1);
  assert.equal(readWorkspaceBlocks([path.join(dir, 'missing')]), null);
  // A single explicit path remains supported.
  assert.equal(readWorkspaceBlocks(current).get('DP-1'), 1);
});
