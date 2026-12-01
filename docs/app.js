// Lyskant site: a small copy of the app's light engine driving the pads on the page.
(() => {
  const reduce = matchMedia("(prefers-reduced-motion: reduce)").matches;
  const $ = (s, r = document) => r.querySelector(s);

  const AMBIENT = [94, 230, 255];
  const pulse = (t, p) => 0.5 - 0.5 * Math.cos((2 * Math.PI * t) / p);

  // Pattern intensity over time (same curves as the app).
  const K = {
    solid: () => 1,
    pulse: (t) => (t < 2.4 ? pulse(t, 0.8) : 0),
    pulse2: (t) => (t < 1.6 ? pulse(t, 0.8) : 0),
    breathe: (t) => 0.15 + 0.85 * pulse(t, 1.6),
    flash: (t) => (t < 1.5 && t % 0.5 < 0.25 ? 1 : 0),
    think: (t) => 0.25 + 0.35 * pulse(t, 2.4),
    fill: (t) => Math.min(1, t / 3.5),
  };
  const ENDS = { pulse: 2.4, pulse2: 1.6, flash: 1.5 };

  // Each signal: who (colour), what (pattern), where (side), and what the panel says.
  const SIGNALS = {
    ambient: { name: "ambient · your colour", short: "AMBIENT", color: AMBIENT, k: "solid", side: "all", wave: "solid" },
    "claude-think": { name: "claude.think · glance · coral", short: "CLAUDE · WORKING", color: [255, 110, 50], k: "think", side: "dot", wave: "think" },
    "claude-done": { name: "claude.done · interrupt · pulse ×3", short: "CLAUDE · DONE", color: [0, 255, 60], k: "pulse", side: "all", wave: "pulse", lean: true },
    input: { name: "claude.input · interrupt · breathe", short: "NEEDS YOU", color: [255, 110, 0], k: "breathe", side: "all", wave: "breathe", lean: true },
    codex: { name: "codex.done · interrupt · pulse ×2", short: "CODEX · DONE", color: [0, 230, 200], k: "pulse2", side: "all", wave: "pulse", lean: true },
    slack: { name: "app.slack · glance · 3 unread", short: "SLACK · 3", color: [190, 40, 255], k: "solid", side: "right", level: 0.55, wave: "solid" },
    onair: { name: "onair · glance · one edge keeps yours", short: "ON AIR", color: [255, 0, 30], k: "solid", side: "right", wave: "solid" },
    meeting: { name: "meeting · glance · standup in 2 min", short: "MEETING · 2 MIN", color: [255, 255, 255], k: "fill", side: "fill", wave: "fill" },
    error: { name: "claude.error · interrupt · flash ×3", short: "ERROR", color: [255, 42, 42], k: "flash", side: "all", wave: "flash", lean: true },
  };

  const GLYPHS = "▁▂▃▄▅▆▇█";
  const glyph = (k) => GLYPHS[Math.max(0, Math.min(7, Math.round(k * 7)))];
  function waveText(kind, t0, cells = 28, span = 4) {
    const f = { solid: () => 0.72, pulse: (t) => pulse(t % 2.4, 0.8), breathe: K.breathe, flash: (t) => (t % 0.5 < 0.25 ? 1 : 0),
      think: K.think, fill: (t) => (t % 4) / 4 }[kind];
    let s = "";
    for (let i = 0; i < cells; i++) s += glyph(f(t0 + (i / cells) * span));
    return s;
  }
  const rgb = (c, k = 1) => `rgb(${c.map((v) => Math.round(v * k)).join(" ")})`;
  const hex = (n) => n.toString(16).toUpperCase().padStart(2, "0");
  // The QcK Prism colour report, as sent over USB (first 24 bytes after the report ID).
  const packet = (z1, z2) => [0x0e, 0, 0x02, 0, ...z1, 0xff, 0x32, 0xc8, 0, 0, 0, 1, 0, 0, ...z2, 0xff, 0x32, 0xc8].map(hex).join(" ") + " …";

  // A pad on the page: renders one signal at a time onto its rim, glow and floor spill.
  function Pad(svg) {
    const q = (c) => svg.querySelector(c);
    const eL = q(".e-left"), eR = q(".e-right"), gL = q(".g-left"), gR = q(".g-right"), sL = q(".s-left"), sR = q(".s-right"), dot = q(".e-dot");
    const perim = dot.getTotalLength(), half = eR.getTotalLength();
    let current = "ambient", started = performance.now();

    function edge(e, g, sp, color, k) {
      e.style.stroke = k <= 0.01 ? "rgb(40 50 64)" : rgb(color, Math.max(0.15, k));
      g.style.stroke = sp.style.stroke = rgb(color);
      g.style.opacity = (0.8 * k).toFixed(3);
      sp.style.opacity = (0.32 * k).toFixed(3);
    }

    return {
      get current() { return current; },
      play(id) { current = id; started = performance.now(); svg.classList.toggle("lean", !!SIGNALS[id].lean); },
      frame(now, still) {
        const s = SIGNALS[current];
        const t = still ? 0.4 : (now - started) / 1000;
        let k = K[s.k](t) * (s.level || 1);
        if (still && s.k.startsWith("pulse")) k = 1;
        dot.setAttribute("opacity", "0");
        eR.style.strokeDasharray = "";
        let z1 = AMBIENT, z2 = AMBIENT, k1 = 1, k2 = 1;
        if (s.side === "all") {
          const end = ENDS[s.k];
          if (end && t > end && !still) { k1 = k2 = Math.min(1, (t - end) / 0.6); }   // fade home
          else { z1 = z2 = s.color; k1 = k2 = k; }
        } else if (s.side === "right") { z2 = s.color; k2 = k; }
        else if (s.side === "fill") { z2 = s.color; eR.style.strokeDasharray = `${half * K.fill(t % 4.2)} ${half}`; }
        else if (s.side === "dot") {
          k1 = k2 = 0.7;
          dot.setAttribute("opacity", "1");
          dot.style.stroke = rgb(s.color);
          dot.style.strokeDasharray = `90 ${perim}`;
          dot.style.strokeDashoffset = String(-((t / 2.4) % 1) * perim);
        }
        edge(eL, gL, sL, z1, k1);
        edge(eR, gR, sR, z2, k2);
        return { s, t, z1: z1.map((v) => Math.round(v * k1)), z2: z2.map((v) => Math.round(v * k2)) };
      },
    };
  }

  const onScreen = (el) => { const o = { v: true }; new IntersectionObserver(([e]) => (o.v = e.isIntersecting)).observe(el); return o; };

  // --- Hero pad + signal console --------------------------------------------
  const heroSvg = $("#hero-pad");
  const hero = heroSvg && Pad(heroSvg);
  if (hero) {
    const rName = $("#r-name"), rWave = $("#r-wave"), rHex = $("#r-hex");
    const chips = [...document.querySelectorAll(".chip")];
    const order = ["claude-think", "claude-done", "slack", "input", "onair", "meeting", "codex", "ambient"];
    const dwell = { "claude-think": 4200, "claude-done": 3000, slack: 3200, input: 3600, onair: 3200, meeting: 4200, codex: 2400, ambient: 2600, error: 2200 };
    let autoplay = !reduce, step = 0, nextAt = performance.now() + 2200, lastText = 0;
    const vis = onScreen(heroSvg);

    const select = (id, user) => {
      hero.play(id);
      chips.forEach((c) => c.setAttribute("aria-pressed", String(c.dataset.signal === id)));
      rName.textContent = SIGNALS[id].name;
      if (user) autoplay = false;
      if (reduce) render(performance.now(), true);
    };
    const render = (now, still) => {
      const f = hero.frame(now, still);
      if (now - lastText > 90 || still) {
        lastText = now;
        rWave.textContent = waveText(f.s.wave, still ? 0 : f.t);
        rWave.style.color = rgb(f.s.color);
        rHex.textContent = packet(f.z1, f.z2);
      }
    };
    chips.forEach((c) => c.addEventListener("click", () => select(c.dataset.signal, true)));
    select("ambient", false);

    if (reduce) render(performance.now(), true);
    else (function loop(now) {
      if (vis.v && !document.hidden) {
        if (autoplay && now > nextAt) { const id = order[step++ % order.length]; select(id, false); nextAt = now + dwell[id]; }
        render(now, false);
      }
      requestAnimationFrame(loop);
    })(performance.now());
  }

  // --- Closing pad: the same object, cycling real signals --------------------
  const closeSvg = $("#close-pad");
  const closer = closeSvg && Pad(closeSvg);
  if (closer) {
    const label = closeSvg.querySelector(".close-live");
    const seq = [["ambient", 2600], ["claude-done", 3000], ["ambient", 1800], ["slack", 2800], ["codex", 2400]];
    let i = 0, next = 0;
    const vis = onScreen(closeSvg);
    const show = (id) => { closer.play(id); label.textContent = SIGNALS[id].short; };
    show("ambient");
    if (reduce) closer.frame(performance.now(), true);
    else (function loop(now) {
      if (vis.v && !document.hidden) {
        if (now > next) { const [id, ms] = seq[i++ % seq.length]; show(id); next = now + ms; }
        closer.frame(now, false);
      }
      requestAnimationFrame(loop);
    })(performance.now());
  }

  // --- Legend waveforms --------------------------------------------------------
  const legend = [...document.querySelectorAll("[data-wave]")];
  const paint = (t) => legend.forEach((el) => (el.textContent = waveText(el.dataset.wave, t, 40, 5)));
  paint(0);
  if (!reduce && legend.length) {
    const vis = onScreen(legend[0].closest(".legend"));
    let last = 0;
    (function tick(now) {
      if (vis.v && now - last > 110) { paint(now / 1000); last = now; }
      requestAnimationFrame(tick);
    })(0);
  }

  // --- Copy buttons --------------------------------------------------------------
  document.querySelectorAll(".copy").forEach((b) =>
    b.addEventListener("click", async () => {
      try { await navigator.clipboard.writeText(b.dataset.copy); b.textContent = "Copied"; }
      catch { b.textContent = "Select and copy"; }
      setTimeout(() => (b.textContent = "Copy"), 1600);
    })
  );
})();
