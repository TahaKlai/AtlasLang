"use strict";
const el = (id) => document.getElementById(id);
const src = el("src"),
  seek = el("seek"),
  listing = el("listing");
const make = (tag, text, cls = "") => {
  const n = document.createElement(tag);
  n.textContent = text;
  n.className = cls;
  return n;
};
let examples,
  data,
  cursor = 0,
  timer,
  pending,
  controller,
  view = "code",
  revision = 0;
const lineAt = (n) => src.value.slice(0, n).split("\n").length;
function sync() {
  el("paint").scrollTop = src.scrollTop;
  el("paint").scrollLeft = src.scrollLeft;
}
function paint(lo = -1, hi = -1, bad = false) {
  const area = el("paint");
  const rebuild = area.dataset.version !== String(revision);
  if (rebuild) {
    area.replaceChildren();
    area.dataset.version = String(revision);
  }
  let index = 0;
  let pos = 0;
  for (const text of src.value.split("\n")) {
    const active = lo >= pos && lo <= pos + text.length;
    const previous = area.children[index++];
    if (previous && !active && previous.className === "line") {
      pos += text.length + 1;
      continue;
    }
    const line = make(
      "span",
      "",
      "line" + (active ? (bad ? " bad" : " active") : ""),
    );
    for (const [word] of text.matchAll(/\/\/.*|"[^"]*"?|\w+|[^\w]/g)) {
      const cls = /^(fn|return|if|else|let|print)$/.test(word)
        ? "kw"
        : /^(int|string|bool)$/.test(word)
          ? "type"
          : /^(\d|true$|false$|")/.test(word)
            ? "num"
            : "";
      line.append(
        make(active && pos >= lo && pos < hi ? "mark" : "span", word, cls),
      );
      pos += word.length;
    }
    if (previous) previous.replaceWith(line);
    else area.append(line);
    pos++;
  }
  if (lo >= 0 && document.activeElement !== src) {
    const selected = area.querySelector(".active,.bad");
    if (
      selected &&
      (selected.offsetTop < src.scrollTop ||
        selected.offsetTop + selected.offsetHeight >
          src.scrollTop + src.clientHeight)
    ) {
      src.scrollTop = selected.offsetTop - src.clientHeight / 2;
    }
  }
  sync();
  el("location").textContent =
    lo < 0
      ? ""
      : "Ln " +
        lineAt(lo) +
        " · Col " +
        (lo - src.value.lastIndexOf("\n", lo - 1));
}
function showTree([lo, hi, name, kids]) {
  const group = make("details", "");
  const title = make("summary", name);
  title.onclick = () => paint(lo, hi);
  group.append(title, ...kids.map(showTree));
  group.open = true;
  return group;
}
function render() {
  listing.replaceChildren();
  const items = data?.[view] || [];
  el("count").textContent =
    items.length + " " + { code: "ops", tokens: "tokens", tree: "roots" }[view];
  if (!items.length)
    listing.append(
      make(
        "div",
        data?.error
          ? "Resolve the diagnostic to inspect."
          : "Nothing to inspect.",
        "empty",
      ),
    );
  items.forEach((item, i) => {
    if (view === "tree") return listing.append(showTree(item));
    const [lo, hi, label] = item,
      row = make("div", "", "row");
    const [op, ...args] = label.split(" ");
    row.append(
      make("span", String(i).padStart(3, "0")),
      make("span", op, "op"),
      make("em", args.join(" ")),
      make("span", "L" + lineAt(lo)),
    );
    row.tabIndex = 0;
    row.setAttribute("role", "button");
    row.onclick = () => paint(lo, hi);
    row.onkeydown = (e) => {
      if (e.key === "Enter" || e.key === " ") {
        e.preventDefault();
        row.click();
      }
    };
    listing.append(row);
  });
}
function panel(id, items, empty) {
  const area = el(id);
  area.replaceChildren();
  if (!items.length) area.append(make("div", empty, "empty"));
  items.forEach((v, i) => {
    const row = make("div", "", "row" + (!i ? " active" : ""));
    row.append(
      make("span", String(i).padStart(2, "0")),
      make("span", v),
      make("span", i ? "" : id === "stack" ? "top" : "current"),
    );
    area.append(row);
  });
}
function output(text, cls = "", label = "") {
  el("out").textContent = text;
  el("out").className = cls;
  el("result").textContent = label;
}
function draw() {
  const run = data?.run,
    frame = run?.trace[cursor],
    pc = frame?.pc ?? data?.entry;
  const instruction = data?.code?.[pc];
  if (instruction)
    instruction[2] === "HALT" ? paint() : paint(...instruction.slice(0, 2));
  if (view === "code") {
    listing.querySelector(".active")?.classList.remove("active");
    const row = listing.children[pc];
    if (row) {
      row.classList.add("active");
      listing.scrollTop = row.offsetTop - listing.clientHeight / 2;
    }
  }
  panel("stack", frame?.stack || [], "Stack is empty");
  panel("frames", frame?.frames || [], "Step to enter main");
  el("size").textContent = frame?.size || 0;
  el("depth").textContent = frame?.depth || 0;
  seek.disabled = !run;
  seek.max = run ? run.trace.length - 1 : 0;
  seek.value = cursor;
  const end = run && cursor === run.trace.length - 1;
  el("progress").textContent = run
    ? cursor +
      1 +
      " / " +
      run.steps +
      (end && run.steps > 512 ? " · capped" : "")
    : "Ready";
  if (run) {
    const text = end ? run.output : run.output.slice(0, frame.written);
    output(
      text || (end ? "No printed values." : "Waiting for print…"),
      text ? "value" : "",
      end ? "Final output" : "",
    );
  }
}
function pause() {
  clearTimeout(timer);
  timer = null;
  el("pause").disabled = true;
}
function play() {
  pause();
  const last = data.run.trace.length - 1;
  if (cursor === last) cursor = 0;
  const tick = () => {
    if (el("speed").value === "0") cursor = last;
    draw();
    if (cursor === last) return pause();
    timer = setTimeout(
      () => {
        cursor++;
        tick();
      },
      Number(el("speed").value),
    );
  };
  tick();
  el("pause").disabled = !timer;
}
function connected(ok) {
  el("status").textContent = ok ? "VM connected" : "Disconnected";
  el("status").className = ok ? "online" : "error";
}
function clear() {
  pause();
  clearTimeout(pending);
  controller?.abort();
  revision++;
  cursor = 0;
  data = null;
  render();
  draw();
  paint();
  el("check").className = "";
  el("check").textContent = "Checking…";
  output("Run or step to see output.");
}
async function request(action) {
  pause();
  clearTimeout(pending);
  controller?.abort();
  controller = new AbortController();
  const key = ++revision;
  try {
    const r = await fetch(action ? "/debug" : "/inspect", {
      method: "POST",
      body: src.value,
      signal: controller.signal,
    });
    if (!r.ok) throw Error();
    const result = await r.json();
    if (key !== revision) return;
    connected(true);
    data = result;
    cursor = 0;
    render();
    draw();
    if (data.error) {
      paint(data.lo, data.hi, true);
      el("check").className = "error";
      el("check").textContent = "Diagnostic · see output";
      output(data.error, "error");
      return;
    }
    el("check").className = "";
    el("check").textContent = "✓ Type checked";
    if (action === "run") play();
  } catch (e) {
    if (key === revision) {
      connected(false);
      output("Check the local server and retry.", "error");
      el("check").textContent = "Unavailable";
    }
  }
}
function execute(action) {
  pause();
  if (!data?.run) return request(action);
  if (action === "run") return play();
  cursor = (cursor + 1) % data.run.trace.length;
  draw();
}
function load() {
  if (!examples) return init();
  src.value = examples[el("example").value];
  src.scrollTop = src.scrollLeft = 0;
  clear();
  request();
}
src.oninput = () => {
  clear();
  pending = setTimeout(() => request(), 240);
};
src.onscroll = sync;
el("example").onchange = load;
el("reset").onclick = () => {
  if (examples) load();
  else init();
};
el("run").onclick = () => execute("run");
el("step").onclick = () => execute("step");
el("pause").onclick = pause;
seek.oninput = () => {
  pause();
  cursor = Number(seek.value);
  draw();
};
document.onkeydown = (e) => {
  if ((e.ctrlKey && e.key === "Enter") || e.key === "F10") {
    e.preventDefault();
    execute(e.key === "F10" ? "step" : "run");
  }
};
document.querySelectorAll("nav button").forEach(
  (btn, i) =>
    (btn.onclick = () => {
      document
        .querySelector("[aria-pressed=true]")
        .setAttribute("aria-pressed", "false");
      btn.setAttribute("aria-pressed", "true");
      view = ["code", "tokens", "tree"][i];
      render();
      draw();
    }),
);
async function init() {
  try {
    examples = await (await fetch("/examples")).json();
    load();
  } catch {
    connected(false);
    output("Start the local server, then reset.", "error");
  }
}
init();
