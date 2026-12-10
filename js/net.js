// Online play between two devices, using the room that Claude provides to this page.
// One player creates a room and gets a short code; the other joins with it.
// The creator (host) is Player 1 and decides the order of actions; both devices run
// the same actions in the same order with the same random numbers, so they stay in step.
'use strict';

(function () {
  const TOPICS = ['hello', 'welcome', 'req', 'act', 'sync', 'full'];
  const realRandom = Math.random;
  function mulberry32(a) {
    return function () {
      a |= 0; a = a + 0x6D2B79F5 | 0;
      let t = Math.imul(a ^ a >>> 15, 1 | a);
      t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t;
      return ((t ^ t >>> 14) >>> 0) / 4294967296;
    };
  }
  const CODE_CHARS = 'abcdefghjkmnpqrstuvwxyz23456789';
  const newCode = () => Array.from({ length: 5 }, () => CODE_CHARS[Math.floor(realRandom() * CODE_CHARS.length)]).join('');
  const rid = () => realRandom().toString(36).slice(2, 10);

  // ------------------------------------------------------------ room access
  // ?fakeroom in the URL swaps in a same-browser room (BroadcastChannel) for testing.
  function fakeRoom() {
    const params = new URLSearchParams(location.search);
    const drop = parseFloat(params.get('drop') || '0');
    const me = 'p' + rid();
    return {
      async join(name) {
        const bc = new BroadcastChannel('fake-' + name);
        const handlers = {}, peerFns = [];
        const others = new Map();
        const snapshot = () => [{ peer: me, isMe: true, sameTab: true, presence: {} }, ...[...others.keys()].map(p => ({ peer: p, isMe: false, sameTab: false, presence: {} }))];
        const firePeers = (joined, left) => { const peers = snapshot(); for (const f of peerFns) f({ peers, joined, left, updated: [] }); };
        const beat = () => bc.postMessage({ sys: 'beat', from: me });
        const timer = setInterval(() => {
          beat();
          const now = Date.now();
          for (const [p, t] of others) if (now - t > 3000) { others.delete(p); firePeers([], [{ peer: p }]); }
        }, 1000);
        bc.onmessage = (ev) => {
          const d = ev.data;
          if (d.sys === 'beat' || d.sys === 'bye') {
            if (d.sys === 'bye') { if (others.delete(d.from)) firePeers([], [{ peer: d.from }]); return; }
            const isNew = !others.has(d.from); others.set(d.from, Date.now());
            if (isNew) { beat(); firePeers([{ peer: d.from }], []); }
            return;
          }
          if (drop && realRandom() < drop) return;
          for (const f of handlers[d.topic] || []) f({ topic: d.topic, data: d.data, peer: d.from, isMe: false, sameTab: false, guest: false, kind: 'viewer', by: null });
        };
        setTimeout(beat, 0);
        return {
          name,
          emit: async (topic, data) => { if (!(drop && realRandom() < drop)) bc.postMessage({ topic, data: JSON.parse(JSON.stringify(data)), from: me }); },
          on: (topic, fn) => { (handlers[topic] = handlers[topic] || []).push(fn); return () => { handlers[topic] = handlers[topic].filter(x => x !== fn); }; },
          onPeers: (fn) => { peerFns.push(fn); setTimeout(() => fn({ peers: snapshot(), joined: snapshot(), left: [], updated: [] }), 0); return () => {}; },
          peers: snapshot,
          connected: () => true,
          onConnection: (fn) => { setTimeout(() => fn(true), 0); return () => {}; },
          presence: async () => {},
          leave: async () => { clearInterval(timer); bc.postMessage({ sys: 'bye', from: me }); bc.close(); },
        };
      },
    };
  }
  // Peer-to-peer room (PeerJS, free public broker, no accounts). Used on the public website
  // and anywhere Claude's room isn't available. Same interface as Claude's room.
  // The host registers the id PEER_PREFIX + room name; the guest connects to it directly.
  function peerRoom() {
    return {
      kind: 'p2p',
      join(name, asHost) {
        return new Promise((resolve, reject) => {
          if (typeof Peer !== 'function') return reject({ code: 'no_p2p' });
          const peer = asHost ? new Peer(P2P_PREFIX + name, P2P_OPTS) : new Peer(P2P_OPTS);
          const handlers = {}, peerFns = [], conns = new Map();
          let me = null, done = false, closed = false;
          const snapshot = () => [{ peer: me, isMe: true, sameTab: true, presence: {} }, ...[...conns.keys()].map(p => ({ peer: p, isMe: false, sameTab: false, presence: {} }))];
          const firePeers = (joined, left) => { const peers = snapshot(); for (const f of peerFns) try { f({ peers, joined, left, updated: [] }); } catch (e) { } };
          const fail = (code) => { if (done) return; done = true; try { peer.destroy(); } catch (e) { } reject({ code }); };
          function attach(conn) {
            conn.on('open', () => { conns.set(conn.peer, conn); firePeers([{ peer: conn.peer }], []); if (!asHost) ok(); });
            conn.on('data', (d) => {
              if (!d || typeof d.topic !== 'string') return;
              for (const f of handlers[d.topic] || []) try { f({ topic: d.topic, data: d.data, peer: conn.peer, isMe: false, sameTab: false }); } catch (e) { console.error(e); }
            });
            const gone = () => { if (conns.delete(conn.peer)) firePeers([], [{ peer: conn.peer }]); };
            conn.on('close', gone); conn.on('error', gone);
          }
          const api = {
            name,
            emit: async (topic, data) => { for (const c of conns.values()) if (c.open) try { c.send({ topic, data }); } catch (e) { } },
            on: (topic, fn) => { (handlers[topic] = handlers[topic] || []).push(fn); return () => { handlers[topic] = handlers[topic].filter(x => x !== fn); }; },
            onPeers: (fn) => { peerFns.push(fn); return () => {}; },
            peers: snapshot,
            connected: () => !closed,
            presence: async () => {},
            leave: async () => { closed = true; try { peer.destroy(); } catch (e) { } },
          };
          function ok() { if (done) return; done = true; resolve(api); }
          peer.on('open', (id) => {
            me = id;
            if (asHost) { peer.on('connection', attach); ok(); }
            else attach(peer.connect(P2P_PREFIX + name, { reliable: true }));
          });
          peer.on('error', (e) => {
            const t = e && e.type;
            if (t === 'unavailable-id') fail('taken');
            else if (t === 'peer-unavailable') fail('no_host');
            else if (!done) fail(t === 'browser-incompatible' ? 'no_p2p' : 'network');
          });
          peer.on('disconnected', () => { if (!closed && !peer.destroyed) try { peer.reconnect(); } catch (e) { } });
          setTimeout(() => fail(asHost ? 'network' : 'no_host'), 15000);
        });
      },
    };
  }
  window.P2P_PREFIX = 'alteria-game-';
  function p2pOpts() {
    // ?peer=host:port points at a self-hosted PeerJS server (used for testing); default is the free public one.
    const o = { debug: 0 }, h = new URLSearchParams(location.search).get('peer');
    if (h) { const [host, port] = h.split(':'); Object.assign(o, { host, port: +(port || 443), secure: location.protocol === 'https:' && !/^(localhost|127\.)/.test(host), path: '/' }); }
    return o;
  }
  window.P2P_OPTS = p2pOpts();
  const P2P_PREFIX = window.P2P_PREFIX, P2P_OPTS = window.P2P_OPTS;

  // Which room to use: Claude's room inside Claude, peer-to-peer everywhere else.
  const params0 = new URLSearchParams(location.search);
  const forceP2P = params0.has('p2p') || /(^|\.)github\.io$/.test(location.hostname) || location.hostname === 'localhost' || location.hostname === '127.0.0.1' || location.protocol === 'file:';
  let roomP = null;
  function getRoom() {
    if (!roomP) {
      if (params0.has('fakeroom')) roomP = Promise.resolve(fakeRoom());
      else if (forceP2P) roomP = Promise.resolve(peerRoom());
      else roomP = (async () => {
        // window.claude can arrive a moment after the page loads
        for (let k = 0; k < 40 && !(window.claude && typeof window.claude.use === 'function'); k++) await new Promise(r => setTimeout(r, 250));
        if (!window.claude || typeof window.claude.use !== 'function') return peerRoom();
        try { const r = await window.claude.use('room'); return r || peerRoom(); } catch (e) { return peerRoom(); }
      })();
      roomP.then(r => { if (!r) roomP = null; });   // don't remember a failure: try again next time
    }
    return roomP;
  }
  const usingP2P = () => forceP2P || !window.claude;

  // ------------------------------------------------------------ state
  let room = null, unsubs = [], timers = [];
  let role = null;          // 'host' | 'guest'
  let otherPeer = null;     // the opponent's peer label
  let log = [];             // ordered actions; log[n] = {seq, rid, type, d}
  let applied = 0;          // how many of log are applied here
  let inbox = [];           // host: requests waiting to be checked
  const seen = new Set();   // host: request ids already handled
  let pending = new Map();  // guest: my requests not yet confirmed
  let welcomed = false;
  let pumping = false;
  let leaving = false;      // this player chose Main menu: keep sending for a moment, apply nothing

  const status = (txt, cls) => { const s = $('#onStatus'); if (s) { s.textContent = txt; s.className = 'onstatus ' + (cls || ''); } };
  const banner = (txt) => { const b = $('#netBanner'); if (!b) return; b.textContent = txt || ''; b.classList.toggle('on', !!txt); };

  function stamp() { return { e: S.gameNo || 0, t: S.game ? S.game.turn : 0, ph: screenPhase() }; }
  function screenPhase() {
    if ($('#battle').classList.contains('on')) return S.phase;
    if ($('#select').classList.contains('on')) return 'select';
    return 'wait';
  }
  const busy = () => $('#battle').classList.contains('on') && S.phase === 'resolving';

  // Is this request allowed right now? Run by the host against its own, up-to-date state.
  function valid(r, from) {
    const st = stamp();
    if (r.type === 'start') return from === 0;
    const d0 = r.d || {};
    if (r.type === 'pick') return r.e === st.e && st.ph !== 'over' && !(S.game && $('#battle').classList.contains('on')) && d0.i === from && PICKABLE.includes(d0.id) && S.picks[from] === null;
    if (r.e !== st.e || r.ph !== st.ph) return false;
    if (st.ph !== 'select' && r.t !== st.t) return false;
    const d = r.d || {};
    const P = S.game && players();
    switch (r.type) {
      case 'choice': return d.i === from && required(P[from], from).some(c => c.id === d.id);
      case 'cont': return S.phase === 'choices' && d.i === from && !S.cready[from];
      case 'abil': return S.phase === 'input' && d.i === from && S.locked[from] === null && optional(P[from], from).some(c => c.id === d.id);
      case 'lock': {
        if (S.phase !== 'input' || d.i !== from || S.locked[from] !== null || !P[from].moves().includes(d.m)) return false;
        return d.pred === undefined || d.pred === null || ['R', 'P', 'S', 'B'].includes(d.pred);
      }
      case 'free': return S.phase === 'freehit';
      case 'ans': return S.phase === 'ask' && S.asking && (S.asking.p === S.game.a ? 0 : 1) === from;
      case 'next': return S.phase === 'reveal' && d.i === from && !S.nready[from];
      case 'rematch': case 'repick': return S.phase === 'over' && from === 0;
      case 'post': return S.phase === 'over' && d.i === from && ['rematch', 'repick', 'menu'].includes(d.v) && S.post[from] !== d.v;
    }
    return false;
  }

  function applyOne(a) {
    if (leaving) return;
    const d = a.d || {};
    switch (a.type) {
      case 'start':
        Math.random = mulberry32(d.seed);
        S.picks = d.picks.slice(); S.skins = d.skins.slice();
        startBattle();
        return;
      case 'pick':
        S.picks[d.i] = d.id; S.skins[d.i] = !!d.skin;
        if (d.i === NET.me) waitScreen('Waiting for your opponent to pick…');
        if (role === 'host' && S.picks[0] && S.picks[1]) hostAdd({ type: 'start', d: { seed: (realRandom() * 2 ** 32) >>> 0, picks: S.picks, skins: S.skins } }, 0);
        return;
      case 'rematch':
        if (role === 'host') hostAdd({ type: 'start', d: { seed: (realRandom() * 2 ** 32) >>> 0, picks: S.picks, skins: S.skins } }, 0);
        return;
      case 'repick':
        S.post = [null, null];
        Math.random = realRandom;
        S.gameNo = (S.gameNo || 0) + 1;
        S.picks = [null, null]; S.skins = [false, false]; startSelect(NET.me);
        return;
      default:
        ACTS[a.type](d);
    }
  }

  // Apply everything that is ready, in order. Never runs while a turn is resolving.
  function pump() {
    if (pumping || !NET.on) return;
    pumping = true;
    try {
      while (true) {
        if (busy()) break;
        if (applied < log.length && log[applied]) {
          const a = log[applied++];
          pending.delete(a.rid);
          applyOne(a);
          continue;
        }
        if (role === 'host' && applied === log.length && inbox.length) {
          const { r, from } = inbox.shift();
          if (!valid(r, from)) continue;
          const a = { seq: log.length, rid: r.rid, type: r.type, d: r.d };
          log.push(a);
          send('act', { acts: log.slice(-3) });   // the last few again, in case one was lost
          continue;
        }
        break;
      }
    } finally { pumping = false; }
    // guest: forget requests that no longer fit the game
    if (role === 'guest') {
      const st = stamp();
      for (const [k, r] of pending) if (r.type !== 'pick' && r.e !== st.e || r.ph !== st.ph || (st.ph !== 'select' && r.t !== st.t)) pending.delete(k);
    }
  }
  function kick() { setTimeout(pump, 0); }

  function hostAdd(r, from) {
    if (r.rid) { if (seen.has(r.rid)) return; seen.add(r.rid); } else r.rid = rid();
    inbox.push({ r, from });
    kick();
  }

  const CNT = {};
  function send(topic, data) { CNT['out_' + topic] = (CNT['out_' + topic] || 0) + 1; if (room) room.emit(topic, data).catch((e) => { if (e && e.code === 'not_permitted') { status('Your access to this game only lets you view it, so you can\'t play online. The owner needs to give you "can interact" (Contributor) access.', 'bad'); banner('Online play is blocked: view-only access.'); } }); }

  function act(type, d) {
    const r = Object.assign({ rid: rid(), type, d }, stamp());
    if (role === 'host') hostAdd(r, 0);
    else { pending.set(r.rid, r); send('req', r); }
  }

  // ------------------------------------------------------------ screens
  function waitScreen(txt) { show('online'); $('#onBody').classList.add('waiting'); status(txt); }

  async function openRoom(code, asHost, tries = 0) {
    status('Connecting…');
    const R = await getRoom();
    if (!R) { status('Can\'t connect to online play from here. Try the public site: ' + PUBLIC_URL, 'bad'); return; }
    status(asHost ? 'Creating room…' : 'Joining room ' + code.toUpperCase() + '…');
    try { room = await R.join('alteria-' + code, asHost); }
    catch (e) {
      room = null;
      const c = e && e.code;
      if (c === 'taken' && asHost && tries < 3) return openRoom(newCode(), true, tries + 1);
      if (c === 'no_host') status('No one is hosting room ' + code.toUpperCase() + ' right now. Check the code, and that your friend still has the room open.', 'bad');
      else if (c === 'no_p2p') status('This browser can\'t do online play. Try an up-to-date Chrome, Edge, Firefox or Safari.', 'bad');
      else if (c === 'network') status('Could not reach the online play server. Check your internet connection and try again.', 'bad');
      else if (c === 'not_permitted' || c === 'not_granted' || c === 'revoked') status('Your access to this game doesn\'t allow online play here. Use the public site instead: ' + PUBLIC_URL, 'bad');
      else status('Could not open the room. Try again in a moment.', 'bad');
      return;
    }
    role = asHost ? 'host' : 'guest';
    NET.on = true; NET.code = code; NET.me = asHost ? 0 : 1;
    log = []; applied = 0; inbox = []; seen.clear(); pending = new Map(); welcomed = false; otherPeer = null;
    S.mode = 'online'; S.gameNo = 0; S.picks = [null, null]; S.skins = [false, false];
    const on = (t, fn) => unsubs.push(room.on(t, (m) => { CNT['in_' + t] = (CNT['in_' + t] || 0) + 1; if (!m.sameTab) fn(m); }, () => {}));

    if (asHost) {
      on('hello', (m) => {
        const present = !otherPeer || room.peers().some(p => p.peer === otherPeer);
        if (otherPeer && otherPeer !== m.peer && present) { send('full', { to: m.data && m.data.n }); return; }
        const first = !otherPeer;
        otherPeer = m.peer;
        send('welcome', { to: m.data && m.data.n, code });
        banner('');
        if (first) { startSelect(0); }
      });
      on('req', (m) => { if (m.peer === otherPeer && m.data && typeof m.data.type === 'string') hostAdd(m.data, 1); });
      on('sync', (m) => {
        if (m.peer !== otherPeer) return;
        const have = Math.max(0, m.data && m.data.have | 0);
        const acts = []; let size = 0;
        for (let k = have; k < log.length; k++) { const s = JSON.stringify(log[k]).length; if (size + s > 3000) break; acts.push(log[k]); size += s; }
        if (acts.length) send('act', { acts });
      });
      status(`Room code: ${code.toUpperCase()} · waiting for your friend to join…`);
      $('#onCode').textContent = code.toUpperCase();
      $('#onBody').classList.add('waiting');
    } else {
      on('welcome', (m) => {
        if (!m.data || m.data.to !== nonce) return;
        if (!welcomed) { welcomed = true; otherPeer = m.peer; banner(''); startSelect(1); send('sync', { have: applied }); }
      });
      on('full', (m) => { if (m.data && m.data.to === nonce && !welcomed) status('That room already has two players.', 'bad'); });
      on('act', (m) => {
        if (otherPeer && m.peer !== otherPeer) return;
        for (const a of (m.data && m.data.acts) || []) if (a && Number.isInteger(a.seq) && a.seq >= applied && !log[a.seq]) log[a.seq] = a;
        if (log.length > applied && !log[applied]) send('sync', { have: applied });   // a gap: ask for it now
        kick();
      });
      status('Joining room ' + code.toUpperCase() + '…');
      const nonce = rid();
      const hello = () => { if (!welcomed) send('hello', { n: nonce }); };
      hello(); timers.push(setInterval(hello, 1000));
      // keep in step: ask for anything missed, resend my unconfirmed actions
      timers.push(setInterval(() => {
        if (!welcomed) return;
        send('sync', { have: applied });
        pump();
        for (const r of [...pending.values()].slice(-3)) send('req', r);
      }, 1200));
      timers.push(setTimeout(() => { if (!welcomed) status('No one is hosting room ' + code.toUpperCase() + ' right now. Check the code, and that your friend still has the room open.', 'bad'); }, 8000));
    }
    unsubs.push(room.onPeers((ch) => {
      if (!otherPeer) return;
      if (ch.left.some(p => p.peer === otherPeer)) banner(role === 'host' ? 'Your opponent disconnected. They can come back by joining code ' + code.toUpperCase() + ' again.' : 'The host left the room. Ask them to create a new room.');
      else if (ch.joined.some(p => p.peer === otherPeer)) banner('');
    }, () => {}));
  }

  // Leave after a short delay, so the last action (e.g. "went to main menu") reaches the other player.
  function leaveSoon() { leaving = true; pump(); setTimeout(() => { if (leaving) leave(); }, 1500); }
  let noticeT = null;
  function notice(txt) { banner(txt); clearTimeout(noticeT); noticeT = setTimeout(() => banner(''), 6000); }
  function leave() {
    leaving = false;
    for (const u of unsubs) try { u(); } catch (e) { }
    for (const t of timers) { clearInterval(t); clearTimeout(t); }
    unsubs = []; timers = [];
    if (room) room.leave().catch(() => {});
    room = null; role = null; NET.on = false;
    Math.random = realRandom;
    S.mode = 'pvp';
    banner('');
    $('#onBody').classList.remove('waiting');
  }

  function pickChar(id, skin) { act('pick', { i: NET.me, id, skin }); }

  const dbg = () => ({ CNT, pumping, busy: busy(), role, applied, logLen: log.length, holes: log.filter(x => !x).length, pending: pending.size, inbox: inbox.length, welcomed, phase: S.phase });
  Object.assign(NET, { act, kick, leave, leaveSoon, notice, pickChar, dbg, isHost: () => role === 'host' });

  // ------------------------------------------------------------ menu wiring
  const PUBLIC_URL = window.ALTERIA_PUBLIC_URL || 'https://alteria-xen.github.io/alteria/';
  function onlineHelp() {
    const h = $('#onHelp'); if (!h) return;
    h.innerHTML = usingP2P()
      ? 'Works on any device with a browser, no account needed. Both players open <b>' + PUBLIC_URL.replace(/^https:\/\//, '') + '</b>. Each of you picks your own character; moves stay hidden until both are locked in.'
      : 'Both players open this game from Claude (the shared link or the desktop app) and need to be signed in. No Claude account? Play at <b>' + PUBLIC_URL.replace(/^https:\/\//, '') + '</b> instead.';
  }
  $('#btOnline').onclick = () => { onlineHelp(); $('#onBody').classList.remove('waiting'); $('#onCode').textContent = ''; status(''); $('#onJoinCode').value = ''; show('online'); getRoom(); };
  $('#onCreate').onclick = () => { if (!NET.on) openRoom(newCode(), true); };
  $('#onJoin').onclick = () => {
    const c = $('#onJoinCode').value.trim().toLowerCase().replace(/[^a-z0-9]/g, '');
    if (c.length < 4) { status('Type the code your friend gave you.', 'bad'); return; }
    if (!NET.on) openRoom(c, false);
  };
  $('#onJoinCode').onkeydown = (e) => { if (e.key === 'Enter') $('#onJoin').onclick(); };
  $('#onBack').onclick = () => { if (NET.on) leave(); show('menu'); };

  // ------------------------------------------------------------ desktop app
  function drawIcon() {
    const c = document.createElement('canvas'); c.width = c.height = 256;
    const x = c.getContext('2d');
    const g = x.createLinearGradient(0, 0, 256, 256); g.addColorStop(0, '#2b3350'); g.addColorStop(1, '#12141c');
    x.fillStyle = g; x.beginPath(); x.roundRect(8, 8, 240, 240, 52); x.fill();
    x.lineWidth = 6; x.strokeStyle = '#4ea1ff'; x.stroke();
    x.save(); x.translate(128, 128);
    for (const [rot, col] of [[-0.62, '#4ea1ff'], [0.62, '#ff6b6b']]) {
      x.save(); x.rotate(rot);
      x.fillStyle = '#e9ecf2'; x.beginPath(); x.moveTo(0, -96); x.lineTo(11, -74); x.lineTo(11, 40); x.lineTo(-11, 40); x.lineTo(-11, -74); x.closePath(); x.fill();
      x.fillStyle = col; x.fillRect(-34, 40, 68, 12); x.fillRect(-7, 52, 14, 34); x.beginPath(); x.arc(0, 92, 10, 0, 7); x.fill();
      x.restore();
    }
    x.restore();
    x.fillStyle = '#ffc857'; x.font = 'bold 64px Georgia, serif'; x.textAlign = 'center'; x.textBaseline = 'middle';
    x.strokeStyle = '#12141c'; x.lineWidth = 10; x.strokeText('A', 128, 132); x.fillText('A', 128, 132);
    return c.toDataURL('image/png');
  }
  (async () => {
    const hint = $('#installHint'), b = $('#btInstall');
    const showHint = (on) => { if (hint) hint.hidden = !on; };
    showHint(!forceP2P);
    if (forceP2P) return;
    // window.claude can arrive a moment after this script runs: wait for it
    for (let k = 0; k < 60 && !(window.claude && typeof window.claude.use === 'function'); k++) await new Promise(r => setTimeout(r, 250));
    if (!window.claude || typeof window.claude.use !== 'function') { showHint(false); return; }
    let desk = null;
    try { desk = await window.claude.use('desktop'); } catch (e) { return; }
    if (!desk) return;
    if (desk.app) {   // running as the installed desktop app
      showHint(false);
      try { desk.app.dock.setIcon(drawIcon()).catch(() => {}); } catch (e) { }
      try { desk.window.setOptions({ width: 1440, height: 920, minWidth: 960, minHeight: 640, backgroundColor: '#14161c' }).catch(() => {}); } catch (e) { }
      return;
    }
    if (!desk.install) return;
    const check = async () => {
      let state = null;
      try { state = await desk.install.state(); } catch (e) { return; }
      if (state === 'available') { b.innerHTML = 'Install as desktop app<small>Its own window and icon on your computer</small>'; b.onclick = () => desk.install.request().catch(() => {}); b.hidden = false; showHint(false); }
      else if (state === 'installed' && desk.install.open) { b.innerHTML = 'Open the desktop app<small>Already installed on this computer</small>'; b.onclick = () => desk.install.open().catch(() => {}); b.hidden = false; showHint(false); }
      else if (state === 'installed') { b.hidden = true; if (hint) hint.textContent = 'The desktop app is installed on this computer: open Alteria The Game from your apps.'; showHint(true); }
      else { b.hidden = true; showHint(true); }
    };
    await check();
    let n = 0; const t = setInterval(() => { if (++n > 24) clearInterval(t); check(); }, 5000);
    document.addEventListener('visibilitychange', () => { if (!document.hidden) check(); });
  })();
})();
