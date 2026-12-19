// Rules engine, ported from balance/simulator/engine.py.
// Each turn both players pick an action at the same time (R, P, S, B = block, or a special).
'use strict';

const BEATS = { R: 'S', P: 'R', S: 'P' };
const BASIC = ['R', 'P', 'S'];
const BLOCK_COST = 0.035;
var SOLVER_ITERS = 3000;
const TIMER_FLAG = 'timer_stopped';
const STATUSES = ['burn', 'poison', 'para', 'holy', 'blacken', 'negated', 'soak'];

function argmaxBy(arr, f) { let b = arr[0], bv = -Infinity; for (const x of arr) { const v = f(x); if (v > bv) { bv = v; b = x; } } return b; }

// ---------- zero-sum solver (regret matching+, averaged strategies) ----------
function solveZeroSum(M) {
  const n = M.length, m = M[0].length;
  if (n === 1 || m === 1) {
    const x = new Array(n).fill(0), y = new Array(m).fill(0);
    if (n === 1) { x[0] = 1; let j = 0; for (let k = 1; k < m; k++) if (M[0][k] < M[0][j]) j = k; y[j] = 1; }
    else { y[0] = 1; let i = 0; for (let k = 1; k < n; k++) if (M[k][0] > M[i][0]) i = k; x[i] = 1; }
    return [x, y];
  }
  const rx = new Array(n).fill(0), ry = new Array(m).fill(0);
  const sx = new Array(n).fill(0), sy = new Array(m).fill(0);
  const norm = (r) => { const s = r.reduce((a, b) => a + b, 0); return s > 0 ? r.map(v => v / s) : r.map(() => 1 / r.length); };
  const T = SOLVER_ITERS;
  for (let t = 1; t <= T; t++) {
    const x = norm(rx), y = norm(ry);
    const ux = M.map(row => row.reduce((a, v, j) => a + v * y[j], 0));
    const uy = []; for (let j = 0; j < m; j++) { let s = 0; for (let i = 0; i < n; i++) s += M[i][j] * x[i]; uy.push(-s); }
    const vx = ux.reduce((a, v, i) => a + v * x[i], 0), vy = uy.reduce((a, v, j) => a + v * y[j], 0);
    for (let i = 0; i < n; i++) rx[i] = Math.max(0, rx[i] + ux[i] - vx);
    for (let j = 0; j < m; j++) ry[j] = Math.max(0, ry[j] + uy[j] - vy);
    for (let i = 0; i < n; i++) sx[i] += t * x[i];
    for (let j = 0; j < m; j++) sy[j] += t * y[j];
  }
  const clean = (v) => { const p = norm(v); const q = p.map(z => z < 0.02 ? 0 : z); return norm(q); };
  return [clean(sx), clean(sy)];
}

class Special {
  constructor(key, o = {}) {
    this.key = key; this.beats = new Set(o.beats || []); this.loses = new Set(o.loses || []); this.ties = new Set(o.ties || []);
    this.dmg = o.dmg || 0; this.beatsAll = !!o.beatsAll; this.ignoreDodge = !!o.ignoreDodge;
    this.blockable = o.blockable !== false; this.label = o.label || key; this.icon = o.icon || '✨';
  }
}

class Char {
  constructor(id, game, auto) {
    this.g = game; this.auto = auto; this.cardId = id;
    const c = CARDS[id];
    this.hp = this.maxhp = c.hp;
    this.armor = c.armor || 0;
    this.base = { R: c.R, P: c.P, S: c.S };
    this.bonus = { R: 0, P: 0, S: 0 };
    this.blk_base = c.block || 0; this.blk_cd = 0; this.soak = 0;
    this.block_uses = c.blockUses ?? null;
    this.noblock = c.block === null || c.block === undefined;
    this.speed = c.dodge ? (c.dodge.chance !== undefined ? ['chance', c.dodge.chance] : c.dodge.count !== undefined ? ['count', c.dodge.count] : ['cd', c.dodge.cd]) : null;
    this.dodges_left = this.speed && this.speed[0] === 'count' ? this.speed[1] : 0;
    this.dodge_cd = 0; this.fails = 0; this.dodge_bonus = 0; this.no_dodge = 0;
    for (const s of STATUSES) this[s] = 0;
    this.fresh = new Set();
    this.disabled = {};
    this.cursed = null;
    this.block_disabled_by = new Set();
    this.vulnerable = false;
    this.dmg_reduction = 0; this.extra_taken = 0; this.immune_damage = false;
    this.dealt_log = {}; this.taken_log = {};
    this.dead = false; this.won_by_ability = false; this.lost_by_ability = false;
    this.last_move = null; this.prev_move = null; this.cur_turn = 0;
    this._force = false;
  }
  get card() { return CARDS[this.cardId]; }
  get NAME() { const alt = this.skin && typeof skinArt !== 'undefined' && skinArt(this.cardId, this.skin); return alt ? alt.name : this.card.name; }
  get CLS() { return this.card.cls; }
  get ELEM() { return this._elem !== undefined ? this._elem : this.card.elem; }
  get opp() { return this._opp; }
  setup() { this.init(); }

  // ---------- hooks to override ----------
  static UNNEGATABLE = false; static STATUS_IMMUNE = false;
  get UNNEGATABLE() { return this.constructor.UNNEGATABLE; }
  get STATUS_IMMUNE() { return this.constructor.STATUS_IMMUNE; }
  init() {}
  match_start() {}
  start_turn() {}
  end_turn() {}
  specials() { return []; }
  temp_bonus(m) { return 0; }
  extra_on_loss(m, dmg) { return 0; }
  on_win(m, dealt, om) {}
  on_lose(m, om) {}
  on_tie(m, om) {}
  tie_events(m, om) { return []; }
  on_block_success(om, amt) {}
  block_events(om, amt) { return []; }
  on_blocked(m) {}
  on_block_used() {}
  on_damaged(amt, src) {}
  on_dealt(amt, src) {}
  on_dodge(attacker) {}
  on_attack_used(m) {}
  on_para_fail() {}
  unblockable(m) { return false; }
  vs_block(m) { return null; }
  lethal_save(dmg) { return false; }
  on_death() { return false; }
  bonus_value(x, ox, outcome) { return 0; }
  is_block(m) { return m === 'B'; }
  special_clash(x, B, y) { return null; }
  wins_ties() { return false; }
  hands(m) { return [m]; }
  extra_events(x, y) { return []; }
  absorb(dmg, src) { return dmg; }
  on_armor_hit(a) {}
  // Human-facing: optional decisions offered at the start of a turn. [{id,label,desc}]
  choices() { return []; }
  choose(id) {}
  // Extra info lines for the HUD
  info() { return []; }
  // Does this player have to make a hidden second pick (Akaza)?
  needsPrediction() { return false; }

  // ---------- helpers ----------
  ab(unneg = false) {
    if (unneg || this.UNNEGATABLE) return true;
    return this.blacken === 0 && this.negated === 0;
  }
  atk(m) {
    const frost = this.frost_stacks >= 3 ? 5 : 0;   // Ice element: Frost 3 stacks
    if (BASIC.includes(m)) return Math.max(0, this.base[m] + this.bonus[m] + this.temp_bonus(m) - frost);
    const sp = this.special(m);
    return sp ? Math.max(0, sp.dmg - frost) : 0;
  }
  best_atk() { return Math.max(...BASIC.map(m => this.atk(m))); }
  special(key) { for (const s of this.specials()) if (s.key === key) return s; return null; }
  can_block() {
    if (this.noblock || this.blk_cd > 0 || this.block_disabled_by.size) return false;
    if (this.block_uses !== null && this.block_uses <= 0) return false;
    if (this.speed) return false;
    return true;
  }
  moves() {
    let ms = BASIC.filter(m => (this.disabled[m] || 0) <= 0);
    if (!ms.length) ms = ['R'];
    ms = ms.concat(this.specials().map(s => s.key));
    if (this.can_block()) ms.push('B');
    return ms;
  }
  use_block() {
    const cd = this.blk_base + this.soak + (this.frost_stacks >= 1 ? 1 : 0);   // Ice element: Frost 1+ stacks
    this.blk_cd = cd + 1;
    if (this.block_uses !== null) this.block_uses -= 1;
    if (this.poison > 0 && !(this.g.poison_lock && this.g.poison_lock.get(this))) this.poison -= 1;
    this.on_block_used();
  }
  inflict(st, x) {
    if (this.STATUS_IMMUNE || x <= 0) return;
    if (this.immune_status && this.immune_status(st)) return;
    // Chaos: while a card with the Chaos symbol is in play, nobody can get Holy or Blacken.
    if ((st === 'holy' || st === 'blacken') && this.g.chaosActive()) {
      this.g.log(`Chaos blocks ${STATUS_NAMES[st]} on ${this.label}`, 'miss');
      return;
    }
    const before = this[st];
    if (st === 'poison' || st === 'soak' || st === 'burn') this[st] += x;
    else {
      this[st] = Math.max(this[st], x);
      if (['para', 'blacken', 'holy', 'negated'].includes(st)) this.fresh.add(st);
    }
    if (this[st] !== before) this.g.log(`${this.label}: ${STATUS_NAMES[st]} ${st === 'poison' || st === 'soak' ? '+' + x + ' (now ' + this[st] + ')' : this[st] + ' turn(s)'}`, 'status');
  }
  heal(x) {
    if (x <= 0 || this.dead) return;
    const old = this.hp; this.hp = Math.min(this.maxhp, this.hp + x);
    if (this.hp > old) this.g.log(`${this.label} heals ${this.hp - old} → ${this.hp} HP`, 'heal');
  }
  hp_eff() { return Math.max(1, this.hp + this.armor); }
  get label() { return `${this.pname} ${this.NAME}`; }

  // Transform into another card form, keeping status effects.
  become(Cls, id, hp = null) {
    const keep = {}; for (const k of ['burn', 'poison', 'para', 'holy', 'blacken', 'negated', 'soak', 'fresh', 'fails', 'dealt_log', 'taken_log', 'disabled']) keep[k] = this[k];
    Object.setPrototypeOf(this, Cls.prototype);
    this.cardId = id; delete this._elem;
    const c = CARDS[id];
    this.base = { R: c.R, P: c.P, S: c.S };
    this.bonus = { R: 0, P: 0, S: 0 };
    this.blk_base = c.block || 0;   // block cooldown carries over between forms
    this.noblock = c.block === null || c.block === undefined;
    this.speed = c.dodge ? (c.dodge.chance !== undefined ? ['chance', c.dodge.chance] : c.dodge.count !== undefined ? ['count', c.dodge.count] : ['cd', c.dodge.cd]) : null;
    this.dodges_left = this.speed && this.speed[0] === 'count' ? this.speed[1] : 0;
    this.dodge_cd = 0;
    this.block_uses = c.blockUses ?? null;
    this.armor = c.armor || 0;
    if (hp !== null) this.hp = hp;
    this.maxhp = Math.max(this.hp, c.hp || this.hp);
    Object.assign(this, keep);
    if (this.STATUS_IMMUNE) this.burn = this.poison = this.para = this.holy = this.blacken = 0;
    this.dead = false;
    this.init();
    this.g.log(`${this.pname} becomes ${this.NAME}!`, 'big');
  }

  // Can this character attempt a dodge right now? (for human prompts)
  can_dodge() {
    if (!this.speed || this.no_dodge > 0) return false;
    if (this.speed[0] === 'count') return this.dodges_left > 0;
    if (this.speed[0] === 'cd') return this.dodge_cd === 0;
    return true;
  }
  // Ice element: -5% dodge per Frost stack, plus an extra 5% at 3 stacks.
  frost_pen() { const n = this.frost_stacks || 0; return 0.05 * n + (n >= 3 ? 0.05 : 0); }
  dodge_chance() { return this.speed[0] === 'chance' ? Math.max(0, Math.min(0.95, this.speed[1] + this.dodge_bonus - this.frost_pen())) : 1.0; }
  forced_dodge(dmg) { return false; }
  // Damage negation offered before a hit lands: return a label, or null.
  negate_offer(dmg) { return null; }
  auto_negate(dmg) { return false; }
  do_negate() {}
  would_dodge(dmg) {
    if (!this.speed || this.no_dodge > 0 || dmg <= 0) return null;
    const kind = this.speed[0];
    if (kind === 'count') {
      if (this.dodges_left > 0 && (dmg >= 20 || dmg >= this.hp)) return 1.0;
      return null;
    }
    if (kind === 'cd') {
      if (this.dodge_cd === 0 && dmg >= 10) return 1.0;
      return null;
    }
    const p = Math.max(0, Math.min(0.95, this.speed[1] + this.dodge_bonus - this.frost_pen()));
    const pen = 10 * (this.fails + 1);
    if (dmg >= this.hp || p * dmg >= (1 - p) * pen * 1.2) return p;
    return null;
  }
}

const STATUS_NAMES = { burn: 'Burn', poison: 'Poison', para: 'Paralysis', holy: 'Holy', blacken: 'Blacken', negated: 'Negated', soak: 'Soak' };

class Game {
  constructor(idA, idB, autoA, autoB, onLog, skins = [false, false]) {
    this.turn = 0; this.flags = new Set(); this.poison_lock = new Map();
    this.onLog = onLog || (() => {});
    this.logs = [];
    this.a = makeChar(idA, this, autoA); this.b = makeChar(idB, this, autoB);
    this.a.skin = skins[0] === true ? 1 : (+skins[0] || 0); this.b.skin = skins[1] === true ? 1 : (+skins[1] || 0);
    this.a.pname = 'P1'; this.b.pname = 'P2';
    this.a._opp = this.b; this.b._opp = this.a;
    this.a.setup(); this.b.setup();
    this.mix = new Map();
    this.a.match_start(); this.b.match_start();
    this.maxturns = 50;
    this.over = null;
    // UI hook for decisions made while a turn resolves (dodge? negate?). Returns a Promise<boolean>.
    this.ask = async (p, q) => false;
  }
  chaosActive() { return !!(this.a.card.chaos || this.b.card.chaos); }
  clearChaos() { if (this.chaosActive()) for (const p of [this.a, this.b]) { p.holy = 0; p.blacken = 0; } }
  log(s, kind = '') { this.logs.push({ s, kind, turn: this.turn }); this.onLog(s, kind); }

  // ---------------- outcome (pure) ----------------
  clash(A, x, B, y) {
    let ev = [];
    let r = A.special_clash(x, B, y); if (r !== null) return r;
    r = B.special_clash(y, A, x); if (r !== null) return r;
    const xb = x === 'B', yb = y === 'B';
    if (xb && yb) return [['bothblock']];
    if (xb || yb) {
      const [blk, att, am] = xb ? [A, B, y] : [B, A, x];
      const sp = att.special(am);
      if (att.unblockable(am) || (sp && !sp.blockable)) {
        ev.push(['hit', att, blk, am, att.atk(am), { unblockable: true }]);
        ev.push(['blockfail', blk]);
        return ev;
      }
      const vb = att.vs_block(am);
      if (vb !== null) {
        ev.push(['hit', att, blk, am, vb, { vsblock: true }]);
        ev.push(['blockfail', blk]);
        return ev;
      }
      const amt = att.atk(am);
      ev.push(['blocked', blk, att, am, amt]);
      ev = ev.concat(blk.block_events(am, amt));
      return ev;
    }
    const sx = A.special(x), sy = B.special(y);
    if (sx || sy) r = this.special_result(A, x, sx, B, y, sy);
    else if (x === y) r = 'tie';
    else if (BEATS[x] === y) r = 'A';
    else r = 'B';
    if (r === 'tie') {
      if (A.wins_ties() && !B.wins_ties()) r = 'A';
      else if (B.wins_ties() && !A.wins_ties()) r = 'B';
    }
    if (r === 'tie') {
      ev.push(['tie', A, x, y]); ev.push(['tie', B, y, x]);
      ev = ev.concat(A.tie_events(x, y), B.tie_events(y, x));
      return ev;
    }
    const [W, wm, L, lm] = r === 'A' ? [A, x, B, y] : [B, y, A, x];
    let dmg = W.atk(wm);
    dmg += L.extra_on_loss(lm, dmg);
    const sp = W.special(wm);
    const flags = {};
    if (sp && sp.ignoreDodge) flags.ignore_dodge = true;
    ev.push(['hit', W, L, wm, dmg, flags]);
    ev.push(['lose', L, lm, wm]);
    return ev;
  }
  special_result(A, x, sx, B, y, sy) {
    if (sx && sy) {
      if (sx.beatsAll && !sy.beatsAll) return 'A';
      if (sy.beatsAll && !sx.beatsAll) return 'B';
      return 'tie';
    }
    if (sx) {
      if (sx.beatsAll || sx.beats.has(y)) return 'A';
      if (sx.loses.has(y)) return 'B';
      return 'tie';
    }
    if (sy.beatsAll || sy.beats.has(x)) return 'B';
    if (sy.loses.has(x)) return 'A';
    return 'tie';
  }
  outcome(A, x, B, y) {
    const xs = A.hands(x), ys = B.hands(y);
    let ev = [];
    if (xs.length > 1) for (const h of xs) ev = ev.concat(this.clash(A, h, B, ys[0]));
    else if (ys.length > 1) for (const h of ys) ev = ev.concat(this.clash(A, xs[0], B, h));
    else ev = this.clash(A, xs[0], B, ys[0]);
    ev = ev.concat(A.extra_events(x, y), B.extra_events(y, x));
    return ev;
  }

  // ---------------- AI evaluation ----------------
  exp_hit(att, dfd, dmg, flags, src = 'atk') {
    if (dmg <= 0) return 0;
    let e = dmg;
    if (src === 'atk' && att.para > 0) e *= 0.5;
    if (dfd.immune_damage) return 0;
    if (src === 'atk' && dfd.summons && dfd.summons.length) return 0;
    if (src === 'atk' && !flags.ignore_dodge) {
      const p = dfd.would_dodge(dmg);
      if (p !== null) e = (1 - p) * (e + 10 * (dfd.fails + 1));
    }
    return Math.max(0, e - dfd.dmg_reduction + (src === 'atk' ? dfd.extra_taken : 0));
  }
  value(A, x, B, y) {
    const ev = this.outcome(A, x, B, y);
    let dA = 0, dB = 0, bonus = 0;
    for (const e of ev) {
      const t = e[0];
      if (t === 'hit') { const [, W, L, m, dmg, fl] = e; const d = this.exp_hit(W, L, dmg, fl); if (L === B) dB += d; else dA += d; bonus += W.bonus_value(m, null, 'hit') * (W === A ? 1 : -1); }
      else if (t === 'abil') { const [, , tgt, amt] = e; if (tgt === B) dB += amt; else dA += amt; }
      else if (t === 'heal') { const [, who, amt] = e; if (who === A) dA -= amt * 0.8; else dB -= amt * 0.8; }
      else if (t === 'bonus') { const [, who, val] = e; bonus += who === A ? val : -val; }
      else if (t === 'blocked') { const [, blk, , am] = e; bonus += blk.bonus_value('B', am, 'blocked') * (blk === A ? 1 : -1); }
    }
    let v = Math.min(dB, B.hp_eff() * 1.2) / B.hp_eff() - Math.min(dA, A.hp_eff() * 1.2) / A.hp_eff() + bonus;
    if (A.is_block(x)) { v -= BLOCK_COST * (A.blk_base + A.soak); if (A.poison > 0) v += 30 / A.hp_eff(); }
    if (B.is_block(y)) { v += BLOCK_COST * (B.blk_base + B.soak); if (B.poison > 0) v -= 30 / B.hp_eff(); }
    if (A.cursed && x === A.cursed) v -= 25 / A.hp_eff();
    if (B.cursed && y === B.cursed) v += 25 / B.hp_eff();
    return v;
  }
  // Equilibrium mixes for both players this turn.
  solve() {
    const a = this.a, b = this.b;
    const ma = a.moves(), mb = b.moves();
    const M = ma.map(x => mb.map(y => this.value(a, x, b, y)));
    const [xa, yb] = solveZeroSum(M);
    this.mix = new Map([[a, Object.fromEntries(ma.map((m, i) => [m, xa[i]]))], [b, Object.fromEntries(mb.map((m, i) => [m, yb[i]]))]]);
    return this.mix;
  }
  aiPick(p, level) {
    const mix = this.mix.get(p);
    const ks = Object.keys(mix);
    if (level === 'easy') return ks[Math.floor(Math.random() * ks.length)];
    let r = Math.random(), acc = 0;
    for (const k of ks) { acc += mix[k]; if (r <= acc) return k; }
    return ks[ks.length - 1];
  }

  // ---------------- applying ----------------
  async deliver(att, dfd, m, dmg, flags, src = 'atk') {
    if (dmg <= 0 || dfd.dead) return 0;
    if (src === 'atk' && att.para > 0) {
      if (Math.random() < 0.5) {
        this.log(`Paralysis coin flip: tails. ${att.label}'s hit does no damage`, 'miss');
        att.on_para_fail();
        return 0;
      }
      this.log(`Paralysis coin flip: heads. ${att.label}'s hit goes through`, 'status');
    }
    if (src === 'atk' && !flags.ignore_dodge && !flags.free) {
      let p = null;
      if (dfd.forced_dodge(dmg)) p = 1.0;
      else if (dfd.auto) p = dfd.would_dodge(dmg);
      else if (dfd.can_dodge() && dmg > 0) {
        const ch = dfd.dodge_chance();
        const yes = await this.ask(dfd, { kind: 'dodge', dmg, chance: ch, att, m, fails: dfd.fails });
        p = yes ? ch : null;
      }
      if (p !== null) {
        const kind = dfd.speed ? dfd.speed[0] : 'forced'; let ok;
        if (kind === 'forced') ok = true;
        else if (kind === 'count') { dfd.dodges_left -= 1; ok = true; }
        else if (kind === 'cd') { dfd.dodge_cd = dfd.speed[1] + 1; ok = true; }
        else {
          const roll = 1 + Math.floor(Math.random() * 20), need = Math.round(20 * (1 - p)) + 1; ok = roll >= need;
          this.log(`${dfd.label} tries to dodge (${Math.round(p * 100)}%): rolled ${roll}`, 'roll');
          if (this.onRoll) await this.onRoll({ who: dfd, roll, need, ok, chance: p });   // UI: show the D20
        }
        if (ok) {
          this.log(`${dfd.label} dodges ${dmg} damage!`, 'dodge');
          dfd.on_dodge(att);
          return 0;
        }
        dfd.fails += 1;
        dmg += 10 * dfd.fails;
        this.log(`${dfd.label} fails the dodge: +${10 * dfd.fails} damage`, 'miss');
      }
    }
    const neg = dfd.negate_offer(dmg);
    if (neg) {
      const yes = dfd.auto ? dfd.auto_negate(dmg) : await this.ask(dfd, { kind: 'negate', dmg, label: neg, att, m });
      if (yes) dfd.do_negate();
    }
    return this.damage(dfd, dmg, src, att);
  }
  damage(dfd, dmg, src, att = null) {
    if (dfd.dead || dmg <= 0) return 0;
    if (dfd.immune_damage) { this.log(`${dfd.label} takes no damage`, 'miss'); return 0; }
    if (src === 'atk') dmg += dfd.extra_taken;
    dmg = Math.max(0, dmg - dfd.dmg_reduction);
    dmg = dfd.absorb(dmg, src);
    if (dmg <= 0) return 0;
    if (dfd.armor > 0 && src !== 'status') {
      const a = Math.min(dfd.armor, dmg);
      dfd.armor -= a; dmg -= a;
      this.log(`${dfd.label}'s armor absorbs ${a}`, 'armor');
      if (src === 'atk') dfd.on_armor_hit(a);
    }
    if (dmg <= 0) return 0;
    let dealt;
    if (dmg >= dfd.hp && dfd.lethal_save(dmg)) {
      dealt = Math.max(0, dfd.hp - 5); dfd.hp = 5;
      this.log(`${dfd.label} survives a fatal blow at 5 HP!`, 'big');
    } else { dealt = dmg; dfd.hp -= dmg; }
    dfd.taken_log[this.turn] = (dfd.taken_log[this.turn] || 0) + dealt;
    if (att) att.dealt_log[this.turn] = (att.dealt_log[this.turn] || 0) + dealt;
    const srcName = src === 'atk' ? '' : src === 'status' ? ' (status)' : ' (ability)';
    this.log(`${dfd.label} takes ${dealt}${srcName} → ${Math.max(0, dfd.hp)} HP`, src === 'atk' ? 'dmg' : 'dmg2');
    dfd.on_damaged(dealt, src);
    if (att && src === 'atk') att.on_dealt(dealt, src);
    this.check_death(dfd);
    return dealt;
  }
  check_death(p) {
    if (p.hp <= 0 && !p.dead) {
      p.dead = true;
      if (p.on_death()) p.dead = false;
    }
  }
  async apply(A, x, B, y, predictions) {
    for (const [P, Q, qm] of [[A, B, y], [B, A, x]]) {
      if (P.compass_ready && P.compass_ready()) {
        let g = predictions ? predictions.get(P) : undefined;
        if (g === undefined) { // AI: guess from the opponent's equilibrium mix
          const mix = this.mix.get(Q) || {};
          const ks = Object.keys(mix);
          if (ks.length) { let r = Math.random(), acc = 0; g = ks[ks.length - 1]; for (const k of ks) { acc += mix[k]; if (r <= acc) { g = k; break; } } }
        }
        if (g) {
          P.cn_cd = P.constructor.CN || 3;
          P._force = (g === qm);
          this.log(`${P.label} uses Compass Needle, predicting ${moveName(Q, g)}: ${P._force ? 'correct!' : 'wrong'}`, P._force ? 'big' : '');
        }
      }
    }
    const ev = this.outcome(A, x, B, y);
    for (const [P, m] of [[A, x], [B, y]]) {
      const hs = P.hands(m);
      if (hs.some(h => P.is_block(h))) P.use_block();
      for (const h of hs) if (!P.is_block(h)) P.on_attack_used(h);
      P.prev_move = P.last_move; P.last_move = m;
    }
    for (const P of [A, B]) P._force = false;
    // describe outcome
    for (const e of ev) {
      const t = e[0];
      if (t === 'hit') {
        const [, W, L, m, dmg, fl] = e;
        let s = `${W.label}'s ${moveName(W, m)} hits for ${dmg}`;
        if (fl.unblockable) s += ' (unblockable)'; if (fl.vsblock) s += ' (breaks the block)';
        this.log(s, 'hit');
        const dealt = await this.deliver(W, L, m, dmg, fl);
        let lm = null; for (const e2 of ev) if (e2[0] === 'lose' && e2[1] === L) lm = e2[2];
        W.on_win(m, dealt, lm);
        this.iceHit(W, L, m, dealt);
        if (W.after_win_ask) await W.after_win_ask();
      } else if (t === 'lose') { const [, L, lm, wm] = e; L.on_lose(lm, wm); }
      else if (t === 'tie') { const [, P, m, om] = e; if (P === A) this.log(`Draw: ${moveName(A, x)} vs ${moveName(B, y)}`, 'tie'); P.on_tie(m, om); }
      else if (t === 'blocked') { const [, blk, att, am, amt] = e; this.log(`${blk.label} blocks ${att.label}'s ${moveName(att, am)} (${amt})`, 'block'); blk.on_block_success(am, amt); att.on_blocked(am); }
      else if (t === 'bothblock') this.log('Both players block', 'tie');
      else if (t === 'blockfail') { }
      else if (t === 'abil') { const [, src, tgt, amt] = e; if (amt > 0) this.damage(tgt, amt, 'ability', src); }
      else if (t === 'heal') { const [, who, amt] = e; who.heal(amt); }
      else if (t === 'call') e[1]();
    }
    for (const [P, m] of [[A, x], [B, y]]) {
      if (P.cursed && m === P.cursed && !P.dead) { this.log(`${P.label} used the cursed attack!`, 'big'); this.damage(P, 25, 'ability', P.opp); }
    }
  }
  async free_hit(att, dfd) {
    let m = argmaxBy(BASIC, k => att.atk(k));
    if (!att.auto) m = (await this.ask(att, { kind: 'freehit', dfd })) || m;
    this.log(`${dfd.label} is defenceless: ${att.label} gets a free ${MOVE_NAMES[m]} for ${att.atk(m)}`, 'hit');
    const d = await this.deliver(att, dfd, m, att.atk(m), { free: true });
    att.on_win(m, d, null);
    this.iceHit(att, dfd, m, d);
  }
  // Ice element: each listed attack that hits applies 1 Frost, once per game (max 3).
  // Frost stays all game. 1: block CD +1. 2: 5 damage at turn start for 3 turns. 3: attacks -5, extra -5% dodge.
  iceHit(W, L, m, dealt) {
    const fm = W.card.frost;   // which attacks apply Frost, from the card (e.g. "RPS" or "R")
    if (!fm || !fm.includes(m) || dealt <= 0 || L.dead || L.STATUS_IMMUNE) return;
    if (!W.ice_used) W.ice_used = new Set();
    if (W.ice_used.has(m) || (L.frost_stacks || 0) >= 3) return;
    W.ice_used.add(m);
    L.frost_stacks = (L.frost_stacks || 0) + 1;
    this.log(`${L.label}: Frost ${L.frost_stacks}/3 (from ${moveName(W, m)})`, 'status');
    if (L.frost_stacks === 2) L.frostbite = 3;
  }
  // Frost from an ability (not the Ice element's once-per-attack Frost): add n stacks, never above cap (max 3).
  addFrost(L, n, cap = 3, why = '') {
    if (L.dead || L.STATUS_IMMUNE) return;
    const cur = L.frost_stacks || 0, next = Math.max(cur, Math.min(cap, 3, cur + n));
    if (next === cur) return;
    L.frost_stacks = next;
    this.log(`${L.label}: Frost ${next}/3${why ? ` (${why})` : ''}`, 'status');
    if (cur < 2 && next >= 2) L.frostbite = 3;
  }
  end_of_turn() {
    for (const p of [this.a, this.b]) {
      if (p.dead) continue;
      if (p.burn > 0) { const d = this.damage(p, 10, 'status'); p.burn -= 1; if (d > 0 && p.opp.on_opp_status_damage) p.opp.on_opp_status_damage(d); }
      if (p.poison > 0 && !p.dead) { const d = this.damage(p, 5 * p.poison, 'status'); if (d > 0 && p.opp.on_opp_status_damage) p.opp.on_opp_status_damage(d); }
    }
    for (const p of [this.a, this.b]) if (!p.dead) p.end_turn();
    for (const p of [this.a, this.b]) {
      for (const st of ['para', 'blacken', 'holy', 'negated']) {
        if (p.fresh.has(st)) continue;
        if (p[st] > 0) p[st] -= 1;
      }
      p.fresh = new Set();
      if (p.blk_cd > 0) p.blk_cd -= 1;
      if (p.dodge_cd > 0) p.dodge_cd -= 1;
      if (p.no_dodge > 0) p.no_dodge -= 1;
      for (const m of Object.keys(p.disabled)) { p.disabled[m] -= 1; if (p.disabled[m] <= 0) delete p.disabled[m]; }
      p.cursed = null;
    }
  }
  result() {
    const a = this.a, b = this.b;
    if (a.won_by_ability && !b.won_by_ability) return 1.0;
    if (b.won_by_ability && !a.won_by_ability) return 0.0;
    if (a.lost_by_ability && !b.lost_by_ability) return 0.0;
    if (b.lost_by_ability && !a.lost_by_ability) return 1.0;
    if (a.dead && b.dead) return 0.5;
    if (a.dead) return 0.0;
    if (b.dead) return 1.0;
    return null;
  }
  timeoutResult() {
    const fa = this.a.hp / this.a.maxhp, fb = this.b.hp / this.b.maxhp;
    if (Math.abs(fa - fb) < 0.05) return 0.5;
    return fa > fb ? 1.0 : 0.0;
  }

  // ---------------- turn flow used by the UI ----------------
  // 1) beginTurn() -> returns result or null.  2) UI offers choices. 3) if needsFreeHit() resolveFreeHit() else resolve(x,y)
  beginTurn() {
    this.turn += 1;
    this.log(`— Turn ${this.turn} —`, 'turn');
    for (const p of [this.a, this.b]) { p.cur_turn = this.turn; if (!p.dead) p.start_turn(); }
    for (const p of [this.a, this.b]) if (p.frostbite > 0 && !p.dead) {
      p.frostbite -= 1;
      this.log(`Frost bites ${p.label} (${p.frostbite} turn(s) left)`, 'status');
      const d = this.damage(p, 5, 'status');
      if (d > 0 && p.opp.on_opp_status_damage) p.opp.on_opp_status_damage(d);
    }
    this.clearChaos();
    return this.result();
  }
  // Re-sync state that depends on start-of-turn choices (e.g. block disabling).
  syncAll() { for (const p of [this.a, this.b]) if (p.sync) p.sync(); }
  // Called when moves are revealed: unused pending choices lapse or are auto-filled.
  afterChoices() {
    for (const p of [this.a, this.b]) if (p.after_choices) p.after_choices();
    this.syncAll();
  }
  needsFreeHit() { return this.a.vulnerable || this.b.vulnerable; }
  async resolveFreeHit() {
    const a = this.a, b = this.b, va = a.vulnerable, vb = b.vulnerable;
    a.vulnerable = b.vulnerable = false;
    if (va && !vb) await this.free_hit(b, a);
    else if (vb && !va) await this.free_hit(a, b);
    else this.log('Both players are defenceless; nothing happens', '');
    return this.finishTurn();
  }
  async resolve(x, y, predictions) {
    this.log(`${this.a.label}: ${moveName(this.a, x)}   vs   ${this.b.label}: ${moveName(this.b, y)}`, 'rev');
    await this.apply(this.a, x, this.b, y, predictions);
    return this.finishTurn();
  }
  finishTurn() {
    let r = this.result(); if (r !== null) return r;
    this.end_of_turn();
    r = this.result(); if (r !== null) return r;
    if (this.turn >= this.maxturns) { this.log(`Turn limit reached: higher HP % wins`, 'big'); return this.timeoutResult(); }
    return null;
  }
}

const MOVE_NAMES = { R: 'Rock', P: 'Paper', S: 'Scissors', B: 'Block' };
const MOVE_ICONS = { R: '✊', P: '✋', S: '✌️', B: '🛡️' };
function moveName(p, m) {
  if (MOVE_NAMES[m]) return MOVE_NAMES[m];
  const sn = p.constructor.SPECIAL_NAMES; if (sn && sn[m]) return sn[m][0];
  const sp = p.special && p.special(m);
  if (sp) return sp.label;
  if (p.moveLabel) return p.moveLabel(m);
  return m;
}
function moveIcon(p, m) {
  if (MOVE_ICONS[m]) return MOVE_ICONS[m];
  const sn = p.constructor.SPECIAL_NAMES; if (sn && sn[m]) return sn[m][1];
  const sp = p.special && p.special(m);
  if (sp) return sp.icon;
  if (p.moveIcon) return p.moveIcon(m);
  return '❔';
}
