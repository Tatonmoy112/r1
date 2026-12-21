/* Prototype runtime: screen steps, EN/BN switch, density switch, annotations, dialogs, toasts.
   No network, no storage beyond localStorage (settings only). Each page declares:
   <body data-flow="POS" data-density="touch"> and screens as
   <section data-step="id" data-scr="SCR-…" data-fr="FR-…,…" data-ops="op,…" data-title="…">. */
(function () {
  "use strict";
  const KEY = "r1-proto-settings";
  const body = document.body;
  const defaults = { lang: "en", density: body.dataset.density || "admin", notes: false };
  let saved = {};
  try { saved = JSON.parse(localStorage.getItem(KEY) || "{}"); } catch (e) { saved = {}; }
  const S = Object.assign({}, defaults, saved, { density: (saved.densityByFlow || {})[body.dataset.flow] || defaults.density });
  const save = () => {
    try {
      const all = JSON.parse(localStorage.getItem(KEY) || "{}");
      all.lang = S.lang; all.notes = S.notes;
      all.densityByFlow = Object.assign({}, all.densityByFlow, { [body.dataset.flow]: S.density });
      localStorage.setItem(KEY, JSON.stringify(all));
    } catch (e) { /* file:// without storage: settings last for this page only */ }
  };

  /* ---------- i18n: elements carry data-bn; English is the markup text ---------- */
  function applyLang() {
    document.documentElement.lang = S.lang;
    document.querySelectorAll("[data-bn]").forEach((el) => {
      if (el.dataset.en === undefined) el.dataset.en = el.textContent;
      el.textContent = S.lang === "bn" ? el.dataset.bn : el.dataset.en;
    });
    document.querySelectorAll("[data-bn-placeholder]").forEach((el) => {
      if (el.dataset.enPlaceholder === undefined) el.dataset.enPlaceholder = el.placeholder;
      el.placeholder = S.lang === "bn" ? el.dataset.bnPlaceholder : el.dataset.enPlaceholder;
    });
    document.querySelectorAll("[data-bn-label]").forEach((el) => {
      if (el.dataset.enLabel === undefined) el.dataset.enLabel = el.getAttribute("aria-label") || "";
      el.setAttribute("aria-label", S.lang === "bn" ? el.dataset.bnLabel : el.dataset.enLabel);
    });
    document.dispatchEvent(new CustomEvent("proto:lang", { detail: S.lang }));
  }
  const t = (en, bn) => (S.lang === "bn" && bn ? bn : en);

  /* ---------- money: minor units → "৳ 1,250" (lakh grouping), whole taka on screen ---------- */
  const money = (minor) => "৳ " + Math.round(minor / 100).toLocaleString("en-IN");

  /* ---------- annotations ---------- */
  function annotate() {
    document.querySelectorAll("section[data-scr]").forEach((s) => {
      if (s.querySelector(":scope > .anno")) return;
      const a = document.createElement("aside");
      a.className = "anno";
      const ops = (s.dataset.ops || "").split(",").filter(Boolean).join(", ") || "UI-only";
      a.innerHTML = "<b>" + s.dataset.scr + "</b> · " + (s.dataset.title || "") +
        "<br>FR: " + (s.dataset.fr || "").split(",").join(", ") +
        "<br>Operations: " + ops +
        (s.dataset.events ? "<br>Realtime: " + s.dataset.events.split(",").join(", ") : "") +
        "<br>Wireframe: ux/wireframes/" + (s.dataset.wf || "") + "#" + s.dataset.scr.toLowerCase();
      s.prepend(a);
    });
    body.classList.toggle("notes-on", !!S.notes);
  }

  /* ---------- steps ---------- */
  const steps = () => Array.from(document.querySelectorAll("section[data-step]"));
  function show(id, push) {
    const all = steps();
    const target = all.find((s) => s.dataset.step === id) || all[0];
    if (!target) return;
    all.forEach((s) => s.classList.toggle("active", s === target));
    document.querySelectorAll(".proto-steps button").forEach((b) => b.setAttribute("aria-current", b.dataset.goto === target.dataset.step ? "step" : "false"));
    if (push !== false && location.hash !== "#" + target.dataset.step) {
      try { history.replaceState(null, "", "#" + target.dataset.step); } catch (e) { /* some file:// contexts refuse; the step still shows */ }
    }
    const h = target.querySelector("h1, h2");
    if (h) { h.setAttribute("tabindex", "-1"); h.focus({ preventScroll: true }); }
    window.scrollTo(0, 0);
    document.dispatchEvent(new CustomEvent("proto:show", { detail: target.dataset.step }));
  }

  /* ---------- control bar ---------- */
  function buildBar() {
    const bar = document.createElement("div");
    bar.className = "proto-bar";
    bar.setAttribute("role", "region");
    bar.setAttribute("aria-label", "Prototype controls");
    bar.innerHTML =
      '<a href="index.html">◀ Flows</a>' +
      '<span class="pb-title">' + (document.title || "") + ' · synthetic data · not the product</span>' +
      '<label>Language <select id="pb-lang"><option value="en">English</option><option value="bn">বাংলা</option></select></label>' +
      '<label>Density <select id="pb-density"><option value="admin">admin</option><option value="touch">touch</option><option value="kds">kds</option></select></label>' +
      '<button type="button" id="pb-notes" aria-pressed="false">Annotations</button>';
    body.prepend(bar);
    const nav = document.createElement("nav");
    nav.className = "proto-steps";
    nav.setAttribute("aria-label", "Screens in this flow");
    steps().forEach((s) => {
      const b = document.createElement("button");
      b.type = "button";
      b.dataset.goto = s.dataset.step;
      b.textContent = (s.dataset.scr ? s.dataset.scr.replace("SCR-", "") + " " : "") + (s.dataset.title || s.dataset.step);
      b.addEventListener("click", () => show(s.dataset.step));
      nav.appendChild(b);
    });
    bar.after(nav);
    const lang = bar.querySelector("#pb-lang"), dens = bar.querySelector("#pb-density"), notes = bar.querySelector("#pb-notes");
    lang.value = S.lang; dens.value = S.density; notes.setAttribute("aria-pressed", String(!!S.notes));
    lang.addEventListener("change", () => { S.lang = lang.value; save(); applyLang(); });
    dens.addEventListener("change", () => { S.density = dens.value; save(); applyDensity(); });
    notes.addEventListener("click", () => { S.notes = !S.notes; save(); notes.setAttribute("aria-pressed", String(S.notes)); annotate(); });
  }
  function applyDensity() { body.setAttribute("data-density", S.density); }

  /* ---------- dialogs and toasts ---------- */
  document.addEventListener("click", (e) => {
    const go = e.target.closest("[data-go]");
    if (go && !go.disabled && go.getAttribute("aria-disabled") !== "true") { e.preventDefault(); show(go.dataset.go); }
    const open = e.target.closest("[data-open]");
    if (open) { const d = document.getElementById(open.dataset.open); if (d && d.showModal) d.showModal(); }
    const close = e.target.closest("[data-close]");
    if (close) { const d = close.closest("dialog"); if (d) d.close(close.dataset.close || ""); }
    const toast = e.target.closest("[data-toast]");
    if (toast) Proto.toast(S.lang === "bn" && toast.dataset.toastBn ? toast.dataset.toastBn : toast.dataset.toast);
    const press = e.target.closest("[data-toggle-pressed]");
    if (press) press.setAttribute("aria-pressed", String(press.getAttribute("aria-pressed") !== "true"));
  });
  let host;
  function toast(msg) {
    if (!host) { host = document.createElement("div"); host.className = "toast-host"; host.setAttribute("role", "status"); host.setAttribute("aria-live", "polite"); body.appendChild(host); }
    const el = document.createElement("div");
    el.className = "toast";
    el.textContent = msg;
    host.appendChild(el);
    setTimeout(() => el.remove(), 2600);
  }

  window.Proto = { show, toast, money, t, settings: S, applyLang };
  document.addEventListener("DOMContentLoaded", () => {
    if (body.dataset.flow) { buildBar(); applyDensity(); annotate(); }
    applyLang();
    if (body.dataset.flow) show(location.hash.slice(1), false);
  });
})();
