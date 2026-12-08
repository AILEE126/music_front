/* 구글 로그인 + 계정 저장 (user request 2026-12-08 — first GitHub, Google the same day — playlists kept only in the browser got lost; music_backend
   docs/plan_github_login.md). The login Worker (music_backend worker/login) checks the GitHub account and hands back the
   token of the 권한 the admin approved it with (승인제 — a new account waits, read-only meanwhile). Everything the player kept in this browser
   (store keys + the playlist) is kept per account there too: pulled at start, pushed a few seconds after a change.
   Not synced (DEV): what belongs to this device — screen sizes, this browser's add-ons, logs, the session itself. */
const ACC_URL = "https://music-login.cyber-sinior-center.workers.dev";
const ACC_DEV = new Set(["acct", "gh","diag", "failReported", "biliScript", "biliTouchOk", "extVer", "bridgeUrl",
  "mZoom", "sideW", "videoH", "game.lag", "last", "lastItem", "playlist2", "playlist2.snap", "acc.reloaded"]);
const ACC = {
  me: null,  // {gid, login, perm, registered, token} once logged in
  guest: false,  // 로그인 없이 (mp3 만) — nothing is kept on the server
  _set: {}, _t: null, _plT: null,
  get session() { return (store.get("acct", null) || {}).s || ""; },
  synced: k => !ACC_DEV.has(k),
  /* the login came back: #login=<session> → kept, taken out of the address */
  takeHash(from) {  // from: the app's musicapp://login#login=… address
    const m = /[#&]login=([\w.-]+)/.exec(from || location.hash);
    if (!m) return false;
    store.set("acct", {s: m[1]});
    if (!from) history.replaceState(null, "", location.pathname + location.search);
    return true;
  },
  /* the app (user 2026-12-08): has this build the login, and a login waiting? (app_bridge.js takeLogin) */
  appLogin: false,
  async takeApp() {
    if (!APP.on) return;
    const url = await APP.takeLogin();
    this.appLogin = url !== null;
    if (url) this.takeHash(url);
  },
  login() {
    // web: back to the shared-card address (the Worker only returns to known ones). App: the phone's browser (already
    // signed in to GitHub there) opens it and hands the login back to the app
    location.href = `${ACC_URL}/login?ret=${encodeURIComponent(APP.on ? "musicapp://login" : APP.publicUrl)}`;
  },
  logout() { store.set("acct", null); location.reload(); },
  async call(path, opt = {}) {
    const r = await fetch(ACC_URL + path, {...opt, cache: "no-store",
      headers: {Authorization: "Bearer " + this.session, ...(opt.body ? {"Content-Type": "application/json"} : {}), ...(opt.headers || {})}});
    if (r.status === 401) { store.set("acct", null); throw Object.assign(new Error("로그인이 끝났어요. 다시 로그인해 주세요."), {login: true}); }
    if (!r.ok) throw new Error(`로그인 서버 응답 ${r.status}`);
    return r.json();
  },
  /* start: who am I + this account's settings and playlist → this browser. A setting another device changed → reload once
     (files read their settings while loading). Nothing on the server yet → this browser's go up (first login here). */
  async start() {
    this.me = await this.call("/me");  // 승인 대기 too: read-only meanwhile, its data kept (user request 2026-12-08)
    const [st, pl] = await Promise.all([this.call("/state"), this.call("/playlist")]);
    const kv = st.kv || {};
    let changed = false;
    if (!Object.keys(kv).length) this.pushAll();
    else for (const [k, v] of Object.entries(kv)) {
      if (!this.synced(k)) continue;
      const raw = JSON.stringify(v);
      if (localStorage.getItem(STORE_PREFIX + k) === raw) continue;
      try { localStorage.setItem(STORE_PREFIX + k, raw); changed = true; } catch (e) {}
    }
    if (Array.isArray(pl.list)) {
      const mine = await PL_DB("get", PL_KEY).catch(() => null);
      if (JSON.stringify(mine) !== JSON.stringify(pl.list)) {
        await PL_DB("put", PL_KEY, pl.list).catch(() => {});
        await PL_DB("put", PL_SNAP, null).catch(() => {});  // the 요약본 was of the old list
      }
    } else this.plPushNow(await PL_DB("get", PL_KEY).catch(() => null) || store.get(PL_KEY, []) || []);
    // once per tab: a second reload would mean the server keeps differing (should not happen) — go on then
    if (changed && !sessionStorage.getItem("acc.reloaded")) { sessionStorage.setItem("acc.reloaded", "1"); location.reload(); return new Promise(() => {}); }
    sessionStorage.removeItem("acc.reloaded");
  },
  pushAll() {
    for (let i = 0; i < localStorage.length; i++) {
      const k = localStorage.key(i);
      if (!k.startsWith(STORE_PREFIX) || !this.synced(k.slice(STORE_PREFIX.length))) continue;
      try { this._set[k.slice(STORE_PREFIX.length)] = JSON.parse(localStorage.getItem(k)); } catch (e) {}
    }
    this.flushSoon();
  },
  mark(k, v) {
    if (!this.me || !this.synced(k)) return;
    this._set[k] = v === undefined ? null : v;
    this.flushSoon();
  },
  flushSoon() { clearTimeout(this._t); this._t = setTimeout(() => this.flush(), 4000); },
  async flush() {
    const set = this._set; this._set = {};
    if (!Object.keys(set).length || !this.me) return;
    try { await this.call("/state", {method: "PUT", body: JSON.stringify({set})}); }
    catch (e) { this._set = {...set, ...this._set}; if (!e.login) this.flushSoon(); }  // offline → again later
  },
  /* playlist (playlist_panel.js PL.save): the same packed list it keeps in IndexedDB */
  plPush(list) {
    if (!this.me) return;
    clearTimeout(this._plT); this._plL = list;
    this._plT = setTimeout(() => this.plPushNow(this._plL), 6000);
  },
  async plPushNow(list) {
    this._plT = null;
    try { await this.call("/playlist", {method: "PUT", body: JSON.stringify({list})}); }
    catch (e) { if (!e.login) { this._plL = list; this._plT = setTimeout(() => this.plPushNow(this._plL), 60e3); } }
  },
};
{ const set = store.set; store.set = function (k, v) { const r = set.call(this, k, v); ACC.mark(k, v); return r; }; }
// closing the tab: what waits goes now (keepalive survives the page)
addEventListener("pagehide", () => {
  if (!ACC.me) return;
  const send = (path, body) => fetch(ACC_URL + path, {method: "PUT", keepalive: true, body: JSON.stringify(body),
    headers: {Authorization: "Bearer " + ACC.session, "Content-Type": "application/json"}}).catch(() => {});
  if (Object.keys(ACC._set).length) { send("/state", {set: ACC._set}); ACC._set = {}; }
  if (ACC._plT) { clearTimeout(ACC._plT); send("/playlist", {list: ACC._plL}); }
});
// the app: the phone's browser handed a login back while the player was open → open again with it
addEventListener("applogin", async () => { await ACC.takeApp(); if (ACC.session && !ACC.me) location.reload(); });
