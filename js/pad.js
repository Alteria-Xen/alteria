// Phone controller for "Phones as controllers" mode. Connects to the main screen
// (index.html) peer-to-peer, lets this player pick a character and moves, and shows
// their own character and stats. The battle itself runs on the main screen.
'use strict';
(function () {
  const PREFIX = window.P2P_PREFIX + 'tv-';
  const $ = (s) => document.querySelector(s);
  const el = (tag, cls, html) => { const e = document.createElement(tag); if (cls) e.className = cls; if (html !== undefined) e.innerHTML = html; return e; };
  const esc = (s) => String(s).replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
  const GROUPS = ['Standard', 'Power', 'Technical', 'Speed'];
  const PICKABLE = Object.keys(CARDS).filter(k => !CARDS[k].form && !CARDS[k].hidden).sort((a, b) => CARDS[a].name.localeCompare(CARDS[b].name));
  const ELEM_ICON = { Fire: '🔥', Water: '💧', Poison: '☠️', Lightning: '⚡', Ice: '❄️', Dark: '🌑', Holy: '✨', Multi: '🌈', 'Ice/Poison': '❄️' };

  const params = new URLSearchParams(location.search);
  const P2P_OPTS = window.P2P_OPTS;
  let code = (params.get('r') || '').toLowerCase().replace(/[^a-z0-9]/g, '');
  let peer = null, conn = null, slot = null, st = null, retryT = null, everConnected = false, fullStop = false;
  const tokKey = () => 'alteria-pad-' + code;

  function view(id) { for (const v of document.querySelectorAll('.view')) v.classList.toggle('on', v.id === id); }
  function vibrate(ms) { try { navigator.vibrate && navigator.vibrate(ms); } catch (e) { } }

  // ------------------------------------------------------------ card pictures
  function cardImg(id, skin) {
    const c = CARDS[id] || {}, alt = skin && SKINS[id];
    const img = alt ? alt.img : c.img;
    if (img) { const i = el('img', 'cimg'); i.src = `img/${img}.jpg`; i.alt = alt ? alt.name : c.name || ''; i.loading = 'lazy'; return i; }
    const g = el('div', 'cimg gen');
    g.innerHTML = `<div class="gname">${esc(c.name || id)}</div><div class="gcls">${esc(c.cls || '')}</div><div class="gstats">❤ ${c.hp ?? '—'} · ✊${c.R ?? '—'} ✋${c.P ?? '—'} ✌️${c.S ?? '—'}</div>`;
    return g;
  }
  const cardName = (id, skin) => (skin && SKINS[id] ? SKINS[id].name : (CARDS[id] || {}).name || id);
  function zoom(id, skin) { const z = $('#pzoom'); z.innerHTML = ''; z.appendChild(cardImg(id, skin)); z.classList.add('on'); }
  $('#pzoom').onclick = () => $('#pzoom').classList.remove('on');

  // ------------------------------------------------------------ connection
  function send(m) { if (conn && conn.open) try { conn.send(m); } catch (e) { } }
  function cmd(c, extra) { vibrate(15); send(Object.assign({ t: 'cmd', c }, extra || {})); }

  function askCode(msg) {
    view('vConnect');
    $('#connMsg').textContent = msg || '';
    $('#codeForm').hidden = false;
    $('#codeIn').value = code.toUpperCase();
  }
  $('#codeForm').onsubmit = (e) => {
    e.preventDefault();
    const c = $('#codeIn').value.trim().toLowerCase().replace(/[^a-z0-9]/g, '');
    if (c.length < 4) return;
    code = c; params.set('r', c); history.replaceState(null, '', '?' + params);
    $('#codeForm').hidden = true; fullStop = false; connect();
  };

  function connect(keepMsg) {
    clearTimeout(retryT);
    if (!code) return askCode('Scan the QR code on the game screen, or type its room code.');
    if (typeof Peer !== 'function') { $('#connMsg').textContent = 'This browser can\'t connect. Try an up-to-date Chrome or Safari.'; return; }
    view('vConnect');
    if (!keepMsg) $('#connMsg').textContent = everConnected ? 'Connection lost. Reconnecting…' : 'Connecting to the game screen…';
    const startPeer = () => {
      if (peer && !peer.destroyed && peer.open) return Promise.resolve();
      if (peer) try { peer.destroy(); } catch (e) { }
      return new Promise((res, rej) => {
        peer = new Peer(P2P_OPTS);
        peer.on('open', res);
        peer.on('error', (e) => {
          if (e && e.type === 'peer-unavailable') { if (!everConnected) return askCode('No game screen is using room ' + code.toUpperCase() + '. Check the code on the screen.'); }
          rej(e);
          retry();
        });
        peer.on('disconnected', () => { try { peer.reconnect(); } catch (e) { } });
      });
    };
    startPeer().then(() => {
      const c = peer.connect(PREFIX + code, { reliable: true });
      conn = c;
      clearTimeout(openT);
      openT = setTimeout(() => {   // the direct link to the game screen never opened
        if (c.open || conn !== c) return;
        slowTries++;
        $('#connMsg').innerHTML = 'Still trying to reach the game screen…<div class="hint">If this keeps happening: connect this phone to the <b>same Wi-Fi</b> as the game screen, and open the link in <b>Chrome or Safari</b> (not inside the camera or another app).</div>';
        conn = null; try { c.close(); } catch (e) { }
        retry(true);
      }, 12000);
      c.on('open', () => {
        clearTimeout(openT);
        let token = ''; try { token = sessionStorage.getItem(tokKey()) || ''; } catch (e) { }
        c.send({ t: 'join', token });
      });
      c.on('data', onData);
      c.on('close', () => { if (conn === c) { conn = null; if (!fullStop) retry(); } });
      c.on('error', () => {});
    }).catch(() => { $('#connMsg').innerHTML = 'Can\'t reach the connection server. Check this phone\'s internet connection. Retrying…'; });
  }
  let openT = null, slowTries = 0;
  setInterval(() => send({ t: 'ping' }), 2500);
  function retry(keepMsg) { clearTimeout(retryT); if (fullStop) return; retryT = setTimeout(() => connect(keepMsg), keepMsg ? 3000 : 1500); if (everConnected && !keepMsg) { view('vConnect'); $('#connMsg').textContent = 'Connection lost. Reconnecting…'; } }
  document.addEventListener('visibilitychange', () => { if (!document.hidden && !(conn && conn.open) && !fullStop) connect(); });

  function onData(m) {
    if (!m || typeof m !== 'object') return;
    if (m.t === 'kicked') { fullStop = true; try { sessionStorage.removeItem(tokKey()); } catch (e) { } view('vConnect'); $('#connMsg').innerHTML = 'The game screen freed your seat. <a href="">Tap here to join again</a>.'; return; }
    if (m.t === 'full') { view('vConnect'); retry(true); $('#connMsg').innerHTML = 'This game already has two players. Waiting for a seat… If one of them is a phone that isn\'t playing, tap <b>Free this seat</b> on the game screen.'; return; }
    if (m.t === 'hello') {
      slot = m.slot; everConnected = true;
      try { sessionStorage.setItem(tokKey(), m.token); } catch (e) { }
      document.body.className = 'p' + (slot + 1);
      $('#pwho').textContent = `Player ${slot + 1}`;
      vibrate([30, 40, 30]);
      return;
    }
    if (m.t === 'state') { const prev = st; st = m; render(prev); }
  }

  // ------------------------------------------------------------ character select
  let gridBuilt = false;
  function buildGrid() {
    const q = $('#pSearch').value.trim().toLowerCase();
    const g = $('#pGrid'); g.innerHTML = '';
    const classes = [...GROUPS, ...new Set(PICKABLE.map(id => CARDS[id].cls).filter(c => !GROUPS.includes(c)))];
    for (const cls of classes) {
      const ids = PICKABLE.filter(id => CARDS[id].cls === cls && (!q || CARDS[id].name.toLowerCase().includes(q) || (SKINS[id] && SKINS[id].name.toLowerCase().includes(q))));
      if (!ids.length) continue;
      g.appendChild(el('div', 'ghead ' + cls.toLowerCase(), esc(cls)));
      const row = el('div', 'grow');
      for (const id of ids) {
        const t = el('button', 'ptile');
        t.appendChild(cardImg(id, false));
        const e = CARDS[id].elem;
        if (e && ELEM_ICON[e]) t.appendChild(el('span', 'pelem', ELEM_ICON[e]));
        t.appendChild(el('span', 'pnm', esc(CARDS[id].name)));
        t.onclick = () => openCard(id, false);
        row.appendChild(t);
      }
      g.appendChild(row);
    }
    gridBuilt = true;
  }
  $('#pSearch').oninput = buildGrid;

  function openCard(id, skin) {
    const b = $('#sheetBody'); b.innerHTML = '';
    const c = CARDS[id], alt = SKINS[id];
    b.appendChild(el('h3', '', esc(cardName(id, skin))));
    if (alt) {
      const r = el('div', 'skinrow');
      const b1 = el('button', 'pbtn small' + (skin ? '' : ' on'), 'Standard art'), b2 = el('button', 'pbtn small' + (skin ? ' on' : ''), 'Alt: ' + esc(alt.name));
      b1.onclick = () => openCard(id, false); b2.onclick = () => openCard(id, true);
      r.append(b1, b2); b.appendChild(r);
    }
    const im = cardImg(id, skin); im.classList.add('big'); b.appendChild(im);
    const stats = [`${esc(c.cls)}${c.elem ? ' · ' + esc(c.elem) : ''}`, `❤ ${c.hp ?? '—'}${c.armor ? ` 🛡 ${c.armor}` : ''}`, `✊ ${c.R ?? '—'} ✋ ${c.P ?? '—'} ✌️ ${c.S ?? '—'}`];
    b.appendChild(el('div', 'pstats', stats.join(' &nbsp;·&nbsp; ')));
    b.appendChild(el('p', 'ptext', esc(c.text || '')));
    const row = el('div', 'sheetbtns');
    const back = el('button', 'pbtn', 'Back'); back.onclick = closeSheet;
    const pick = el('button', 'pbtn primary', 'Pick ' + esc(cardName(id, skin)));
    pick.onclick = () => { closeSheet(); cmd('pick', { id, skin: !!(skin && alt) }); };
    row.append(back, pick); b.appendChild(row);
    $('#sheet').classList.add('on'); b.scrollTop = 0;
  }
  function closeSheet() { $('#sheet').classList.remove('on'); }
  $('#sheet').onclick = (e) => { if (e.target.id === 'sheet') closeSheet(); };
  $('#btUnpick').onclick = () => cmd('unpick');

  // ------------------------------------------------------------ battle
  function hpBar(s) {
    const pct = Math.max(0, Math.min(1, s.hp / s.maxhp));
    return `<div class="hpbar"><div class="fill ${pct < .3 ? 'low' : pct < .6 ? 'mid' : ''}" style="width:${pct * 100}%"></div><div class="txt">${s.hp} / ${s.maxhp} HP${s.armor ? ` · 🛡 ${s.armor}` : ''}</div></div>`;
  }
  function chips(s) { return `<div class="chips">${s.chips.map(c => `<span class="chip ${esc(c.cls)}">${c.html}</span>`).join('')}</div>`; }

  function render(prev) {
    if (slot === null || !st) return;
    if (st.scr === 'lobby') {
      $('#pturn').textContent = '';
      const mine = st.picks[slot];
      if (!mine) { if (!gridBuilt) buildGrid(); view('vSelect'); return; }
      const wc = $('#waitCard'); wc.innerHTML = ''; wc.appendChild(cardImg(mine, st.skins[slot]));
      $('#waitMsg').innerHTML = `<b>${esc(cardName(mine, st.skins[slot]))}</b><br>${st.picks[1 - slot] ? 'Starting…' : `Waiting for Player ${2 - slot} to pick…`}`;
      view('vWait'); closeSheet();
      return;
    }
    closeSheet();
    view('vBattle');
    $('#pturn').textContent = st.turn ? 'Turn ' + st.turn : '';
    // opponent: compact
    const o = st.opp;
    $('#opp').innerHTML = `<div class="ohead"><span class="otag">P${st.oppSlot + 1}</span> <b>${esc(o.name)}</b></div>${hpBar(o)}${chips(o)}`;
    const ot = el('div', 'othumb'); ot.appendChild(cardImg(o.cardId, o.skin)); ot.onclick = () => zoom(o.cardId, o.skin); $('#opp').prepend(ot);
    // me
    const m = st.me, me = $('#me'); me.innerHTML = '';
    const th = el('div', 'mthumb'); th.appendChild(cardImg(m.cardId, m.skin)); th.onclick = () => zoom(m.cardId, m.skin);
    const col = el('div', 'mcol', `<div class="mname">${esc(m.name)}</div>${hpBar(m)}${chips(m)}`);
    me.append(th, col);
    $('#meMore').innerHTML = (m.info.length ? `<div class="minfo">${m.info.map(esc).join(' · ')}</div>` : '') + `<p class="ptext">${esc((CARDS[m.cardId] || {}).text || '')}</p>`;
    // HP change buzz
    if (prev && prev.me && prev.scr === 'battle' && m.hp < prev.me.hp) { vibrate(120); me.classList.remove('hit'); void me.offsetWidth; me.classList.add('hit'); }

    const a = $('#act'); a.innerHTML = '';
    const ph = st.phase;
    const h = (t) => a.appendChild(el('h3', '', t));
    const note = (t) => a.appendChild(el('div', 'pnote', t));
    const btn = (label, cls, fn, disabled) => { const b = el('button', 'pbtn ' + (cls || ''), label); b.onclick = fn; b.disabled = !!disabled; a.appendChild(b); return b; };

    if (ph === 'ask') {
      if (st.ask) {
        const A = st.ask; vibrate(60);
        h('Your call');
        note(esc(A.msg));
        if (A.kind === 'yesno') { btn(esc(A.yes), 'primary big', () => cmd('ans', { v: true })); btn(esc(A.no), 'big', () => cmd('ans', { v: false })); }
        else for (const op of A.options) btn(esc(op.label), A.kind === 'freehit' ? 'primary big' : 'big', () => cmd('ans', { v: op.v }));
      } else { h('Wait…'); note('Your opponent is deciding. Watch the main screen.'); }
      return;
    }
    if (ph === 'choices') {
      if (st.required && st.required.length) {
        h('Start of turn: choose');
        note('This choice is public. If you continue without picking, the strongest option is chosen.');
        for (const c of st.required) btn(`${esc(c.label)}${c.desc ? `<small>${esc(c.desc)}</small>` : ''}`, 'big', () => cmd('choice', { id: c.id }));
      } else { h('Start of turn'); note(st.oppChoosing ? 'Your opponent is making a start-of-turn choice.' : ''); }
      if (st.cready) note('Waiting for the other player…');
      else btn('Continue to moves', 'primary', () => cmd('cont'));
      return;
    }
    if (ph === 'freehit') {
      h(st.vuln === slot ? 'You are defenceless this turn' : 'Your opponent is defenceless');
      note('A free hit is coming. Either player can resolve it.');
      btn('Resolve free hit', 'primary big', () => cmd('free'));
      return;
    }
    if (ph === 'input') {
      if (st.predStep) {
        h('Compass Needle: predict their move');
        const g = el('div', 'movegrid');
        for (const [k, lab, ic] of [['R', 'Rock', '✊'], ['P', 'Paper', '✋'], ['S', 'Scissors', '✌️'], ['B', 'Block', '🛡️']]) {
          const b = el('button', 'mvbtn', `<span class="ic">${ic}</span><span class="nm">${lab}</span>`); b.onclick = () => cmd('pred', { g: k }); g.appendChild(b);
        }
        a.appendChild(g);
        btn('No prediction', '', () => cmd('pred', { g: null }));
        return;
      }
      if (st.locked) {
        a.appendChild(el('div', 'lockedbox', `<div class="lk">${st.lockedMove ? st.lockedMove[0] : '✔'}</div><div>Locked in${st.lockedMove ? ': <b>' + esc(st.lockedMove[1]) + '</b>' : ''}</div><div class="pnote">${st.oppLocked ? 'Both locked. Watch the main screen!' : 'Waiting for your opponent…'}</div>`));
        return;
      }
      h('Pick your move');
      note(st.oppLocked ? 'Your opponent has locked in.' : 'Your opponent is choosing.');
      const g = el('div', 'movegrid');
      for (const mv of st.moves) {
        const b = el('button', 'mvbtn' + (mv.on ? '' : ' off'), `<span class="ic">${mv.icon}</span><span class="nm">${esc(mv.name)}</span>${mv.dmg ? `<span class="dm">${esc(mv.dmg)}</span>` : ''}`);
        b.disabled = !mv.on;
        if (mv.on) b.onclick = () => { for (const x of g.querySelectorAll('button')) x.disabled = true; cmd('lock', { m: mv.m }); };
        g.appendChild(b);
      }
      a.appendChild(g);
      if (st.abil && st.abil.length) {
        const box = el('div', 'abil', '<div class="abilh">Abilities this turn <small>(public, use before locking in)</small></div>');
        for (const c of st.abil) { const b = el('button', 'pbtn', `${esc(c.label)}${c.desc ? `<small>${esc(c.desc)}</small>` : ''}`); b.disabled = !st.canAbil; b.onclick = () => cmd('abil', { id: c.id }); box.appendChild(b); }
        a.appendChild(box);
      }
      return;
    }
    if (ph === 'resolving') {
      if (st.reveal) a.appendChild(el('div', 'prev', `<div><div class="hand">${st.reveal[0][0]}</div><small>You</small></div><div class="vs">VS</div><div><div class="hand">${st.reveal[1][0]}</div><small>Them</small></div>`));
      h('Resolving…'); note('Watch the main screen.');
      return;
    }
    if (ph === 'reveal' || ph === 'over') {
      if (st.reveal) a.appendChild(el('div', 'prev', `<div><div class="hand">${st.reveal[0][0]}</div><small>${esc(st.reveal[0][1])}</small></div><div class="vs">VS</div><div><div class="hand">${st.reveal[1][0]}</div><small>${esc(st.reveal[1][1])}</small></div>`));
      if (st.lines && st.lines.length) a.appendChild(el('div', 'plog', st.lines.map(esc).join('<br>')));
      if (ph === 'over') {
        a.appendChild(el('div', 'result ' + st.result, st.result === 'win' ? 'You win!' : st.result === 'lose' ? 'You lose' : 'Draw!'));
        if (!prev || prev.phase !== 'over') vibrate(st.result === 'win' ? [80, 60, 80, 60, 200] : 300);
        btn('Rematch', 'primary', () => cmd('rematch'));
        btn('New characters', '', () => cmd('repick'));
        return;
      }
      if (st.nready) note('Waiting for the other player…');
      else btn('Next turn', 'primary big', () => cmd('next'));
      return;
    }
  }

  connect();
})();
