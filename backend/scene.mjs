import { clamp, DEFAULT_THEME } from './model.mjs';

export const MIN_WIDTH = { button: 58, slider: 165, media: 280, workspaces: 145, clock: 90, battery: 85, cpu: 80, memory: 80, app: 135, spacer: 12 };
const safeText = value => String(value ?? '').replace(/[\x00-\x1f]/g, ' ').slice(0, 300);
export function rgb(hex) {
  if (!/^#[0-9a-f]{6}$/i.test(hex)) return { r: 1, g: 1, b: 1 };
  return { r: parseInt(hex.slice(1, 3), 16) / 255, g: parseInt(hex.slice(3, 5), 16) / 255, b: parseInt(hex.slice(5, 7), 16) / 255 };
}
export function normalizeTheme(value) {
  const t = { ...DEFAULT_THEME };
  for (const key of ['background', 'foreground', 'muted', 'accent', 'selected', 'urgent']) if (/^#[0-9a-f]{6}$/i.test(value?.[key])) t[key] = value[key];
  if (typeof value?.fontFamily === 'string' && value.fontFamily.length < 200) t.fontFamily = value.fontFamily;
  if (Number.isFinite(value?.radius)) t.radius = clamp(value.radius, 0, 12);
  return t;
}

export function layout(preset, pageId, geometry) {
  const { width, height } = geometry;
  if (!Number.isFinite(width) || width < 1000 || width > 6000 || height < 40 || height > 200) throw new Error('Unsupported Touch Bar geometry');
  const page = preset.pages.find(p => p.id === pageId) || preset.pages.find(p => p.id === preset.defaultPage);
  if (!page) throw new Error('The preset has no active page');
  const escapeWidth = (geometry.softwareEscape ?? width >= 2170) ? 96 : 0;
  const menuWidth = 66, gap = 5, start = escapeWidth + (escapeWidth ? gap : 0);
  const available = width - start - menuWidth - gap * (page.widgets.length + 1);
  const minimum = page.widgets.reduce((sum, w) => sum + MIN_WIDTH[w.type], 0);
  if (minimum > available) throw new Error(`This page needs ${Math.ceil(minimum - available)} fewer pixels. Remove a widget or put it on another page.`);
  const total = page.widgets.reduce((sum, w) => sum + w.weight, 0), spare = available - minimum;
  let x = start;
  const boxes = page.widgets.map(w => {
    const box = { ...w, x, y: 0, w: MIN_WIDTH[w.type] + spare * w.weight / total, h: height };
    x += box.w + gap; return box;
  });
  return { page, boxes, escapeWidth, menuX: width - menuWidth, menuWidth, width, height };
}

// Nerd Font (Material Design) glyphs. Omarchy's monospace font always carries them.
const glyph = code => String.fromCodePoint(code);
export const ICONS = {
  volume: glyph(0xf057e), muted: glyph(0xf0581), brightness: glyph(0xf00df), keyboard: glyph(0xf030c), touchbar: glyph(0xf062e), seek: glyph(0xf0387),
  battery: glyph(0xf0079), batteryHalf: glyph(0xf007e), batteryLow: glyph(0xf007b), charging: glyph(0xf0084), cpu: glyph(0xf0ee0), memory: glyph(0xf035b),
  app: glyph(0xf08c6), music: glyph(0xf0387), previous: glyph(0xf04ae), play: glyph(0xf040a), pause: glyph(0xf03e4), next: glyph(0xf04ad), menu: glyph(0xf066a),
};
// The panel packs about 220 pixels into an inch, so 60 pixels is only 7 mm tall.
// Small type is unreadable at arm's length. Sizes are points at 96 dpi, as Pango takes them.
const TYPE = { icon: 30, title: 23, label: 21, small: 15 };
// Omarchy themes a monospace family: an advance is 0.6 em, or 0.8 pixels a point.
const advance = (value, size) => [...String(value)].length * size * 0.8;
// Shrink rather than clip.
const fitted = (value, width, size, smallest = TYPE.small) => Math.max(smallest, Math.min(size, Math.floor(width / Math.max(1, advance(value, 1)))));

export function scene(preset, pageId, geometry, data = {}, theme = DEFAULT_THEME, interaction = {}) {
  const t = normalizeTheme(theme), l = layout(preset, pageId, geometry), commands = [], targets = [];
  const H = l.height, inset = 1.5;
  const rect = (x, y, w, h, color, a = 1, radius = t.radius) => commands.push({ cmd: 'fill_rect', x, y, w, h, ...rgb(color), a, tl: radius, tr: radius, br: radius, bl: radius });
  const write = (str, x, w, { size = TYPE.label, y = (H - size * 1.3) / 2, color = t.foreground, a = 1, align = 'center', bold = false } = {}) => commands.push({ cmd: 'text', text: safeText(str), x, y, ...rgb(color), a, size, family: t.fontFamily, bold, italic: false, align, containerX: x, containerW: w, lineHeight: size * 1.3 });
  const quiet = 0.62;
  const key = (x, w, down = false, strength = 1) => rect(x + inset, 0, w - inset * 2, H, down ? t.accent : t.selected, down ? 0.45 : strength);
  const target = (box, extra) => targets.push({ x: box.x, y: box.y, w: box.w, h: box.h, widgetId: box.id, ...extra });
  // Icon and text centered together; the text goes first when there is no room for both.
  const pair = (box, icon, label, { size = TYPE.label, color = t.foreground, iconColor = color, bold = false } = {}) => {
    const room = box.w - 16, gap = 8, iconW = 42;
    if (icon && label && room - iconW - gap >= advance(label, TYPE.small)) {
      const s = fitted(label, room - iconW - gap, size), total = iconW + gap + advance(label, s), x = box.x + (box.w - total) / 2;
      write(icon, x, iconW, { size: TYPE.icon, color: iconColor });
      write(label, x + iconW + gap, total - iconW - gap + 4, { size: s, color, bold, align: 'left' });
    } else if (icon) write(icon, box.x, box.w, { size: TYPE.icon, color: iconColor });
    else write(label, box.x + 6, box.w - 12, { size: fitted(label, box.w - 12, size), color, bold });
  };
  const meter = (box, icon, value, color = t.accent) => {
    pair(box, icon, Number.isFinite(value) ? `${Math.round(value)}%` : '–', { size: TYPE.title, iconColor: color, bold: true });
  };
  commands.push({ cmd: 'clear', ...rgb(t.background) });
  if (l.escapeWidth) {
    key(0, l.escapeWidth, interaction.widgetId === '__escape');
    write('esc', 0, l.escapeWidth);
    target({ id: '__escape', x: 0, y: 0, w: l.escapeWidth, h: H }, { kind: 'button', action: { type: 'key', key: 'Escape', modifiers: [] }, safeAtLock: true });
  }
  for (const b of l.boxes) {
    if (b.type === 'spacer') continue;
    const down = interaction.widgetId === b.id, readout = ['clock', 'battery', 'cpu', 'memory', 'app'].includes(b.type);
    // Things you can press look like keys. Things you only read sit flat on the bar.
    if (!readout) key(b.x, b.w, down && b.type === 'button');
    commands.push({ cmd: 'clip_push', x: b.x + 2, y: 0, w: b.w - 4, h: H, tl: 0, tr: 0, br: 0, bl: 0 });
    switch (b.type) {
      case 'button':
        pair(b, b.icon, b.label || (b.icon ? '' : 'Button'));
        target(b, { kind: 'button', action: b.action, holdAction: b.holdAction });
        break;
      case 'slider': {
        const value = b.channel === 'touchbar' ? data.touchbar : b.channel === 'seek' ? (data.media?.length > 0 ? data.media.position / data.media.length * 100 : null) : data[b.channel];
        const percent = Number.isFinite(value) ? clamp(value, 0, 100) : null, enabled = percent !== null;
        const icon = b.icon || (b.channel === 'volume' && (data.muted || percent === 0) ? ICONS.muted : ICONS[b.channel]);
        const showValue = b.w >= 230, left = 72, right = showValue ? 88 : 28;
        write(icon, b.x + 10, 44, { size: TYPE.icon, a: enabled ? 1 : 0.4 });
        const trackX = b.x + left, trackW = b.w - left - right, trackH = 8, trackY = (H - trackH) / 2;
        rect(trackX, trackY, trackW, trackH, t.foreground, 0.16, trackH / 2);
        if (enabled) {
          const fillW = trackW * percent / 100;
          if (fillW > 0) rect(trackX, trackY, fillW, trackH, t.accent, 1, trackH / 2);
          const knob = down ? 32 : 26;
          rect(trackX + fillW - knob / 2, (H - knob) / 2, knob, knob, t.foreground, 1, knob / 2);
        }
        if (showValue) write(enabled ? `${Math.round(percent)}%` : '–', b.x + b.w - 72, 60, { size: 20, a: quiet, align: 'right' });
        target(b, { kind: 'slider', channel: b.channel, trackX, trackW, enabled });
        break;
      }
      case 'clock': {
        const now = new Date(), time = data.time || now.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
        write(time, b.x + 3, b.w - 6, { size: fitted(time, b.w - 6, TYPE.title), y: 3, bold: true });
        write(data.date || now.toLocaleDateString([], { weekday: 'short', day: 'numeric', month: 'short' }), b.x + 3, b.w - 6, { size: TYPE.small, y: 34, a: quiet });
        break;
      }
      case 'battery': {
        const low = !data.charging && Number.isFinite(data.battery) && data.battery <= 20;
        meter(b, data.charging ? ICONS.charging : low ? ICONS.batteryLow : data.battery <= 60 ? ICONS.batteryHalf : ICONS.battery, data.battery, low ? t.urgent : t.accent);
        break;
      }
      case 'cpu': meter(b, ICONS.cpu, data.cpu, data.cpu >= 90 ? t.urgent : t.accent); break;
      case 'memory': meter(b, ICONS.memory, data.memory, data.memory >= 90 ? t.urgent : t.accent); break;
      case 'app':
        write(ICONS.app, b.x + 10, 44, { size: TYPE.icon, color: t.accent });
        write(data.app || 'Omarchy', b.x + 68, b.w - 74, { size: TYPE.label, y: 3, align: 'left', bold: true });
        write(data.title || 'Your workspace', b.x + 68, b.w - 74, { size: TYPE.small, y: 34, a: quiet, align: 'left' });
        break;
      case 'workspaces': {
        const workspaces = data.workspaces?.length ? data.workspaces : [{ id: 1 }, { id: 2 }, { id: 3 }];
        const ws = workspaces.slice(0, 7);
        const activeIndex = workspaces.findIndex(v => v.id === data.workspace);
        if (activeIndex >= ws.length) ws[ws.length - 1] = workspaces[activeIndex];
        const unit = b.w / ws.length;
        for (const [i, v] of ws.entries()) {
          const x = b.x + unit * i, active = v.id === data.workspace, name = String(v.name || v.id);
          if (active) rect(x + inset, 0, unit - inset * 2, H, t.accent);
          write(name, x + 2, unit - 4, { size: fitted(name, unit - 8, TYPE.title, 12), color: active ? t.background : t.foreground, bold: active });
          target({ ...b, x, w: unit }, { kind: 'button', action: { type: 'workspace', workspace: v.id } });
        }
        break;
      }
      case 'media': {
        const m = data.media || {}, unit = 56, controlsW = unit * 3, labelX = b.x + 16, labelW = b.w - controlsW - 28;
        if (m.title) {
          write(m.title, labelX, labelW, { size: 20, y: 3, align: 'left', bold: true });
          write(m.artist || m.player || '', labelX, labelW, { size: TYPE.small, y: 30, a: quiet, align: 'left' });
          if (m.length > 0 && Number.isFinite(m.position)) {
            rect(labelX, H - 6, labelW, 3, t.foreground, 0.16, 1.5);
            rect(labelX, H - 6, Math.max(2, labelW * clamp(m.position / m.length, 0, 1)), 3, t.accent, 1, 1.5);
          }
        } else write('Nothing playing', labelX, labelW, { size: fitted('Nothing playing', labelW, 20, 11), a: quiet, align: 'left' });
        for (const [i, [icon, command]] of [[ICONS.previous, 'previous'], [m.status === 'Playing' ? ICONS.pause : ICONS.play, 'play-pause'], [ICONS.next, 'next']].entries()) {
          const x = b.x + b.w - controlsW - 4 + i * unit;
          write(icon, x, unit, { size: command === 'play-pause' ? 38 : 30, a: m.player ? 1 : 0.35 });
          target({ ...b, x, w: unit }, { kind: 'button', action: { type: 'media', command }, enabled: !!m.player });
        }
        break;
      }
    }
    commands.push({ cmd: 'clip_pop' });
  }
  key(l.menuX, l.menuWidth, interaction.widgetId === '__menu');
  write(ICONS.menu, l.menuX, l.menuWidth, { size: 30 });
  target({ id: '__menu', x: l.menuX, y: 0, w: l.menuWidth, h: H }, { kind: 'button', action: { type: 'editor' } });
  return { commands, targets, boxes: l.boxes, page: l.page.id, geometry };
}

export class Gesture {
  constructor({ action, slider, changed = () => {}, released = () => {} }) { Object.assign(this, { action, slider, changed, released }); this.capture = null; this.timer = null; }
  input(phase, x, y, targets, revision, locked = false) {
    if (![x, y].every(Number.isFinite)) return;
    if (phase === 'start') {
      this.cancel();
      const hit = targets.find(t => x >= t.x && x <= t.x + t.w && y >= t.y && y <= t.y + t.h && t.enabled !== false && (!locked || t.safeAtLock));
      if (!hit) return;
      this.capture = { ...structuredClone(hit), revision, startX: x, startY: y, moved: false, held: false };
      if (hit.kind === 'slider') this.slide(x, false);
      else if (hit.holdAction) this.timer = setTimeout(() => { if (this.capture) { this.capture.held = true; this.action(this.capture.holdAction); } }, 550);
      this.changed();
    } else if (phase === 'move' && this.capture) {
      if (Math.abs(x - this.capture.startX) > 12 || Math.abs(y - this.capture.startY) > 12) { this.capture.moved = true; clearTimeout(this.timer); }
      if (this.capture.kind === 'slider') this.slide(x, false);
    } else if (phase === 'end' && this.capture) {
      const c = this.capture;
      if (c.kind === 'slider') this.slide(x, true);
      else if (!c.held && !c.moved && x >= c.x && x <= c.x + c.w && y >= c.y && y <= c.y + c.h) this.action(c.action);
      this.cancel(); this.released();
    } else if (phase === 'cancel') { this.cancel(); this.released(); }
  }
  slide(x, final) { const c = this.capture; this.slider(c.channel, clamp((x - c.trackX) / c.trackW * 100, 0, 100), final); }
  cancel() { clearTimeout(this.timer); this.timer = null; this.capture = null; this.changed(); }
}
