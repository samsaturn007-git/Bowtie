"use strict";
const $ = (id) => document.getElementById(id);
const presets = {
  Duo: [1, 1],
  Trio: [1, 1, 1],
  "Left stack": [2, 1],
  "Right stack": [1, 2],
  Quad: [2, 2],
  Five: [2, 1, 2],
  Six: [2, 2, 2],
  Strip: [1, 1, 1, 1, 1, 1],
};
const apps = [
  ["Files", "▰", "#2078ee"],
  ["Browser", "◈", "#1398c9"],
  ["Notes", "≡", "#d68d16"],
  ["Music", "♫", "#eb3763"],
  ["Calendar", "14", "#dd5948"],
  ["Mail", "✉", "#4567c6"],
];
const fresh = () => ({
  focus: 1,
  preset: "Trio",
  columns: apps.map((_, id) => ({ ids: [id], width: 100 / 3, tabs: false })),
});
let state = fresh();
const past = [],
  future = [];
const current = () =>
  state.columns.findIndex((c) => c.ids.includes(state.focus));
const selected = () => state.columns[current()];
const copy = (obj) => JSON.parse(JSON.stringify(obj));
const total = (cols) => cols.reduce((sum, c) => sum + c.width, 0);
const key = "bowtie.playground.v1";
function valid(row) {
  if (typeof row?.name !== "string" || !Array.isArray(row.state?.columns))
    return false;
  const columns = row.state.columns;
  return (
    columns.every(
      (c) =>
        Array.isArray(c?.ids) &&
        c.ids.length &&
        Number.isFinite(c.width) &&
        c.width >= 10 &&
        c.width <= 100 &&
        typeof c.tabs === "boolean",
    ) &&
    columns
      .flatMap((c) => c.ids)
      .sort()
      .every((id, i) => id === i) &&
    columns.flatMap((c) => c.ids).length === apps.length &&
    apps[row.state.focus] !== undefined &&
    Number.isInteger(row.state.focus)
  );
}
let saved = [];
try {
  saved = JSON.parse(localStorage.getItem(key) || "[]").filter(valid);
} catch {}
function persist() {
  try {
    localStorage.setItem(key, JSON.stringify(saved));
  } catch {
    document.querySelector(".privacy").textContent =
      "Storage unavailable. Workspaces last until this page closes.";
  }
  renderSaved();
}
function change(mutator) {
  const old = copy(state);
  mutator();
  if (JSON.stringify(old) !== JSON.stringify(state)) {
    past.push(old);
    if (past.length > 30) past.shift();
    future.length = 0;
  }
  render();
}
function historyStep(from, to) {
  if (!from.length) return;
  to.push(state);
  state = from.pop();
  render();
}
function focus(id) {
  if (!Number.isInteger(id) || !apps[id]) return;
  state.focus = id;
  render();
}
function step(delta) {
  const col = state.columns[current() + delta];
  if (col) focus(col.ids[0]);
}
function arrange(name) {
  const shape = presets[name],
    ids = state.columns.flatMap((c) => c.ids);
  const n = shape.reduce((a, b) => a + b);
  const start = Math.max(
    0,
    Math.min(
      ids.length - n,
      ids.indexOf(state.focus) - Math.floor((n - 1) / 2),
    ),
  );
  const single = (id) => ({ ids: [id], width: 50, tabs: false });
  let offset = start;
  state.columns = [
    ...ids.slice(0, start).map(single),
    ...shape.map((count) => {
      const group = ids.slice(offset, offset + count);
      offset += count;
      return {
        ids: group,
        width: name === "Strip" ? 50 : 100 / shape.length,
        tabs: false,
      };
    }),
    ...ids.slice(offset).map(single),
  ];
  state.preset = name;
}
function stack(id, target) {
  const source = state.columns.find((c) => c.ids.includes(id));
  if (!source || !target || source === target) return;
  source.ids.splice(source.ids.indexOf(id), 1);
  if (source.ids.length < 2) source.tabs = false;
  state.columns = state.columns.filter((c) => c.ids.length);
  target.ids.push(id);
  state.focus = id;
  state.preset = "";
}
function node(tag, cls, text) {
  const el = document.createElement(tag);
  if (cls) el.className = cls;
  if (text !== undefined) el.textContent = text;
  return el;
}
function button(text, label, act) {
  const b = node("button", "", text);
  b.type = "button";
  b.title = label;
  b.setAttribute("aria-label", label);
  b.onclick = act;
  return b;
}
function renderSaved() {
  $("saved").replaceChildren();
  for (const entry of saved) {
    const row = node("div", "saved-row");
    row.append(
      button(entry.name, "Restore " + entry.name, () =>
        change(() => {
          state = copy(entry.state);
        }),
      ),
      button("×", "Remove " + entry.name, () => {
        saved = saved.filter((x) => x !== entry);
        persist();
      }),
    );
    $("saved").append(row);
  }
}
function render() {
  const strip = $("strip"),
    dock = $("dock"),
    active = selected(),
    pos = current();
  // Keep the DOM for each card through focus changes so swipes animate.
  const existing = new Map(
    Array.from(strip.querySelectorAll(".window"), (w) => [
      Number(w.dataset.id),
      w,
    ]),
  );
  const columns = [];
  for (const col of state.columns) {
    const group = node("div", "column");
    group.style.width = col.width + "%";
    const top = col.ids.includes(state.focus) ? state.focus : col.ids[0];
    for (const id of col.tabs ? [top] : col.ids) {
      const [name] = apps[id];
      const w =
        existing.get(id) ?? button("", "Focus " + name, () => focus(id));
      w.className = "window" + (state.focus === id ? " selected" : "");
      w.setAttribute("aria-pressed", String(state.focus === id));
      w.dataset.id = id;
      w.draggable = true;
      w.ondragstart = (e) =>
        e.dataTransfer.setData("application/x-bowtie-window", String(id));
      w.ondragover = (e) => {
        e.preventDefault();
        w.classList.add("over");
      };
      w.ondragleave = () => w.classList.remove("over");
      w.ondrop = (e) => {
        e.preventDefault();
        w.classList.remove("over");
        const raw = e.dataTransfer.getData("application/x-bowtie-window");
        if (raw) change(() => stack(Number(raw), col));
      };
      const title = node(
        "span",
        "titlebar",
        name +
          (col.tabs
            ? " · " + (col.ids.indexOf(id) + 1) + "/" + col.ids.length
            : ""),
      );
      const paper = $("samples").content.children[id].cloneNode(true);
      paper.classList.add("paper");
      w.replaceChildren(title, paper);
      group.append(w);
    }
    columns.push(group);
  }
  strip.replaceChildren(...columns);
  const left = total(state.columns.slice(0, pos));
  let offset = Math.max(
    0,
    Math.min(total(state.columns) - 100, left + active.width / 2 - 50),
  );
  if (state.preset && state.preset !== "Strip") {
    const shape = presets[state.preset];
    if (Array.isArray(shape)) {
      const group = state.columns.findIndex(
        (_, start) =>
          start <= pos &&
          pos < start + shape.length &&
          shape.every(
            (n, i) =>
              state.columns[start + i]?.ids.length === n &&
              Math.abs(state.columns[start + i].width - 100 / shape.length) <
                0.01,
          ),
      );
      if (group >= 0) offset = total(state.columns.slice(0, group));
    }
  }
  strip.style.transform = "translateX(-" + offset + "%)";
  const prev = button("‹", "Previous column", () => step(-1));
  const next = button("›", "Next column", () => step(1));
  prev.disabled = !pos;
  next.disabled = pos === columns.length - 1;
  dock.replaceChildren(prev);
  for (const id of state.columns.flatMap((c) => c.ids)) {
    const [name, icon, color] = apps[id];
    const b = button(icon, name, () => focus(id));
    b.style.setProperty("--icon", color);
    if (id === state.focus) b.classList.add("selected");
    dock.append(b);
  }
  dock.append(next);
  $("position").textContent =
    apps[state.focus][0] + " · Column " + (pos + 1) + " of " + columns.length;
  $("ratio").textContent = Math.round(active.width) + "%";
  $("width").value = active.width;
  $("undo").disabled = !past.length;
  $("redo").disabled = !future.length;
  $("stack").disabled = !pos;
  $("unstack").disabled = $("tabs").disabled = active.ids.length < 2;
  $("tabs").textContent = active.tabs ? "Split" : "Tabs";
  for (const b of $("presets").children)
    b.setAttribute("aria-pressed", String(b.title === state.preset));
}
for (const [name, shape] of Object.entries(presets)) {
  const b = button(name, name, () => change(() => arrange(name)));
  const glyph = node("span", "glyph");
  for (const count of shape.slice(0, 4)) {
    const column = node("span");
    for (let i = 0; i < count; i++) column.append(node("i"));
    glyph.append(column);
  }
  b.prepend(glyph);
  $("presets").append(b);
}
$("stack").onclick = () =>
  change(() => stack(state.focus, state.columns[current() - 1]));
$("unstack").onclick = () =>
  change(() => {
    const col = selected(),
      i = current();
    col.ids.splice(col.ids.indexOf(state.focus), 1);
    if (col.ids.length === 1) col.tabs = false;
    state.columns.splice(i + 1, 0, {
      ids: [state.focus],
      width: col.width,
      tabs: false,
    });
    state.preset = "";
  });
$("tabs").onclick = () =>
  change(() => {
    selected().tabs = !selected().tabs;
    state.preset = "";
  });
$("match").onclick = () =>
  change(() => {
    const width = selected().width;
    for (const col of state.columns) col.width = width;
    state.preset = "";
  });
$("width").oninput = (e) => {
  $("ratio").textContent = e.target.value + "%";
  $("strip").children[current()].style.width = e.target.value + "%";
};
$("width").onchange = (e) =>
  change(() => {
    selected().width = +e.target.value;
    state.preset = "";
  });
$("undo").onclick = () => historyStep(past, future);
$("redo").onclick = () => historyStep(future, past);
$("reset").onclick = () =>
  change(() => {
    state = fresh();
  });
$("save").onsubmit = (e) => {
  e.preventDefault();
  const input = e.target.querySelector("input"),
    name = input.value.trim();
  if (!name) return;
  saved = saved.filter((x) => x.name !== name);
  saved.push({ name, state: copy(state) });
  input.value = "";
  persist();
};
$("export").onclick = () => {
  const columns = state.columns.map((c) => ({
    count: c.ids.length,
    percent: Math.round(c.width),
    tabs: c.tabs,
  }));
  const blob = new Blob(
    [JSON.stringify({ name: "Browser layout", columns }, null, 2)],
    { type: "application/json" },
  );
  const link = node("a");
  link.href = URL.createObjectURL(blob);
  link.download = "Bowtie Layout.json";
  link.click();
  setTimeout(() => URL.revokeObjectURL(link.href), 2000);
};
document.addEventListener("keydown", (e) => {
  if (e.target.tagName === "INPUT" || e.metaKey || e.altKey || e.ctrlKey)
    return;
  if (e.key === "ArrowLeft" || e.key === "ArrowRight") {
    e.preventDefault();
    step(e.key === "ArrowLeft" ? -1 : 1);
  }
});
let last = 0,
  startX = 0;
$("strip").addEventListener(
  "wheel",
  (e) => {
    if (Math.abs(e.deltaX) <= Math.abs(e.deltaY)) return;
    e.preventDefault();
    if (Date.now() - last > 320) {
      step(Math.sign(e.deltaX));
      last = Date.now();
    }
  },
  { passive: false },
);
$("strip").addEventListener(
  "touchstart",
  (e) => {
    startX = e.touches[0].clientX;
  },
  { passive: true },
);
$("strip").addEventListener(
  "touchend",
  (e) => {
    const distance = startX - e.changedTouches[0].clientX;
    if (Math.abs(distance) > 45) {
      e.preventDefault();
      step(Math.sign(distance));
    }
  },
  { passive: false },
);
renderSaved();
render();
