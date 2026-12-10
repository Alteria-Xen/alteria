// "Phones as controllers": this screen runs the battle; each player's phone is a controller.
// The phones connect peer-to-peer (PeerJS, no accounts) to this screen by scanning a QR code
// that opens pad.html. Phones only send choices; this screen runs the game and sends each
// phone what its player needs to see (their own character and stats, moves, questions).
'use strict';

const COUCH = (() => {
  const PUBLIC_URL = window.ALTERIA_PUBLIC_URL || 'https://alteria-xen.github.io/alteria/';
  const PREFIX = (window.P2P_PREFIX || 'alteria-game-') + 'tv-';
  const CODE_CHARS = 'abcdefghjkmnpqrstuvwxyz23456789';
  const newCode = () => Array.from({ length: 5 }, () => CODE_CHARS[Math.floor(Math.random() * CODE_CHARS.length)]).join('');

  let peer = null, code = '', active = false, scr = 'lobby', pushT = null;
  const conns = [null, null], tokens = [null, null], lastSeen = [0, 0];
  const alive = (i) => isOpen(conns[i]) && Date.now() - lastSeen[i] < 7000;

  const status = (t, cls) => { const s = $('#couchStatus'); if (s) { s.textContent = t || ''; s.className = 'onstatus ' + (cls || ''); } };
  const isOpen = (c) => !!(c && c.open);

  // Phones open pad.html. On the public site (or a local server) use this same site;
  // inside Claude, send phones to the public site, which needs no sign-in.
  function padURL() {
    const local = /^https?:$/.test(location.protocol) && (/(^|\.)github\.io$/.test(location.hostname) || /^(localhost|127\.|10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.)/.test(location.hostname));
    const base = local ? new URL('pad.html', location.href).href.split('?')[0] : PUBLIC_URL + 'pad.html';
    const ph = new URLSearchParams(location.search).get('peer');
    return base + '?r=' + code + (ph ? '&peer=' + encodeURIComponent(ph) : '');
  }

  function drawQR(box, text, cell) {
    box.innerHTML = '';
    if (typeof qrcode !== 'function') { box.textContent = text; return; }
    const q = qrcode(0, 'M'); q.addData(text); q.make();
    box.innerHTML = q.createSvgTag({ cellSize: cell, margin: 2, scalable: true });
  }

  function slotsUI() {
    for (const i of [0, 1]) {
      const box = $('#slot' + i); if (!box) continue;
      const c = conns[i], pick = S.picks[i];
      let t;
      if (!isOpen(c)) t = tokens[i] ? 'Phone disconnected. Scan again to reconnect.' : 'Waiting for a phone…';
      else if (pick) t = '✓ Picked ' + ((S.skins[i] && SKINS[pick]) ? SKINS[pick].name : CARDS[pick].name);
      else t = 'Connected · picking a character…';
      box.querySelector('.ss').textContent = t;
      let kb = box.querySelector('.kick');
      if (!kb) { kb = el('button', 'kick', 'Free this seat'); kb.title = 'Disconnect this phone so another one can join'; kb.onclick = () => freeSeat(i); box.appendChild(kb); }
      kb.hidden = !(isOpen(c) || tokens[i]);
      box.classList.toggle('on', isOpen(c));
      box.classList.toggle('done', isOpen(c) && !!pick);
    }
    const mini = $('#couchMini');
    if (mini) {
      const lost = [0, 1].filter(i => !isOpen(conns[i]));
      mini.classList.toggle('on', active && scr === 'battle');
      mini.classList.toggle('alert', active && scr === 'battle' && lost.length > 0);
      const t = mini.querySelector('.mt');
      if (t) t.textContent = lost.length ? `Player ${lost.map(i => i + 1).join(' & ')}: scan to reconnect` : `Room ${code.toUpperCase()}`;
    }
  }

  function freeSeat(i) {
    const c = conns[i]; conns[i] = null; tokens[i] = null; S.picks[i] = null;
    if (c) { try { c.send({ t: 'kicked' }); } catch (e) { } setTimeout(() => { try { c.close(); } catch (e) { } }, 300); }
    slotsUI();
  }
  // Drop phones that went silent (screen locked, left the page, lost network) so they can rejoin.
  setInterval(() => {
    if (!active) return;
    for (const i of [0, 1]) if (conns[i] && !alive(i)) { try { conns[i].close(); } catch (e) { } conns[i] = null; slotsUI(); }
  }, 3000);

  function start(tries = 0) {
    stop();
    active = true; scr = 'lobby';
    S.mode = 'couch'; S.picks = [null, null]; S.skins = [false, false]; S.game = null;
    tokens[0] = tokens[1] = null;
    code = newCode();
    show('couch');
    $('#couchQR').innerHTML = '<div class="qrwait">Setting up…</div>';
    $('#couchURL').textContent = '';
    slotsUI();
    if (typeof Peer !== 'function') { status('Phone controllers need the peer-to-peer library, which didn\'t load. Open the game at ' + PUBLIC_URL, 'bad'); return; }
    status('Connecting…');
    let opened = false;
    peer = new Peer(PREFIX + code, window.P2P_OPTS || { debug: 0 });
    peer.on('open', () => {
      opened = true;
      const url = padURL();
      drawQR($('#couchQR'), url, 8);
      drawQR($('#couchMini .mq'), url, 3);
      $('#couchURL').innerHTML = `<a href="${esc(url)}" target="_blank" rel="noopener">${esc(url.replace(/^https?:\/\//, ''))}</a><div class="rc">Room code <b>${code.toUpperCase()}</b></div>`;
      status('');
    });
    peer.on('connection', attach);
    peer.on('error', (e) => {
      const t = e && e.type;
      if (t === 'unavailable-id' && tries < 3) return start(tries + 1);
      if (t === 'peer-unavailable') return;
      if (!opened) status(`Couldn't reach the phone connection server (${t || 'error'}). Check your internet connection${window.claude ? ', or open the game at ' + PUBLIC_URL : ''}.`, 'bad');
    });
    peer.on('disconnected', () => { if (active && peer && !peer.destroyed) try { peer.reconnect(); } catch (e) { } });
  }

  function stop() {
    active = false;
    for (const i of [0, 1]) { try { conns[i] && conns[i].close(); } catch (e) { } conns[i] = null; }
    if (peer) try { peer.destroy(); } catch (e) { }
    peer = null;
    if (S.mode === 'couch') S.mode = 'pvp';
    const mini = $('#couchMini'); if (mini) mini.classList.remove('on', 'alert');
  }

  function attach(conn) {
    conn.on('data', (m) => { try { handle(conn, m); } catch (e) { console.error(e); } });
    conn.on('close', () => {
      for (const i of [0, 1]) if (conns[i] === conn) conns[i] = null;
      slotsUI();
    });
    conn.on('error', () => {});
  }

  function handle(conn, m) {
    if (!m || typeof m !== 'object' || !active) return;
    if (m.t === 'join') {
      const tok = typeof m.token === 'string' ? m.token.slice(0, 40) : '';
      let s = [0, 1].find(i => tok && tokens[i] === tok);
      if (s === undefined) s = [0, 1].find(i => !tokens[i]);
      if (s === undefined) s = [0, 1].find(i => !alive(i));   // take over a lost or silent phone's seat
      if (s === undefined) { conn.send({ t: 'full' }); setTimeout(() => conn.close(), 500); return; }
      if (conns[s] && conns[s] !== conn) try { conns[s].close(); } catch (e) { }
      conns[s] = conn; tokens[s] = tok || ('t' + Math.random().toString(36).slice(2));
      conn.slot = s; lastSeen[s] = Date.now();
      conn.send({ t: 'hello', slot: s, token: tokens[s], code });
      slotsUI(); push(true);
      return;
    }
    if (conn.slot !== undefined && conns[conn.slot] === conn) lastSeen[conn.slot] = Date.now();
    if (m.t === 'cmd' && conn.slot !== undefined && conns[conn.slot] === conn) command(conn.slot, m);
  }

  function command(i, c) {
    const inBattle = scr === 'battle' && S.game;
    const P = inBattle ? players() : null;
    switch (c.c) {
      case 'pick':
        if (scr !== 'lobby' || !PICKABLE.includes(c.id)) break;
        S.picks[i] = c.id; S.skins[i] = !!c.skin && !!SKINS[c.id];
        slotsUI();
        if (S.picks[0] && S.picks[1]) { scr = 'battle'; slotsUI(); startBattle(); }
        break;
      case 'unpick':
        if (scr === 'lobby') { S.picks[i] = null; slotsUI(); }
        break;
      case 'lock':
        if (inBattle && S.phase === 'input' && S.locked[i] === null && !S.predStep[i] && P[i].moves().includes(c.m)) lockMove(i, c.m);
        break;
      case 'pred':
        if (inBattle && S.phase === 'input' && S.predStep[i] && (c.g === null || ['R', 'P', 'S', 'B'].includes(c.g))) lockPrediction(i, c.g);
        break;
      case 'abil':
        if (inBattle && S.phase === 'input' && S.locked[i] === null && optional(P[i], i).some(x => x.id === c.id)) act('abil', { i, id: c.id });
        break;
      case 'choice':
        if (inBattle && S.phase === 'choices' && required(P[i], i).some(x => x.id === c.id)) act('choice', { i, id: c.id });
        break;
      case 'cont':
        if (inBattle && S.phase === 'choices' && !S.cready[i]) act('cont', { i });
        break;
      case 'ans': {
        if (!inBattle || S.phase !== 'ask' || !S.asking) break;
        const A = askInfo();
        if (A.i !== i) break;
        const okv = A.kind === 'yesno' ? (c.v === true || c.v === false) : A.options.some(o => o.v === c.v);
        if (okv) act('ans', { v: c.v });
        break;
      }
      case 'free':
        if (inBattle && S.phase === 'freehit') act('free', {});
        break;
      case 'next':
        if (inBattle && S.phase === 'reveal' && !S.nready[i]) act('next', { i });
        break;
      case 'rematch':
        if (inBattle && S.phase === 'over') act('rematch', {});
        break;
      case 'repick':
        if (inBattle && S.phase === 'over') act('repick', {});
        break;
    }
    push();
  }

  function lobby() {
    if (!active) return start();
    scr = 'lobby'; S.picks = [null, null]; S.skins = [false, false];
    show('couch'); slotsUI(); push(true);
  }

  // ------------------------------------------------------------ state sent to each phone
  function sideData(p) {
    return { name: p.NAME, cardId: p.cardId, skin: !!(p.skin && !p.borrowed), hp: Math.max(0, p.hp), maxhp: p.maxhp, armor: p.armor || 0, chips: sideChips(p), info: p.info() };
  }
  function movesData(p, i) {
    const avail = new Set(p.moves()), shown = [...avail];
    for (const m of ['R', 'P', 'S', 'B']) if (!avail.has(m) && !(p instanceof Hantengu && p.ab() && m !== 'B') && !(m === 'B' && (p.speed || p.noblock)) && !(p instanceof WiiFit && m === 'B' && avail.has('BR'))) shown.push(m);
    return shown.map(m => ({ m, on: avail.has(m), icon: moveIcon(p, m), name: moveName(p, m), dmg: m === 'B' || (m.length === 2 && m[0] === 'B') || m === 'C' ? '' : p.hands(m).map(h => p.atk(h)).join(' + ') }));
  }
  function stateFor(i) {
    const base = { t: 'state', slot: i, code, scr, picks: S.picks.slice(), skins: S.skins.slice() };
    if (scr !== 'battle' || !S.game) return base;
    const g = S.game, P = players(), me = P[i], op = P[1 - i];
    const d = Object.assign(base, { phase: S.phase, turn: g.turn, me: sideData(me), opp: sideData(op), oppSlot: 1 - i });
    if (S.phase === 'input' || S.phase === 'choices') {
      d.moves = movesData(me, i);
      d.locked = S.locked[i] !== null && !S.predStep[i];
      d.lockedMove = S.locked[i] !== null && S.locked[i] !== 'AI' ? [moveIcon(me, S.locked[i]), moveName(me, S.locked[i])] : null;
      d.oppLocked = S.locked[1 - i] !== null && !S.predStep[1 - i];
      d.predStep = !!S.predStep[i];
      d.abil = optional(me, i).map(c => ({ id: c.id, label: c.label, desc: c.desc || '' }));
      d.canAbil = S.phase === 'input' && S.locked[i] === null && !S.predStep[i];
    }
    if (S.phase === 'choices') { d.required = required(me, i).map(c => ({ id: c.id, label: c.label, desc: c.desc || '' })); d.cready = !!S.cready[i]; d.oppChoosing = required(op, 1 - i).length > 0; }
    if (S.phase === 'ask' && S.asking) { const A = askInfo(); if (A.i === i) d.ask = A; else d.askOther = true; }
    if (S.phase === 'freehit') { d.vuln = g.a.vulnerable ? 0 : 1; }
    if (S.phase === 'reveal' || S.phase === 'over' || S.phase === 'resolving') {
      if (S.revealMoves) d.reveal = [S.revealMoves[i], S.revealMoves[1 - i]];
      d.lines = g.logs.slice(S.turnLogStart).filter(l => l.kind !== 'turn' && l.kind !== 'rev' && l.kind !== 'roll').slice(0, 14).map(l => l.s);
      d.nready = !!S.nready[i];
    }
    if (S.phase === 'over') d.result = S.result === 0.5 ? 'draw' : ((S.result === 1) === (i === 0) ? 'win' : 'lose');
    return d;
  }
  function sendAll() {
    pushT = null;
    for (const i of [0, 1]) if (isOpen(conns[i])) try { conns[i].send(stateFor(i)); } catch (e) { console.error(e); }
  }
  function push(now) {
    if (!active) return;
    if (now) { if (pushT) clearTimeout(pushT); sendAll(); return; }
    if (!pushT) pushT = setTimeout(sendAll, 40);
  }
  // keep phones fresh (HP animations, statuses that change outside render())
  setInterval(() => { if (active && scr === 'battle') push(); }, 2000);

  // ------------------------------------------------------------ menu wiring
  $('#btCouch').onclick = () => start();
  $('#couchBack').onclick = () => { stop(); show('menu'); };

  return { start, stop, lobby, push, code: () => code, active: () => active };
})();
