/* 러닝 모드 (user request 2026-12-06): in the phone 설정 page, on the phone screen for every user (first admin only —
   opened to everyone the same day).
   · 속도 (km/h) · 거리 (km) · 시간 (분): fill two → the third is worked out (the two typed last count; typing into the
     worked-out one makes it a typed one and the older typed one is worked out instead)
   · ON/OFF at the bottom: plays a running beat (steps per minute from the speed) — its own Web Audio clicks, so the song
     keeps playing as it is; 박자 소리 크기 sets the beat's own loudness (the song's volume stays)
   · 프리셋: 5 km paces from the user's list, each with its note — a pick sets 거리 5 km and the time, the speed follows */
(() => {
  const body = document.body, box = $("mRun"), dlg = $("mSetDlg");
  const F = {speed: $("runSpeed"), dist: $("runDist"), time: $("runTime")};
  const shown = () => body.classList.contains("m");
  // [pace min/km, note] — 5 km each (user's list 2026-12-06)
  const PRESETS = [[7.5, "가벼운 조깅 · 입문자 수준"], [7, "여유로운 유산소 러닝"], [6, "일반 러너의 대표적인 목표 구간"],
    [5, "꾸준히 달린 숙련 아마추어 수준"], [4, "상급자 · 기록 경쟁 수준"]];
  const mmss = m => `${Math.floor(m)}:${String(Math.round(m % 1 * 60)).padStart(2, "0")}`;
  const minSec = m => Math.round(m % 1 * 60) ? `${Math.floor(m)}분 ${Math.round(m % 1 * 60)}초` : `${m}분`;
  $("runPre").innerHTML = PRESETS.map(([p, note]) => `<button type="button" data-pace="${p}"><b>${mmss(p)} 페이스 · 시속 ${(60 / p).toFixed(1)} km</b><small>5 km ${minSec(p * 5)} — ${note}</small></button>`).join("");
  const num = el => { const v = parseFloat(el.value); return v > 0 && isFinite(v) ? v : 0; };
  const fmt = (v, d) => String(+v.toFixed(d));
  let order = store.get("run.order", []).filter(k => F[k]);  // typed fields, oldest first

  function calc() {
    const typed = order.filter(k => num(F[k])).slice(-2);
    for (const k in F) F[k].classList.remove("calc");
    if (typed.length < 2) return;
    const k = Object.keys(F).find(x => !typed.includes(x)), s = num(F.speed), d = num(F.dist), t = num(F.time);
    F[k].value = k === "speed" ? fmt(d / (t / 60), 1) : k === "dist" ? fmt(s * t / 60, 2) : fmt(d / s * 60, 1);
    F[k].classList.add("calc");
  }
  /* steps per minute from the speed — usual running cadence: ~158 at 8 km/h, ~172 at 12, ~183 at 15 */
  const bpm = () => { const s = num(F.speed); return s ? Math.round(Math.min(200, Math.max(140, 130 + 3.5 * s))) : 0; };

  /* the beat: clicks scheduled ~2.5 s ahead (a hidden page runs timers only once a second) on a gain node that is
     dropped at OFF / a new speed, so nothing scheduled sounds after it */
  let ac = null, out = null, timer = 0, next = 0, n = 0, on = false, playing = 0;
  const vol = () => store.get("run.vol", 60) / 100;
  function click(at, hi) {
    const o = ac.createOscillator(), g = ac.createGain();
    o.frequency.value = hi ? 1100 : 850;
    g.gain.setValueAtTime(0.0001, at);
    g.gain.exponentialRampToValueAtTime(0.6, at + 0.004);
    g.gain.exponentialRampToValueAtTime(0.0001, at + 0.05);
    o.connect(g).connect(out); o.start(at); o.stop(at + 0.06);
  }
  function tick() {
    const step = 60 / bpm();
    while (next < ac.currentTime + 2.5) { click(next, n++ % 2 === 0); next += step; }
  }
  function start() {
    if (!(playing = bpm())) return;
    ac = ac || new (window.AudioContext || window.webkitAudioContext)();
    ac.resume();
    if (out) out.disconnect();
    out = ac.createGain(); out.gain.value = vol(); out.connect(ac.destination);
    next = ac.currentTime + 0.1; n = 0;
    clearInterval(timer); timer = setInterval(tick, 250); tick();
  }
  function stop() {
    clearInterval(timer); timer = 0;
    if (out) { out.disconnect(); out = null; }
  }
  function render() {
    const b = bpm();
    if (on && (!b || !shown())) on = false;
    $("runOn").classList.toggle("on", on); $("runOn").setAttribute("aria-pressed", on);
    $("runOn").disabled = !b && !on;
    const pace = num(F.dist) && num(F.time) ? num(F.time) / num(F.dist) : num(F.speed) ? 60 / num(F.speed) : 0;  // min/km
    $("runPre").querySelectorAll("button").forEach(x => x.classList.toggle("on", Math.abs(pace - x.dataset.pace) < 0.02));
    $("runNote").textContent = b ? "두 칸을 채우면 나머지 한 칸은 계산됩니다." : "속도가 정해지면 박자를 켤 수 있습니다.";
    if (on && (!timer || playing !== b)) start(); else if (!on && timer) stop();  // a new speed → the beat follows at once
  }

  function save() {
    calc();
    store.set("run.order", order);
    for (const x in F) store.set("run." + x, F[x].value);
    render();
  }
  box.addEventListener("input", e => {
    const k = e.target.dataset.run; if (!k) return;
    order = order.filter(x => x !== k);
    if (num(F[k])) order.push(k);
    save();
  });
  $("runPre").addEventListener("click", e => {
    const b = e.target.closest("button[data-pace]"); if (!b) return;
    F.dist.value = 5; F.time.value = +b.dataset.pace * 5; order = ["dist", "time"];
    save();
  });
  function renderVol() {
    const r = $("runVol"); r.value = vol() * 100; fillRange(r); $("runVolVal").textContent = r.value + "%";
  }
  $("runVol").addEventListener("input", e => {
    store.set("run.vol", +e.target.value); renderVol();
    if (out) out.gain.setTargetAtTime(vol(), ac.currentTime, 0.02);
  });
  $("runOn").addEventListener("click", () => { on = !on; render(); });
  dlg.addEventListener("toggle", () => { box.hidden = !shown(); render(); });
  new MutationObserver(() => { if (on && !shown()) render(); }).observe(body, {attributes: true, attributeFilter: ["class"]});

  for (const k in F) F[k].value = store.get("run." + k, "");
  calc(); box.hidden = !shown(); renderVol(); render();
})();
