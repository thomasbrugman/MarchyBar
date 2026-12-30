import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { matches } from './model.mjs';

// Desktop-entry segments that say nothing about the application name.
const GENERIC_SEGMENTS = new Set(['client', 'app', 'application', 'desktop', 'electron']);

function unescapeDesktop(value) {
  return String(value || '').replace(/\\([sntr\\])/g, (_, c) => ({ s: ' ', n: '\n', t: '\t', r: '\r', '\\': '\\' })[c]);
}

// Read only the [Desktop Entry] group. Localized keys such as Name[de] are ignored.
export function parseDesktopEntry(source) {
  const values = {};
  let inEntry = false;
  for (const raw of String(source || '').split(/\r?\n/)) {
    const line = raw.trim();
    if (!line || line.startsWith('#')) continue;
    if (line.startsWith('[')) { inEntry = line === '[Desktop Entry]'; continue; }
    if (!inEntry) continue;
    const equal = line.indexOf('=');
    if (equal <= 0) continue;
    const key = line.slice(0, equal).trim();
    if (key.includes('[') || key in values) continue;
    values[key] = unescapeDesktop(line.slice(equal + 1).trim());
  }
  return {
    type: values.Type || '',
    name: values.Name || '',
    exec: values.Exec || '',
    icon: values.Icon || '',
    startupWMClass: values.StartupWMClass || '',
    noDisplay: values.NoDisplay === 'true' || values.NoDisplay === '1',
    hidden: values.Hidden === 'true' || values.Hidden === '1',
    categories: values.Categories || '',
  };
}

// A forgiving window-class pattern for a desktop entry. StartupWMClass is the
// class the application reports; otherwise the last meaningful part of the
// desktop ID is a good guess (org.mozilla.firefox -> firefox,
// com.spotify.Client -> spotify). The pattern stays editable as a custom one.
export function appPatternFor(id, startupWMClass = '') {
  const explicit = String(startupWMClass || '').trim();
  if (explicit) return `*${explicit}*`;
  const parts = String(id || '').split('.').filter(Boolean);
  while (parts.length > 1 && GENERIC_SEGMENTS.has(parts[parts.length - 1].toLowerCase())) parts.pop();
  const key = parts[parts.length - 1] || String(id || '').trim();
  return key ? `*${key}*` : '';
}

export function desktopDirs(env = process.env) {
  const home = env.HOME || os.homedir();
  const dataHome = env.XDG_DATA_HOME || path.join(home, '.local', 'share');
  const dataDirs = (env.XDG_DATA_DIRS || '/usr/local/share:/usr/share').split(':').filter(Boolean);
  return [...new Set([
    path.join(dataHome, 'applications'),
    ...dataDirs.map(dir => path.join(dir, 'applications')),
    path.join(home, '.local/share/flatpak/exports/share/applications'),
    '/var/lib/flatpak/exports/share/applications',
  ])];
}

function desktopFiles(dir, depth = 0) {
  let entries;
  try { entries = fs.readdirSync(dir, { withFileTypes: true }); } catch { return []; }
  const files = [];
  for (const entry of entries.sort((a, b) => a.name.localeCompare(b.name))) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory() && depth < 4) files.push(...desktopFiles(full, depth + 1));
    else if (entry.isFile() && entry.name.endsWith('.desktop')) files.push(full);
  }
  return files;
}

export function listApplications(env = process.env) {
  const seen = new Set(), apps = [];
  for (const dir of desktopDirs(env)) {
    for (const file of desktopFiles(dir)) {
      const id = path.relative(dir, file).replace(/\.desktop$/, '').split(path.sep).join('-');
      if (!id || seen.has(id)) continue;
      seen.add(id);
      try {
        const entry = parseDesktopEntry(fs.readFileSync(file, 'utf8'));
        if (entry.type !== 'Application' || entry.noDisplay || entry.hidden || !entry.name) continue;
        const pattern = appPatternFor(id, entry.startupWMClass);
        if (pattern) apps.push({ id, name: entry.name, pattern, icon: entry.icon });
      } catch {}
    }
  }
  return apps.sort((a, b) => a.name.localeCompare(b.name) || a.id.localeCompare(b.id));
}

// Map the windows Hyprland reports to pickable entries. Matching windows are
// folded into the installed application; unknown classes are offered as-is.
export function runningApplications(clients, installed = []) {
  const classes = new Map();
  for (const client of Array.isArray(clients) ? clients : []) {
    const app = String(client?.class || client?.initialClass || '').trim();
    if (!app || /quickshell|marchybar/i.test(app)) continue;
    if (!classes.has(app)) classes.set(app, { app, title: String(client?.title || '') });
  }
  return [...classes.values()].map(({ app, title }) => {
    const match = installed.find(entry => matches(entry.pattern, app));
    return match
      ? { ...match, running: true, app, title }
      : { id: app, name: app, pattern: app, icon: '', running: true, app, title };
  });
}

export function appCatalog(installed, running) {
  const byPattern = new Map();
  for (const app of [...running, ...installed]) {
    const key = String(app.pattern || '').toLowerCase();
    if (!key) continue;
    const existing = byPattern.get(key);
    if (!existing) byPattern.set(key, { id: app.id, name: app.name, pattern: app.pattern, icon: app.icon || '', running: Boolean(app.running) });
    else if (app.running) byPattern.set(key, { ...existing, running: true });
  }
  return [...byPattern.values()].sort((a, b) => (Number(b.running) - Number(a.running)) || a.name.localeCompare(b.name) || a.id.localeCompare(b.id));
}
