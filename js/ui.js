// Screens: menu -> character select -> battle.
'use strict';

const $ = (s) => document.querySelector(s);
const el = (tag, cls, html) => { const e = document.createElement(tag); if (cls) e.className = cls; if (html !== undefined) e.innerHTML = html; return e; };
const esc = (s) => String(s).replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));

// Where this version simplifies or automates a card's rules.
const NOTES = {
  akaza: 'Compass Needle: after locking your move, you lock a secret prediction too (or skip it).',
  alatreon: 'Elemental Shift is offered at the start of a turn (cooldown 2). Starts as Poison.',
  beheaded: 'Stem cells and Cursed Sword are offered on turn 1; you can buy or change weapons at the start of any turn you can afford one. The shop is on your panel. Magic Missiles\' Corrupted Power and Tombstone\'s Parry healing are not in yet. Wave of Denial is offered when a hit is about to land.',
  nyxara: 'Ice: Frost is applied automatically. Each of Rock, Paper and Scissors can apply it once per game when it hits.',
  selynis: 'Obliterate shows up as a button at the start of a turn once the opponent has both Poison and Frost.',
  erza: 'Requip is offered at the start of the turn after you block (or after a draw in Clear Heart).',
  frey_sword: 'Weapon Swap is on your panel at the start of a turn (cooldown 2). Leaving the Shield lets you keep Fortitude or take block cooldown -1.',
  hantengu: 'Pick both hands as one key. Menacing Aura is split in steps of 10.',
  kirby: 'A copied ability keeps Kirby\'s own card and stats; copied transformations (Super Saiyan, weapon shops…) don\'t work.',
  megaman: 'Single-match mode: 3 random abilities, toggled from your panel. Transforming characters are left out of the pool.',
  malygos: 'Upgrades are bought at the start of a turn. "2x" is read as 5 damage per 2 crystals. The self-Holy upgrade is left out.',
  alfaune: 'Curse and Strangle targets are picked at the start of the next turn.',
  diabolos: "Demon's Favor is offered at the start of the turn after a successful block.",
  lucy: 'Spirit summon is offered on turn 1, after both characters are known.',
  darkrai: 'Nightmare triggers automatically when ready.',
  hunter: 'Partbreaker and phials are tracked automatically.',
  wiifit: 'Deep Breathing shows up as "Block + Rock/Paper/Scissors" moves.',
  osiris: 'Counter is its own move key.',
  toga: 'Transforming is automatic. Once copied, Toga uses the opponent\'s card art, stats, block and abilities; her own HP carries over plus 20 temporary HP. If the copied card transforms (e.g. Goku), Toga follows.',
  khion: 'Ice: Frost is applied automatically (see Nyxara). Becoming Red Khion is offered once you have 7 Ice; it clears the opponent\'s Frost so Red Khion can apply it again.',
  tracer: 'Recall rolls back stat steals, curses, disabled attacks, Frost and ability effects such as Lara\'s Flame Arrow that were placed on you in the last 3 turns.',
  zenitsu: 'Falling asleep is offered at the start of a turn once damage is stored.',
};
const SPEED_NOTE = 'Every time an attack would hit you, you choose whether to dodge (or spend a guaranteed dodge). Dodges are only offered against attacks, not ability or status damage.';

const P1KEYS = { R: 'a', P: 's', S: 'd', B: 'f', extra: ['1', '2', '3', '4', '5', '6'] };
const P2KEYS = { R: 'j', P: 'k', S: 'l', B: ';', extra: ['7', '8', '9', '0', '-', '='] };

// NET is filled in by net.js; online = two devices, each controls one side (NET.me).
const NET = { on: false, me: 0 };
const vsAI = () => S.mode === 'ai' || S.mode === 'aieasy';
const canControl = (i) => NET.on ? i === NET.me : S.mode === 'couch' ? false : !isAI(i);
const couch = () => S.mode === 'couch';
const keysFor = (i) => NET.on || i === 0 ? P1KEYS : P2KEYS;
const S = { mode: 'pvp', cready: [false, false], nready: [false, false], picks: [null, null], skins: [false, false], selSkin: false, selecting: 0, sel: null, game: null, phase: null, locked: [null, null], preds: [undefined, undefined], predStep: [false, false], turnLogStart: 0, result: null };

// skin: true = show the alternate art (SKINS in skins.js) when the card has one
function cardVisual(id, cls = 'thumb', skin = false) {
  const c = CARDS[id], alt = skin && SKINS[id];
  const img = alt ? alt.img : c.img;
  if (img) { const i = el('img', cls); i.src = `img/${img}.jpg`; i.alt = alt ? alt.name : c.name; if (cls === 'thumb') i.loading = 'lazy'; i.onclick = (e) => { if (cls !== 'thumb') { e.stopPropagation(); zoom(id, skin); } }; return i; }
  const g = el('div', 'gen ' + cls);
  const blk = c.block === null || c.block === undefined ? (c.dodge ? dodgeText(c.dodge) : 'No block') : c.blockUses ? `${c.blockUses} block` : `Block CD ${c.block}`;
  g.innerHTML = `<div class="gname">${esc(c.name)}</div><div class="gcls">${esc(c.cls)}${c.elem ? ' · ' + esc(c.elem) : ''}</div>
    <div class="gstats"><span>❤ ${c.hp ?? '—'}</span>${c.armor ? `<span>🛡 ${c.armor}</span>` : ''}</div>
    <div class="gstats"><span>✊${c.R ?? '—'}</span><span>✋${c.P ?? '—'}</span><span>✌️${c.S ?? '—'}</span></div>
    <div class="gcls">${esc(blk)}</div><div class="gtext">${esc(c.text)}</div>`;
  if (cls !== 'thumb') g.onclick = (e) => { e.stopPropagation(); zoom(id); };
  return g;
}
function dodgeText(d) { return d.chance !== undefined ? `Dodge ${Math.round(d.chance * 100)}%` : d.count !== undefined ? `${d.count} guaranteed dodges` : `Guaranteed dodge, CD ${d.cd}`; }
function zoom(id, skin = false) { const z = $('#zoom'); z.innerHTML = ''; z.appendChild(cardVisual(id, 'bigcard', skin)); z.classList.add('on'); }
$('#zoom').onclick = () => $('#zoom').classList.remove('on');

function show(id) {
  for (const s of document.querySelectorAll('.screen')) s.classList.toggle('on', s.id === id);
  if (typeof FX !== 'undefined') FX.setMode(id === 'battle' ? 'battle' : id === 'select' ? 'select' : 'menu');
}
$('#btRules').onclick = () => show('rules');
$('#rulesBack').onclick = () => show('menu');
for (const a of document.querySelectorAll('.rulesnav a')) a.onclick = (e) => { e.preventDefault(); const t = document.querySelector(a.getAttribute('href')); if (t) t.scrollIntoView({ behavior: 'smooth', block: 'start' }); };
const ELEM_ICON = { Fire: '🔥', Water: '💧', Poison: '☠️', Lightning: '⚡', Ice: '❄️', Dark: '🌑', Holy: '✨', Multi: '🌈', 'Ice/Poison': '❄️' };
const STATUS_ICON = { burn: '🔥', poison: '☠️', para: '⚡', holy: '✨', blacken: '🌑', negated: '🚫', soak: '💧' };
const GROUPS = [['Standard', 'standard'], ['Power', 'power'], ['Technical', 'technical'], ['Speed', 'speed']];

// ---------------------------------------------------------------- menu
for (const b of document.querySelectorAll('#menu [data-mode]')) b.onclick = () => { S.mode = b.dataset.mode; S.picks = [null, null]; startSelect(0); };

// ---------------------------------------------------------------- select
const PICKABLE = Object.keys(CARDS).filter(k => !CARDS[k].form && !CARDS[k].hidden).sort((a, b) => CARDS[a].name.localeCompare(CARDS[b].name));
const FORMS = {
  asta: ['asta_demon'], beheaded: ['beheaded_shop', 'beheaded_cs', 'beheaded_ls', 'beheaded_tr', 'beheaded_as', 'beheaded_mm', 'beheaded_ts', 'beheaded_is'],
  erza: ['erza_wheel', 'erza_ataraxia', 'erza_clearheart'], frey_sword: ['frey_shield', 'frey_whip'], goku: ['goku_ssj'],
  lucy: ['lucy_aquarius', 'lucy_aries', 'lucy_cancer', 'lucy_loke', 'lucy_taurus'], magala: ['magala_frenzied', 'magala_chaotic', 'magala_shagaru'],
  khion: ['khion_red'], grezhul: ['grezhul_skel', 'grezhul_demon'], malygos: ['malygos_list'],
};
function startSelect(who) {
  S.selecting = who; S.sel = null;
  const ai = vsAI() && who === 1;
  $('#selTitle').innerHTML = NET.on ? '<span class="who1">Pick your character</span>' : ai ? '<span class="who2">Pick the AI\'s character</span>' : `<span class="who${who + 1}">Player ${who + 1}</span>: pick a character`;
  $('#selPick').disabled = true;
  $('#detail').innerHTML = '<div class="info">Click a card to see it. Double-click to pick.</div>';
  renderGrid();
  show('select');
}
function renderGrid() {
  const q = $('#selSearch').value.trim().toLowerCase();
  const g = $('#grid'); g.innerHTML = ''; g.classList.add('grouped');
  const known = new Set(GROUPS.map(x => x[0]));
  const groups = [...GROUPS, ...[...new Set(PICKABLE.map(id => CARDS[id].cls))].filter(c => !known.has(c)).map(c => [c, 'other'])];
  for (const [cls, key] of groups) {
    const ids = PICKABLE.filter(id => CARDS[id].cls === cls).filter(id => {
      const altName = SKINS[id] ? SKINS[id].name : '';
      return !q || CARDS[id].name.toLowerCase().includes(q) || altName.toLowerCase().includes(q);
    });
    if (!ids.length) continue;
    const box = el('div', 'group ' + key);
    box.appendChild(el('div', 'grouphead', `<span class="grouph ${key}">${esc(cls)}</span><span class="cnt">${ids.length} character${ids.length === 1 ? '' : 's'}</span>`));
    const grid = el('div', 'groupgrid');
    for (const id of ids) {
      const altName = SKINS[id] ? SKINS[id].name : '';
      const t = el('div', 'tile');
      if (S.picks[0] === id) t.classList.add('p1pick');
      if (S.picks[1] === id) t.classList.add('p2pick');
      if (S.sel === id) t.classList.add('sel');
      const showAlt = S.sel === id && S.selSkin;
      t.appendChild(cardVisual(id, 'thumb', showAlt));
      const e = CARDS[id].elem;
      if (e && ELEM_ICON[e]) { const b = el('div', 'elem', ELEM_ICON[e]); b.title = e; t.appendChild(b); }
      t.appendChild(el('div', 'nm', esc(CARDS[id].name) + (altName && altName !== CARDS[id].name ? `<small> · ${esc(altName)}</small>` : '')));
      t.onclick = () => selectCard(id);
      t.ondblclick = () => { selectCard(id); confirmPick(); };
      grid.appendChild(t);
    }
    box.appendChild(grid); g.appendChild(box);
  }
}
function selectCard(id, skin) {
  if (id !== S.sel) S.selSkin = false;
  if (skin !== undefined) S.selSkin = skin && !!SKINS[id];
  S.sel = id; $('#selPick').disabled = false;
  const gy = $('#grid').scrollTop;
  renderGrid();
  $('#grid').scrollTop = gy;
  const d = $('#detail'); d.innerHTML = '';
  const alt = SKINS[id];
  d.appendChild(el('h3', '', esc(S.selSkin && alt ? alt.name : CARDS[id].name)));
  if (alt) {
    const row = el('div', 'skins');
    const b1 = el('button', S.selSkin ? '' : 'on', 'Standard art'), b2 = el('button', S.selSkin ? 'on' : '', `Alt art: ${esc(alt.name)}`);
    b1.onclick = () => selectCard(id, false); b2.onclick = () => selectCard(id, true);
    row.appendChild(b1); row.appendChild(b2); d.appendChild(row);
  }
  d.appendChild(cardVisual(id, 'bigcard', S.selSkin));
  const c = CARDS[id];
  d.appendChild(el('div', 'info', esc(c.text)));
  const notes = [NOTES[id], c.dodge ? SPEED_NOTE : null].filter(Boolean);
  if (notes.length) d.appendChild(el('div', 'notes', '<b>In this version:</b> ' + notes.map(esc).join(' ')));
  if (FORMS[id]) {
    d.appendChild(el('div', 'info', 'Other forms (click to enlarge):'));
    const f = el('div', 'forms');
    for (const k of FORMS[id]) { const w = el('div', 'fcard'); w.appendChild(cardVisual(k, 'bigcard', S.selSkin)); w.title = S.selSkin && SKINS[k] ? SKINS[k].name : CARDS[k].name; f.appendChild(w); }
    d.appendChild(f);
  }
}
function confirmPick() {
  if (!S.sel) return;
  if (NET.on) return NET.pickChar(S.sel, S.selSkin && !!SKINS[S.sel]);
  S.picks[S.selecting] = S.sel; S.skins[S.selecting] = S.selSkin && !!SKINS[S.sel];
  if (S.selecting === 0) startSelect(1);
  else startBattle();
}
$('#selPick').onclick = confirmPick;
$('#selRandom').onclick = () => { const id = PICKABLE[Math.floor(Math.random() * PICKABLE.length)]; selectCard(id, false); };
$('#selSearch').oninput = renderGrid;
$('#selBack').onclick = () => { if (NET.on) NET.leave(); show('menu'); };

// ---------------------------------------------------------------- battle
const isAI = (i) => vsAI() && i === 1;
function players() { return [S.game.a, S.game.b]; }

function startBattle() {
  $('#log').innerHTML = '';
  S.game = new Game(S.picks[0], S.picks[1], false, vsAI(), (s, kind) => addLog(s, kind), S.skins);
  S.game.ask = askHuman;
  S.game.onRoll = (info) => { render(); return FX.d20(info); };
  S.hpPrev = null; S.hpShown = [null, null]; S.animTurn = 0;
  S.result = null; S.post = [null, null];
  S.gameNo = (S.gameNo || 0) + 1;
  $('#btMenu').textContent = NET.on ? '← Leave game' : couch() ? '← New characters' : '← Characters';
  $('#modeTxt').textContent = NET.on ? `Online · room ${NET.code} · you are Player ${NET.me + 1} · keys A S D F, or click a move` : S.mode === 'pvp' ? 'Two players · P1 keys A S D F · P2 keys J K L ;' : couch() ? `Phones as controllers · room ${COUCH.code().toUpperCase()} · pick moves on your phones` : `Vs AI${S.mode === 'aieasy' ? ' (easy)' : ''} · your keys A S D F, or click a move`;
  show('battle');
  nextTurn();
}
$('#btMenu').onclick = () => { if (NET.on) { NET.leave(); show('menu'); return; } S.picks = [null, null]; if (couch()) return COUCH.lobby(); startSelect(0); };

function addLog(s, kind) {
  if (S.game && ['dmg', 'dmg2', 'heal', 'armor', 'big', 'status'].includes(kind)) setTimeout(hpWatch, 0);
  const d = el('div', kind, esc(s));
  const L = $('#log'); L.appendChild(d); L.scrollTop = L.scrollHeight;
}

const required = (p, i) => isAI(i) ? [] : p.choices().filter(c => c.required);
const optional = (p, i) => isAI(i) ? [] : p.choices().filter(c => !c.required);
function nextTurn() {
  S.turnLogStart = S.game.logs.length;
  const r = S.game.beginTurn();
  if (r !== null) return gameOver(r);
  S.game.syncAll();
  S.cready = [false, false]; S.nready = [false, false];
  if (players().some((p, i) => required(p, i).length)) { S.phase = 'choices'; render(); }
  else afterChoices();
}
// After any required choices: go to the secret-move phase (optional abilities sit on each panel).
function afterChoices() {
  const g = S.game;
  g.syncAll();
  const r = g.result(); if (r !== null) return gameOver(r);
  if (g.needsFreeHit()) { S.phase = 'freehit'; render(); return; }
  S.locked = [null, null]; S.preds = [undefined, undefined]; S.predStep = [false, false];
  S.phase = 'input';
  if (vsAI()) S.locked[1] = 'AI';   // the AI decides at reveal, after the human's abilities
  render();
}
function useAbility(i, id) {
  const g = S.game, p = players()[i];
  if (S.phase !== 'input' || (S.locked[i] !== null) || S.predStep[i]) return;
  p.choose(id);
  g.syncAll();
  const r = g.result(); if (r !== null) return gameOver(r);
  if (g.needsFreeHit()) { S.phase = 'freehit'; render(); return; }
  // a locked move may no longer be legal
  players().forEach((q, j) => { if (S.locked[j] !== null && S.locked[j] !== 'AI' && !q.moves().includes(S.locked[j])) { S.locked[j] = null; S.predStep[j] = false; } });
  render();
}
async function doFreeHit() {
  S.phase = 'resolving'; S.revealMoves = null; render();
  S.game.afterChoices();
  const r = await S.game.resolveFreeHit();
  S.phase = 'reveal'; S.pendingResult = r; render();
}
function lockMove(i, m) {
  if (S.phase !== 'input' || S.locked[i] !== null) return;
  if (S.predStep[i]) return;
  S.locked[i] = m;
  const p = players()[i];
  if (p.needsPrediction() && !isAI(i)) { S.predStep[i] = true; render(); return; }
  if (NET.on) { S.locked[i] = null; return NET.act('lock', { i, m, pred: undefined }); }
  checkBothLocked();
}
function lockPrediction(i, g) {
  if (!S.predStep[i]) return;
  if (NET.on) { const m = S.locked[i]; S.locked[i] = null; S.predStep[i] = false; render(); return NET.act('lock', { i, m, pred: g }); }
  S.preds[i] = g; S.predStep[i] = false;
  checkBothLocked();
}
function checkBothLocked() {
  render();
  if (S.locked[0] !== null && S.locked[1] !== null && !S.predStep[0] && !S.predStep[1]) { if (NET.on) reveal(); else setTimeout(reveal, 250); }
}
async function reveal() {
  if (S.phase !== 'input') return;
  const g = S.game;
  g.afterChoices();
  if (g.needsFreeHit()) { S.phase = 'freehit'; render(); return; }
  if (vsAI()) { g.solve(); S.locked[1] = g.aiPick(g.b, S.mode === 'aieasy' ? 'easy' : 'normal'); }
  const preds = new Map();
  players().forEach((p, i) => { if (!isAI(i) && p.needsPrediction()) preds.set(p, S.preds[i] || null); });
  const [x, y] = S.locked;
  S.revealMoves = [[moveIcon(g.a, x), moveName(g.a, x)], [moveIcon(g.b, y), moveName(g.b, y)]];
  S.phase = 'resolving'; render();
  const r = await g.resolve(x, y, preds);
  S.phase = 'reveal'; S.pendingResult = r; render();
}
// Mid-turn questions to a human player (dodge? negate?)
function askHuman(p, q) {
  return new Promise(res => { S.asking = { p, q, res, prev: S.phase }; S.phase = 'ask'; render(); });
}
function answerAsk(yes) {
  const a = S.asking; if (!a) return;
  S.asking = null; S.phase = a.prev; render();
  a.res(yes);
}
function continueReveal() {
  if (S.pendingResult !== null && S.pendingResult !== undefined) return gameOver(S.pendingResult);
  nextTurn();
}
function gameOver(r) {
  S.phase = 'over'; S.result = r;
  addLog(r === 0.5 ? 'Draw!' : `${r === 1 ? 'Player 1' : (vsAI() ? 'The AI' : 'Player 2')} wins!`, 'big');
  render();
}

// key → move for a player, based on the moves available right now
function keyMap(p, i) {
  const K = keysFor(i);
  const map = {}; let x = 0;
  for (const m of p.moves()) {
    if (K[m]) map[K[m]] = m;
    else map[K.extra[x++]] = m;
  }
  return map;
}
function keyFor(map, m) { for (const [k, v] of Object.entries(map)) if (v === m) return k; return null; }

// Status chips under a character's HP bar: [{cls, html}]. Also sent to phone controllers.
function sideChips(p) {
  const out = [], chip = (cls, html) => ({ cls, html });
  const blkChip = p.speed ? (p.speed[0] === 'chance' ? `Dodge ${Math.round(Math.min(.95, p.speed[1] + p.dodge_bonus) * 100)}%${p.fails ? ` · fails ${p.fails}` : ''}` : p.speed[0] === 'count' ? `Dodges left: ${p.dodges_left}` : (p.dodge_cd ? `Dodge in ${p.dodge_cd}` : 'Dodge ready'))
    : p.noblock ? 'No block' : p.block_uses !== null && p.block_uses <= 0 ? 'Block used up' : p.can_block() ? 'Block ready' : p.blk_cd > 0 ? `Block in ${p.blk_cd}` : 'Block disabled';
  out.push(chip((p.can_block() || (p.speed && (p.dodges_left || p.speed[0] !== 'count')) ? 'good' : 'bad'), esc(blkChip)));
  if (p.no_dodge && p.speed) out.push(chip('bad', `No dodge ${p.no_dodge}`));
  for (const st of STATUSES) if (p[st] > 0) out.push(chip(st, `<span class="ci">${STATUS_ICON[st] || ''}</span>${STATUS_NAMES[st]} ${p[st]}`));
  if (p.cursed) out.push(chip('bad', `Cursed: ${MOVE_NAMES[p.cursed]}`));
  for (const [m, t] of Object.entries(p.disabled)) out.push(chip('bad', `${MOVE_NAMES[m]} disabled ${t}`));
  if (p.extra_taken) out.push(chip('bad', `+${p.extra_taken} taken`));
  if (p.dmg_reduction) out.push(chip('good', `-${p.dmg_reduction} taken`));
  if (p.frost_stacks > 0) {
    const f = p.frost_stacks, fx = [];
    if (p.speed && p.speed[0] === 'chance') fx.push(`-${Math.round(100 * p.frost_pen())}% dodge`);
    if (!p.speed && !p.noblock) fx.push('block CD +1');
    if (p.frostbite > 0) fx.push(`5 dmg/turn (${p.frostbite} left)`);
    if (f >= 3) fx.push('attacks -5');
    out.push(chip('frost', `<span class="ci">❄️</span>Frost ${f}/3: ${fx.join(', ')}`));
  }
  if (p.temp > 0) out.push(chip('good', `Temp HP ${p.temp}`));
  if (p.card.chaos) out.push(chip('', '<img src="img/chaos.png" alt="" style="height:14px;vertical-align:-2px"> Chaos: no Holy or Blacken'));
  if (!p.ab() && !p.UNNEGATABLE) out.push(chip('bad', 'Abilities off'));
  return out;
}

function renderSide(i) {
  const g = S.game, p = players()[i], side = $(`#side${i + 1}`);
  side.innerHTML = '';
  const head = el('div', 'head', `<span class="tag">${isAI(i) ? 'AI' : 'P' + (i + 1)}${NET.on && i === NET.me ? ' · you' : ''}</span><span class="cname">${esc(p.NAME)}</span>`);
  side.appendChild(head);
  const wrap = el('div', 'cardwrap'); wrap.appendChild(cardVisual(p.cardId, 'cardimg', p.skin && !p.borrowed)); side.appendChild(wrap);
  const hpPct = Math.max(0, Math.min(1, p.hp / p.maxhp));
  const from = S.hpShown && S.hpShown[i] !== null && S.hpShown[i] !== undefined ? S.hpShown[i] : hpPct;
  const bar = el('div', 'hpbar', `<div class="ghost" style="width:${Math.max(from, hpPct) * 100}%"></div><div class="fill ${hpPct < .3 ? 'low' : hpPct < .6 ? 'mid' : ''}" style="width:${from * 100}%"></div><div class="txt"><b class="hpnow">${Math.max(0, p.hp)}</b> / ${p.maxhp} HP${p.armor ? ` · 🛡 ${p.armor}` : ''}</div>`);
  side.appendChild(bar);
  if (S.hpShown) S.hpShown[i] = hpPct;
  if (from !== hpPct) requestAnimationFrame(() => requestAnimationFrame(() => { const f = bar.querySelector('.fill'), gh = bar.querySelector('.ghost'); if (f) f.style.width = hpPct * 100 + '%'; if (gh) gh.style.width = hpPct * 100 + '%'; }));
  const chips = el('div', 'row');
  for (const c of sideChips(p)) chips.appendChild(el('span', 'chip ' + c.cls, c.html));
  side.appendChild(chips);
  const info = p.info();
  if (info.length) side.appendChild(el('div', 'info', info.map(esc).join(' · ')));
  // optional start-of-turn abilities
  const opts = optional(p, i);
  if (opts.length && (S.phase === 'input' || S.phase === 'choices')) {
    const box = el('div', 'abil');
    box.appendChild(el('div', 'abilh', 'Abilities this turn <small>(public; use before you lock in)</small>'));
    const can = S.phase === 'input' && S.locked[i] === null && !S.predStep[i] && (!NET.on || i === NET.me);
    for (const c of opts) {
      const b = el('button', '', `${esc(c.label)}${c.desc ? `<small>${esc(c.desc)}</small>` : ''}`);
      b.disabled = !can; b.onclick = () => act('abil', { i, id: c.id });
      box.appendChild(b);
    }
    side.appendChild(box);
  }
  if (p.panel) {
    const pn = p.panel();
    if (pn && pn.items.length) {
      const box = el('div', 'extras');
      box.appendChild(el('div', 'abilh', esc(pn.title)));
      const row = el('div', 'exrow');
      for (const it of pn.items) {
        const w = el('div', 'ex'); w.appendChild(cardVisual(it.cardId, 'exc')); w.title = 'Click to enlarge';
        w.appendChild(el('div', 'exl', esc(it.label) + (it.note ? `<br><small>${esc(it.note)}</small>` : '')));
        w.onclick = () => zoom(it.cardId);
        row.appendChild(w);
      }
      box.appendChild(row); side.appendChild(box);
    }
  }

  // moves
  const mv = el('div', 'moves');
  const map = keyMap(p, i);
  const avail = new Set(p.moves());
  const shown = [...avail];
  for (const m of ['R', 'P', 'S', 'B']) if (!avail.has(m) && !(p instanceof Hantengu && p.ab() && m !== 'B') && !(m === 'B' && (p.speed || p.noblock)) && !(p instanceof WiiFit && m === 'B' && avail.has('BR'))) shown.push(m);
  const canClick = S.phase === 'input' && S.locked[i] === null && canControl(i) && !S.predStep[i];
  for (const m of shown) {
    const on = avail.has(m);
    const k = keyFor(map, m);
    const dmg = m === 'B' || (m.length === 2 && m[0] === 'B') || m === 'C' ? '' : p.hands(m).map(h => p.atk(h)).join(' + ');
    const b = el('button', 'mv' + (on ? '' : ' off'), `<span class="ic">${moveIcon(p, m)}</span><span class="nm">${esc(moveName(p, m))}</span><span class="dm">${dmg}</span>${on && k && canControl(i) ? `<kbd>${esc(k.toUpperCase())}</kbd>` : ''}`);
    b.disabled = !on || !canClick;
    if (on) b.onclick = () => lockMove(i, m);
    mv.appendChild(b);
  }
  const firstBox = side.querySelector('.abil, .extras');
  if (firstBox) side.insertBefore(mv, firstBox); else side.appendChild(mv);
}

function renderStage() {
  const g = S.game, st = $('#stage'); st.innerHTML = '';
  $('#turnNo').textContent = `Turn ${g.turn}`;
  const names = (i) => isAI(i) ? 'AI' : NET.on ? (i === NET.me ? 'You' : 'Opponent') : `Player ${i + 1}`;
  if (S.phase === 'choices') {
    st.appendChild(el('h3', '', 'Start of turn: pick a target'));
    st.appendChild(el('div', 'info', 'These are public. If you continue without picking, the strongest attack is chosen.'));
    players().forEach((p, i) => {
      if (isAI(i)) return;
      const ch = required(p, i); if (!ch.length) return;
      if (NET.on && i !== NET.me) { st.appendChild(el('div', 'info', 'Your opponent is making a start-of-turn choice…')); return; }
      const box = el('div', 'choices');
      box.appendChild(el('div', 'who', `<span style="color:var(--p${i + 1})">${names(i)}</span> · ${esc(p.NAME)}`));
      for (const c of ch) {
        const b = el('button', '', `${esc(c.label)}${c.desc ? `<small>${esc(c.desc)}</small>` : ''}`);
        b.onclick = () => act('choice', { i, id: c.id });
        box.appendChild(b);
      }
      st.appendChild(box);
    });
    if (NET.on && S.cready[NET.me]) st.appendChild(el('div', 'info', 'Waiting for your opponent…'));
    else { const go = el('button', 'primary', 'Continue to moves <kbd>Space</kbd>'); go.onclick = () => act('cont', { i: NET.me, force: couch() }); st.appendChild(go); }
  } else if (S.phase === 'ask') {
    const { p, q } = S.asking, i = p === g.a ? 0 : 1;
    st.appendChild(el('h3', '', `<span style="color:var(--p${i + 1})">${names(i)}</span> · ${esc(p.NAME)}`));
    if (NET.on && i !== NET.me) { st.appendChild(el('div', 'info', 'Your opponent is deciding (dodge, block ability or choice)…')); return; }
    if (couch()) st.appendChild(el('div', 'keys', 'Answer on your phone (or here).'));
    const A = askInfo();
    if (A.kind === 'choose') {
      st.appendChild(el('div', '', esc(A.msg)));
      const col = el('div', 'choices');
      for (const o of A.options) { const b = el('button', '', esc(o.label)); b.onclick = () => act('ans', { v: o.v }); col.appendChild(b); }
      st.appendChild(col);
      return;
    } else if (A.kind === 'freehit') {
      st.appendChild(el('div', '', esc(A.msg)));
      const row = el('div', 'row');
      for (const o of A.options) { const b = el('button', 'primary', esc(o.label)); b.onclick = () => act('ans', { v: o.v }); row.appendChild(b); }
      st.appendChild(row);
      return;
    }
    const msg = A.msg, yes = A.yes, no = A.no;
    st.appendChild(el('div', '', esc(msg)));
    const row = el('div', 'row');
    const b1 = el('button', 'primary', esc(yes) + ' <kbd>Y</kbd>'); b1.onclick = () => act('ans', { v: true });
    const b2 = el('button', '', esc(no) + ' <kbd>N</kbd>'); b2.onclick = () => act('ans', { v: false });
    row.append(b1, b2); st.appendChild(row);
  } else if (S.phase === 'resolving') {
    if (S.revealMoves) st.appendChild(el('div', 'reveal' + revealAnim(), `<div><div class="hand">${S.revealMoves[0][0]}</div></div><div class="vs">VS</div><div><div class="hand">${S.revealMoves[1][0]}</div></div>`));
    st.appendChild(el('h3', '', 'Resolving…'));
  } else if (S.phase === 'freehit') {
    const v = g.a.vulnerable ? 0 : 1;
    st.appendChild(el('h3', '', `${names(v)} is defenceless this turn`));
    st.appendChild(el('div', 'info', `${names(1 - v)} gets a free hit with their strongest attack.`));
    const go = el('button', 'primary', 'Resolve <kbd>Space</kbd>'); go.onclick = () => act('free', {}); st.appendChild(go);
  } else if (S.phase === 'input') {
    st.appendChild(el('h3', '', 'Pick your moves in secret'));
    if (players().some((p, i) => optional(p, i).length)) st.appendChild(el('div', 'info', 'Optional abilities are on the player panels. Use them before locking in.'));
    const row = el('div', 'readyrow');
    for (const i of [0, 1]) {
      const p = players()[i];
      const ok = S.locked[i] !== null && !S.predStep[i];
      const box = el('div', `readybox p${i + 1}` + (ok ? ' ok' : ''));
      let msg;
      if (S.predStep[i] && couch()) msg = `<div class="big">Predict…</div>${names(i)} is making a prediction on their phone`;
      else if (S.predStep[i]) {
        const K = keysFor(i);
        msg = `<div class="big">Predict…</div>Compass Needle: guess their move<br><kbd>${K.R.toUpperCase()}</kbd> Rock <kbd>${K.P.toUpperCase()}</kbd> Paper <kbd>${K.S.toUpperCase()}</kbd> Scissors <kbd>${K.B.toUpperCase()}</kbd> Block<br><kbd>${K.extra[0]}</kbd> no prediction`;
        if (vsAI() || NET.on) { msg += '<br>'; }
      } else msg = ok ? `<div class="big">READY</div>${names(i)} ${names(i) === 'You' ? 'have' : 'has'} locked in` : `<div class="big">…</div>${names(i)} ${names(i) === 'You' ? 'are' : 'is'} choosing`;
      box.innerHTML = msg;
      if (S.predStep[i] && (vsAI() || NET.on)) {
        const r = el('div', 'row'); r.style.justifyContent = 'center'; r.style.marginTop = '6px';
        for (const [gk, lab] of [['R', 'Rock'], ['P', 'Paper'], ['S', 'Scissors'], ['B', 'Block'], [null, 'Skip']]) { const b = el('button', '', lab); b.onclick = () => lockPrediction(i, gk); r.appendChild(b); }
        box.appendChild(r);
      }
      row.appendChild(box);
    }
    st.appendChild(row);
    if (couch()) st.appendChild(el('div', 'keys', 'Pick your move on your phone. Moves stay secret until both are locked in.'));
    if (S.mode === 'pvp') st.appendChild(el('div', 'keys', 'P1: <kbd>A</kbd><kbd>S</kbd><kbd>D</kbd><kbd>F</kbd> + <kbd>1</kbd>–<kbd>6</kbd> &nbsp;·&nbsp; P2: <kbd>J</kbd><kbd>K</kbd><kbd>L</kbd><kbd>;</kbd> + <kbd>7</kbd>–<kbd>=</kbd>'));
  } else if (S.phase === 'reveal' || S.phase === 'over') {
    if (S.revealMoves) {
      const rv = el('div', 'reveal' + revealAnim());
      rv.innerHTML = `<div><div class="hand">${S.revealMoves[0][0]}</div><div class="lbl" style="color:var(--p1)">${esc(S.revealMoves[0][1])}</div></div><div class="vs">VS</div><div><div class="hand">${S.revealMoves[1][0]}</div><div class="lbl" style="color:var(--p2)">${esc(S.revealMoves[1][1])}</div></div>`;
      st.appendChild(rv);
    }
    const lines = g.logs.slice(S.turnLogStart).filter(l => l.kind !== 'turn' && l.kind !== 'rev' && l.kind !== 'roll');
    const sum = el('div', 'info'); sum.style.color = 'var(--ink)';
    sum.innerHTML = lines.slice(0, 12).map(l => esc(l.s)).join('<br>') + (lines.length > 12 ? '<br>… (see log)' : '');
    st.appendChild(sum);
    if (S.phase === 'over') {
      const r = S.result;
      st.appendChild(el('div', 'banner', r === 0.5 ? 'Draw!' : NET.on ? ((r === 1) === (NET.me === 0) ? 'You win!' : 'Your opponent wins!') : `${r === 1 ? 'Player 1' : names(1)} wins!`));
      if (NET.on) { renderPostVote(st); S.revealMoves = null; return; }
      const row = el('div', 'row');
      const re = el('button', 'primary', 'Rematch'); re.onclick = () => act('rematch', {});
      const nc = el('button', '', 'New characters'); nc.onclick = () => act('repick', {});
      const mm = el('button', '', 'Menu'); mm.onclick = () => { if (NET.on) NET.leave(); if (couch()) COUCH.stop(); show('menu'); };
      row.append(re, nc, mm); st.appendChild(row);
      S.revealMoves = null;
    } else {
      if (NET.on && S.nready[NET.me]) st.appendChild(el('div', 'info', 'Waiting for your opponent…'));
      else { const go = el('button', 'primary', 'Next turn <kbd>Space</kbd>'); go.onclick = () => act('next', { i: NET.me, force: couch() }); st.appendChild(go); }
    }
  }
}
// The question a player is being asked mid-turn (dodge? use an ability? pick one), as plain data.
function askInfo() {
  const g = S.game, { p, q } = S.asking, i = p === g.a ? 0 : 1;
  const att = q.att ? `${q.att.NAME}'s ${moveName(q.att, q.m)}` : 'An attack';
  if (q.kind === 'choose') return { i, kind: 'choose', msg: q.text, options: q.options.map(o => ({ v: o.id, label: o.label })) };
  if (q.kind === 'freehit') return { i, kind: 'freehit', msg: `${q.dfd.NAME} is defenceless. Pick your free attack:`, options: BASIC.map(m => ({ v: m, label: (p.freeHitLabel && p.freeHitLabel(m)) || `${MOVE_NAMES[m]}: ${p.atk(m)} damage` })) };
  let msg, yes, no = `Take ${q.dmg} damage`;
  if (q.kind === 'dodge') {
    if (q.chance >= 1) {
      const left = p.speed[0] === 'count' ? ` (${p.dodges_left} left)` : ` (then on cooldown for ${p.speed[1]} turns)`;
      msg = `${att} is about to hit you for ${q.dmg}. Spend a guaranteed dodge${left}?`; yes = 'Dodge';
    } else {
      const need = 20 - Math.round(20 * (1 - q.chance));
      msg = `${att} is about to hit you for ${q.dmg}. Try to dodge? ${Math.round(q.chance * 100)}% (D20 roll of ${21 - need} or more). If it fails you take ${q.dmg + 10 * (q.fails + 1)}.`;
      yes = 'Roll to dodge';
    }
  } else { msg = `${att} is about to hit you for ${q.dmg}. Use ${q.label}?`; yes = 'Use it'; }
  return { i, kind: 'yesno', msg, yes, no };
}
function render() { renderSide(0); renderSide(1); renderStage(); hpWatch(true); if (NET.on) NET.kick(); if (couch() && typeof COUCH !== 'undefined') COUCH.push(); }
// Online, after a match: both players vote. Main menu goes at once (for both);
// otherwise once both have voted, New characters beats Rematch.
const POST_LABELS = { rematch: 'Rematch', repick: 'New characters', menu: 'Main menu' };
function renderPostVote(st) {
  const mine = S.post[NET.me], theirs = S.post[1 - NET.me];
  const row = el('div', 'row postvote');
  for (const v of ['rematch', 'repick', 'menu']) {
    const b = el('button', (mine === v ? 'primary chosen' : '') + (theirs === v ? ' theirs' : ''), POST_LABELS[v] + (mine === v ? ' ✓' : ''));
    b.onclick = () => postVote(v);
    row.appendChild(b);
  }
  st.appendChild(row);
  const info = el('div', 'postinfo');
  info.innerHTML = `<div>You picked: <b>${mine ? POST_LABELS[mine] : '…'}</b></div><div>Your opponent picked: <b class="${theirs ? 'opick' : ''}">${theirs ? POST_LABELS[theirs] : 'still choosing…'}</b></div>`
    + (mine && !theirs ? '<div class="info">Waiting for your opponent. You can still change your pick.</div>' : '')
    + (mine && theirs ? '<div class="info">Starting…</div>' : '')
    + '<div class="info">New characters wins over Rematch. Main menu ends the match for both players right away.</div>';
  st.appendChild(info);
}
function postVote(v) {
  if (S.phase !== 'over' || S.post[NET.me] === v) return;
  if (v === 'menu') { NET.act('post', { i: NET.me, v }); NET.leaveSoon(); show('menu'); return; }
  act('post', { i: NET.me, v });
}

// Play the clash animation once per turn.
function revealAnim() { if (S.animTurn === S.game.turn) return ''; S.animTurn = S.game.turn; return ' anim'; }
// Show damage / healing numbers and hit flashes whenever a character's HP changes.
function hpWatch(fromRender) {
  if (!S.game || !$('#battle').classList.contains('on')) return;
  const ps = players();
  const now = ps.map(p => p.hp);
  if (!S.hpPrev || S.hpPrev.ids !== ps.map(p => p.pname).join()) { S.hpPrev = { hp: now, ids: ps.map(p => p.pname).join() }; return; }
  let changed = false;
  ps.forEach((p, i) => {
    const d = now[i] - S.hpPrev.hp[i];
    if (!d) return;
    changed = true;
    const side = $(`#side${i + 1}`), anchor = side.querySelector('.cardwrap') || side;
    if (d < 0) {
      FX.float(i, String(d), Math.abs(d) < 10 ? 'dmg small' : 'dmg', anchor);
      side.classList.remove('hit'); void side.offsetWidth; side.classList.add('hit');
      setTimeout(() => side.classList.remove('hit'), 600);
    } else {
      FX.float(i, '+' + d, 'heal', anchor);
      side.classList.remove('healed'); void side.offsetWidth; side.classList.add('healed');
      setTimeout(() => side.classList.remove('healed'), 800);
    }
  });
  S.hpPrev.hp = now;
  if (changed && !fromRender) { renderSide(0); renderSide(1); }
}

// Every player action goes through act(). Offline it runs at once; online it goes to the
// room host, who puts it in order, and both devices run it in that same order.
const ACTS = {
  choice({ i, id }) { players()[i].choose(id); if (!players().some((q, j) => required(q, j).length)) afterChoices(); else render(); },
  cont({ i, force }) {
    if (!NET.on && (!couch() || force)) return afterChoices();
    S.cready[i] = true;
    if (players().every((p, j) => S.cready[j] || !required(p, j).length)) afterChoices(); else render();
  },
  abil({ i, id }) { useAbility(i, id); },
  lock({ i, m, pred }) { S.locked[i] = m; S.preds[i] = pred; S.predStep[i] = false; checkBothLocked(); },
  free() { doFreeHit(); },
  ans({ v }) { answerAsk(v); },
  next({ i, force }) {
    if ((NET.on || couch()) && !force) { S.nready[i] = true; if (!(S.nready[0] && S.nready[1])) return render(); }
    S.revealMoves = null; continueReveal();
  },
  rematch() { startBattle(); },
  post({ i, v }) {
    if (v === 'menu') {
      if (i !== NET.me) { NET.leave(); show('menu'); NET.notice('Your opponent went back to the main menu.'); }
      return;
    }
    S.post[i] = v; render();
    if (S.post[0] && S.post[1] && NET.isHost()) NET.act(S.post.includes('repick') ? 'repick' : 'rematch', {});
  },
  repick() { S.picks = [null, null]; if (couch()) return COUCH.lobby(); startSelect(0); },
};
function act(type, d) { if (NET.on) NET.act(type, d); else ACTS[type](d); }

document.addEventListener('keydown', (e) => {
  if (!$('#battle').classList.contains('on')) {
    if ($('#select').classList.contains('on') && e.key === 'Enter' && S.sel) confirmPick();
    return;
  }
  if (e.repeat || e.ctrlKey || e.metaKey || e.altKey) return;
  const k = e.key.toLowerCase();
  if (S.phase === 'ask') {
    if (S.asking.q.kind === 'freehit' || S.asking.q.kind === 'choose') return;
    if (NET.on && (S.asking.p === S.game.a ? 0 : 1) !== NET.me) return;
    if (k === 'y') act('ans', { v: true }); else if (k === 'n') act('ans', { v: false });
    return;
  }
  if (k === ' ' || k === 'enter') {
    e.preventDefault();
    if (S.phase === 'choices') { if (!(NET.on && S.cready[NET.me])) act('cont', { i: NET.me, force: couch() }); }
    else if (S.phase === 'freehit') act('free', {});
    else if (S.phase === 'reveal') { if (!(NET.on && S.nready[NET.me])) act('next', { i: NET.me, force: couch() }); }
    return;
  }
  if (S.phase !== 'input') return;
  for (const i of [0, 1]) {
    if (!canControl(i)) continue;
    const K = keysFor(i);
    if (S.predStep[i]) {
      const g = { [K.R]: 'R', [K.P]: 'P', [K.S]: 'S', [K.B]: 'B' }[k];
      if (g) { e.preventDefault(); lockPrediction(i, g); return; }
      if (k === K.extra[0]) { e.preventDefault(); lockPrediction(i, null); return; }
      continue;
    }
    const map = keyMap(players()[i], i);
    if (map[k] !== undefined) { e.preventDefault(); lockMove(i, map[k]); return; }
  }
});
