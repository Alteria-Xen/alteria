// Plays seeded matches with the web version's engine (../js) and prints every log line,
// so tests/parity.gd can check that the Godot version plays the same matches the same way.
// Usage: node tests/parity_web.js <games.json> [solver iterations]
// games.json: [[idA, idB, mode, seed], ...]; mode: "ai" (both AI), "hum" (both random humans),
// "mix" (random human vs AI).
'use strict';
const fs = require('fs'), vm = require('vm'), path = require('path');
const WEB = path.join(__dirname, '..', '..', 'js');
const games = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'));
const iters = +(process.argv[3] || 3000);

function mulberry32(a) {
  return function () {
    a |= 0; a = a + 0x6D2B79F5 | 0;
    let t = Math.imul(a ^ a >>> 15, 1 | a);
    t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t;
    return ((t ^ t >>> 14) >>> 0) / 4294967296;
  };
}

const ctx = { console };
vm.createContext(ctx);
for (const f of ['cards.js', 'skins.js', 'engine.js', 'chars.js']) vm.runInContext(fs.readFileSync(path.join(WEB, f), 'utf8'), ctx, { filename: f });
vm.runInContext(`SOLVER_ITERS = ${iters}; this.api = { Game, BASIC, CARDS, M: Math };`, ctx);
// The Godot version builds Megaman's random ability pool in card order; use the same order here.
vm.runInContext('{ const o = { ...CHAR_CLASSES }; for (const k in CHAR_CLASSES) delete CHAR_CLASSES[k]; for (const id of Object.keys(CARDS)) if (o[id]) CHAR_CLASSES[id] = o[id]; }', ctx);
const { Game, BASIC, M } = ctx.api;

const out = [];
const pick = (hr, arr) => arr[Math.floor(hr() * arr.length)];
function state(g) {
  const s = (p) => [p.hp, p.armor, p.blk_cd, p.base.R, p.base.P, p.base.S, p.bonus.R, p.bonus.P, p.bonus.S,
    p.burn, p.poison, p.para, p.holy, p.blacken, p.negated, p.soak, p.frost_stacks || 0, p.cardId].join(',');
  return `S ${s(g.a)} | ${s(g.b)}`;
}

async function play(idA, idB, mode, seed) {
  M.random = mulberry32(seed);
  const hr = mulberry32(seed + 777);   // the random "human" player's decisions
  const human = [mode !== 'ai', mode === 'hum'];
  const g = new Game(idA, idB, !human[0], !human[1], (s, k) => out.push(`${k}|${s}`), [false, false]);
  g.ask = async (p, q) => {
    if (q.kind === 'dodge' || q.kind === 'negate') return hr() < 0.5;
    if (q.kind === 'freehit') return pick(hr, BASIC);
    if (q.kind === 'choose') return pick(hr, q.options).id;
    return false;
  };
  const P = [g.a, g.b];
  const required = (i) => human[i] ? P[i].choices().filter(c => c.required) : [];
  const optional = (i) => human[i] ? P[i].choices().filter(c => !c.required) : [];
  let r = null;
  while (true) {
    r = g.beginTurn(); if (r !== null) break;
    g.syncAll();
    for (let n = 0; n < 10; n++) {
      const i = required(0).length ? 0 : required(1).length ? 1 : -1;
      if (i < 0) break;
      P[i].choose(pick(hr, required(i)).id);
    }
    g.syncAll();
    r = g.result(); if (r !== null) break;
    let free = g.needsFreeHit();
    if (!free) {
      for (const i of [0, 1]) {
        if (free || r !== null) break;
        if (!human[i] || hr() >= 0.4) continue;
        const opts = optional(i); if (!opts.length) continue;
        P[i].choose(pick(hr, opts).id);
        g.syncAll();
        r = g.result(); free = g.needsFreeHit();
      }
      if (r !== null) break;
    }
    if (!free) {
      const locked = [null, null], preds = new Map();
      for (const i of [0, 1]) {
        if (!human[i]) continue;
        locked[i] = pick(hr, P[i].moves());
        if (P[i].needsPrediction()) preds.set(P[i], pick(hr, P[1 - i].moves()));
      }
      g.afterChoices();
      if (g.needsFreeHit()) free = true;
      else {
        if (!human[0] || !human[1]) g.solve();
        for (const i of [0, 1]) if (!human[i]) locked[i] = g.aiPick(P[i], 'normal');
        r = await g.resolve(locked[0], locked[1], preds);
      }
    }
    if (free) { g.afterChoices(); r = await g.resolveFreeHit(); }
    out.push(state(g));
    if (r !== null) break;
  }
  out.push(`R ${r}`);
}

(async () => {
  for (const [a, b, mode, seed] of games) {
    out.push(`G ${a} ${b} ${mode} ${seed}`);
    try { await play(a, b, mode, seed); } catch (e) { out.push(`ERR ${e.message}`); }
  }
  process.stdout.write(out.join('\n') + '\n');
})();
