"use strict";
// A working copy of the dotdo drop-down on sample data, shown inside a laptop that tilts with the mouse and
// the scroll. Scrolling plays the app being used; at the end the visitor takes over. Nothing is saved or sent.
const $ = (s, r = document) => r.querySelector(s);
const h = (tag, cls, html) => { const e = document.createElement(tag); if (cls) e.className = cls; if (html != null) e.innerHTML = html; return e; };
const clone = (x) => JSON.parse(JSON.stringify(x));
const DAYS = [1,0,0,2,1,0,0,1,0,1,0,0,2,3,1,0,1,0,0,1,2,0,1,0,0,1,0,2,1,3];

const INITIAL = {
  open: 0,
  tab: "overview",
  projects: [
    { id: "duplex", name: "Duplex", tasks: [
      ["Reply to review comments", 0, 0], ["Bench 8 users", 0, 1, [["Warm up the GPU", 1], ["Run 8 users for 10 minutes", 0]]], ["Update Duplex topic note", 1, 0], ["Fix VAD timeout on dev", 1, 0], ["Draft the Q4 plan", 0, 1]] },
    { id: "falcon", name: "Falcon", tasks: [["Review cold-start PR", 0, 0], ["Bench B200 kernels", 0, 0]] },
    { id: "home", name: "Home", tasks: [["Pay electricity bill", 0, 0], ["Renew passport", 0, 0]] },
    { id: "reading", name: "Reading list", tasks: [["Finish the Doto specimen", 0, 0]] },
  ],
};
const fresh = () => Object.assign(clone(INITIAL), { unfold: new Set(), menu: 0 });
let state = fresh();
const doneCount = (p) => p.tasks.filter((t) => t[1]).length;
const dotRow = (done, total, n = 44) => { const f = total ? Math.round(done / total * n) : 0; return '<div class="dots">' + Array.from({ length: n }, (_, i) => '<i class="' + (i < f ? "on" : "") + '"></i>').join("") + "</div>"; };
function dotCols(counts, { rows = 8, hi = -1, labels } = {}) {
  const peak = Math.max(1, ...counts);
  return '<div class="cols">' + counts.map((c, i) => {
    const lit = c ? Math.max(1, Math.round(c / peak * rows)) : 0;
    const d = Array.from({ length: rows }, (_, r) => '<i class="' + (rows - r <= lit ? (i === hi ? "on" : "m") : "") + '"></i>').join("");
    return "<div>" + d + (labels ? '<span class="lab" style="margin-top:4px;color:' + (i === hi ? "var(--ink)" : "var(--dim)") + '">' + labels[i] + "</span>" : "") + "</div>";
  }).join("") + "</div>";
}

function render() {
  const app = $("#app");
  app.dataset.open = String(state.open);
  app.innerHTML = "";
  const tabs = h("div", "tabs");
  tabs.setAttribute("role", "tablist");
  const row = h("div", "tabrow");
  [["overview", "Overview"], ...state.projects.map((p) => [p.id, p.name])].forEach(([id, label]) => {
    const b = h("button", "tab", esc(label)); b.setAttribute("role", "tab"); b.setAttribute("aria-selected", String(state.tab === id));
    b.onclick = () => { state.tab = id; state.menu = 0; render(); }; row.append(b);
  });
  const menu = h("button", "menu", "<i></i>"); menu.type = "button"; menu.setAttribute("aria-label", "Menu"); menu.setAttribute("aria-expanded", String(!!state.menu));
  menu.onclick = () => { state.menu = state.menu ? 0 : 1; render(); };
  tabs.append(row, menu);
  app.append(tabs);
  const sel = row.querySelector('[aria-selected=true]');
  row.scrollLeft = sel ? Math.max(0, sel.offsetLeft - (row.clientWidth - sel.offsetWidth) / 2) : 0;
  if (state.menu) {
    const pop = h("div", "pop");
    [["Insights", () => { state.tab = "insights"; }], ["Reveal Log in Finder"], ["Reload Log"], ["About dotdo"], ["Quit"]].forEach(([label, fn], i) => {
      if (i === 1) pop.append(h("hr"));
      const b = h("button", "", label); b.type = "button"; b.onclick = () => { if (fn) fn(); state.menu = 0; render(); }; pop.append(b);
    });
    app.append(pop);
  }
  const page = h("div", "page");
  if (state.tab === "overview") overview(page); else if (state.tab === "insights") insights(page); else project(page, state.projects.find((p) => p.id === state.tab) || state.projects[2]);
  app.append(page);
  const all = state.projects.flatMap((p) => p.tasks);
  $("#mbcount").textContent = all.filter((t) => t[1]).length + "/" + all.length;
}

function overview(page) {
  const all = state.projects.flatMap((p) => p.tasks), done = all.filter((t) => t[1]).length;
  page.append(h("div", "row", '<div><div class="lab">Today</div><div class="big" style="font-size:22px;margin-top:4px">MON 7 DEC</div></div><div class="big" style="font-size:30px">' + done + "/" + all.length + "</div>"));
  const add = h("form", "add", '<span style="color:var(--muted);font-size:14px">+</span><input name="project" placeholder="New project" aria-label="New project"><button type="submit">ADD</button>');
  add.onsubmit = (e) => { e.preventDefault(); const v = $("input", add).value.trim(); if (!v) return; const id = "p" + Date.now(); state.projects.push({ id, name: v, tasks: [] }); state.tab = id; render(); };
  page.append(add);
  state.projects.forEach((p) => {
    const b = h("button", "proj", '<div class="t"><span>' + esc(p.name) + "</span><span>" + doneCount(p) + "/" + p.tasks.length + " · " + (p.tasks.length - doneCount(p)) + " LEFT</span></div>" + dotRow(doneCount(p), p.tasks.length));
    b.onclick = () => { state.tab = p.id; render(); }; page.append(b);
  });
  page.append(h("div", "stats", [["Done today", done], ["Open", all.length - done], ["Streak", "2d"], ["7 days", 11], ["30 days", 20], ["Projects", state.projects.length]].map(([l, v]) => '<div><span class="lab">' + l + "</span><b>" + v + "</b></div>").join("")));
  page.append(h("div", "", '<div class="row" style="align-items:center;margin-bottom:6px"><span class="lab">Done per day · 30 days</span><span class="lab">max 3</span></div>' + dotCols(DAYS, { hi: DAYS.length - 1 })));
}

function project(page, p) {
  const back = h("button", "back", "← Overview"); back.onclick = () => { state.tab = "overview"; render(); }; page.append(back);
  page.append(h("div", "", '<div class="lab">Project</div><div class="big" style="font-size:22px;margin-top:4px">' + esc(p.name) + "</div>"));
  const add = h("form", "add", '<span style="color:var(--muted);font-size:14px">+</span><input name="task" placeholder="New task" aria-label="New task"><button type="submit">ADD</button>');
  add.onsubmit = (e) => { e.preventDefault(); const v = $("input", add).value.trim(); if (!v) return; p.tasks.unshift([v, 0, 0]); render(); $("input", $("#app")).focus({ preventScroll: true }); };
  page.append(add);
  const sorted = p.tasks.map((t, i) => [t, i]).sort((a, b) => a[0][1] - b[0][1] || b[0][2] - a[0][2]);
  const list = h("div", "");
  sorted.forEach(([t, i]) => {
    const subs = t[3] || [], open = state.unfold.has(t[0]);
    const b = h("div", "task" + (t[1] ? " done" : "") + (t[2] ? " flag" : ""), '<span class="bar"></span><button class="chk" type="button" aria-label="Complete"></button><span class="tt" title="Shift-click for priority">' + esc(t[0]) + "</span>" +
      (subs.length ? '<button class="cnt" type="button" aria-expanded="' + open + '" aria-label="Subtasks">' + subs.filter((s) => s[1]).length + "/" + subs.length + '<i class="chev"></i></button>' : ""));
    $(".chk", b).onclick = () => { t[1] = t[1] ? 0 : 1; render(); };
    $(".tt", b).onclick = (e) => { if (e.shiftKey && !t[1]) { t[2] = t[2] ? 0 : 1; render(); } };
    const cnt = $(".cnt", b); if (cnt) cnt.onclick = () => { open ? state.unfold.delete(t[0]) : state.unfold.add(t[0]); render(); };
    list.append(b);
    if (open) subs.forEach((s) => { const r = h("div", "sub" + (s[1] ? " done" : ""), '<button class="chk" type="button" aria-label="Complete subtask"></button><span>' + esc(s[0]) + "</span>"); $(".chk", r).onclick = () => { s[1] = s[1] ? 0 : 1; render(); }; list.append(r); });
  });
  page.append(list);
  page.append(h("div", "lab", "Click a circle to complete. Shift-click a task for priority."));
}

function insights(page) {
  const back = h("button", "back", "← Overview"); back.onclick = () => { state.tab = "overview"; render(); }; page.append(back);
  const wk = DAYS.slice(-14), cards = [["Completion rate", "73%", "19 of 26 new, 30 days"], ["Per day", "0.7", "30-day average"], ["Best day", "3", "Mon 7 Dec"], ["Priority open", "2", "7 open in all"]];
  page.append(h("div", "card2", '<div class="row" style="align-items:center"><span class="lab">This week</span><span class="chip">2-day streak</span></div><div class="hero2" style="margin-top:8px"><div><div class="big" style="font-size:44px">11</div><div class="lab" style="margin-top:6px;color:var(--muted)">Tasks done</div><div class="lab" style="margin-top:4px">+120% vs last week</div></div><div style="width:128px">' + dotCols(wk, { rows: 7, hi: 13 }) + "</div></div>"));
  page.append(h("div", "tiles", cards.map(([l, v, d]) => '<div class="card2"><small>' + l + "</small><b>" + v + "</b><small>" + d + "</small></div>").join("")));
  const lv = ["var(--faint)", "#6b6b6b", "#999", "#ccc", "var(--ink)"], seed = (i) => ((i * 9301 + 49297) % 233280) / 233280;
  const cells = Array.from({ length: 140 }, (_, i) => { const r = seed(i); const l = i > 118 ? Math.min(4, Math.floor(r * 5)) : r > 0.86 ? Math.floor(r * 3) : 0; return '<i style="background:' + lv[l] + '"></i>'; }).join("");
  page.append(h("div", "", '<div class="row" style="margin-bottom:8px"><span class="lab">Activity</span><span class="lab">Last 20 weeks</span></div><div class="card2"><div class="cal">' + cells + "</div></div>"));
  page.append(h("div", "", '<div class="lab" style="margin-bottom:8px">By weekday</div><div class="card2">' + dotCols([3, 2, 1, 2, 2, 2, 1], { rows: 6, hi: 0, labels: "SMTWTFS".split("") }) + "</div>"));
  page.append(h("div", "", '<div class="lab" style="margin-bottom:8px">Open by project</div><div class="card2" style="display:grid;gap:12px">' + state.projects.map((p) => '<div class="proj" style="cursor:default"><div class="t"><span>' + esc(p.name) + "</span><span>" + (p.tasks.length - doneCount(p)) + " OPEN</span></div>" + dotRow(doneCount(p), p.tasks.length, 40) + "</div>").join("") + "</div>"));
}

function esc(s) { return s.replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" }[c])); }


// ---- scripted tour ----
const desk = $("#desk"), cursor = $("#cursor"), story = $("#story"), device = $("#device"), screen = $("#screen");
const steps = [...document.querySelectorAll(".steps li")], rail = $("#rail");
rail.innerHTML = steps.map(() => "<i></i>").join("");
let scale = 0.8, run = 0, current = -1;
const reduce = matchMedia("(prefers-reduced-motion: reduce)").matches;
const wait = (ms) => new Promise((r) => setTimeout(r, ms));

new ResizeObserver(() => { scale = screen.clientWidth / 960; desk.style.setProperty("--s", scale); }).observe(screen);

function pos(el) { // an element's place on the desktop, in the desktop's own pixels
  const a = el.getBoundingClientRect(), d = desk.getBoundingClientRect();
  return [(a.left + Math.min(a.width * 0.5, 40) - d.left) / scale, (a.top + a.height * 0.55 - d.top) / scale];
}
function moveTo(el, tap) {
  const [x, y] = pos(el), t = "translate(" + x + "px," + y + "px)";
  cursor.style.setProperty("--at", t); cursor.style.transform = t; cursor.classList.add("show");
  if (tap) setTimeout(() => { cursor.classList.remove("tap"); void cursor.offsetWidth; cursor.classList.add("tap"); }, 780);
}
const hideCursor = () => cursor.classList.remove("show");
const find = (sel) => document.querySelector("#app " + sel);

async function play(n) {
  const my = ++run, live = () => my === run;
  state = fresh(); state.open = 0; render();
  const icon = $("#mbicon"), last = steps.length - 1;
  if (n === last) { state.open = 1; render(); hideCursor(); return; }
  if (n === 0) { moveTo(icon, false); return; }
  moveTo(icon, false); await wait(n === 1 ? 700 : 20); if (!live()) return;
  state.open = 1; render();
  if (n === 1) {
    moveTo(icon, true); await wait(900); if (!live()) return; hideCursor();
    await wait(500); if (!live()) return; // the tab row slides sideways, then back
    const row = find(".tabrow"); if (row) { row.scrollTo({ left: row.scrollWidth, behavior: "smooth" }); await wait(1100); if (!live()) return; row.scrollTo({ left: 0, behavior: "smooth" }); }
    return;
  }
  if (n === 5) {
    await wait(300); if (!live()) return;
    moveTo(find(".menu"), true); await wait(900); if (!live()) return;
    state.menu = 1; render();
    const item = find(".pop button"); moveTo(item, false); await wait(800); if (!live()) return;
    moveTo(item, true); await wait(380); if (!live()) return;
    state.menu = 0; state.tab = "insights"; render(); await wait(400); if (live()) hideCursor();
    return;
  }
  // steps 2, 3 and 4 work inside the Duplex project
  await wait(250); if (!live()) return;
  state.tab = "duplex"; render();
  if (n === 4) {
    const cnt = find(".cnt"); moveTo(cnt, false); await wait(800); if (!live()) return;
    moveTo(cnt, true); await wait(380); if (!live()) return;
    state.unfold.add("Bench 8 users"); render(); await wait(900); if (live()) hideCursor();
    return;
  }
  const input = find("input[name=task]"); moveTo(input, true); await wait(900); if (!live()) return;
  const text = "Ship the landing page";
  if (n === 2) {
    for (const ch of text) { input.value += ch; await wait(55); if (!live()) return; }
    await wait(350); if (!live()) return; input.form.requestSubmit();
    await wait(700); if (live()) hideCursor();
    return;
  }
  state.projects[0].tasks.unshift([text, 0, 0]); render();
  const box = find(".task .chk"); moveTo(box, false); await wait(700); if (!live()) return;
  moveTo(box, true); await wait(380); if (!live()) return;
  state.projects[0].tasks[0][1] = 1; render(); await wait(800); if (live()) hideCursor();
}

function setStep(n) {
  if (n === current) return;
  current = n;
  steps.forEach((li, i) => li.classList.toggle("on", i === n));
  [...rail.children].forEach((d, i) => d.classList.toggle("on", i === n));
  play(n);
}

// The lid hinges open as the section scrolls in; the pointer adds a slight turn. Both ease toward their
// target in one frame loop that sleeps when nothing is moving, so the motion stays smooth and cheap.
const lid = $("#lid");
let target = { open: 0, ry: 0 }, now = { open: 0, ry: 0 }, raf = 0;
function frame() {
  raf = 0;
  now.open += (target.open - now.open) * 0.14; now.ry += (target.ry - now.ry) * 0.1;
  const still = Math.abs(target.open - now.open) < 0.02 && Math.abs(target.ry - now.ry) < 0.02;
  if (still) { now.open = target.open; now.ry = target.ry; }
  lid.style.setProperty("--open", now.open.toFixed(2) + "deg"); lid.style.setProperty("--ry", now.ry.toFixed(2) + "deg");
  if (!still) raf = requestAnimationFrame(frame);
}
const nudge = () => { if (!raf) raf = requestAnimationFrame(frame); };

function onScroll() {
  const r = story.getBoundingClientRect(), vh = innerHeight;
  const arrive = Math.min(1, Math.max(0, 1 - r.top / (vh * 0.85))); // 0 as it enters, 1 once pinned
  target.open = (1 - arrive) * 72; // lid starts nearly closed
  const p = Math.min(1, Math.max(0, -r.top / Math.max(1, r.height - vh)));
  setStep(Math.min(steps.length - 1, Math.floor(p * steps.length)));
  nudge();
}

if (reduce) {
  story.classList.add("rm"); steps.forEach((li) => li.classList.add("on")); current = steps.length - 1; play(current);
} else {
  let ticking = false;
  addEventListener("scroll", () => { if (!ticking) { ticking = true; requestAnimationFrame(() => { ticking = false; onScroll(); }); } }, { passive: true });
  const scene = $(".scene");
  scene.addEventListener("pointermove", (e) => {
    const b = scene.getBoundingClientRect(); target.ry = ((e.clientX - b.left) / b.width - 0.5) * 5; nudge();
  }, { passive: true });
  scene.addEventListener("pointerleave", () => { target.ry = 0; nudge(); });
  onScroll();
}

$("#copy").onclick = async (e) => {
  try { await navigator.clipboard.writeText($("#cmd").textContent); e.target.textContent = "Copied"; } catch { e.target.textContent = "Press ⌘C"; }
  setTimeout(() => (e.target.textContent = "Copy"), 1600);
};
