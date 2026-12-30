
const $ = (selector) => document.querySelector(selector);
const folderInput = $("#folderInput");
const levelSelect = $("#levelSelect");
const copyBtn = $("#copyBtn");
const statusEl = $("#status");
const mainEl = $("#main");
const enemyList = $("#enemyList");
const enemyCount = $("#enemyCount");
const ambientList = $("#ambientList");
const ambientCount = $("#ambientCount");
const mapList = $("#mapList");
const mapCount = $("#mapCount");
const metaEl = $("#meta");
const dropZone = $("#dropZone");
const timelineHead = $("#timelineHead");
const timelineBar = $("#timelineBar");
const output = $("#output");
const toastEl = $("#toast");

const state = {
  files: new Map(),
  registry: {},
  enemies: {},
  enemyKeys: [],
  ambient: {},
  ambientKeys: [],
  maps: {},
  mapKeys: [],
  tilesets: {},
  selectedKey: "",
  level: null,
  dirty: false
};

const KNOWN_WAVE_KEYS = new Set(["at", "gap", "count", "type", "loops", "powerup", "shot", "shoot_every", "shoot_once", "shot_type", "laser_duration", "laserduration", "laser_rotation_speed", "targets", "lines", "formation", "star_speed", "star_intensity", "rotation", "rotation_speed", "origin_x", "origin_y", "target_x", "target_y", "scale", "kind", "map", "speed", "speed_px", "direction", "z"]);
const MAP_DIRECTIONS = ["static", "top", "right", "bottom", "left"];
const SHOT_PATHS = ["", "shot_path_to_hero", "shot_path_double_down", "shot_path_triple_down", "shot_path_septuple_down", "shot_path_octuple_radial", "shot_path_quindecuple_radial", "laser_down", "laser_top", "laser_right", "laser_left", "laser_spin_cw"];
const AMBIENT_CONTROL_ITEMS = [
  { key: "star_speed", label: "Background Star", defaultSpeed: 1, defaultIntensity: 0.1, kind: "control" }
];
const DEFAULT_FPS = 15;
const previews = new Map();
let previewLoopRunning = false;
const dropPlaceholder = document.createElement("div");
dropPlaceholder.className = "drop-placeholder";
dropPlaceholder.textContent = "DROP WAVE HERE";
let draggingType = "";
let draggingWaveIndex = -1;
let currentDropIndex = -1;
let currentDropSlot = -1;

function setStatus(text, kind) {
  statusEl.className = "status" + (kind ? " " + kind : "");
  statusEl.textContent = text;
}

function toast(text, bad) {
  toastEl.textContent = text;
  toastEl.className = "toast show" + (bad ? " bad" : "");
  clearTimeout(toast.timer);
  toast.timer = setTimeout(() => { toastEl.className = "toast"; }, 1800);
}

function normalizePath(file) {
  const name = file.name;
  const relative = (file.webkitRelativePath || name).replace(/\\/g, "/");
  const marker = relative.indexOf("data/");
  if (marker >= 0) return relative.slice(marker);
  if (["levels.json", "enemies.json", "ambient.json", "powerups.json", "maps.json"].includes(name)) return "data/" + name;
  if (/^nivel.+\.json$/i.test(name)) return "data/levels/" + name;
  if (relative.startsWith("grids/") || relative.startsWith("tiles/")) return "data/maps/" + relative;
  return "data/" + relative;
}

function readFileText(file) {
  if (typeof file.text === "function") return file.text();
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = () => resolve(String(reader.result));
    reader.onerror = () => reject(reader.error);
    reader.readAsText(file);
  });
}

async function readJSON(path) {
  const file = state.files.get(path);
  if (!file) throw new Error("Missing file: " + path);
  const text = await readFileText(file);
  return JSON.parse(text);
}

function resolveLevelPath(value) {
  let raw = String(value || "").trim();
  if (!raw) throw new Error("Empty registry entry");
  if (raw.startsWith("res://")) raw = raw.slice(6);
  if (raw.startsWith("/")) raw = raw.slice(1);
  raw = raw.replace(/^\.\//, "");
  if (raw.startsWith("data/")) return raw;
  if (raw.startsWith("levels/")) return "data/" + raw;
  return "data/levels/" + raw;
}

function levelKeys() {
  return Object.keys(state.registry).sort((a, b) => {
    const na = Number(a);
    const nb = Number(b);
    const aNum = Number.isFinite(na);
    const bNum = Number.isFinite(nb);
    if (aNum && bNum) return na - nb;
    if (aNum) return -1;
    if (bNum) return 1;
    return a.localeCompare(b);
  });
}

function markDirty() {
  if (!state.dirty) {
    state.dirty = true;
    setStatus("Unsaved in-memory changes. Use JSON TO CLIPBOARD to export.", "ok");
  }
}

function formatValue(value) {
  if (typeof value === "string") return value;
  if (value === undefined) return "-";
  return JSON.stringify(value);
}

function stripWaveOrigins(level) {
  if (!level || !Array.isArray(level.waves)) return;
  for (const wave of level.waves) {
    delete wave.origin;
  }
}

function makeCanvas(type, width, height) {
  const canvas = document.createElement("canvas");
  canvas.width = width;
  canvas.height = height;
  startPreview(canvas, type);
  return canvas;
}

function drawPreviewPlaceholder(canvas, text, color, size) {
  const ctx = canvas.getContext("2d");
  ctx.clearRect(0, 0, canvas.width, canvas.height);
  ctx.fillStyle = "#050505";
  ctx.fillRect(0, 0, canvas.width, canvas.height);
  ctx.fillStyle = color;
  ctx.font = (size || 10) + "px monospace";
  ctx.textAlign = "center";
  ctx.textBaseline = "middle";
  ctx.fillText(text, canvas.width / 2, canvas.height / 2);
}

function drawPreviewFrame(preview, frame) {
  const canvas = preview.canvas;
  const ctx = preview.ctx;
  const sy = Math.min(frame * preview.frameH, Math.max(0, preview.imageH - preview.frameH));
  const scale = Math.min(canvas.width / preview.frameW, canvas.height / preview.frameH);
  const drawW = preview.frameW * scale;
  const drawH = preview.frameH * scale;
  const dx = (canvas.width - drawW) / 2;
  const dy = (canvas.height - drawH) / 2;
  ctx.clearRect(0, 0, canvas.width, canvas.height);
  ctx.fillStyle = "#050505";
  ctx.fillRect(0, 0, canvas.width, canvas.height);
  ctx.imageSmoothingEnabled = false;
  ctx.drawImage(preview.image, 0, sy, preview.frameW, preview.frameH, dx, dy, drawW, drawH);
  preview.frame = frame;
}

function startPreviewLoop() {
  if (previewLoopRunning) return;
  previewLoopRunning = true;
  requestAnimationFrame(tickPreviews);
}

function tickPreviews(now) {
  for (const [canvas, preview] of previews) {
    if (!canvas.isConnected) {
      previews.delete(canvas);
      continue;
    }
    if (!preview.ready) continue;
    const frame = Math.floor(((now - preview.start) / 1000) * preview.fps) % preview.frames;
    if (frame !== preview.frame) drawPreviewFrame(preview, frame);
  }
  if (previews.size > 0) {
    requestAnimationFrame(tickPreviews);
  } else {
    previewLoopRunning = false;
  }
}

function startPreview(canvas, type) {
  const def = state.enemies[type] || state.ambient[type];
  if (!def) {
    drawPreviewPlaceholder(canvas, "?", "#ff6b6b", 14);
    return;
  }
  const preview = {
    canvas: canvas,
    ctx: canvas.getContext("2d"),
    image: new Image(),
    frames: Math.max(1, Number(def.frames) || 1),
    fps: Math.max(1, Number(def.anim_fps) || DEFAULT_FPS),
    frame: -1,
    ready: false,
    start: performance.now(),
    frameW: 0,
    frameH: 0,
    imageH: 0
  };
  previews.set(canvas, preview);
  preview.image.onload = () => {
    if (previews.get(canvas) !== preview) return;
    preview.frameW = preview.image.naturalWidth || Number(def.w) || 40;
    preview.imageH = preview.image.naturalHeight || preview.frameW * preview.frames;
    preview.frameH = Math.max(1, preview.imageH / preview.frames);
    preview.start = performance.now();
    preview.ready = true;
    drawPreviewFrame(preview, 0);
    startPreviewLoop();
  };
  preview.image.onerror = () => {
    if (previews.get(canvas) !== preview) return;
    previews.delete(canvas);
    drawPreviewPlaceholder(canvas, "NO IMG", "#ffcc66", 10);
  };
  preview.image.src = "assets/images/" + String(def.texture || "");
}

function drawStaticFrame(canvas, type) {
  const ctx = canvas.getContext("2d");
  ctx.clearRect(0, 0, canvas.width, canvas.height);
  ctx.fillStyle = "#050505";
  ctx.fillRect(0, 0, canvas.width, canvas.height);
  const def = state.enemies[type] || state.ambient[type];
  if (!def) {
    ctx.fillStyle = "#ff6b6b";
    ctx.fillRect(2, 2, 6, 6);
    return;
  }
  const image = new Image();
  image.onload = () => {
    const frames = Math.max(1, Number(def.frames) || 1);
    const frameW = image.naturalWidth || Number(def.w) || 40;
    const frameH = Math.max(1, (image.naturalHeight || frameW * frames) / frames);
    ctx.imageSmoothingEnabled = false;
    ctx.drawImage(image, 0, 0, frameW, frameH, 0, 0, canvas.width, canvas.height);
  };
  image.src = "assets/images/" + String(def.texture || "");
}

function renderPalette() {
  enemyList.innerHTML = "";
  state.enemyKeys = Object.keys(state.enemies);
  enemyCount.textContent = String(state.enemyKeys.length);
  for (const key of state.enemyKeys) {
    const def = state.enemies[key];
    const card = document.createElement("div");
    card.className = "enemy-card";
    card.draggable = true;
    card.title = "Drag into the level or click to add a wave";
    card.appendChild(makeCanvas(key, 72, 44));
    const info = document.createElement("div");
    const name = document.createElement("strong");
    name.textContent = key;
    const stats = document.createElement("span");
    stats.textContent = [
      "class: " + (def.class || "creep"),
      "hp: " + (def.hp ?? 1),
      "spd: " + (def.speed ?? 0),
      "path: " + (def.path || "-"),
    ].join(" ");
    const origin = document.createElement("span");
    origin.className = "enemy-origin";
    origin.textContent = "x: " + formatValue(def.origin_x) + " y: " + formatValue(def.origin_y);
    info.appendChild(name);
    info.appendChild(stats);
    info.appendChild(origin);
    card.appendChild(info);
    card.addEventListener("dragstart", (event) => {
      event.dataTransfer.setData("text/plain", key);
      event.dataTransfer.effectAllowed = "copy";
      draggingType = key;
      card.classList.add("dragging");
    });
    card.addEventListener("dragend", () => {
      card.classList.remove("dragging");
      draggingType = "";
      clearDropFeedback();
    });
    card.addEventListener("click", () => addWave(key));
    enemyList.appendChild(card);
  }
  renderAmbientPalette();
  renderMapPalette();
}

function isAmbientType(type) {
  return AMBIENT_CONTROL_ITEMS.some((item) => item.key === type) || !!state.ambient[type];
}

function ambientDef(type) {
  return state.ambient[type] || AMBIENT_CONTROL_ITEMS.find((item) => item.key === type) || null;
}

function isAmbientControlWave(wave) {
  return !!wave && (wave.star_speed !== undefined || wave.star_intensity !== undefined) && !wave.type;
}

function isAmbientObjectWave(wave) {
  return !!wave && !!wave.type && !!state.ambient[wave.type];
}

function isAmbientWave(wave) {
  return isAmbientControlWave(wave) || isAmbientObjectWave(wave);
}

function makeAmbientIcon() {
  const canvas = document.createElement("canvas");
  canvas.width = 72;
  canvas.height = 44;
  const ctx = canvas.getContext("2d");
  ctx.fillStyle = "#050505";
  ctx.fillRect(0, 0, canvas.width, canvas.height);
  ctx.strokeStyle = "#d2b84f";
  ctx.lineWidth = 1;
  ctx.beginPath();
  for (let y = 10; y < 40; y += 8) {
    ctx.moveTo(6, y);
    ctx.lineTo(66, y);
  }
  ctx.stroke();
  ctx.fillStyle = "#b8d8ff";
  for (const [x, y] of [[12, 10], [28, 18], [50, 10], [58, 26], [20, 34], [40, 30]]) {
    ctx.fillRect(x, y - 1, 2, 2);
  }
  return canvas;
}

function renderAmbientPalette() {
  ambientList.innerHTML = "";
  const items = [
    ...state.ambientKeys.map((key) => ({ key, label: key, kind: "object", def: state.ambient[key] })),
    ...AMBIENT_CONTROL_ITEMS,
  ];
  ambientCount.textContent = String(items.length);
  for (const item of items) {
    const card = document.createElement("div");
    card.className = "enemy-card";
    card.draggable = true;
    card.title = "Drag into the level or click to add an ambient event";
    card.appendChild(item.kind === "object" ? makeCanvas(item.key, 72, 44) : makeAmbientIcon());
    const info = document.createElement("div");
    const name = document.createElement("strong");
    name.textContent = item.label;
    const stats = document.createElement("span");
    stats.textContent = item.kind === "object"
      ? ("ambient / " + String((item.def && item.def.path) || "top_down"))
      : "ambient / star_speed";
    info.appendChild(name);
    info.appendChild(stats);
    if (item.kind === "object" && item.def) {
      const size = document.createElement("div");
      size.className = "enemy-origin";
      size.textContent = "w " + String(item.def.w ?? "-") + " , h " + String(item.def.h ?? "-");
      info.appendChild(size);
    }
    card.appendChild(info);
    card.addEventListener("dragstart", (event) => {
      event.dataTransfer.setData("text/plain", item.key);
      event.dataTransfer.effectAllowed = "copy";
      draggingType = item.key;
      card.classList.add("dragging");
    });
    card.addEventListener("dragend", () => {
      card.classList.remove("dragging");
      draggingType = "";
      clearDropFeedback();
    });
    card.addEventListener("click", () => addWave(item.key));
    ambientList.appendChild(card);
  }
}

function mapDragKey(name) {
  return "map:" + name;
}

function isMapType(type) {
  return typeof type === "string" && type.startsWith("map:");
}

function isMapWave(wave) {
  return !!wave && (wave.kind === "map" || (typeof wave.map === "string" && wave.map !== "" && !wave.type));
}

function mapDimensions(def, tileset) {
  const rows = Array.isArray(def && def.rows) ? def.rows : [];
  let maxCols = 0;
  for (const row of rows) {
    if (Array.isArray(row)) maxCols = Math.max(maxCols, row.length);
  }
  const tileSize = Math.max(1, Number(tileset && tileset.tile_size) || Number(def && def.tile_size) || 40);
  return { w: maxCols * tileSize, h: rows.length * tileSize, tileSize: tileSize };
}

function isMapToken(token) {
  const t = String(token ?? "").trim().toLowerCase();
  return t !== "" && t !== "." && t !== ".." && t !== "none" && t !== "null";
}

function makeMapIcon(def, tileset) {
  const canvas = document.createElement("canvas");
  canvas.width = 72;
  canvas.height = 44;
  const ctx = canvas.getContext("2d");
  ctx.fillStyle = "#050505";
  ctx.fillRect(0, 0, canvas.width, canvas.height);
  const rows = Array.isArray(def && def.rows) ? def.rows : [];
  if (rows.length === 0) {
    ctx.fillStyle = "#ff6b6b";
    ctx.font = "10px monospace";
    ctx.textAlign = "center";
    ctx.textBaseline = "middle";
    ctx.fillText("NO ROWS", canvas.width / 2, canvas.height / 2);
    return canvas;
  }
  let maxCols = 0;
  for (const row of rows) {
    if (Array.isArray(row)) maxCols = Math.max(maxCols, row.length);
  }
  const cellW = canvas.width / Math.max(1, maxCols);
  const cellH = canvas.height / rows.length;
  for (let y = 0; y < rows.length; y++) {
    const row = rows[y];
    if (!Array.isArray(row)) continue;
    for (let x = 0; x < row.length; x++) {
      if (!isMapToken(row[x])) continue;
      ctx.fillStyle = (x + y) % 2 === 0 ? "#5ef2c2" : "#3bb995";
      ctx.fillRect(Math.floor(x * cellW), Math.floor(y * cellH), Math.max(1, Math.ceil(cellW)), Math.max(1, Math.ceil(cellH)));
    }
  }
  return canvas;
}

function renderMapPalette() {
  mapList.innerHTML = "";
  state.mapKeys = Object.keys(state.maps).sort();
  mapCount.textContent = String(state.mapKeys.length);
  for (const key of state.mapKeys) {
    const def = state.maps[key];
    const tileset = state.tilesets[String(def.tiles || "")] || null;
    const dims = mapDimensions(def, tileset);
    const dragKey = mapDragKey(key);
    const card = document.createElement("div");
    card.className = "enemy-card";
    card.draggable = true;
    card.title = "Drag into the level or click to add a map wave";
    card.appendChild(makeMapIcon(def, tileset));
    const info = document.createElement("div");
    const name = document.createElement("strong");
    name.textContent = key;
    const stats = document.createElement("span");
    stats.textContent = "speed: " + formatValue(def.speed_px ?? 0) + " tiles: " + formatValue(def.tiles ?? "-");
    const size = document.createElement("div");
    size.className = "enemy-origin";
    size.textContent = "w " + String(dims.w) + " , h " + String(dims.h);
    info.appendChild(name);
    info.appendChild(stats);
    info.appendChild(size);
    card.appendChild(info);
    card.addEventListener("dragstart", (event) => {
      event.dataTransfer.setData("text/plain", dragKey);
      event.dataTransfer.effectAllowed = "copy";
      draggingType = dragKey;
      card.classList.add("dragging");
    });
    card.addEventListener("dragend", () => {
      card.classList.remove("dragging");
      draggingType = "";
      clearDropFeedback();
    });
    card.addEventListener("click", () => addWave(dragKey));
    mapList.appendChild(card);
  }
}

function addNumberField(parent, label, value, step, commit, small) {
  const field = document.createElement("div");
  field.className = "field" + (small ? " field-small" : "");
  const input = document.createElement("input");
  const labelEl = document.createElement("label");
  labelEl.textContent = label;
  input.type = "number";
  input.step = String(step);
  input.value = String(value ?? 0);
  input.addEventListener("change", () => {
    commit(Number(input.value));
    markDirty();
    renderWaves();
  });
  field.appendChild(labelEl);
  field.appendChild(input);
  parent.appendChild(field);
}

function addTextField(parent, label, value, commit, wide) {
  const field = document.createElement("div");
  field.className = "field" + (wide ? " field-wide" : "");
  const input = document.createElement("input");
  const labelEl = document.createElement("label");
  labelEl.textContent = label;
  input.type = "text";
  input.value = String(value ?? "");
  input.addEventListener("change", () => {
    commit(input.value);
    markDirty();
    renderWaves();
  });
  field.appendChild(labelEl);
  field.appendChild(input);
  parent.appendChild(field);
}

function addJsonArea(parent, label, value, commit) {
  const wrap = document.createElement("div");
  const labelEl = document.createElement("label");
  labelEl.textContent = label;
  const area = document.createElement("textarea");
  area.value = value === undefined ? "" : JSON.stringify(value, null, 2);
  area.addEventListener("change", () => {
    const raw = area.value.trim();
    if (raw === "") {
      commit(undefined);
      markDirty();
      renderWaves();
      return;
    }
    try {
      commit(JSON.parse(raw));
      markDirty();
      renderWaves();
    } catch (error) {
      area.classList.add("bad");
      toast("Invalid JSON: " + label, true);
    }
  });
  wrap.appendChild(labelEl);
  wrap.appendChild(area);
  parent.appendChild(wrap);
}

function addMiniNumber(parent, label, value, step, onChange, rerenderTimeline, narrow) {
  const wrap = document.createElement("div");
  wrap.className = "mini mini-num" + (narrow ? " mini-narrow" : "");
  const labelEl = document.createElement("label");
  labelEl.textContent = label;
  const input = document.createElement("input");
  input.type = "number";
  input.step = String(step);
  input.value = String(value);
  input.addEventListener("change", () => {
    onChange(input.value === "" ? 0 : Number(input.value));
    markDirty();
    if (rerenderTimeline) renderTimeline();
  });
  wrap.appendChild(labelEl);
  wrap.appendChild(input);
  parent.appendChild(wrap);
  return input;
}

function addMiniText(parent, label, value, onChange, narrow) {
  const wrap = document.createElement("div");
  wrap.className = "mini mini-text" + (narrow ? " mini-narrow" : "");
  const labelEl = document.createElement("label");
  labelEl.textContent = label;
  const input = document.createElement("input");
  input.type = "text";
  input.value = String(value ?? "");
  input.addEventListener("change", () => {
    onChange(input.value);
    markDirty();
  });
  wrap.appendChild(labelEl);
  wrap.appendChild(input);
  parent.appendChild(wrap);
  return input;
}

function formatPropValue(value) {
  if (value === undefined || value === null) return "";
  if (typeof value === "string") return value;
  return JSON.stringify(value);
}

function parsePropValue(raw) {
  const text = raw.trim();
  if (!text) return undefined;
  try {
    return JSON.parse(text);
  } catch (_) {
    return text;
  }
}

function addMiniProp(parent, label, value, wave, key) {
  return addMiniText(parent, label, formatPropValue(value), (text) => {
    const parsed = parsePropValue(text);
    if (parsed === undefined) delete wave[key];
    else wave[key] = parsed;
    renderWaves();
  }, true);
}

function addMiniSelect(parent, label, options, value, onChange, narrow) {
  const wrap = document.createElement("div");
  wrap.className = "mini" + (narrow ? " mini-narrow" : "");
  const labelEl = document.createElement("label");
  labelEl.textContent = label;
  const select = document.createElement("select");
  for (const opt of options) {
    const option = document.createElement("option");
    option.value = String(opt.value);
    option.textContent = opt.label;
    if (String(opt.value) === String(value)) option.selected = true;
    select.appendChild(option);
  }
  select.addEventListener("change", () => {
    onChange(select.value);
    markDirty();
  });
  wrap.appendChild(labelEl);
  wrap.appendChild(select);
  parent.appendChild(wrap);
  return select;
}

function renderAmbientControlWave(wave, index) {
  const card = document.createElement("article");
  card.className = "wave-card";
  const head = document.createElement("div");
  head.className = "wave-head";
  head.appendChild(makeAmbientIcon());
  addMiniNumber(head, "AT", wave.at ?? 0, 0.5, (value) => { wave.at = value; }, true);

  const typeField = document.createElement("div");
  typeField.className = "mini mini-type-text";
  const typeLabel = document.createElement("label");
  typeLabel.textContent = "TYPE";
  const typeValue = document.createElement("span");
  typeValue.textContent = "Background Star";
  typeField.appendChild(typeLabel);
  typeField.appendChild(typeValue);
  head.appendChild(typeField);

  addMiniNumber(head, "SPEED", wave.star_speed ?? 1, 1, (value) => { wave.star_speed = Math.max(0, Math.round(value)); }, false);
  addMiniNumber(head, "INTENSITY", wave.star_intensity ?? 0.1, 0.01, (value) => {
    const v = Math.max(0, Math.min(1, Number(value)));
    if (!Number.isFinite(v)) return;
    wave.star_intensity = Math.round(v * 100) / 100;
  }, false);
  addMiniNumber(head, "Z", wave.z ?? 0, 1, (value) => {
    if (!value || value === 0) delete wave.z;
    else wave.z = Math.round(value);
  }, false, true);

  const del = document.createElement("button");
  del.className = "delete";
  del.textContent = "X";
  del.title = "Delete wave";
  del.addEventListener("click", () => deleteWave(index));
  head.appendChild(del);
  card.appendChild(head);
  return card;
}

function renderAmbientObjectWave(wave, index) {
  const card = document.createElement("article");
  card.className = "wave-card";
  const head = document.createElement("div");
  head.className = "wave-head";
  head.appendChild(makeCanvas(wave.type, 64, 34));

  addMiniNumber(head, "AT", wave.at ?? 0, 0.5, (value) => { wave.at = value; }, true);

  const typeField = document.createElement("div");
  typeField.className = "mini mini-type-text";
  const typeLabel = document.createElement("label");
  typeLabel.textContent = "TYPE";
  const typeValue = document.createElement("span");
  typeValue.textContent = String(wave.type);
  typeField.appendChild(typeLabel);
  typeField.appendChild(typeValue);
  head.appendChild(typeField);

  addMiniNumber(head, "GAP", wave.gap ?? 0, 0.5, (value) => { wave.gap = value; }, false, true);
  addMiniNumber(head, "COUNT", wave.count ?? 1, 1, (value) => { wave.count = Math.max(1, Math.round(value)); }, false, true);
  addMiniNumber(head, "SPEED", wave.speed ?? Number((ambientDef(wave.type) || {}).speed ?? 0), 1, (value) => { wave.speed = value; }, false, true);
  addMiniNumber(head, "Z", wave.z ?? 1, 1, (value) => {
    if (!value || value === 1) delete wave.z;
    else wave.z = Math.round(value);
  }, false, true);
  addMiniText(head, "PATH", wave.path ?? "", (value) => { const v = value.trim(); if (v) wave.path = v; else delete wave.path; }, false, true);
  addMiniProp(head, "ORIGIN X", wave.origin_x, wave, "origin_x");
  addMiniProp(head, "ORIGIN Y", wave.origin_y, wave, "origin_y");
  addMiniProp(head, "TARGET X", wave.target_x, wave, "target_x");
  addMiniProp(head, "TARGET Y", wave.target_y, wave, "target_y");
  addMiniNumber(head, "SCALE", wave.scale ?? 1, 0.1, (value) => {
    if (value > 0) wave.scale = Number(value);
    else delete wave.scale;
  }, false, true);
  addMiniSelect(head, "ROTATION", [
    { value: "-1", label: "-1" },
    { value: "0", label: "0" },
    { value: "1", label: "1" },
  ], String(Number(wave.rotation ?? 0)), (value) => {
    const n = Number(value);
    if (n === 0) delete wave.rotation;
    else wave.rotation = Math.max(-1, Math.min(1, Math.round(n)));
    renderWaves();
  }, true);
  addMiniNumber(head, "ROTATION SPEED", Number(wave.rotation_speed ?? 0), 0.1, (value) => {
    if (!value) delete wave.rotation_speed;
    else wave.rotation_speed = Math.max(0, Number(value));
  }, false, true);

  const del = document.createElement("button");
  del.className = "delete";
  del.textContent = "X";
  del.title = "Delete wave";
  del.addEventListener("click", () => deleteWave(index));
  head.appendChild(del);
  card.appendChild(head);
  return card;
}

function renderMapWave(wave, index) {
  const card = document.createElement("article");
  card.className = "wave-card";
  const head = document.createElement("div");
  head.className = "wave-head";
  const def = state.maps[String(wave.map || "")] || {};
  const tileset = state.tilesets[String(def.tiles || "")] || null;
  head.appendChild(makeMapIcon(def, tileset));

  addMiniNumber(head, "AT", wave.at ?? 0, 0.5, (value) => { wave.at = value; }, true);

  const typeField = document.createElement("div");
  typeField.className = "mini mini-type-text";
  const typeLabel = document.createElement("label");
  typeLabel.textContent = "MAP";
  const typeValue = document.createElement("span");
  typeValue.textContent = String(wave.map || "-");
  typeField.appendChild(typeLabel);
  typeField.appendChild(typeValue);
  head.appendChild(typeField);

  addMiniNumber(head, "SPEED", wave.speed ?? def.speed_px ?? 0, 1, (value) => { wave.speed = value; }, false, true);
  const loopsInput = addMiniNumber(head, "LOOPS", wave.loops ?? 1, 1, (value) => { wave.loops = value; }, false, true);
  loopsInput.title = "Number of full displacement routines (0 = repeat forever)";
  addMiniSelect(head, "DIRECTION", MAP_DIRECTIONS.map((value) => ({ value, label: value })), wave.direction ?? "bottom", (value) => {
    wave.direction = value;
    renderWaves();
  }, true);
  addMiniProp(head, "ORIGIN X", wave.origin_x, wave, "origin_x");
  addMiniProp(head, "ORIGIN Y", wave.origin_y, wave, "origin_y");

  const del = document.createElement("button");
  del.className = "delete";
  del.textContent = "X";
  del.title = "Delete wave";
  del.addEventListener("click", () => deleteWave(index));
  head.appendChild(del);
  card.appendChild(head);
  return card;
}

function renderWave(wave, index) {
  if (isMapWave(wave)) {
    return renderMapWave(wave, index);
  }
  if (isAmbientControlWave(wave)) {
    return renderAmbientControlWave(wave, index);
  }
  if (isAmbientObjectWave(wave)) {
    return renderAmbientObjectWave(wave, index);
  }
  const card = document.createElement("article");
  card.className = "wave-card";
  const head = document.createElement("div");
  head.className = "wave-head";
  head.appendChild(makeCanvas(wave.type, 64, 34));

  addMiniNumber(head, "AT", wave.at ?? 0, 0.5, (value) => { wave.at = value; }, true);

  const typeField = document.createElement("div");
  typeField.className = "mini mini-type-text";
  const typeLabel = document.createElement("label");
  typeLabel.textContent = "TYPE";
  const typeValue = document.createElement("span");
  typeValue.textContent = String(wave.type);
  typeField.appendChild(typeLabel);
  typeField.appendChild(typeValue);
  head.appendChild(typeField);

  addMiniNumber(head, "GAP", wave.gap ?? 0, 0.5, (value) => { wave.gap = value; }, false, true);
  addMiniNumber(head, "COUNT", wave.count ?? 1, 1, (value) => { wave.count = value; }, false, true);
  addMiniNumber(head, "LOOPS", wave.loops ?? 1, 1, (value) => { wave.loops = value; }, false, true);
  addMiniProp(head, "ORIGIN X", wave.origin_x, wave, "origin_x");
  addMiniProp(head, "ORIGIN Y", wave.origin_y, wave, "origin_y");
  addMiniProp(head, "TARGET X", wave.target_x, wave, "target_x");
  addMiniProp(head, "TARGET Y", wave.target_y, wave, "target_y");
  addMiniNumber(head, "SCALE", wave.scale ?? 1, 0.1, (value) => {
    if (value > 0) wave.scale = Number(value);
    else delete wave.scale;
  }, false, true);

  const powerField = document.createElement("div");
  powerField.className = "mini mini-powerup";
  const powerLabel = document.createElement("label");
  powerLabel.textContent = "POWERUP";
  const powerSelect = document.createElement("select");
  for (const value of ["", "speed", "power", "energy"]) {
    const option = document.createElement("option");
    option.value = value;
    option.textContent = value === "" ? "none" : value;
    powerSelect.appendChild(option);
  }
  powerSelect.value = String(wave.powerup || "");
  powerSelect.addEventListener("change", () => {
    if (powerSelect.value) wave.powerup = powerSelect.value;
    else delete wave.powerup;
    markDirty();
    renderWaves();
  });
  powerField.appendChild(powerLabel);
  powerField.appendChild(powerSelect);
  head.appendChild(powerField);

  const shotField = document.createElement("div");
  shotField.className = "mini mini-type";
  const shotLabel = document.createElement("label");
  shotLabel.textContent = "SHOT";
  const shotSelect = document.createElement("select");
  for (const value of SHOT_PATHS) {
    const option = document.createElement("option");
    option.value = value;
    option.textContent = value === "" ? "none" : value;
    shotSelect.appendChild(option);
  }
  const shotValue = typeof wave.shot === "string" ? wave.shot : "";
  if (shotValue && !SHOT_PATHS.includes(shotValue)) {
    const option = document.createElement("option");
    option.value = shotValue;
    option.textContent = shotValue + " (custom)";
    shotSelect.appendChild(option);
  }
  shotSelect.value = shotValue;
  shotSelect.addEventListener("change", () => {
    if (shotSelect.value) {
      wave.shot = shotSelect.value;
      if (wave.shoot_every === undefined) wave.shoot_every = 1;
    } else {
      delete wave.shot;
      delete wave.shoot_every;
      delete wave.shoot_once;
    }
    markDirty();
  });
  shotField.appendChild(shotLabel);
  shotField.appendChild(shotSelect);
  head.appendChild(shotField);

  addMiniNumber(head, "SHOOT EVERY", wave.shoot_every ?? 1, 0.05, (value) => {
    wave.shoot_every = value;
    if (!wave.shot && value === 1) delete wave.shoot_every;
  }, false);

  const onceField = document.createElement("div");
  onceField.className = "mini mini-check";
  const onceLabel = document.createElement("label");
  onceLabel.textContent = "SHOOT ONCE";
  const onceInput = document.createElement("input");
  onceInput.type = "checkbox";
  onceInput.checked = Boolean(wave.shoot_once);
  onceInput.addEventListener("change", () => {
    if (onceInput.checked) wave.shoot_once = true;
    else delete wave.shoot_once;
    markDirty();
  });
  onceField.appendChild(onceLabel);
  onceField.appendChild(onceInput);
  head.appendChild(onceField);

  const extrasWrap = document.createElement("div");
  extrasWrap.className = "fields extras-wrap";
  extrasWrap.hidden = true;
  const advancedFields = document.createElement("div");
  advancedFields.className = "json-fields";
  for (const key of ["targets", "lines", "formation"]) {
    addJsonArea(advancedFields, key.toUpperCase(), wave[key], (value) => {
      if (value === undefined) delete wave[key];
      else wave[key] = value;
    });
  }
  const extras = {};
  for (const key of Object.keys(wave)) {
    if (!KNOWN_WAVE_KEYS.has(key)) extras[key] = wave[key];
  }
  addJsonArea(advancedFields, "EXTRA KEYS", Object.keys(extras).length ? extras : undefined, (value) => {
    for (const key of Object.keys(wave)) {
      if (!KNOWN_WAVE_KEYS.has(key)) delete wave[key];
    }
    if (value && typeof value === "object" && !Array.isArray(value)) {
      for (const key of Object.keys(value)) wave[key] = value[key];
    }
  });
  extrasWrap.appendChild(advancedFields);

  const extrasBtn = document.createElement("button");
  extrasBtn.className = "extras-toggle";
  extrasBtn.textContent = "extras";
  extrasBtn.title = "Show extra wave fields";
  extrasBtn.addEventListener("click", () => {
    extrasWrap.hidden = !extrasWrap.hidden;
    extrasBtn.classList.toggle("active", !extrasWrap.hidden);
  });
  head.appendChild(extrasBtn);

  const del = document.createElement("button");
  del.className = "delete";
  del.textContent = "X";
  del.title = "Delete wave";
  del.addEventListener("click", () => deleteWave(index));
  head.appendChild(del);
  card.appendChild(head);
  card.appendChild(extrasWrap);
  return card;
}

function renderWaves() {
  dropZone.innerHTML = "";
  if (!state.level) return;
  const waves = state.level.waves || [];
  if (waves.length === 0) {
    const empty = document.createElement("div");
    empty.className = "empty";
    empty.textContent = "Drop enemies or ambient events here to create waves.";
    dropZone.appendChild(empty);
    return;
  }
  const order = waves.map((_, index) => index);
  order.sort((a, b) => (Number(waves[a].at) || 0) - (Number(waves[b].at) || 0) || a - b);
  order.forEach((index) => {
    const card = renderWave(waves[index], index);
    card.draggable = true;
    card.dataset.index = String(index);
    card.addEventListener("dragstart", (event) => {
      if (event.target.closest("input, select, textarea, button, label")) {
        event.preventDefault();
        return;
      }
      draggingWaveIndex = index;
      draggingType = "";
      card.classList.add("dragging");
      event.dataTransfer.effectAllowed = "move";
      event.dataTransfer.setData("text/plain", "wave:" + index);
    });
    card.addEventListener("dragend", () => {
      draggingWaveIndex = -1;
      clearDropFeedback();
    });
    dropZone.appendChild(card);
  });
}

function renderMeta() {
  metaEl.innerHTML = "";
  if (!state.level) return;
  const musicField = document.createElement("div");
  musicField.className = "meta-row";
  const musicLabel = document.createElement("label");
  musicLabel.textContent = "MUSIC";
  const musicInput = document.createElement("input");
  musicInput.type = "text";
  musicInput.value = String(state.level.music || "");
  musicInput.addEventListener("change", () => {
    if (musicInput.value) state.level.music = musicInput.value;
    else delete state.level.music;
    markDirty();
  });
  musicField.appendChild(musicLabel);
  musicField.appendChild(musicInput);

  const fileInfo = document.createElement("div");
  fileInfo.className = "file-info";
  fileInfo.textContent = String(state.registry[state.selectedKey] || "") + " Â· " + (state.level.waves || []).length + " waves";

  metaEl.appendChild(musicField);
  metaEl.appendChild(fileInfo);
}

function timelineTotal() {
  return Math.max(1, Number(state.level && state.level.time) || 1);
}

function waveLabel(wave, index) {
  if (isMapWave(wave)) {
    return "MAP " + (index + 1) + " Â· " + String(wave.map || "-") + " Â· at " + (wave.at ?? 0);
  }
  if (isAmbientControlWave(wave)) {
    return "AMBIENT " + (index + 1) + " Â· star_speed " + (wave.star_speed ?? 1) + " Â· intensity " + (wave.star_intensity ?? 0.1) + " Â· z " + (wave.z ?? 0) + " Â· at " + (wave.at ?? 0);
  }
  if (isAmbientObjectWave(wave)) {
    return "AMBIENT " + (index + 1) + " Â· " + wave.type + " Â· at " + (wave.at ?? 0);
  }
  return "WAVE " + (index + 1) + " Â· " + wave.type + " Â· at " + (wave.at ?? 0);
}

function renderTimeline() {
  timelineHead.innerHTML = "";
  timelineBar.innerHTML = "";
  if (!state.level) return;

  const label = document.createElement("label");
  label.textContent = "TIME";
  const input = document.createElement("input");
  input.type = "number";
  input.step = "1";
  input.min = "1";
  input.value = String(timelineTotal());
  input.addEventListener("change", () => {
    const value = Math.max(1, Number(input.value) || 1);
    state.level.time = value;
    input.value = String(value);
    markDirty();
    renderTimeline();
  });
  timelineHead.appendChild(label);
  timelineHead.appendChild(input);

  for (const ratio of [0, 0.25, 0.5, 0.75, 1]) {
    const tick = document.createElement("div");
    tick.className = "timeline-tick";
    tick.style.top = (ratio * 100) + "%";
    const tickLabel = document.createElement("span");
    tickLabel.textContent = Math.round(ratio * 100) + "%";
    tick.appendChild(tickLabel);
    timelineBar.appendChild(tick);
  }

  const total = timelineTotal();
  const waves = state.level.waves || [];
  const laneHeight = Math.max(1, timelineBar.clientHeight || 1);
  const groups = new Map();

  waves.forEach((wave, index) => {
    const ratio = Math.min(1, Math.max(0, (Number(wave.at) || 0) / total));
    const row = Math.round(ratio * laneHeight);
    const key = String(row);
    if (!groups.has(key)) groups.set(key, { ratio: ratio, items: [] });
    groups.get(key).items.push({ wave: wave, index: index });
  });

  for (const group of groups.values()) {
    const shown = group.items.slice(0, 6);
    const extra = group.items.length - shown.length;
    const top = (group.ratio * 100) + "%";

    shown.forEach((item, slot) => {
      const marker = document.createElement("div");
      marker.className = "timeline-marker";
      marker.style.top = top;
      const offset = (slot - (shown.length - 1) / 2) * 10;
      marker.style.left = "calc(50% " + (offset < 0 ? "- " : "+ ") + Math.abs(offset) + "px)";
      marker.title = waveLabel(item.wave, item.index);

      const canvas = document.createElement("canvas");
      canvas.width = 10;
      canvas.height = 10;
      if (isMapWave(item.wave)) {
        const ctx = canvas.getContext("2d");
        ctx.fillStyle = "#5ef2c2";
        ctx.fillRect(1, 1, 8, 8);
        ctx.fillStyle = "#06110d";
        ctx.fillRect(3, 3, 2, 2);
        ctx.fillRect(6, 5, 2, 2);
      } else if (isAmbientControlWave(item.wave)) {
        const ctx = canvas.getContext("2d");
        ctx.fillStyle = "#d2b84f";
        ctx.fillRect(1, 1, 8, 8);
        ctx.fillStyle = "#06110d";
        ctx.fillRect(4, 3, 2, 4);
      } else {
        drawStaticFrame(canvas, item.wave.type);
      }
      marker.appendChild(canvas);

      let dragging = false;
      const applyPointer = (event) => {
        const rect = timelineBar.getBoundingClientRect();
        if (rect.height <= 0) return;
        let nextRatio = (event.clientY - rect.top) / rect.height;
        nextRatio = Math.min(1, Math.max(0, nextRatio));
        const value = Math.round(nextRatio * total * 10) / 10;
        const target = state.level.waves[item.index];
        if (!target) return;
        target.at = value;
        marker.style.top = (nextRatio * 100) + "%";
        marker.title = waveLabel(target, item.index);
      };

      marker.addEventListener("pointerdown", (event) => {
        dragging = true;
        marker.setPointerCapture(event.pointerId);
        applyPointer(event);
        event.preventDefault();
      });
      marker.addEventListener("pointermove", (event) => {
        if (dragging) applyPointer(event);
      });
      const stopDrag = (event) => {
        if (!dragging) return;
        dragging = false;
        if (marker.hasPointerCapture(event.pointerId)) marker.releasePointerCapture(event.pointerId);
        markDirty();
        renderWaves();
        renderTimeline();
      };
      marker.addEventListener("pointerup", stopDrag);
      marker.addEventListener("pointercancel", stopDrag);
      timelineBar.appendChild(marker);
    });

    if (extra > 0) {
      const badge = document.createElement("div");
      badge.className = "timeline-extra";
      badge.style.top = top;
      badge.textContent = "+" + extra;
      badge.title = extra + " more waves at this time";
      timelineBar.appendChild(badge);
    }
  }
}

function addWave(type, insertIndex) {
  if (!state.level) return;
  const mapKey = isMapType(type) ? type.slice(4) : "";
  if (mapKey && !state.maps[mapKey]) {
    toast("Unknown map: " + mapKey, true);
    return;
  }
  if (!mapKey && !state.enemies[type] && !isAmbientType(type)) {
    toast("Unknown type: " + type, true);
    return;
  }
  if (!Array.isArray(state.level.waves)) state.level.waves = [];
  let lastAt = 0;
  for (const wave of state.level.waves) {
    lastAt = Math.max(lastAt, Number(wave.at) || 0);
  }
  let wave;
  if (mapKey) {
    const def = state.maps[mapKey];
    const dims = mapDimensions(def, state.tilesets[String(def.tiles || "")] || null);
    wave = {
      at: lastAt + 5,
      kind: "map",
      map: mapKey,
      speed: Number(def.speed_px ?? 0),
      loops: 1,
      direction: "bottom",
      origin_x: 0,
      origin_y: -dims.h,
    };
  } else if (type === "star_speed") {
    wave = { at: lastAt + 5, star_speed: 1, star_intensity: 0.1 };
  } else {
    const def = state.ambient[type] || state.enemies[type] || {};
    wave = {
      at: lastAt + 5,
      gap: 0,
      count: 1,
      type: type,
      scale: 1,
    };
    if (state.ambient[type]) {
      wave.path = String(def.path || "top_down");
      if (def.speed !== undefined && def.speed !== null) wave.speed = Number(def.speed);
    } else wave.loops = 1;
    for (const key of ["origin_x", "origin_y", "target_x", "target_y"]) {
      if (def[key] !== undefined && def[key] !== null) wave[key] = def[key];
    }
  }
  const waves = state.level.waves;
  if (typeof insertIndex === "number" && insertIndex >= 0 && insertIndex <= waves.length) {
    waves.splice(insertIndex, 0, wave);
  } else {
    waves.push(wave);
  }
  markDirty();
  renderMeta();
  renderWaves();
  renderTimeline();
}

function deleteWave(index) {
  if (!state.level || !Array.isArray(state.level.waves)) return;
  state.level.waves.splice(index, 1);
  markDirty();
  renderMeta();
  renderWaves();
  renderTimeline();
}

async function loadLevel(key) {
  if (state.dirty && !confirm("Discard unsaved in-memory changes and load another level?")) return;
  try {
    const path = resolveLevelPath(state.registry[key]);
    const level = await readJSON(path);
    if (!level || typeof level !== "object" || Array.isArray(level)) {
      throw new Error("Level JSON must be an object: " + path);
    }
    if (!Array.isArray(level.waves)) level.waves = [];
    stripWaveOrigins(level);
    state.level = level;
    state.selectedKey = key;
    state.dirty = false;
    levelSelect.value = key;
    output.classList.add("hidden");
    mainEl.classList.remove("hidden");
    copyBtn.disabled = false;
    setStatus("Loaded " + path + ". Edits stay in memory only.", "ok");
    renderMeta();
    renderWaves();
    renderTimeline();
  } catch (error) {
    setStatus("ERROR loading level: " + error.message, "error");
  }
}

function populateLevelSelect() {
  const keys = levelKeys();
  levelSelect.innerHTML = "";
  if (keys.length === 0) {
    const option = document.createElement("option");
    option.textContent = "NO LEVELS";
    levelSelect.appendChild(option);
    levelSelect.disabled = true;
    return;
  }
  for (const key of keys) {
    const option = document.createElement("option");
    option.value = key;
    option.textContent = "LEVEL " + key + " â€” " + String(state.registry[key]);
    levelSelect.appendChild(option);
  }
  levelSelect.disabled = false;
  levelSelect.value = keys[0];
}

function legacyCopy(text) {
  const area = document.createElement("textarea");
  area.value = text;
  area.setAttribute("readonly", "");
  area.style.position = "fixed";
  area.style.top = "0";
  area.style.left = "0";
  area.style.opacity = "0";
  document.body.appendChild(area);
  area.select();
  area.setSelectionRange(0, area.value.length);
  let copied = false;
  try {
    copied = document.execCommand("copy");
  } catch (_) {
    copied = false;
  }
  area.remove();
  return copied;
}

function levelExportText() {
  const cloned = JSON.parse(JSON.stringify(state.level));
  stripWaveOrigins(cloned);
  return JSON.stringify(cloned, null, 2);
}

async function copyJSON() {
  if (!state.level) return;
  const text = levelExportText();
  try {
    if (navigator.clipboard && navigator.clipboard.writeText) {
      await navigator.clipboard.writeText(text);
      output.classList.add("hidden");
      toast("JSON copied to clipboard");
      return;
    }
    throw new Error("clipboard API unavailable");
  } catch (_) {
    if (legacyCopy(text)) {
      output.classList.add("hidden");
      toast("JSON copied to clipboard");
      return;
    }
    output.value = text;
    output.classList.remove("hidden");
    output.focus();
    output.select();
    toast("Clipboard blocked: JSON selected, press Cmd/Ctrl+C", true);
  }
}

folderInput.addEventListener("change", async (event) => {
  const files = Array.from(event.target.files || []);
  if (files.length === 0) return;
  state.files = new Map(files.map((file) => [normalizePath(file), file]));
  try {
    state.registry = await readJSON("data/levels.json");
    state.enemies = await readJSON("data/enemies.json");
    try { state.ambient = await readJSON("data/ambient.json"); } catch (_) { state.ambient = {}; }
    if (!state.registry || typeof state.registry !== "object" || Array.isArray(state.registry)) {
      throw new Error("levels.json must be an object");
    }
    if (!state.enemies || typeof state.enemies !== "object" || Array.isArray(state.enemies)) {
      throw new Error("enemies.json must be an object");
    }
    if (!state.ambient || typeof state.ambient !== "object" || Array.isArray(state.ambient)) {
      state.ambient = {};
    }
    state.ambientKeys = Object.keys(state.ambient);
    state.maps = {};
    state.tilesets = {};
    for (const [path, file] of state.files) {
      const gridMatch = /^data\/maps\/grids\/(.+)\.json$/i.exec(path);
      const tilesMatch = /^data\/maps\/tiles\/(.+)\.json$/i.exec(path);
      if (gridMatch) {
        try { state.maps[gridMatch[1]] = JSON.parse(await readFileText(file)); } catch (_) {}
      } else if (tilesMatch) {
        try { state.tilesets[tilesMatch[1]] = JSON.parse(await readFileText(file)); } catch (_) {}
      }
    }
    state.mapKeys = Object.keys(state.maps).sort();
    state.dirty = false;
    const keys = levelKeys();
    if (keys.length === 0) {
      setStatus("ERROR: levels.json has no registered levels", "error");
      return;
    }
    populateLevelSelect();
    renderPalette();
    await loadLevel(keys[0]);
  } catch (error) {
    setStatus("ERROR loading data folder: " + error.message, "error");
  }
});

levelSelect.addEventListener("change", () => loadLevel(levelSelect.value));
copyBtn.addEventListener("click", copyJSON);

function waveCards() {
  return Array.from(dropZone.querySelectorAll(".wave-card"));
}

function dropTargetIndex(cards, slot) {
  if (slot < cards.length) return Number(cards[slot].dataset.index);
  let maxIndex = -1;
  for (const card of cards) maxIndex = Math.max(maxIndex, Number(card.dataset.index) || 0);
  return maxIndex + 1;
}

function updateDropPreview(event) {
  const cards = waveCards().filter((card) => !card.classList.contains("dragging"));
  let slot = cards.length;
  for (let i = 0; i < cards.length; i++) {
    const rect = cards[i].getBoundingClientRect();
    if (event.clientY < rect.top + rect.height / 2) {
      slot = i;
      break;
    }
  }
  const index = dropTargetIndex(cards, slot);
  if (slot !== currentDropSlot || index !== currentDropIndex) {
    currentDropSlot = slot;
    currentDropIndex = index;
    cards.forEach((card, i) => {
      card.classList.toggle("shift-up", i < slot);
      card.classList.toggle("shift-down", i >= slot);
    });
    dropZone.insertBefore(dropPlaceholder, cards[slot] || null);
  }
  const label = draggingWaveIndex >= 0 ? "MOVE WAVE HERE" : (draggingType ? "DROP " + draggingType + " HERE" : "DROP WAVE HERE");
  dropPlaceholder.textContent = label;
  dropZone.classList.add("dragover");
}

function clearDropFeedback() {
  currentDropIndex = -1;
  currentDropSlot = -1;
  dropPlaceholder.remove();
  dropZone.classList.remove("dragover");
  for (const card of waveCards()) {
    card.classList.remove("shift-up", "shift-down");
    card.classList.remove("dragging");
  }
}

function moveWave(fromIndex, slotIndex) {
  if (!state.level || !Array.isArray(state.level.waves)) return;
  const waves = state.level.waves;
  if (fromIndex < 0 || fromIndex >= waves.length) return;
  const order = waves.map((_, i) => i).sort((a, b) => (Number(waves[a].at) || 0) - (Number(waves[b].at) || 0) || a - b);
  const display = order.filter((i) => i !== fromIndex);
  const slot = Math.max(0, Math.min(slotIndex, display.length));
  const prev = slot > 0 ? (Number(waves[display[slot - 1]].at) || 0) : null;
  const next = slot < display.length ? (Number(waves[display[slot]].at) || 0) : null;
  let newAt;
  if (prev === null && next === null) newAt = Number(waves[fromIndex].at) || 0;
  else if (prev === null) newAt = next - 1;
  else if (next === null) newAt = prev + 1;
  else newAt = (prev + next) / 2;
  newAt = Math.round(Math.max(0, newAt) * 100) / 100;

  if ((prev !== null && newAt <= prev) || (next !== null && newAt >= next)) {
    newAt = prev !== null ? prev : Math.max(0, next);
    waves[fromIndex].at = Math.round(Math.max(0, newAt) * 100) / 100;
    let cur = waves[fromIndex].at;
    for (let i = slot; i < display.length; i++) {
      const v = Number(waves[display[i]].at) || 0;
      if (v <= cur) {
        cur = Math.round((cur + 0.5) * 100) / 100;
        waves[display[i]].at = cur;
      } else {
        break;
      }
    }
  } else {
    waves[fromIndex].at = newAt;
  }
  markDirty();
  renderMeta();
  renderWaves();
  renderTimeline();
}

dropZone.addEventListener("dragover", (event) => {
  event.preventDefault();
  event.dataTransfer.dropEffect = draggingWaveIndex >= 0 ? "move" : "copy";
  updateDropPreview(event);
});
dropZone.addEventListener("dragenter", (event) => {
  event.preventDefault();
  updateDropPreview(event);
});
dropZone.addEventListener("dragleave", (event) => {
  if (!dropZone.contains(event.relatedTarget)) clearDropFeedback();
});
dropZone.addEventListener("drop", (event) => {
  event.preventDefault();
  const index = currentDropIndex;
  const slot = currentDropSlot;
  const movingIndex = draggingWaveIndex;
  const type = draggingType || event.dataTransfer.getData("text/plain");
  clearDropFeedback();
  draggingType = "";
  draggingWaveIndex = -1;
  if (movingIndex >= 0) {
    moveWave(movingIndex, slot);
    return;
  }
  if (type) addWave(type, index);
});
document.addEventListener("dragend", () => {
  draggingType = "";
  draggingWaveIndex = -1;
  clearDropFeedback();
});

