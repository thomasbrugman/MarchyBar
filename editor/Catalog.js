.pragma library
// Names, icons and conversions for the editor. Plain data and pure functions, so
// tests/catalog.test.mjs can check them without a shell.

function glyph(code) { return String.fromCodePoint(code) }

var icons = {
  touchbar: glyph(0xf066a), layouts: glyph(0xf09fe), apps: glyph(0xf003b), undo: glyph(0xf054c), redo: glyph(0xf044e),
  more: glyph(0xf01d8), plus: glyph(0xf0415), close: glyph(0xf0156), check: glyph(0xf012c), up: glyph(0xf0143), down: glyph(0xf0140),
  left: glyph(0xf0141), right: glyph(0xf0142), pin: glyph(0xf0403), trash: glyph(0xf0a7a), copy: glyph(0xf018f), exportFile: glyph(0xf0207),
  importFile: glyph(0xf02fa), restore: glyph(0xf02da), pencil: glyph(0xf0cb6), alert: glyph(0xf0026), info: glyph(0xf02fd),
  done: glyph(0xf05e0), todo: glyph(0xf0766), home: glyph(0xf02dc), filter: glyph(0xf0349), play: glyph(0xf040a), power: glyph(0xf0425),
  brightness: glyph(0xf00df)
}

var widgets = {
  button: { name: "Button", icon: glyph(0xf0741), hint: "Shortcut or app" },
  slider: { name: "Slider", icon: glyph(0xf057e), hint: "Volume, brightness" },
  media: { name: "Now playing", icon: glyph(0xf0387), hint: "Track, play, skip", about: "Shows the current track. Tap to play, pause or skip." },
  workspaces: { name: "Workspaces", icon: glyph(0xf0570), hint: "Tap to switch", about: "Shows the workspaces on your current monitor. Tap one to go there." },
  clock: { name: "Clock", icon: glyph(0xf0150), hint: "Time and date", about: "Shows the time and date." },
  battery: { name: "Battery", icon: glyph(0xf0079), hint: "Charge level", about: "Shows the charge level, and turns red at 20%." },
  cpu: { name: "CPU", icon: glyph(0xf0ee0), hint: "Processor load", about: "Shows how busy the processor is." },
  memory: { name: "Memory", icon: glyph(0xf035b), hint: "Memory in use", about: "Shows how much memory is in use." },
  app: { name: "Current app", icon: glyph(0xf08c6), hint: "Name and title", about: "Shows the app you are using and its window title." },
  spacer: { name: "Space", icon: glyph(0xf084e), hint: "An empty gap", about: "Leaves an empty gap between two widgets." }
}

var channels = {
  volume: { name: "Volume", icon: glyph(0xf057e) },
  brightness: { name: "Display", icon: glyph(0xf00df) },
  keyboard: { name: "Keyboard", icon: glyph(0xf030c) },
  touchbar: { name: "Touch Bar", icon: glyph(0xf062e) },
  seek: { name: "Track", icon: glyph(0xf0387) }
}

var actions = [
  { value: "key", label: "Press keys" },
  { value: "launch", label: "Open an app" },
  { value: "media", label: "Control music" },
  { value: "workspace", label: "Go to workspace" },
  { value: "page", label: "Show another page" },
  { value: "preset", label: "Switch layout" },
  { value: "command", label: "Run a command" }
]

var mediaCommands = [
  { value: "play-pause", label: "Play or pause" },
  { value: "previous", label: "Previous" },
  { value: "next", label: "Next" },
  { value: "stop", label: "Stop" }
]

var buttonIcons = [
  0xf004d, 0xf0054, 0xf0141, 0xf0142, 0xf0143, 0xf0140, 0xf0450, 0xf0349, 0xf02dc, 0xf04ce, 0xf02d1, 0xf00c3,
  0xf0704, 0xf0156, 0xf012c, 0xf0818, 0xf018f, 0xf0a7a, 0xf054c, 0xf044e, 0xf0cb6, 0xf0293, 0xf019e, 0xf0e51,
  0xf018d, 0xf0174, 0xf059f, 0xf0239, 0xf02a4, 0xf0256, 0xf0224, 0xf01f0, 0xf00ed, 0xf009c, 0xf036c, 0xf036d,
  0xf040a, 0xf03e4, 0xf04db, 0xf04ae, 0xf04ad, 0xf045f, 0xf0211, 0xf049d, 0xf0456, 0xf0cb8, 0xf02cb, 0xf0581,
  0xf0100, 0xf0976, 0xf01f2, 0xf0336, 0xf0594, 0xf033e, 0xf0425, 0xf08bb, 0xf05a9, 0xf00af, 0xf0379, 0xf030c,
  0xf0b8f, 0xf0e07, 0xf0339, 0xf1786, 0xf048a, 0xf167a, 0xf14de, 0xf0e0c, 0xf0eb7, 0xf06ca, 0xf0111, 0xf06d0
].map(glyph)

var statuses = {
  ready: { text: "Touch Bar on", detail: "Your layouts are showing on the Touch Bar." },
  "setup-required": { text: "Needs setup", detail: "Choose Set up to put your layouts on the Touch Bar." },
  "wrong-kernel": { text: "Wrong kernel", detail: "Start the T2 kernel to use the Touch Bar." },
  "preview-only": { text: "Preview only", detail: "This computer has no supported Touch Bar. You can still design layouts." },
  preview: { text: "Preview only", detail: "You can design layouts. Nothing is sent to a Touch Bar." },
  available: { text: "Touch Bar off", detail: "Everything is ready. Turn it on to use your layouts." },
  disabled: { text: "Touch Bar off", detail: "The original controls are showing. Turn it on to use your layouts." },
  recovering: { text: "Reconnecting", detail: "Lost the Touch Bar. Trying again in a few seconds." },
  error: { text: "Needs attention", detail: "The Touch Bar could not start." },
  locked: { text: "Locked", detail: "Your layouts come back when you unlock." },
  starting: { text: "Starting", detail: "One moment." }
}
function status(name) { return statuses[name] || statuses.starting }

function widgetInfo(widget) {
  if (!widget) return { name: "", icon: "" }
  var type = widgets[widget.type] || { name: String(widget.type || ""), icon: "" }
  if (widget.type === "button") return { name: widget.label || type.name, icon: widget.icon || type.icon }
  if (widget.type === "slider") {
    var channel = channels[widget.channel] || type
    return { name: channel.name, icon: widget.icon || channel.icon }
  }
  return type
}

// The layout math of backend/scene.mjs, so tiles move with the pointer instead of
// waiting for a reply. tests/catalog.test.mjs keeps the two in step.
var minimums = { button: 58, slider: 165, media: 280, workspaces: 145, clock: 90, battery: 85, cpu: 80, memory: 80, app: 135, spacer: 12 }
var gap = 5, escapeWidth = 96, menuWidth = 66
function layout(list, width) {
  var esc = width >= 2170 ? escapeWidth : 0, start = esc + (esc ? gap : 0)
  var available = width - start - menuWidth - gap * (list.length + 1), minimum = 0, total = 0
  for (var i = 0; i < list.length; i++) { minimum += minimums[list[i].type] || 0; total += list[i].weight }
  // A page that does not fit still has to be editable, so squeeze its tiles here.
  var squeeze = Math.min(1, available / minimum), spare = Math.max(0, available - minimum), x = start, boxes = []
  for (var j = 0; j < list.length; j++) {
    var w = (minimums[list[j].type] || 0) * squeeze + spare * list[j].weight / total
    boxes.push({ id: list[j].id, x: x, w: w }); x += w + gap
  }
  return { boxes: boxes, escapeWidth: esc, menuX: width - menuWidth, menuWidth: menuWidth, spare: spare, missing: Math.max(0, Math.ceil(minimum - available)) }
}
// The weight that makes one widget `target` pixels wide, in quarter steps.
function weightFor(list, index, target, width) {
  var spare = layout(list, width).spare, others = 0
  for (var i = 0; i < list.length; i++) if (i !== index) others += list[i].weight
  if (spare <= 0 || others <= 0) return list[index].weight
  var share = Math.max(0, Math.min(0.98, (target - minimums[list[index].type]) / spare))
  return Math.max(0.25, Math.min(12, Math.round(share * others / (1 - share) * 4) / 4))
}

// Command lines. Quotes and backslashes group words. Nothing else is special,
// because the backend runs the program directly, without a shell.
function splitCommand(line) {
  var words = [], word = "", open = false, quote = ""
  for (var i = 0; i < line.length; i++) {
    var c = line[i]
    if (quote) {
      if (c === quote) quote = ""
      else if (c === "\\" && quote === "\"" && (line[i + 1] === "\"" || line[i + 1] === "\\")) word += line[++i]
      else word += c
    } else if (c === "'" || c === "\"") { quote = c; open = true }
    else if (c === "\\") { if (++i >= line.length) throw new Error("The command ends with a loose backslash"); word += line[i]; open = true }
    else if (c === " " || c === "\t") { if (open) { words.push(word); word = ""; open = false } }
    else { word += c; open = true }
  }
  if (quote) throw new Error("The command has an unclosed quote")
  if (open) words.push(word)
  if (!words.length || !words[0]) throw new Error("Enter a command")
  return words
}
function joinCommand(argv) {
  return (argv || []).map(function(word) {
    return /^[A-Za-z0-9_@%+=:,.\/-]+$/.test(word) ? word : "'" + word.replace(/'/g, "'\\''") + "'"
  }).join(" ")
}

// Qt key codes to the XKB names that wtype takes.
var namedKeys = {
  0x01000000: "Escape", 0x01000001: "Tab", 0x01000002: "Tab", 0x01000003: "BackSpace", 0x01000004: "Return", 0x01000005: "KP_Enter",
  0x01000006: "Insert", 0x01000007: "Delete", 0x01000008: "Pause", 0x01000009: "Print", 0x01000010: "Home", 0x01000011: "End",
  0x01000012: "Left", 0x01000013: "Up", 0x01000014: "Right", 0x01000015: "Down", 0x01000016: "Prior", 0x01000017: "Next", 0x01000055: "Menu",
  0x01000070: "XF86AudioLowerVolume", 0x01000071: "XF86AudioMute", 0x01000072: "XF86AudioRaiseVolume",
  0x01000080: "XF86AudioPlay", 0x01000081: "XF86AudioStop", 0x01000082: "XF86AudioPrev", 0x01000083: "XF86AudioNext",
  0x010000b2: "XF86MonBrightnessUp", 0x010000b3: "XF86MonBrightnessDown",
  0x20: "space", 0x21: "exclam", 0x22: "quotedbl", 0x23: "numbersign", 0x24: "dollar", 0x25: "percent", 0x26: "ampersand", 0x27: "apostrophe",
  0x28: "parenleft", 0x29: "parenright", 0x2a: "asterisk", 0x2b: "plus", 0x2c: "comma", 0x2d: "minus", 0x2e: "period", 0x2f: "slash",
  0x3a: "colon", 0x3b: "semicolon", 0x3c: "less", 0x3d: "equal", 0x3e: "greater", 0x3f: "question", 0x40: "at",
  0x5b: "bracketleft", 0x5c: "backslash", 0x5d: "bracketright", 0x5e: "asciicircum", 0x5f: "underscore", 0x60: "grave",
  0x7b: "braceleft", 0x7c: "bar", 0x7d: "braceright", 0x7e: "asciitilde"
}
function keyName(code) {
  if (namedKeys[code]) return namedKeys[code]
  if (code >= 0x30 && code <= 0x39) return String.fromCharCode(code)
  if (code >= 0x41 && code <= 0x5a) return String.fromCharCode(code).toLowerCase()
  if (code >= 0x01000030 && code <= 0x01000052) return "F" + (code - 0x01000030 + 1)
  return ""
}
var modifierNames = { ctrl: "Ctrl", alt: "Alt", shift: "Shift", logo: "Super" }
var keyLabels = { Return: "Enter", BackSpace: "Backspace", Prior: "Page Up", Next: "Page Down", space: "Space", Escape: "Esc", comma: ",", period: ".",
  slash: "/", backslash: "\\", minus: "-", equal: "=", plus: "+", semicolon: ";", apostrophe: "'", grave: "`", bracketleft: "[", bracketright: "]",
  XF86AudioLowerVolume: "Volume down", XF86AudioRaiseVolume: "Volume up", XF86AudioMute: "Mute", XF86AudioPlay: "Play", XF86AudioStop: "Stop",
  XF86AudioPrev: "Previous track", XF86AudioNext: "Next track", XF86MonBrightnessUp: "Brightness up", XF86MonBrightnessDown: "Brightness down" }
function chordLabel(action) {
  if (!action || !action.key) return ""
  var key = keyLabels[action.key] || (action.key.length === 1 ? action.key.toUpperCase() : action.key)
  return ["ctrl", "alt", "shift", "logo"].filter(function(m) { return (action.modifiers || []).indexOf(m) >= 0 })
    .map(function(m) { return modifierNames[m] }).concat([key]).join(" + ")
}

function duration(seconds) {
  if (!seconds) return "Never"
  if (seconds < 60) return seconds + " seconds"
  if (seconds % 60) return Math.floor(seconds / 60) + " min " + seconds % 60 + " s"
  return seconds === 60 ? "1 minute" : seconds / 60 + " minutes"
}
// Keep a hand-edited value selectable next to the usual ones.
function durationOptions(current) {
  var values = [0, 15, 30, 60, 120, 300, 600, 1800]
  if (values.indexOf(current) < 0) values.push(current)
  return values.sort(function(a, b) { return (a || Infinity) - (b || Infinity) }).map(function(v) { return { value: String(v), label: duration(v) } })
}

var macs = {
  "MacBookPro15,1": "MacBook Pro 15-inch, 2018", "MacBookPro15,2": "MacBook Pro 13-inch, 2018", "MacBookPro15,3": "MacBook Pro 15-inch, 2019",
  "MacBookPro15,4": "MacBook Pro 13-inch, 2019", "MacBookPro16,1": "MacBook Pro 16-inch, 2019", "MacBookPro16,2": "MacBook Pro 13-inch, 2020, four ports",
  "MacBookPro16,3": "MacBook Pro 13-inch, 2020, two ports", "MacBookPro16,4": "MacBook Pro 16-inch, 2019, 5600M"
}
// The 16-inch and 2020 models have a real Esc key and a shorter Touch Bar.
function panelWidth(model) { return /^MacBookPro16,/.test(model || "") ? 2008 : /^MacBookPro15,/.test(model || "") ? 2170 : 0 }

// What a rule matches, in words.
function appLabel(rule, catalog) {
  var pattern = String(rule.app || "")
  if (!pattern || pattern === "*") return "Any app"
  for (var i = 0; i < (catalog || []).length; i++) if (String(catalog[i].pattern).toLowerCase() === pattern.toLowerCase()) return catalog[i].name
  if (pattern.indexOf("|") >= 0) return rule.name || "Several apps"
  return pattern.replace(/^\*+|\*+$/g, "") || pattern
}

// backend/model.mjs matches(), for one app name. tests/catalog.test.mjs compares them.
function matchesApp(pattern, app) {
  return String(pattern).split("|").some(function(part) {
    var source = part.trim().replace(/[.+^${}()|[\]\\]/g, "\\$&").replace(/\*+/g, ".*").replace(/\?/g, ".")
    return new RegExp("^" + source + "$", "i").test(app)
  })
}
// The first row above `index` that already matches every app that row is for, or -1.
function coveredBy(rules, index) {
  var apps = String(rules[index].app || "").split("|").map(function(part) { return part.trim().replace(/^\*+|\*+$/g, "") })
  if (apps.some(function(app) { return !app })) return -1
  for (var i = 0; i < index; i++) {
    var rule = rules[i]
    if (rule.enabled && !rule.title && apps.every(function(app) { return matchesApp(rule.app, app) })) return i
  }
  return -1
}
