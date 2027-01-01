import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import vm from 'node:vm';
import { fileURLToPath } from 'node:url';
import { layout, MIN_WIDTH } from '../backend/scene.mjs';
import { TYPES, CHANNELS, DEFAULT_RULES, matches, validateAction } from '../backend/model.mjs';
import { diagnose } from '../backend/hardware.mjs';
const root = fileURLToPath(new URL('../', import.meta.url));
const catalog = vm.createContext({});
vm.runInContext(fs.readFileSync(root + 'editor/Catalog.js', 'utf8').replace('.pragma library', ''), catalog);
const plain = value => JSON.parse(JSON.stringify(value));
const presets = fs.readdirSync(root + 'presets').map(f => JSON.parse(fs.readFileSync(root + 'presets/' + f)));

test('editor tiles line up with the widgets the renderer draws', () => {
  assert.deepEqual(plain(catalog.minimums), MIN_WIDTH);
  for (const preset of presets) for (const page of preset.pages) for (const width of [2008, 2170]) {
    const drawn = layout(preset, page.id, { width, height: 60 }), tiles = catalog.layout(page.widgets, width);
    assert.equal(tiles.missing, 0); assert.equal(tiles.menuX, drawn.menuX); assert.equal(tiles.escapeWidth, drawn.escapeWidth);
    tiles.boxes.forEach((tile, i) => { assert.ok(Math.abs(tile.x - drawn.boxes[i].x) < 0.001); assert.ok(Math.abs(tile.w - drawn.boxes[i].w) < 0.001); });
  }
});
test('a page that does not fit still lays out on the panel and says so', () => {
  const plan = catalog.layout(Array.from({ length: 12 }, (_, i) => ({ id: `m${i}`, type: 'media', weight: 1 })), 2170), last = plan.boxes.at(-1);
  assert.ok(plan.missing > 0); assert.ok(last.x + last.w <= plan.menuX);
});
test('resizing a tile lands on the width asked for, within a quarter step', () => {
  const widgets = presets.find(p => p.id === 'everyday').pages[0].widgets;
  const wide = structuredClone(widgets); wide[2].weight = catalog.weightFor(widgets, 2, 400, 2170);
  assert.ok(Math.abs(catalog.layout(wide, 2170).boxes[2].w - 400) < 15);
  assert.equal(catalog.weightFor(widgets, 2, 0, 2170), 0.25);
  assert.equal(catalog.weightFor(widgets, 2, 9999, 2170), 12);
});
test('every widget and slider the backend offers has a name and an icon', () => {
  for (const type of TYPES) assert.ok(catalog.widgets[type].name && catalog.widgets[type].icon, type);
  for (const channel of CHANNELS) assert.ok(catalog.channels[channel].name && catalog.channels[channel].icon, channel);
});
test('commands survive a round trip through the editor', () => {
  for (const argv of [['omarchy', 'launch', 'terminal'], ['bash', '-lc', 'echo "$HOME" && it\'s'], ['a', ''], ['say', 'back\\slash', 'two words']]) assert.deepEqual(plain(catalog.splitCommand(catalog.joinCommand(argv))), argv);
  assert.deepEqual(plain(catalog.splitCommand('notify-send "Hello there"  now')), ['notify-send', 'Hello there', 'now']);
  for (const bad of ['', '   ', "echo 'x", 'echo \\', "''"]) assert.throws(() => catalog.splitCommand(bad));
});
test('recorded keys are names the backend accepts', () => {
  const codes = [...Object.keys(catalog.namedKeys).map(Number), 0x30, 0x41, 0x5a, 0x01000030, 0x0100003b];
  for (const code of codes) assert.deepEqual(validateAction({ type: 'key', key: catalog.keyName(code), modifiers: [] }), [], catalog.keyName(code));
  assert.equal(catalog.keyName(0x41), 'a'); assert.equal(catalog.keyName(0x0100003b), 'F12'); assert.equal(catalog.keyName(0x01000021), '');
  assert.equal(catalog.chordLabel({ key: 's', modifiers: ['shift', 'ctrl'] }), 'Ctrl + Shift + S');
});
test('hand-edited durations stay selectable', () => {
  const options = plain(catalog.durationOptions(45));
  assert.deepEqual(options.slice(0, 4).map(o => o.label), ['15 seconds', '30 seconds', '45 seconds', '1 minute']);
  assert.equal(options.at(-1).label, 'Never');
});
test('diagnostics tell whether the system package is there', () => { assert.equal(typeof diagnose().helperPackage, 'boolean'); });
test('a row for one app is found under a group that already matches it', () => {
  const row = (app, more = {}) => ({ app, title: '', enabled: true, ...more }), under = (...rules) => catalog.coveredBy(rules, rules.length - 1);
  const browsers = DEFAULT_RULES[0];
  assert.equal(under(...DEFAULT_RULES, row('*firefox*')), 0);
  assert.equal(under(row('*slack*'), browsers, row('firefox|brave')), 1);
  assert.equal(under(browsers, row('firefox|slack')), -1);
  assert.equal(under({ ...browsers, enabled: false }, row('firefox')), -1);
  assert.equal(under({ ...browsers, title: 'Mail' }, row('firefox')), -1);
  assert.equal(under(browsers, row('*')), -1);
  for (const pattern of ['*firefox*', 'a.b', 'a?b', '*ZEN*| x ', 'c++', '*']) for (const app of ['firefox', 'axb', 'a.b', 'zen', 'x', 'c++']) assert.equal(catalog.matchesApp(pattern, app), matches(pattern, app), `${pattern} ${app}`);
});
