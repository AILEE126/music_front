/* 구글 로그인 + 계정 저장 (user request 2026-12-08 — first GitHub, Google the same day — playlists kept only in the browser got lost; music_backend
   docs/plan_github_login.md). The login Worker (music_backend worker/login) checks the Google account and hands back the
   token of the 권한 the admin approved it with (승인제 — a new account waits, read-only meanwhile).
   Only the PLAYLIST is kept per account, and only when its 저장 button is pressed (playlist_panel.js btnPlSave) — never
   settings, never on a change or a timer (user 2026-12-08 "바뀔때마다 아니고 저장버튼을 누를때만": KV allows 1000 writes
   a day for everyone; saving every setting used them up and login broke). Taken at start only when
   another device saved after this browser's last save/take (acct.at), so a newer list here is not undone. */
const ACC_URL = "https://music-login.cyber-sinior-center.workers.dev";
const ACC = {
  me: null,  // {gid, login, perm, registered, token} once logged in
  get session() { return (store.get("acct", null) || {}).s || ""; },
  _plSent: null,  // the list as the account has it (JSON) — the 저장 button lights up while the list differs
  /* the login came back: #login=<session> → kept, taken out of the address */
  takeHash(from) {  // from: the app's musicapp://login#login=… address
    const e = /[#&]loginerr=([^&]*)/.exec(from || location.hash);  // the Worker refused the login (no 닉네임 · 소개받은 닉네임)
    if (e) { this.loginErr = decodeURIComponent(e[1]); if (!from) history.replaceState(null, "", location.pathname + location.search); }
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
  loginErr: "",
  async viaOk(via) {
    const r = await fetch(`${ACC_URL}/via?via=${encodeURIComponent(via)}`, {cache: "no-store"});
    if (!r.ok) throw new Error(`로그인 서버 응답 ${r.status}`);
    return !!(await r.json()).ok;
  },
  login(nick, via) {
    // web: back to the shared-card address (the Worker only returns to known ones). App: the phone's browser (already
    // signed in to Google there) opens it and hands the login back to the app
    location.href = `${ACC_URL}/login?ret=${encodeURIComponent(APP.on ? "musicapp://login" : APP.publicUrl)}&nick=${encodeURIComponent(nick)}&via=${encodeURIComponent(via)}`;
  },
  logout() { store.set("acct", null); location.reload(); },
  async call(path, opt = {}) {
    const r = await fetch(ACC_URL + path, {...opt, cache: "no-store",
      headers: {Authorization: "Bearer " + this.session, ...(opt.body ? {"Content-Type": "application/json"} : {}), ...(opt.headers || {})}});
    if (r.status === 401) { store.set("acct", null); throw Object.assign(new Error("로그인이 끝났어요. 다시 로그인해 주세요."), {login: true}); }
    if (!r.ok) throw new Error((await r.json().catch(() => ({}))).message || `로그인 서버 응답 ${r.status}`);
    return r.json();
  },
  /* start: who am I + the account's playlist, when it is newer than this browser's last save / take (acct.at) */
  async start() {
    this.me = await this.call("/me");  // 승인 대기 too: read-only meanwhile, its data kept (user request 2026-12-08)
    // the account's 닉네임 · 소개받은 닉네임 win over this browser's (a new device gets them too)
    if (this.me.nick && this.me.nick !== store.get("reportWho", "")) store.set("reportWho", this.me.nick);
    if (this.me.via && this.me.via !== store.get("ghVia", "")) store.set("ghVia", this.me.via);
    const pl = await this.call("/playlist");
    const acct = store.get("acct", null) || {}, at = acct.at || 0;
    if ((pl.at || 0) > at && Array.isArray(pl.list)) {
      const mine = await PL_DB("get", PL_KEY).catch(() => null);
      if (JSON.stringify(mine) !== JSON.stringify(pl.list)) {
        await PL_DB("put", PL_KEY, pl.list).catch(() => {});
        await PL_DB("put", PL_SNAP, null).catch(() => {});  // the 요약본 was of the old list
      }
      store.set("acct", {...acct, at: pl.at});
    }
    if (Array.isArray(pl.list)) this._plSent = JSON.stringify(pl.list);
  },
  /* 닉네임 · 소개받은 닉네임 → the account (a nickname change in editMe; the entry window sends them with the login) */
  async profile(nick, via) {
    const r = await this.call("/profile", {method: "PUT", body: JSON.stringify({nick, via})});
    Object.assign(this.me, r);
  },
  plDirty(list) { return !!this.me && JSON.stringify(list) !== this._plSent; },
  /* 저장 button: the playlist → the account (one write; the Worker skips it when nothing changed) */
  async plSave(list) {
    // 닉네임 · 소개받은 닉네임 ride along for 음원 관리 › 사용자 (no write of their own)
    const r = await this.call("/playlist", {method: "PUT", body: JSON.stringify({list, nick: store.get("reportWho", ""), via: store.get("ghVia", "")})});
    this._plSent = JSON.stringify(list);
    store.set("acct", {...(store.get("acct", null) || {}), at: r.at || 0});
  },
};
// the app: the phone's browser handed a login back while the player was open → open again with it
addEventListener("applogin", async () => { await ACC.takeApp(); if (ACC.session && !ACC.me) location.reload(); });
