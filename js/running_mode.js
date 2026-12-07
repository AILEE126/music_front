/* 러닝 모드 (user request 2026-12-06): on the phone screen for every user (first admin only — opened to everyone the same
   day). First in 설정, moved the same day to 액티비티: the bottom menu's 노래방 became 액티비티, the 노래방 page with
   tabs 노래방 | 러닝 on top (the last one picked opens again; 간단 = 노래방 off there, 러닝 only). Wide screen: 노래방 only.
   · 속도 (km/h) · 거리 (km) · 시간 (분): fill two → the third is worked out (the two typed last count; typing into the
     worked-out one makes it a typed one and the older typed one is worked out instead)
   · ON/OFF at the bottom: plays a running beat (steps per minute from the speed) — its own Web Audio clicks, so the song
     keeps playing as it is; 박자 소리 크기 sets the beat's own loudness (the song's volume stays)
   · 프리셋: 5 km paces from the user's list, each with its note — a pick sets 거리 5 km and the time, the speed follows */
(() => {
  const body = document.body, box = $("mRun"), dlg = $("karaDlg");
  const F = {speed: $("runSpeed"), dist: $("runDist"), time: $("runTime")};
  const shown = () => body.classList.contains("m");
  // [pace min/km, note] — 5 km each (user's list 2026-12-06; 2026-12-07: 7:30 dropped for 11:00 = 시속 5.5 km, "완전 조깅")
  const PRESETS = [[11, "아주 가벼운 조깅 · 걷듯이 편하게"], [7, "여유로운 유산소 러닝"], [6, "일반 러너의 대표적인 목표 구간"],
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
  const bpmOf = s => s ? Math.round(Math.min(200, Math.max(140, 130 + 3.5 * s))) : 0;
  const bpm = () => bpmOf(num(F.speed));
  /* each preset's songs (user request 2026-12-07): BPM within ±3 % of its beat (the song is then nudged to the beat — runRate),
     cut at the middle between two presets so no song is in two of them → 11:00 145–153 · 7:00 156–162 · 6:00 163–168 ·
     5:00 169–177 · 4:00 178–188. A preset's speed as calc() makes it (one decimal) */
  const PRE_BPM = PRESETS.map(([p]) => bpmOf(+(60 / p).toFixed(1)));
  function preRange(b) {
    const i = PRE_BPM.indexOf(b), lo = PRE_BPM[i - 1], hi = PRE_BPM[i + 1];
    return [Math.max(Math.ceil(b * 0.97), lo ? Math.ceil((lo + b) / 2) : 0), Math.min(Math.floor(b * 1.03), hi ? Math.ceil((b + hi) / 2) - 1 : 999)];
  }

  /* the beat: clicks scheduled ~2.5 s ahead (a hidden page runs timers only once a second) on a gain node that is
     dropped at OFF / a new speed, so nothing scheduled sounds after it */
  let ac = null, out = null, timer = 0, next = 0, n = 0, on = false, playing = 0;
  const vol = () => store.get("run.vol", 60) / 100;
  /* the click as it was (user 2026-12-06: the square-wave try was rolled back — "볼륨만 5배 키우라고"); its loudness is
     LOUD × the slider (out gain) */
  const LOUD = 5;  // "5배 크게 — 100인데도 노래랑 비슷해서 묻힘" (user 2026-12-06)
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
    out = ac.createGain(); out.gain.value = vol() * LOUD; out.connect(ac.destination);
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
    if (audio.lastRate !== audio.rateFor(audio.kind)) audio.applyRate();  // the song's speed follows the beat (runRate)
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
    F.dist.value = 5; F.time.value = fmt(+b.dataset.pace * 5, 1); order = ["dist", "time"];
    save();
  });
  function renderVol() {
    const r = $("runVol"); r.value = vol() * 100; fillRange(r); $("runVolVal").textContent = r.value + "%";
  }
  $("runVol").addEventListener("input", e => {
    store.set("run.vol", +e.target.value); renderVol();
    if (out) out.gain.setTargetAtTime(vol() * LOUD, ac.currentTime, 0.02);
  });
  /* 박자 ON on a preset (user request 2026-12-07): asks whether to fill the playlist with the songs of that preset's BPM range
     (preRange) — yes → the 노래방 preset (KARA.presetGroups) + that BPM range in the same group, made into the playlist and played */
  const preset = () => $("runPre").querySelector("button.on");
  async function bpmList(b) {
    const [lo, hi] = preRange(b);
    const ok = await uiConfirm(`${lo}–${hi} BPM 곡을 재생목록에 넣으시겠습니까? 노래방 수록곡으로 재생목록을 새로 만들고, 곡 속도를 ${b} BPM 박자에 맞춰 바로 재생합니다.`, "넣기");
    if (!ok) return;
    const vals = Array.from({length: hi - lo + 1}, (_, i) => String(lo + i));
    const pre = KARA.presetGroups(), groups = JSON.parse(JSON.stringify(pre.groups));
    for (const g of groups.filter(g => !g.x)) g.c.push({k: "bpm", v: vals});
    const f = {...pre, groups};
    delete f.name;
    await loadWait(searchBase());  // every song made (the list is read in the background after opening)
    const seen = new Set(), list = filterGroups(VDB.all(), groups).filter(it => canPlay(it) && !seen.has(keyOf(it)) && seen.add(keyOf(it)));
    if (!list.length) return uiAlert(`${lo}–${hi} BPM 노래방 수록곡이 없습니다.`);
    setPlFilter(f);
    PL.set(list.map(it => LOCAL.remember(it)));
    playView();
  }
  /* the song's speed to the beat while it is on (user request 2026-12-07, play_engine.js rateFor): song BPM s, beat b →
     b / s when 2 < |b − s| and within ±3.5 % (more sounds stretched — user: "곡이 어색해지면 안 됨"); else as it is.
     A range BPM (within 4) counts as its middle */
  window.runRate = () => {
    const b = on && timer ? bpm() : 0, it = b && SHELL.now, v = it ? bpmVals(it.bpm) : [];
    if (!v.length) return 0;
    const s = (+v[0] + +v[v.length - 1]) / 2, r = b / s;
    return Math.abs(b - s) > 2 && Math.abs(r - 1) <= 0.035 ? Math.round(r * 1000) / 1000 : 0;
  };
  $("runOn").addEventListener("click", () => {
    on = !on; render();
    if (on && preset() && ONLINE) bpmList(bpm());
  });
  dlg.addEventListener("toggle", () => { box.hidden = !shown(); render(); });
  new MutationObserver(() => { if (on && !shown()) render(); }).observe(body, {attributes: true, attributeFilter: ["class"]});

  /* 액티비티 tabs */
  let tab = store.get("act.tab", "kara");
  function renderTab() {
    const simple = body.classList.contains("simple"), run = shown() && (tab === "run" || simple);
    dlg.classList.toggle("act-run", run);
    $("actTabs").querySelectorAll("button").forEach(b => b.classList.toggle("on", (b.dataset.act === "run") === run));
    $("actTabs").querySelector('[data-act="kara"]').disabled = simple;
  }
  window.actOpen = () => {
    renderTab();
    if (dlg.classList.contains("act-run")) dlg.showModal(); else KARA.open();
  };
  $("actTabs").addEventListener("click", e => {
    const b = e.target.closest("button[data-act]"); if (!b || b.disabled) return;
    tab = b.dataset.act; store.set("act.tab", tab);
    if (tab === "kara") KARA.open();  // counts the machines as when it opens
    renderTab();
  });
  new MutationObserver(renderTab).observe(body, {attributes: true, attributeFilter: ["class"]});

  /* 달린 거리 · 지도 경로 (user request 2026-12-06: "지금까지 몇m 뛰었는지 · gps 권한 써서라도 · 핸드폰 꺼진 상태에서도 ·
     지도경로 · 발열 많이 안되게"). Phone app (build with run, info version 5): its RunService collects GPS fixes even with
     the screen off; this page pulls them every 3 s only while the screen is on and the page is seen — nothing runs here
     with the screen off. A plain browser: watchPosition, so only while the page is open with the screen on.
     A fix counts when it is sure enough (≤ 25 m) and moved ≥ 5 m (standing still drifts) at under 36 km/h (jumps); 멈춤 →
     다시 시작 starts a new piece of the route (no distance over the gap). Kept in the browser (`run.track`) — a reload
     goes on with the same run. Map: Leaflet + OpenStreetMap tiles, loaded the first time the route is shown.
     While measuring the video is folded (video_box.js vidRun — opening it asks first: battery). */
  const TR = Object.assign({segs: [], dist: 0, ms: 0, on: false, since: 0, got: 0, last: null}, store.get("run.track", {}));
  const LEAFLET = "https://unpkg.com/leaflet@1.9.4/dist/leaflet";
  let trNat = null, trWatch = null, trTick = 0, trSaved = 0, trMap = null, trLines = null, trDot = null;
  const nativeRun = async () => {
    if (trNat === null) trNat = !!(APP.on && APP.native && +((await APP.native.info().catch(() => ({}))).version || 0) >= 5);
    return trNat;
  };
  const trSave = (now = false) => { if (now || Date.now() - trSaved > 5000) { trSaved = Date.now(); store.set("run.track", TR); } };
  function meters(a, b) {
    const r = Math.PI / 180, x = (b[1] - a[1]) * r * Math.cos((a[0] + b[0]) / 2 * r), y = (b[0] - a[0]) * r;
    return Math.hypot(x, y) * 6371000;
  }
  function addFix(t, lat, lon, acc) {
    if (acc > 25) return;
    const p = [+lat.toFixed(6), +lon.toFixed(6)];
    if (!TR.segs.length) TR.segs.push([]);
    const seg = TR.segs[TR.segs.length - 1];
    if (TR.last && seg.length) {
      const d = meters(TR.last, p), dt = (t - TR.last[2]) / 1000;
      if (d < 5) return;
      if (dt > 0 && d / dt > 10) return;
      TR.dist += d;
    }
    seg.push(p); TR.last = [...p, t];
  }
  const elapsed = () => TR.ms + (TR.on ? Date.now() - TR.since : 0);
  function trRender() {
    const d = TR.dist, ms = elapsed(), sec = Math.floor(ms / 1000);
    $("trDist").textContent = d < 1000 ? `${Math.round(d)} m` : `${(d / 1000).toFixed(2)} km`;
    $("trTime").textContent = sec >= 3600 ? `${Math.floor(sec / 3600)}:${String(Math.floor(sec / 60) % 60).padStart(2, "0")}:${String(sec % 60).padStart(2, "0")}`
      : `${Math.floor(sec / 60)}:${String(sec % 60).padStart(2, "0")}`;
    const pace = d > 50 ? ms / 60000 / (d / 1000) : 0;  // min/km
    $("trPace").textContent = pace && pace < 60 ? `${mmss(pace)}/km` : "-";
    $("trGo").textContent = TR.on ? "멈춤" : TR.segs.length ? "다시 시작" : "측정 시작";
    $("trGo").classList.toggle("primary", !TR.on);
    $("trReset").disabled = TR.on || !TR.segs.length;
  }
  const seen = () => dlg.open && dlg.classList.contains("act-run") && !document.hidden && !(APP.on && APP.screenOff);
  async function trPull() {
    if (!TR.on || !(await nativeRun())) return;
    const r = await APP.native.runPoints({from: TR.got}).catch(() => null);
    if (!r) return;
    for (const [t, lat, lon, acc] of r.points) addFix(t, lat, lon, acc);
    TR.got += r.points.length;
    if (!r.on) { trStopClock(); $("trNote").textContent = "측정이 멈췄습니다 (휴대폰이 앱을 끔) — 다시 시작을 누르세요."; }
    trSave();
  }
  function trLoop() {
    clearInterval(trTick); trTick = 0;
    if (!TR.on || !seen()) return;  // screen off / page not shown: nothing here — the app's service keeps collecting
    let n = 0;
    const step = async () => { if (n++ % 3 === 0) await trPull(); trRender(); trDraw(); };
    trTick = setInterval(step, 1000); step();
  }
  function trStopClock() { if (TR.on) { TR.ms += Date.now() - TR.since; TR.on = false; } trSave(true); vidRun(false); }
  async function trStart() {
    const fresh = !TR.segs.length;
    TR.segs.push([]); TR.last = null;
    if (await nativeRun()) {
      if (fresh) TR.got = 0;
      const r = await APP.native.runStart({fresh}).catch(() => ({ok: false, why: "start"}));
      if (!r.ok) {
        TR.segs.pop();
        return uiAlert(r.why === "perm" ? "위치 권한을 허용해야 거리를 잴 수 있습니다." : r.why === "gps" ? "휴대폰의 위치(GPS)를 켜 주세요." : "거리 측정을 시작하지 못했습니다.");
      }
      if (!fresh) TR.got = (await APP.native.runPoints({from: 0}).catch(() => ({points: []}))).points.length;  // the pause's fixes don't count
      $("trNote").textContent = "화면을 꺼도 계속 잽니다 (알림에 '러닝 거리 측정 중').";
    } else {
      if (!navigator.geolocation) { TR.segs.pop(); return uiAlert("이 브라우저는 위치를 알 수 없습니다."); }
      trWatch = navigator.geolocation.watchPosition(p => { addFix(p.timestamp, p.coords.latitude, p.coords.longitude, p.coords.accuracy); trSave(); },
        e => { $("trNote").textContent = e.code === 1 ? "위치 권한을 허용해야 거리를 잴 수 있습니다." : "위치를 아직 못 찾았습니다 — 하늘이 보이는 곳에서 잠시 기다려 주세요."; },
        {enableHighAccuracy: true, maximumAge: 0, timeout: 30000});
      $("trNote").textContent = APP.on ? "이 앱 버전은 화면이 켜져 있을 때만 잽니다 — 새 앱을 설치하면 화면을 꺼도 잽니다." : "브라우저에서는 이 화면이 켜져 있을 때만 잽니다.";
    }
    TR.on = true; TR.since = Date.now(); trSave(true); vidRun(true);
  }
  async function trStop() {
    if (await nativeRun()) { await trPull(); APP.native.runStop().catch(() => {}); }
    if (trWatch !== null) { navigator.geolocation.clearWatch(trWatch); trWatch = null; }
    trStopClock(); $("trNote").textContent = "";
  }
  /* the route on a map (Leaflet loaded once, when first shown) — redrawn only while it is seen */
  async function trDraw() {
    const has = TR.segs.some(s => s.length);
    $("trMap").hidden = !has;
    if (!has || !seen()) return;
    if (!window.L) {
      if (trDraw.loading) return;
      trDraw.loading = true;
      const css = document.createElement("link"); css.rel = "stylesheet"; css.href = LEAFLET + ".css"; document.head.appendChild(css);
      const ok = await new Promise(res => { const s = document.createElement("script"); s.src = LEAFLET + ".js"; s.onload = () => res(true); s.onerror = () => { s.remove(); res(false); }; document.head.appendChild(s); });
      trDraw.loading = false;
      if (!ok) { $("trMap").textContent = "지도를 불러오지 못했습니다 (인터넷 확인) — 거리는 그대로 잽니다."; return; }
    }
    if (!trMap) {
      trMap = L.map($("trMap"), {zoomControl: false, attributionControl: true});
      L.tileLayer("https://tile.openstreetmap.org/{z}/{x}/{y}.png", {maxZoom: 19, attribution: "© OpenStreetMap"}).addTo(trMap);
      trLines = L.polyline([], {color: "#ff5a36", weight: 5}).addTo(trMap);
      trDot = L.circleMarker([0, 0], {radius: 6, color: "#fff", weight: 2, fillColor: "#ff5a36", fillOpacity: 1}).addTo(trMap);
    }
    trMap.invalidateSize();
    const segs = TR.segs.filter(s => s.length), tail = segs[segs.length - 1], last = tail[tail.length - 1];
    trLines.setLatLngs(segs); trDot.setLatLng(last);
    if (TR.on) trMap.setView(last, trMap.getZoom() || 16);
    else trMap.fitBounds(trLines.getBounds(), {padding: [20, 20], maxZoom: 17});
  }
  $("trGo").addEventListener("click", async () => {
    $("trGo").disabled = true;
    try { if (TR.on) await trStop(); else await trStart(); } finally { $("trGo").disabled = false; }
    trRender(); trDraw(); trLoop();
  });
  $("trReset").addEventListener("click", async () => {
    if (!(await uiConfirm("달린 거리 · 경로를 지울까요?", "지우기"))) return;
    Object.assign(TR, {segs: [], dist: 0, ms: 0, on: false, since: 0, got: 0, last: null});
    trSave(true); $("trNote").textContent = ""; trRender(); trDraw();
  });
  const trWake = () => { trLoop(); if (!TR.on) { trRender(); trDraw(); } };
  dlg.addEventListener("toggle", trWake);
  document.addEventListener("visibilitychange", trWake);
  addEventListener("appscreen", trWake);
  new MutationObserver(trWake).observe(dlg, {attributes: true, attributeFilter: ["class"]});
  // a reload during a run: the app's service went on (pull the rest); a browser starts watching again
  if (TR.on) vidRun(true);
  if (TR.on) nativeRun().then(n => {
    if (n) return APP.native.runPoints({from: 0}).then(r => { if (!r.on) trStopClock(); trRender(); trLoop(); }).catch(() => {});
    TR.ms += Date.now() - TR.since; TR.on = false; TR.segs.length && trStart().then(() => { trRender(); trLoop(); });
  });
  trRender();

  for (const k in F) F[k].value = store.get("run." + k, "");
  calc(); box.hidden = !shown(); renderVol(); render(); renderTab();
})();
