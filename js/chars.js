// Character abilities, ported from balance/simulator/chars.py.
// Numbers that appear on the printed card (HP, block, R/P/S) live in cards.js.
// `this.auto` is true for the AI: it then makes the card's optional decisions with the
// simulator's heuristics. Human players get those decisions as buttons via choices()/choose().
'use strict';

const timer_stopped = (p) => p.g.flags.has(TIMER_FLAG);
const C = (id, label, desc) => ({ id, label, desc });

// ---------------------------------------------------------------- A2
class A2 extends Char {
  init() { this.berserk = false; }
  start_turn() {
    if (!this.ab() || !this.auto) return;
    const o = this.opp, add = { R: 10, P: 15, S: 15 };
    const kill_range = o.hp + o.armor <= Math.max(...BASIC.map(m => this.base[m] + add[m]));
    const danger = this.hp <= o.best_atk() + 5;
    this.berserk = (kill_range || danger) && this.hp > 5;
  }
  choices() {
    if (!this.ab()) return [];
    if (this.berserk) return [C('off', 'Turn Berserk OFF')];
    if (this.hp > 5) return [C('on', 'Turn Berserk ON', '+10 Rock, +15 Paper, +15 Scissors; take 5 at the end of each turn')];
    return [];
  }
  choose(id) { this.berserk = id === 'on'; this.g.log(`${this.label}: Berserk ${this.berserk ? 'ON' : 'OFF'}`, 'big'); }
  temp_bonus(m) { return this.berserk && this.ab() ? { R: 10, P: 15, S: 15 }[m] : 0; }
  end_turn() { if (this.berserk && this.ab()) this.g.damage(this, 5, 'ability'); }
  lethal_save(dmg) { if (this.berserk && this.hp > 5) { this.berserk = false; return true; } return false; }
  info() { return [this.berserk ? 'Berserk ON' : 'Berserk off']; }
}

class Acnologia extends Char {
  end_turn() { if (this.cur_turn > 5 && this.ab() && !timer_stopped(this)) this.g.damage(this, 5, 'ability'); }
  block_events(om, amt) {
    if (!this.ab()) return [];
    const t = this.g.turn - 1, mine = this.taken_log[t] || 0, theirs = this.dealt_log[t] || 0;
    return [['bonus', this, (mine - theirs) / this.opp.hp_eff() * 0.8 + 0.05]];
  }
  on_block_success(om, amt) {
    if (!this.ab()) return;
    const t = this.g.turn - 1;
    this.g.log(`${this.label}: Time Manipulation undoes last turn's damage`, 'big');
    this.heal(this.taken_log[t] || 0);
    this.opp.heal(this.dealt_log[t] || 0);
    this.g.damage(this, 5, 'ability');
    this.opp.inflict('blacken', 2);
  }
  info() { return [this.cur_turn >= 5 ? 'Separated Body: -5/turn' : `Separated Body after turn 5`]; }
}

class Akaza extends Char {
  static CN = 4;   // set after use, ticks down the same turn: 3-turn cooldown
  init() { this.cn_cd = 0; }
  end_turn() { if (this.cn_cd > 0) this.cn_cd -= 1; }
  compass_ready() { return this.cn_cd === 0 && this.ab(); }
  needsPrediction() { return this.compass_ready(); }
  special_clash(x, B, y) {
    if (!this._force || !BASIC.includes(x) || y === 'B' || B.is_block(y)) return null;
    const natural = BASIC.includes(y) && BEATS[x] === y;
    const dmg = this.atk(x) * (natural ? 2 : 1);
    return [['hit', this, B, x, dmg, {}], ['lose', B, y, x]];
  }
  bonus_value(x, ox, outcome) { return this.cn_cd === 0 && outcome === 'hit' ? 0.04 : 0; }
  info() { return [this.cn_cd === 0 ? 'Compass Needle ready' : `Compass Needle: ${this.cn_cd} turn(s)`]; }
}

const ELEM_STATUS = { Fire: 'burn', Water: 'soak', Poison: 'poison', Lightning: 'para' };
const ESCATON = 8;   // Escaton Judgement counter needed
class Alatreon extends Char {
  init() { this.escaton = 0; this.elem = 'Poison'; this.shift_cd = 0; }
  get ELEM() { return this.elem; }
  immune_status(st) { return ELEM_STATUS[this.elem] === st; }
  temp_bonus(m) { return this.escaton >= ESCATON && 'PS'.includes(m) && this.ab() ? 20 : 0; }
  on_attack_used(m) { if ('PS'.includes(m)) this.escaton += 1; }
  on_block_used() { this.escaton += 1; }
  start_turn() { this.judgement = this.escaton >= ESCATON && this.ab(); if (this.judgement) this.g.log(`${this.label}: Escaton Judgement!`, 'big'); this.sync(); }
  after_choices() { this.sync(); }
  sync() {
    if (this.escaton >= ESCATON && this.ab()) { this.opp.block_disabled_by.add('escaton'); this.noblock = true; }
    else { this.opp.block_disabled_by.delete('escaton'); this.noblock = false; }
  }
  choices() {
    if (this.shift_cd > 0 || !this.ab()) return [];
    return Object.keys(ELEM_STATUS).filter(e => e !== this.elem).map(e => C(e, `Shift to ${e}`, `Rock wins inflict ${STATUS_NAMES[ELEM_STATUS[e]]}; immune to it`));
  }
  choose(e) { this.elem = e; this.shift_cd = 3; this.g.log(`${this.label} shifts to ${e}`, 'big'); }
  end_turn() {
    if (this.shift_cd > 0) this.shift_cd -= 1;
    // Escaton Judgement is spent after its turn: the counter goes back to 0
    if (this.judgement) { this.judgement = false; this.escaton = 0; this.sync(); this.g.log(`${this.label}: Escaton Judgement ends, counter back to 0`, 'status'); }
  }
  on_win(m, dealt, om) {
    if (m === 'R' && this.ab()) {
      const o = this.opp;
      if (this.escaton >= ESCATON) { o.inflict('burn', 1); o.inflict('soak', 1); o.inflict('poison', 1); o.inflict('para', 1); }
      else o.inflict(ELEM_STATUS[this.elem], 1);
    }
  }
  bonus_value(x, ox, outcome) { return x === 'R' && outcome === 'hit' ? 15 / this.opp.hp_eff() : 0; }
  info() { return [`Element: ${this.elem}`, this.judgement ? 'Escaton Judgement this turn!' : `Escaton: ${Math.min(ESCATON, this.escaton)}/${ESCATON}`]; }
}

class Alfaune extends Char {
  init() { this.curse_next = null; this.curse_pending = false; this.strangle_pending = false; }
  on_win(m, dealt, om) {
    if (dealt > 0 && this.ab()) {
      if (this.auto) { const o = this.opp; this.curse_next = argmaxBy(BASIC, k => o.atk(k)); }
      else this.curse_pending = true;
    }
  }
  start_turn() { if (this.curse_next) { this.opp.cursed = this.curse_next; this.curse_next = null; } }
  choices() {
    const out = [];
    if (this.curse_pending) for (const m of BASIC) out.push({ ...C('curse' + m, `Curse their ${MOVE_NAMES[m]}`, '25 damage if they use it this turn'), required: true });
    if (this.strangle_pending) for (const m of BASIC) out.push({ ...C('str' + m, `Strangle their ${MOVE_NAMES[m]}`, 'Disabled for 2 turns'), required: true });
    return out;
  }
  choose(id) {
    if (id.startsWith('curse')) { this.opp.cursed = id[5]; this.curse_pending = false; this.g.log(`${this.label} curses ${this.opp.label}'s ${MOVE_NAMES[id[5]]}`, 'big'); }
    else { this.opp.disabled[id[3]] = 2; this.strangle_pending = false; this.g.log(`${this.label} strangles ${this.opp.label}'s ${MOVE_NAMES[id[3]]}`, 'big'); }
  }
  after_choices() {
    const o = this.opp;
    if (this.curse_pending) { this.curse_pending = false; o.cursed = argmaxBy(BASIC, k => o.atk(k)); this.g.log(`${this.label} curses ${o.label}'s ${MOVE_NAMES[o.cursed]}`, 'big'); }
    if (this.strangle_pending) { this.strangle_pending = false; const b = argmaxBy(BASIC, k => o.atk(k)); o.disabled[b] = 2; this.g.log(`${this.label} strangles ${o.label}'s ${MOVE_NAMES[b]}`, 'big'); }
  }
  tie_events(m, om) {
    if (m === 'S' && this.ab() && !this.opp.cursed) return [['call', () => this.opp.inflict('poison', 1)], ['bonus', this, 10 / this.opp.hp_eff()]];
    return [];
  }
  on_block_success(om, amt) {
    if (!this.ab()) return;
    if (this.auto) { const o = this.opp; o.disabled[argmaxBy(BASIC, k => o.atk(k))] = 3; }
    else this.strangle_pending = true;
  }
  bonus_value(x, ox, outcome) { return outcome === 'blocked' ? 0.12 : outcome === 'hit' ? 0.06 : 0; }
}

class Amaterasu extends Char {
  init() { this.swap_turns = 0; }
  would_dodge(dmg) {
    if (this.no_dodge > 0 || this.dodges_left <= 0 || dmg <= 0) return null;
    const o = this.opp;
    const mine = this.base.R + this.base.P + this.base.S, theirs = o.base.R + o.base.P + o.base.S;
    if (theirs > mine || dmg >= 25 || dmg >= this.hp) return 1.0;
    return null;
  }
  on_dodge(attacker) {
    if (!this.ab() || this.swap_turns > 0) return;
    const o = this.opp;
    [this.base, o.base] = [o.base, this.base];
    this.swap_turns = 3; this.no_dodge = 3; o.no_dodge = 3;
    o.block_disabled_by.add('sunrise');
    this.g.log('Sunrise: attack stats swapped for 3 turns, no block or dodge', 'big');
  }
  end_turn() {
    if (this.swap_turns > 0) {
      this.swap_turns -= 1;
      if (this.swap_turns === 0) { const o = this.opp; [this.base, o.base] = [o.base, this.base]; o.block_disabled_by.delete('sunrise'); this.g.log('Sunrise ends: stats swap back', 'big'); }
    }
  }
  info() { return this.swap_turns ? [`Sunrise: ${this.swap_turns} turn(s)`] : []; }
}

class AstaDemon extends Char {
  static STATUS_IMMUNE = true;
  on_win(m, dealt, om) { if (dealt > 0 && this.ab()) this.opp.inflict('negated', 1); }
}
class Asta extends Char {
  on_win(m, dealt, om) { if (dealt > 0 && this.ab()) this.opp.inflict('negated', 1); }
  on_block_used() { if (this.ab()) this.burn = this.poison = this.para = this.blacken = 0; }
  on_death() { this.become(AstaDemon, 'asta_demon', 70); return true; }
  hp_eff() { return Math.max(1, this.hp + 70); }
  info() { return ['Demon Form at 0 HP']; }
}

class Axuris extends Char {
  on_armor_hit(a) { if (this.ab()) this.opp.inflict('poison', 1); }
  temp_bonus(m) { return this.opp.poison > 0 && this.ab() ? (m === 'S' ? 10 : 5) : 0; }
  on_win(m, dealt, om) { if (dealt > 0 && this.ab() && this.opp.poison > 0) this.opp.poison -= 1; }
  on_blocked(m) { if (m === 'S' && this.ab() && this.opp.poison > 0) this.opp.poison += 1; }
  end_turn() { if (this.cur_turn % 5 === 0 && this.ab()) this.armor = Math.min(20, this.armor + 5); }
}

class Azen3 extends Char {
  temp_bonus(m) { return m === 'S' && this.ab() ? 5 * Math.floor((100 - Math.max(0, this.hp)) / 10) : 0; }
  on_win(m, dealt, om) { if (m === 'P' && this.hp <= 70 && this.ab()) this.opp.inflict('para', 1); }
  on_death() {
    if (this.ab()) {
      this.g.log(`${this.label} self-destructs!`, 'big');
      this.g.damage(this.opp, 10, 'ability', this);
      if (this.opp.dead) this.won_by_ability = true;
    }
    return false;
  }
}

class Ban extends Char {
  init() { this.fest = 0; this.used = false; this.saved = null; }
  start_turn() { if (this.auto && !this.used && this.ab()) this.hunterFest(); }
  choices() { return !this.used && this.ab() ? [C('fest', 'Hunter Fest', 'Steal up to 50 attack points for 4 turns, then both reset')] : []; }
  choose() { this.hunterFest(); }
  hunterFest() {
    const o = this.opp;
    this.used = true; this.fest = timer_stopped(this) ? 999 : 4;
    this.saved = [{ ...this.base }, { ...o.base }];
    let pool = 50, stolen = 0;
    while (pool > 0) { const m = argmaxBy(BASIC, k => o.base[k]); if (o.base[m] <= 5) break; o.base[m] -= 5; pool -= 5; stolen += 5; }
    let i = 0; while (stolen > 0) { this.base[BASIC[i % 3]] += 5; stolen -= 5; i++; }
    this.g.log(`${this.label}: Hunter Fest! Stole ${50 - pool} attack points`, 'big');
  }
  end_turn() {
    if (this.fest > 0) {
      this.fest -= 1;
      if (this.fest === 0) { [this.base, this.opp.base] = this.saved; this.g.log('Hunter Fest ends: stats reset', 'big'); }
    }
  }
  info() { return this.fest ? [`Hunter Fest: ${this.fest} turn(s)`] : this.used ? ['Hunter Fest used'] : ['Hunter Fest ready']; }
}

// ---------------------------------------------------------------- Beheaded
const WEAPONS = { CS: ['Cursed Sword', 0, 'beheaded_cs'], LS: ['Light Sword', 950, 'beheaded_ls'], TR: ['Abyssal Trident', 1200, 'beheaded_tr'],
  AS: ['Assault Shield', 1250, 'beheaded_as'], MM: ['Magic Missiles', 1300, 'beheaded_mm'], TS: ['Tombstone', 1300, 'beheaded_ts'], IS: ['Ice Shards', 1450, 'beheaded_is'] };
class Beheaded extends Char {
  init() {
    this.weapon = null; this.gold = 0; this.cells = 0; this.plan = 'LS';
    this.charged = false; this.after_block = false; this.blocked_last = false;
    this.wod_cd = 0; this.wod_active = false; this.triage_cd = 0; this.triage_left = 4; this.marks = 0; this.ties = 0;
  }
  setCells(n) { this.cells = n; this.extra_taken = 10 * n; }
  equip(w) {
    const id = WEAPONS[w][2], c = CARDS[id];
    this.weapon = w; this.cardId = id;
    if (w === 'CS') this.hp = 5;
    this.base = { R: c.R, P: c.P, S: c.S };
    if (c.block === null || c.block === undefined) this.noblock = true; else { this.noblock = false; this.blk_base = c.block; }
    this.armor = Math.max(this.armor, c.armor || 0);
    this.charged = false; this.marks = 0; this.ties = 0;
    this.opp.block_disabled_by.delete('doom');
    this.g.log(`${this.pname} Beheaded equips the ${WEAPONS[w][0]}!`, 'big');
  }
  start_turn() {
    if (this.auto && this.weapon === null && this.ab()) {
      const tgt = this.plan;
      if (tgt === 'CS' && this.cur_turn === 1) this.equip('CS');
      else if (tgt !== 'CS' && this.gold >= WEAPONS[tgt][1]) { this.gold -= WEAPONS[tgt][1]; this.equip(tgt); }
    }
    const w = this.weapon;
    if ((w === 'IS' || w === 'TS') && this.triage_left > 0 && this.triage_cd === 0 && this.maxhp - this.hp >= 10) {
      this.g.log(`${this.label}: Emergency Triage`, ''); this.heal(10); this.triage_left -= 1; this.triage_cd = 4;
    }
    this.after_block = this.blocked_last; this.blocked_last = false;
    this.sync();
  }
  sync() {
    const w = this.weapon;
    if (w === 'CS') this.opp.inflict('negated', 1);
    if (w === 'TS' && this.marks >= 2) this.opp.block_disabled_by.add('doom'); else this.opp.block_disabled_by.delete('doom');
  }
  weaponDesc(k) {
    const c = CARDS[WEAPONS[k][2]];
    const blk = c.block === null || c.block === undefined ? 'no block' : `block CD ${c.block}`;
    const hp = k === 'CS' ? 'HP becomes 5!' : 'keeps your HP';
    return `R${c.R} P${c.P} S${c.S} · ${blk}${c.armor ? ` · ${c.armor} armor` : ''} · ${hp}. ${c.text}`;
  }
  choices() {
    const out = [];
    if (this.cur_turn === 1 && this.weapon === null && this.cells < 4) out.push(C('cell', `Add a Boss Stem Cell (${this.cells}/4)`, '+100 gold per turn, but +10 damage taken from attacks'));
    if (this.ab()) for (const [k, [n, cost]] of Object.entries(WEAPONS)) {
      if (k === this.weapon) continue;
      if (k === 'CS' && this.cur_turn !== 1) continue;
      if (this.gold >= cost) out.push(C('buy' + k, `Buy ${n} (${cost} gold)`, this.weaponDesc(k)));
    }
    return out;
  }
  choose(id) {
    if (id === 'cell') { this.setCells(this.cells + 1); this.g.log(`${this.label} adds a stem cell (${this.cells})`, ''); return; }
    const k = id.slice(3); this.gold -= WEAPONS[k][1]; this.equip(k);
  }
  panel() {
    return { title: `Weapon shop · ${this.gold} gold`, items: Object.entries(WEAPONS).map(([k, [n, cost]]) => ({
      cardId: WEAPONS[k][2], label: `${n} · ${cost} gold`, note: k === this.weapon ? 'equipped' : (k === 'CS' && this.cur_turn > 1) ? 'turn 1 only' : this.gold >= cost ? 'affordable' : '',
    })) };
  }
  temp_bonus(m) {
    const w = this.weapon; let b = 0;
    if ((w === 'TR' || w === 'LS') && this.after_block) b += 10;
    if (w === 'TR' && this.charged) b += 20;
    if (w === 'LS' && this.marks >= 3) b += 10;
    if (w === 'TS' && this.marks >= 6) b += 10;
    return b;
  }
  extra_on_loss(m, dmg) { return this.weapon === 'TR' && this.charged ? 20 : 0; }
  unblockable(m) { return this.weapon === 'MM'; }
  // Wave of Denial: offered when a hit is about to land
  negate_offer(dmg) { return ['IS', 'LS', 'MM'].includes(this.weapon) && this.wod_cd === 0 && !this.wod_active && this.ab() ? 'Wave of Denial: negate all damage this turn (cooldown 8)' : null; }
  auto_negate(dmg) { return dmg >= 25 || dmg >= this.hp; }
  do_negate() { this.wod_active = true; this.wod_cd = 9; this.g.log(`${this.label}: Wave of Denial!`, 'dodge'); }
  absorb(dmg, src) { if (this.wod_active) { this.g.log('Wave of Denial negates the damage', 'dodge'); return 0; } return dmg; }
  on_win(m, dealt, om) {
    if (dealt > 0) this.gold += 100;
    const w = this.weapon;
    if (w === 'TR') { this.charged = dealt > 0; if (dealt > 0 && this.after_block) this.heal(15); }
    if (w === 'AS' && dealt > 0 && this.after_block) this.heal(5);
    if (w === 'IS' && dealt > 0 && this.after_block) { this.opp.vulnerable = true; this.g.log(`${this.opp.label} is frozen!`, 'big'); }
    if (w === 'TS' && dealt > 0) { if (this.marks >= 6) { this.heal(10); this.marks = 0; } else this.marks += 1; }
  }
  on_lose(m, om) { if (this.weapon === 'TR') this.charged = false; }
  on_tie(m, om) { if (this.weapon === 'CS') { this.ties += 1; if (this.ties >= 2) this.g.damage(this, 5, 'ability'); } }
  block_events(om, amt) { return this.weapon === 'AS' ? [['abil', this, this.opp, 10]] : []; }
  on_block_success(om, amt) {
    this.gold += 100; this.blocked_last = true;
    if (this.weapon === 'LS' && this.marks < 3) this.marks += 1;
    if (this.weapon === 'TS') { this.marks += 1; this.blk_cd = Math.max(1, Math.floor(this.blk_cd / 2)); }
  }
  end_turn() {
    this.gold += 100 + 100 * this.cells;
    this.wod_active = false;
    if (this.wod_cd > 0) this.wod_cd -= 1;
    if (this.triage_cd > 0) this.triage_cd -= 1;
  }
  bonus_value(x, ox, outcome) { return outcome === 'blocked' ? 0.08 : 0; }
  info() {
    const out = [`Gold: ${this.gold}`, `Stem cells: ${this.cells}`];
    if (this.weapon === 'CS') out.push(`Ties: ${this.ties}/2 (2nd tie = 5 damage)`);
    if (this.weapon === 'LS' || this.weapon === 'TS') out.push(`Marks: ${this.marks}`);
    if (this.weapon === 'TR' && this.charged) out.push('Charged (+20)');
    if (['IS', 'LS', 'MM'].includes(this.weapon)) out.push(this.wod_cd ? `Wave of Denial: ${this.wod_cd}` : 'Wave of Denial ready');
    return out;
  }
}

class Chronos extends Char {
  init() { this.g.flags.add(TIMER_FLAG); }
  start_turn() {
    if (this.ab()) this.g.flags.add(TIMER_FLAG); else this.g.flags.delete(TIMER_FLAG);
    const o = this.opp, self = this;
    if (!o._chronos_hook) {
      o._chronos_hook = true;
      o.on_para_fail = function () { Object.getPrototypeOf(this).on_para_fail.call(this); if (self.ab()) self.g.damage(o, 5, 'ability', self); };
    }
  }
  on_damaged(amt, src) { if (src === 'atk' && this.ab()) this.opp.inflict('para', 2); }
  info() { return ['Round timer stopped']; }
}

class CodeScar extends Char {
  init() { this.vanish = false; this.lock = 0; this._boosted = false; }
  temp_bonus(m) { return m === 'P' && this.vanish && this.ab() ? 10 : 0; }
  on_block_success(om, amt) { if (this.ab()) this.vanish = true; }
  on_attack_used(m) { if (m === 'P' && this.vanish) { this.vanish = false; this.lock = 2; this._boosted = true; } else this._boosted = false; }
  on_win(m, dealt, om) { if (m === 'P' && this._boosted) this.opp.inflict('poison', 2); }
  on_blocked(m) { if (m === 'P' && this._boosted) this.opp.inflict('poison', 1); }
  can_block() { return this.lock === 0 && super.can_block(); }
  end_turn() { if (this.lock > 0) this.lock -= 1; }
  bonus_value(x, ox, outcome) { return outcome === 'blocked' ? 0.1 : 0; }
  info() { return this.vanish ? ['Vanish: Paper boosted'] : []; }
}

class Darkrai extends Char {
  init() { this.awake_rounds = 0; this.nightmare = false; }
  ready() { return this.awake_rounds >= 7 && this.ab() && !timer_stopped(this); }
  start_turn() {
    this.nightmare = false;
    if (this.auto && this.ready()) this.cast();
  }
  cast() { this.awake_rounds = 0; this.nightmare = true; this.opp.vulnerable = true; this.g.log(`${this.label}: Nightmare! ${this.opp.label} falls asleep`, 'big'); }
  choices() { return this.ready() && !this.nightmare ? [C('nightmare', 'Cast Nightmare', 'Opponent falls asleep: you get a free Dreameater attack (pick heal, damage, or half of both)')] : []; }
  choose() { this.cast(); }
  temp_bonus(m) { return this.nightmare ? { R: 15, P: 40, S: -10 }[m] : 0; }
  freeHitLabel(m) { if (!this.nightmare) return null; return { R: 'Rock: 20 damage + heal 20', P: 'Paper: 40 damage', S: 'Scissors: heal 40' }[m]; }
  on_win(m, dealt, om) {
    if (this.nightmare) { if (m === 'R') this.heal(20); if (m === 'S') this.heal(40); }
    else if (m === 'P' && this.ab()) this.opp.inflict('blacken', 1);
  }
  end_turn() { if (!this.nightmare) this.awake_rounds += 1; }
  info() { return [this.nightmare ? 'Dreameater active' : `Nightmare: ${Math.min(7, this.awake_rounds)}/7`]; }
}

class Defect extends Char {
  init() { this.orbs = []; }
  frost() { return this.ab() ? 5 * this.orbs.filter(o => o === 'frost').length : 0; }
  on_win(m, dealt, om) {
    if (!this.ab() || !BASIC.includes(m)) return;
    const orb = { R: 'dark', P: 'frost', S: 'light' }[m];
    if (this.orbs.length < 3) { this.orbs.push(orb); return; }
    if (this.auto) {
      // aim for three of a kind: replace an orb that doesn't match the new one (oldest first)
      let i = this.orbs.findIndex(o => o !== orb);
      if (i < 0) i = 0;
      this.orbs.splice(i, 1); this.orbs.push(orb);
    } else this.new_orb = orb;
  }
  async after_win_ask() {
    if (!this.new_orb) return;
    const orb = this.new_orb; this.new_orb = null;
    const opts = this.orbs.map((o, i) => ({ id: String(i), label: `Replace orb ${i + 1} (${o}) with ${orb}` }));
    opts.push({ id: 'keep', label: `Keep ${this.orbs.join(', ')} (discard the ${orb} orb)` });
    const pick = await this.g.ask(this, { kind: 'choose', text: `Your orbs are full. Slot the new ${orb} orb?`, options: opts });
    if (pick !== 'keep' && pick !== undefined && pick !== null && pick !== true && pick !== false) {
      const i = +pick; this.g.log(`${this.label} replaces a ${this.orbs[i]} orb with ${orb}`, 'status'); this.orbs[i] = orb;
    }
  }
  absorb(dmg, src) {
    const f = this.frost();
    if (f > 0 && src !== 'status') { const r = Math.min(f, dmg); if (r) this.g.log(`Frost orbs absorb ${r}`, 'armor'); dmg -= r; }
    return dmg;
  }
  end_turn() {
    if (!this.orbs.length || !this.ab()) return;
    const triple = this.orbs.length === 3 && new Set(this.orbs).size === 1, mult = triple ? 2 : 1;
    for (const o of this.orbs) {
      if (o === 'dark') {
        let done = false;
        for (const st of ['burn', 'para', 'blacken']) if (this[st] > 0) { this[st] = Math.max(0, this[st] - mult); done = true; break; }
        if (!done && this.poison > 0) this.poison = Math.max(0, this.poison - mult);
      } else if (o === 'frost') { /* passive: see absorb() */ }
      else this.g.damage(this.opp, 5 * mult, 'ability', this);
    }
    if (triple) {
      const [st, n] = { dark: ['blacken', 2], frost: ['frost', 2], light: ['para', 2] }[this.orbs[0]];
      if (st === 'frost') this.g.addFrost(this.opp, n, 2, 'three Frost orbs');   // Frost from this never goes above 2
      else this.opp.inflict(st, n);
      this.orbs = this.orbs.slice(0, 1);
    }
  }
  bonus_value(x, ox, outcome) { return outcome === 'hit' && x === 'S' ? 15 / this.opp.hp_eff() : outcome === 'hit' && x === 'P' ? 5 / this.opp.hp_eff() : 0; }
  info() { return [`Orbs: ${this.orbs.join(', ') || 'none'}`].concat(this.frost() ? [`Frost: -${this.frost()} damage taken`] : []); }
}

class Destroyah extends Char {
  tie_events(m, om) {
    if (m === 'R' && this.ab()) return [['call', () => this.opp.inflict('burn', 1)], ['bonus', this, 10 / this.opp.hp_eff()]];
    return [];
  }
}

class Diabolos extends Char {
  init() { this.favor = false; this.favor_pending = false; }
  can_block() { if (this.cur_turn <= 3 && this.ab() && !timer_stopped(this)) return false; return super.can_block(); }
  on_block_success(om, amt) {
    const o = this.opp;
    if (this.favor || !this.ab()) return;
    if (this.auto) { if (o.CLS === 'Technical') this.activate(); }
    else this.favor_pending = true;
  }
  activate() { this.favor = true; this.favor_pending = false; this.base = { R: 10, P: 15, S: 5 }; this.g.log(`${this.label}: Demon's Favor! Opponent's abilities negated for the rest of the game`, 'big'); this.opp.inflict('negated', 1); }
  choices() { return this.favor_pending ? [C('favor', "Use Demon's Favor", "Negate the opponent's abilities for the rest of the game; your damage becomes R10 P15 S5")] : []; }
  choose() { this.activate(); }
  after_choices() { this.favor_pending = false; }
  start_turn() { if (this.favor) this.opp.inflict('negated', 1); }
  info() { return this.favor ? ["Demon's Favor active"] : this.cur_turn <= 3 ? ["Can't block until turn 4"] : []; }
}

class Rathalos extends Char {
  init() { this.p_low = 0; this.r_low = 0; this.p_flag = false; this.r_flag = false; }
  start_turn() { this.p_low = this.p_flag ? 1 : 0; this.r_low = this.r_flag ? 1 : 0; this.p_flag = this.r_flag = false; }
  temp_bonus(m) {
    if (!this.ab()) return 0;
    if (m === 'P' && this.p_low) return 5 - this.base.P;
    if (m === 'R' && this.r_low) return 20 - this.base.R;
    return 0;
  }
  on_block_used() { this.p_flag = true; }
  on_damaged(amt, src) { if (amt > 0) this.p_flag = true; }
  end_turn() { if ((this.dealt_log[this.g.turn] || 0) > 0) this.r_flag = true; }
  on_win(m, dealt, om) {
    if (this.ab()) { if (m === 'P' && this.p_low) this.opp.inflict('burn', 2); if (m === 'R' && this.r_low) this.opp.inflict('burn', 1); }
  }
  // Every time he deals damage (attacks, abilities, Burn/Poison ticks on the opponent)
  on_dealt(amt) { if (amt > 0) this.r_flag = true; }
  on_opp_status_damage(amt) { if (amt > 0) this.r_flag = true; }
  info() { const o = []; if (this.p_low) o.push('Rage: Paper 5 (+2 Burn)'); if (this.r_low) o.push('Rage: Rock 20 (+1 Burn)'); return o; }
}

// ---------------------------------------------------------------- Erza
const ERZA = { erza_wheel: "Heaven's Wheel", erza_ataraxia: 'Ataraxia', erza_clearheart: 'Clear Heart' };
class ErzaBase extends Char {
  start_turn() { }
  canRequip() { return this.cur_turn > 2 && this.ab(); }
  on_block_used() {
    if (!this.canRequip()) return;
    if (this.auto) { if (this.cardId !== 'erza_wheel') { this.requip('erza_wheel'); this.blk_cd = 2; } }
    else this.requip_pending = true;
  }
  choices() {
    if (!this.requip_pending) return [];
    return Object.entries(ERZA).filter(([id]) => id !== this.cardId).map(([id, n]) => C(id, `Requip: ${n}`, CARDS[id].text));
  }
  choose(id) { const cd = this.blk_cd; this.requip(id); this.blk_cd = cd; this.requip_pending = false; }
  after_choices() { this.requip_pending = false; }
  requip(id) { const hp = this.hp; this.become(ERZA_CLS[id], id, hp); this.maxhp = 100; }
}
class Erza extends ErzaBase { info() { return [this.cur_turn > 2 ? 'Requip on block' : 'Requip after turn 2']; } }
class ErzaWheel extends ErzaBase {
  init() { this.wheel = 0; }
  temp_bonus(m) { return this.ab() ? this.wheel : 0; }
  end_turn() { const o = this.opp; if (BASIC.includes(o.last_move) && o.prev_move === o.last_move && this.wheel < 20) { this.wheel += 10; this.g.log(`Heaven's Wheel: +10 (now +${this.wheel})`, 'status'); } }
  info() { return [`Heaven's Wheel: +${this.wheel}`]; }
}
class ErzaAtaraxia extends ErzaBase {
  init() { this.atx = 0; }
  temp_bonus(m) { return this.ab() ? this.atx : 0; }
  on_block_success() { if (this.ab()) this.atx += 10; }
  on_damaged(amt, src) { if (src === 'atk' && amt > 0) this.atx = Math.max(0, this.atx - 10); }
  info() { return [`Ataraxia: +${this.atx}`]; }
}
class ErzaClearHeart extends ErzaBase {
  temp_bonus(m) { return this.hp <= 50 && this.ab() ? { R: 10, P: 0, S: 20 }[m] : 0; }
  on_tie() { if (!this.auto && this.ab()) this.requip_pending = true; }
  info() { return ['Requip on a draw']; }
}
const ERZA_CLS = { erza_wheel: ErzaWheel, erza_ataraxia: ErzaAtaraxia, erza_clearheart: ErzaClearHeart };

// ---------------------------------------------------------------- Frey
const FREY = { frey_sword: 'Sword', frey_shield: 'Shield', frey_whip: 'Whip' };
class FreyBase extends Char {
  init() { if (this.swap_cd === undefined) { this.swap_cd = 0; this.fort = false; this.fort_used = false; } this.flurry = 0; }
  choices() {
    if (this.swap_cd > 0 || !this.ab()) return [];
    const out = [];
    for (const [id, n] of Object.entries(FREY)) {
      if (id === this.cardId) continue;
      if (this.cardId === 'frey_shield') {
        out.push(C(id, `Swap to ${n}${this.fort ? ' · keep Fortitude' : ''}`, CARDS[id].text));
        if (id !== 'frey_whip') out.push(C(id + '|cd', `Swap to ${n} · block cooldown -1`, `Gives up Fortitude; ${n} blocks with cooldown ${CARDS[id].block - 1}`));
      } else out.push(C(id, `Swap to ${n}`, CARDS[id].text));
    }
    return out;
  }
  choose(choice) {
    const [id, opt] = choice.split('|'); const hp = this.hp;
    if (opt === 'cd') this.fort = false;
    this.become(FREY_CLS[id], id, hp); this.maxhp = 110; this.swap_cd = 3;
    if (opt === 'cd') { this.blk_base = Math.max(0, this.blk_base - 1); this.g.log(`${this.label}: block cooldown reduced to ${this.blk_base}`, 'status'); }
  }
  lethal_save(dmg) { if (this.fort && this.hp > 5 && this.ab()) { this.fort = false; this.fort_used = true; return true; } return false; }
  end_turn() { if (this.swap_cd > 0) this.swap_cd -= 1; }
  info() { const o = [this.swap_cd ? `Weapon Swap: ${this.swap_cd}` : 'Weapon Swap ready']; if (this.fort) o.push('Fortitude ready'); return o; }
}
class FreySword extends FreyBase {
  temp_bonus(m) { return this.ab() ? 5 * this.flurry : 0; }
  on_win(m, dealt, om) { if (dealt > 0) this.flurry = Math.min(3, this.flurry + 1); }
  on_block_success() { this.flurry = Math.min(3, this.flurry + 1); }
  on_lose() { this.flurry = Math.max(0, this.flurry - 1); }
  info() { return super.info().concat([`Blade Flurry: +${5 * this.flurry}`]); }
}
class FreyShield extends FreyBase {
  init() { super.init(); if (!this.fort_used) this.fort = true; }
}
class FreyWhip extends FreyBase {
  on_win(m, dealt, om) {
    if (!this.ab() || dealt <= 0) return;
    if (m === 'P') this.opp.inflict('burn', 1);
    if (m === 'R') this.heal(10);
  }
  on_dodge() { if (this.ab()) this.opp.inflict('burn', 2); }
}
const FREY_CLS = { frey_sword: FreySword, frey_shield: FreyShield, frey_whip: FreyWhip };

class Jack extends Char {
  init() { this.boost = 0; }
  on_dodge() { if (this.ab()) this.boost = 3; }
  temp_bonus(m) { return this.boost > 0 ? (m === 'S' ? 20 : 5) : 0; }
  end_turn() { if (this.boost > 0) this.boost -= 1; }
  info() { return [this.dodge_cd ? `Blink: ${this.dodge_cd} turn(s)` : 'Blink ready'].concat(this.boost ? ['Boosted after dodge'] : []); }
}

class GodcatCreator extends Char {
  init() { this.pcd = 0; this.crystal = 0; }
  mult() { return this.holy > 0 ? 2 : 1; }
  moves() { return super.moves().filter(m => !(m === 'P' && this.pcd > 0)); }
  // Rock armor on every use; Scissors Holy only on a win
  on_attack_used(m) {
    if (!this.ab()) return;
    if (m === 'P') this.pcd = 3;
    if (m === 'R') { const a = this.armor; this.armor = Math.min(30, this.armor + 10 * this.mult()); if (this.armor > a) this.g.log(`${this.label} gains ${this.armor - a} armor`, 'armor'); }
  }
  on_win(m) {
    if (!this.ab()) return;
    if (m === 'S' && this.holy === 0) this.inflict('holy', 2);
  }
  on_block_used() {
    if (!this.ab()) return;
    this.crystal = 2;
    if (this.holy > 0) { const red = this.mult(); this.pcd = Math.max(0, this.pcd - red); this.blk_cd = Math.max(0, this.blk_cd - red); }
  }
  temp_bonus(m) { return this.crystal > 0 && this.ab() ? 10 * this.mult() : 0; }
  end_turn() { if (this.pcd > 0) this.pcd -= 1; if (this.crystal > 0) this.crystal -= 1; }
  info() { return [this.pcd ? `Paper cooldown: ${this.pcd}` : 'Paper ready'].concat(this.crystal ? ['Blue Crystal active'] : []); }
}

class GodcatDestroyer extends Char {
  init() { this.rcd = 0; this.orbs = 0; }
  moves() { return super.moves().filter(m => !(m === 'R' && this.rcd > 0)); }
  temp_bonus(m) { if (!this.ab()) return 0; if (m === 'P') return 5 * this.orbs; if (m === 'S') return 5 * Math.floor(this.orbs / 2); return 0; }
  on_attack_used(m) {
    if (!this.ab()) return;
    if (m === 'R') this.rcd = 3;
    if (m === 'S') { this.orbs = this.orbs >= 5 ? 0 : this.orbs + 1; this.g.log(`${this.label}: Dark Orbs ${this.orbs}`, 'status'); }
  }
  on_win(m, dealt, om) {
    if (this.ab() && m === 'P') this.opp.inflict('blacken', 2);
  }
  end_turn() { if (this.rcd > 0) this.rcd -= 1; }
  info() { return [`Dark Orbs: ${this.orbs}/5`, this.rcd ? `Rock cooldown: ${this.rcd}` : 'Rock ready']; }
}

class GokuSSJ extends Char {
  on_attack_used(m) { if (this.ab()) this.g.damage(this, 10, 'ability'); }
  info() { return ['Stamina Depletion: -10 per attack']; }
}
class Goku extends Char {
  start_turn() { if (this.auto && this.hp <= 60 && this.ab()) this.transform(); }
  transform() { this.become(GokuSSJ, 'goku_ssj', this.hp); this.maxhp = 100; }
  choices() { return this.hp <= 60 && this.ab() ? [C('ssj', 'Go Super Saiyan', 'R60 P30 S40, block CD 1, but take 10 each time you attack')] : []; }
  choose() { this.transform(); }
  info() { return [this.hp <= 60 ? 'Super Saiyan available' : 'Super Saiyan at ≤60 HP']; }
}

class Grezhul extends Char {
  static UNNEGATABLE = true;
  init() { this.summons = [['skel', 1], ['skel', 1]]; this.mp = 0; }
  absorb(dmg, src) { if (src === 'atk' && this.summons.length) { this.g.log('A summon shields Grezhul', 'dodge'); return 0; } return dmg; }
  on_lose(m, om) {
    if (this.summons.length) {
      let s = this.summons[0]; for (const z of this.summons) if (z[1] < s[1]) s = z;
      s[1] -= 1;
      if (s[1] <= 0) { this.summons.splice(this.summons.indexOf(s), 1); this.g.log(`A ${s[0] === 'skel' ? 'Skeleton' : 'Demon'} is destroyed`, 'status'); }
    }
  }
  on_win(m, dealt, om) { if ('PS'.includes(m)) this.mp += 1; }
  counts() { const nsk = this.summons.filter(s => s[0] === 'skel').length; return [nsk, this.summons.length - nsk]; }
  start_turn() {
    if (!this.auto) return;
    let [nsk, nde] = this.counts();
    while (true) {
      if (this.mp >= 2 && nsk < 5) { this.mp -= 2; this.summons.push(['skel', 1]); nsk++; }
      else if (this.mp >= 5 && nde < 3) { this.mp -= 5; this.summons.push(['demon', 2]); nde++; }
      else break;
    }
  }
  choices() {
    const [nsk, nde] = this.counts(), out = [];
    if (this.mp >= 2 && nsk < 5) out.push(C('skel', 'Summon Skeleton (2 MP)', '5 damage per turn, 1 HP'));
    if (this.mp >= 5 && nde < 3) out.push(C('demon', 'Summon Demon (5 MP)', '10 damage per turn, 2 HP'));
    return out;
  }
  choose(id) { if (id === 'skel') { this.mp -= 2; this.summons.push(['skel', 1]); } else { this.mp -= 5; this.summons.push(['demon', 2]); } this.g.log(`${this.label} summons a ${id === 'skel' ? 'Skeleton' : 'Demon'}`, 'big'); }
  end_turn() { const d = this.summons.reduce((a, s) => a + (s[0] === 'skel' ? 5 : 10), 0); if (d) this.g.damage(this.opp, d, 'ability', this); }
  bonus_value(x, ox, outcome) { return outcome === 'hit' && 'PS'.includes(x) ? 6 / this.opp.hp_eff() : 0; }
  hp_eff() { return Math.max(1, this.hp + 15 * this.summons.length); }
  info() { const [a, b] = this.counts(); return [`MP: ${this.mp}`, `Skeletons: ${a}/5, Demons: ${b}/3`, 'Summons block all attack damage']; }
  panel() {
    return { title: 'Summons (deal damage at end of turn)', items: this.summons.map(([k, hp]) => ({ cardId: k === 'skel' ? 'grezhul_skel' : 'grezhul_demon', label: k === 'skel' ? 'Skeleton · 5 dmg' : 'Demon · 10 dmg', note: `${hp} HP` })) };
  }
}

const PAIR_NAMES = ['RR', 'PP', 'SS', 'RP', 'RS', 'PS'];
// Menacing Aura: every way to spread +20 over Rock/Paper/Scissors in steps of 5 (key like "R10P5S5")
const AURAS = {};
for (let r = 0; r <= 20; r += 5) for (let p = 0; p <= 20 - r; p += 5) AURAS[`R${r}P${p}S${20 - r - p}`] = { R: r, P: p, S: 20 - r - p };
class Hantengu extends Char {
  init() { this.aura_cd = 0; this.bonus = { R: 20, P: 0, S: 0 }; }
  place() {
    const o = this.opp; this.bonus = { R: 0, P: 0, S: 0 };
    const best = argmaxBy(BASIC, k => o.atk(k));
    this.bonus[{ R: 'P', P: 'S', S: 'R' }[best]] = 20;
  }
  match_start() { if (this.auto) this.place(); }
  start_turn() {
    if (this.auto && this.aura_cd === 0 && this.ab() && this.cur_turn > 1) {
      const old = JSON.stringify(this.bonus); this.place();
      if (JSON.stringify(this.bonus) !== old) this.aura_cd = 4;
    }
    if (this.aura_cd > 0) this.aura_cd -= 1;
  }
  choices() {
    if (!(this.cur_turn === 1 || (this.aura_cd === 0 && this.ab()))) return [];
    return Object.entries(AURAS).filter(([, v]) => JSON.stringify(v) !== JSON.stringify(this.bonus))
      .map(([k, v]) => C(k, `Aura: ${BASIC.filter(m => v[m]).map(m => `+${v[m]} ${MOVE_NAMES[m]}`).join(', ')}`));
  }
  choose(k) { this.bonus = { ...AURAS[k] }; if (this.cur_turn > 1) this.aura_cd = 3; this.g.log(`${this.label} redistributes Menacing Aura`, 'status'); }
  // Manifestation: one hand or two hands, the player's choice
  moves() {
    const ms = BASIC.filter(h => (this.disabled[h] || 0) <= 0);
    if (!ms.length) ms.push('R');
    if (this.ab()) ms.push(...PAIR_NAMES.filter(p => [...p].every(h => (this.disabled[h] || 0) <= 0)));
    if (this.can_block()) ms.push('B');
    return ms;
  }
  hands(x) { return x.length === 2 ? [...x] : [x]; }
  moveLabel(m) { return m.length === 2 ? `${MOVE_NAMES[m[0]]} + ${MOVE_NAMES[m[1]]}` : m; }
  moveIcon(m) { return m.length === 2 ? MOVE_ICONS[m[0]] + MOVE_ICONS[m[1]] : '❔'; }
  info() { return [`Aura: R+${this.bonus.R} P+${this.bonus.P} S+${this.bonus.S}`, this.aura_cd ? `Redistribute in ${this.aura_cd}` : 'Can redistribute']; }
}

class Iris extends Char {
  init() { this.light = 0; }
  temp_bonus(m) { return m === 'P' && this.light > 0 && this.ab() ? 10 : 0; }
  on_block_success() { if (this.ab()) this.light = 2; }
  on_win(m, dealt, om) { if (dealt > 0 && this.ab()) this.opp.inflict('holy', m === 'P' ? 2 : 1); }
  end_turn() { if (this.light > 0) this.light -= 1; }
  info() { return this.light ? ['Godly Light: Paper +10'] : []; }
}

class Kena extends Char {
  init() { this.won = new Set(); this.sw = false; this.used = false; this.opp_hits = new Set(); }
  on_win(m, dealt, om) {
    if (BASIC.includes(m)) this.won.add(m);
    if (!this.used && this.won.size === 3 && this.ab()) { this.sw = true; this.used = true; this.opp_hits = new Set(); this.g.log(`${this.label} enters the Spirit World!`, 'big'); }
  }
  temp_bonus(m) { return this.sw && this.ab() ? { R: 20, P: 0, S: 25 }[m] : 0; }
  start_turn() { this.sync(); }
  after_choices() { this.sync(); }
  sync() {
    if (this.sw && this.ab()) { this.opp.block_disabled_by.add('kena'); this.dmg_reduction = 5; }
    else { this.opp.block_disabled_by.delete('kena'); this.dmg_reduction = 0; }
  }
  on_lose(m, om) {
    if (this.sw && BASIC.includes(om)) {
      this.opp_hits.add(om);
      if (this.opp_hits.size === 3) { this.sw = false; this.opp.inflict('soak', 2); this.opp.block_disabled_by.delete('kena'); this.dmg_reduction = 0; this.g.log('Spirit World is broken', 'big'); }
    }
  }
  bonus_value(x, ox, outcome) { return outcome === 'hit' && !this.used && BASIC.includes(x) && !this.won.has(x) ? 0.12 : 0; }
  info() { return this.sw ? [`Spirit World active (they've won with: ${[...this.opp_hits].map(m => MOVE_NAMES[m]).join(', ') || '—'})`] : this.used ? ['Spirit World used'] : [`Won with: ${[...this.won].map(m => MOVE_NAMES[m]).join(', ') || '—'}`]; }
}

// ---------------------------------------------------------------- borrowed abilities (Kirby, Megaman)
// A host character can take on another card's ability class while keeping its own card and stats.
// Transformations are blocked while borrowed (the host keeps its own card).
const BORROW_SKIP = new Set(['kirby', 'megaman']);
function borrowMix(Cls, host) {
  const key = '_mix_' + host;
  if (Object.prototype.hasOwnProperty.call(Cls, key)) return Cls[key];
  const H = host === 'kirby' ? KirbyHooks : MegaHooks;
  class Mix extends Cls {
    become() { this.g.log(`${this.label} can't transform with a borrowed ability`, 'miss'); }
    on_death() { return false; }
    equip() { this.g.log(`${this.label} can't use that with a borrowed ability`, 'miss'); }
    start_turn() { H.start_turn(this); super.start_turn(); }
    end_turn() { super.end_turn(); H.end_turn(this); }
    on_damaged(amt, src) { super.on_damaged(amt, src); H.on_damaged(this, amt, src); }
    choices() { return H.choices(this).concat(super.choices()); }
    choose(id) { if (id.startsWith('host:')) H.choose(this, id.slice(5)); else super.choose(id); }
    info() { return H.info(this).concat(super.info()); }
    panel() { return H.panel(this); }
  }
  Object.defineProperty(Cls, key, { value: Mix, enumerable: false });
  return Mix;
}
function borrowAbility(p, id, Cls = CHAR_CLASSES[id] || Char) {
  p._borrow_blocks = new Set(p.opp.block_disabled_by);
  p._borrow_bonus = { ...p.bonus };
  p.borrowed = id;
  Object.setPrototypeOf(p, borrowMix(Cls, p.hostId).prototype);
  Cls.prototype.init.call(p);
  if (p.match_start && p.cur_turn <= 1) Cls.prototype.match_start.call(p);
}
function dropAbility(p, HostCls) {
  for (const k of [...p.opp.block_disabled_by]) if (!p._borrow_blocks.has(k)) p.opp.block_disabled_by.delete(k);
  p.noblock = CARDS[p.hostId].block === null || CARDS[p.hostId].block === undefined;
  p.immune_damage = false; p.dmg_reduction = 0; p.extra_taken = 0; delete p._elem;
  if (p._borrow_bonus) p.bonus = p._borrow_bonus;
  if (p.borrowed === 'chronos' && !(p.opp instanceof Chronos)) p.g.flags.delete(TIMER_FLAG);
  if (p.cardId !== p.hostId) { p.cardId = p.hostId; }
  p.borrowed = null;
  Object.setPrototypeOf(p, HostCls.prototype);
}

class Kirby extends Char {
  static SPECIAL_NAMES = { K: ['Copy Ability', '🐾'] };
  init() { this.hostId = 'kirby'; if (this.ccd === undefined) this.ccd = 0; this.borrowed = null; }
  specials() { return this.ccd === 0 && this.ab() ? [new Special('K', { beats: ['P', 'S'], loses: ['R'], dmg: 0, label: 'Copy Ability', icon: '🐾' })] : []; }
  on_attack_used(m) { if (m === 'K') this.ccd = 3; }
  on_win(m) {
    if (m !== 'K') return;
    const o = this.opp;
    let Cls = o.constructor;
    if (o.borrowed) Cls = Object.getPrototypeOf(Cls);   // opponent is itself borrowing: copy what it uses
    if (Cls === Char || Cls === Kirby || Cls === Megaman) { this.g.log(`${this.label} copies… nothing to copy`, 'miss'); return; }
    this.g.log(`${this.label} copies ${o.NAME}'s abilities until it takes damage!`, 'big');
    borrowAbility(this, o.cardId, Cls);
  }
  end_turn() { if (this.ccd > 0) this.ccd -= 1; }
  bonus_value(x, ox, outcome) { return x === 'K' && outcome === 'hit' ? 0.12 : 0; }
  info() { return [this.ccd ? `Copy: ${this.ccd} turn(s)` : 'Copy Ability ready']; }
}
const KirbyHooks = {
  start_turn(p) {},
  end_turn(p) { if (p.ccd > 0) p.ccd -= 1; },
  on_damaged(p, amt) { if (amt > 0 && p.borrowed) { p.g.log(`${p.label} loses the copied ability`, 'status'); dropAbility(p, Kirby); } },
  choices(p) { return []; },
  choose(p, id) {},
  info(p) { return [`Copied: ${CARDS[p.borrowed].name}`]; },
  panel(p) { return { title: 'Copied ability', items: [{ cardId: p.borrowed, label: CARDS[p.borrowed].name, note: 'until Kirby takes damage' }] }; },
};

// Megaman: 3 random abilities per match; toggle one at the start of a turn.
const MEGA_POOL = () => Object.keys(CHAR_CLASSES).filter(id => !CARDS[id].form && !['kirby', 'megaman', 'toga', 'beheaded', 'lucy', 'erza', 'frey_sword', 'goku', 'khion', 'magala', 'asta', 'sung'].includes(id) && !CARDS[id].hidden);
class Megaman extends Char {
  init() {
    this.hostId = 'megaman'; this.borrowed = null;
    if (!this.weapons) { const pool = MEGA_POOL(); this.weapons = []; while (this.weapons.length < 3) { const k = pool.splice(Math.floor(Math.random() * pool.length), 1)[0]; this.weapons.push(k); } }
  }
  start_turn() { MegaHooks.start_turn(this); if (this.auto && this.cur_turn === 1) MegaHooks.choose(this, this.weapons[0]); }
  choices() { return MegaHooks.choices(this); }
  choose(id) { MegaHooks.choose(this, id.replace(/^host:/, '')); }
  info() { return MegaHooks.info(this); }
  panel() { return MegaHooks.panel(this); }
}
const MegaHooks = {
  start_turn(p) { p.mm_toggled = false; },
  end_turn(p) {},
  on_damaged(p) {},
  choices(p) {
    if (p.mm_toggled || !p.ab(true)) return [];
    const out = p.weapons.filter(k => k !== p.borrowed).map(k => C('host:' + k, `Weapon Copy: activate ${CARDS[k].name}`, `Your damage becomes R25 P15 S10. ${CARDS[k].text}`));
    if (p.borrowed) out.push(C('host:off', 'Weapon Copy: turn off', 'Back to R35 P20 S15'));
    return out;
  },
  choose(p, k) {
    p.mm_toggled = true;
    if (p.borrowed) dropAbility(p, Megaman);
    if (k === 'off') { p.base = { R: 35, P: 20, S: 15 }; p.g.log(`${p.label}: Weapon Copy off`, 'big'); return; }
    p.base = { R: 25, P: 15, S: 10 };
    p.g.log(`${p.label} activates ${CARDS[k].name}'s ability`, 'big');
    borrowAbility(p, k);
    p.mm_toggled = true;
  },
  info(p) { return [p.borrowed ? `Active: ${CARDS[p.borrowed].name}` : 'No ability active']; },
  panel(p) { return { title: 'Weapon Copy System', items: p.weapons.map(k => ({ cardId: k, label: CARDS[k].name, note: k === p.borrowed ? 'active' : '' })) }; },
};

class Lara extends Char {
  init() { this.arrow = false; }
  on_win(m, dealt) { if (m === 'P' && dealt > 0 && this.ab() && !this.arrow) { this.arrow = true; this.arrow_turn = this.g.turn; } }
  end_turn() { if (this.arrow && this.ab()) this.g.damage(this.opp, 5, 'ability', this); }
  undo_effects_on_opp(since) { if (this.arrow && this.arrow_turn >= since) { this.arrow = false; this.g.log('Recall pulls out the Flame Arrow', 'status'); } }
  bonus_value(x, ox, outcome) { return x === 'P' && outcome === 'hit' && !this.arrow ? 40 / this.opp.hp_eff() : 0; }
  info() { return this.arrow ? ['Flame Arrow burning'] : []; }
}

class Legard extends Char {
  temp_bonus(m) {
    if (!this.ab()) return 0;
    let b = 0;
    if (this.armor >= 30) b += { R: 15, P: 10, S: 20 }[m];
    if (m === 'R' && this.hp <= 10) b += 30;
    if (m === 'P' && this.hp <= 30) b += 10;
    return b;
  }
  on_win(m) {
    if (m === 'P' && this.hp <= 30 && this.ab()) this.opp.inflict('soak', 2);
    if (m === 'S' && this.hp <= 20 && this.ab()) this.armor = Math.min(30, this.armor + 10);
  }
  end_turn() { const t = this.g.turn; if (!(this.taken_log[t] || 0) && !(this.dealt_log[t] || 0) && this.ab()) this.armor = Math.min(30, this.armor + 5); }
  info() { return this.armor >= 30 ? ['Serpent of Seas active'] : []; }
}

class Link extends Char {
  init() { this.blocks = 0; }
  on_block_used() { this.blocks += 1; }
  temp_bonus(m) { return this.blocks >= 3 && this.ab() ? this.base[m] + this.bonus[m] : 0; }
  bonus_value(x, ox, outcome) { return outcome === 'blocked' && this.blocks < 3 ? 0.12 : 0; }
  info() { return [this.blocks >= 3 ? 'Master Sword: double damage' : `Blocks: ${this.blocks}/3`]; }
}

// Lucy & spirits
const SPIRITS = ['lucy_aquarius', 'lucy_aries', 'lucy_cancer', 'lucy_loke', 'lucy_taurus'];
class Lucy extends Char {
  start_turn() { if (this.auto && this.cur_turn === 1) { const k = Math.floor(Math.random() * 6); if (k < 5) this.summon(SPIRITS[k]); } }
  summon(id) { this.become(SPIRIT_CLS[id], id, CARDS[id].hp); this.maxhp = CARDS[id].hp; }
  choices() { return this.cur_turn === 1 ? SPIRITS.map(id => C(id, `Summon ${CARDS[id].name.replace('Lucy: ', '')} (${CARDS[id].hp} HP)`, `R${CARDS[id].R} P${CARDS[id].P} S${CARDS[id].S}, block CD ${CARDS[id].block}. ${CARDS[id].text}`)) : []; }
  choose(id) { this.summon(id); }
  info() { return this.cur_turn <= 1 ? ['Can summon a spirit on turn 1'] : []; }
}
class Aquarius extends Char {
  init() { this.used = false; }
  on_win(m, dealt) { if (dealt > 0 && !this.used && this.ab()) { this.used = true; this.opp.inflict('soak', 4); } }
}
class Aries extends Char {
  init() { this.wool = 0; }
  on_block_success() { if (this.ab()) this.wool = 3; }
  temp_bonus(m) { return this.wool > 0 && this.ab() ? this.base[m] : 0; }
  end_turn() { if (this.wool > 0) this.wool -= 1; }
  bonus_value(x, ox, outcome) { return outcome === 'blocked' ? 0.2 : 0; }
  info() { return this.wool ? ['Wool Wall: double damage'] : []; }
}
class Cancer extends Char { tie_events(m) { return m === 'S' && this.ab() ? [['abil', this, this.opp, 5]] : []; } }
class Loke extends Char { temp_bonus() { return this.hp <= 100 && this.ab() ? 5 : 0; } }
class Taurus extends Char { temp_bonus() { return this.hp <= 50 && this.ab() ? 15 : 0; } }
const SPIRIT_CLS = { lucy_aquarius: Aquarius, lucy_aries: Aries, lucy_cancer: Cancer, lucy_loke: Loke, lucy_taurus: Taurus };

class Lyra extends Char {
  init() { this.angel = 0; this.angel_amt = 15; this.dead_move = null; this.dm_turns = 0; }
  on_tie(m) { if (this.ab() && BASIC.includes(m)) { this.angel = 3; this.angel_amt = this.holy > 0 ? 30 : 15; this.dead_move = m; this.dm_turns = 2; } }
  temp_bonus(m) { const b = this.angel > 0 && this.ab() ? this.angel_amt : 0; if (m === this.dead_move && this.dm_turns > 0) return -999; return b; }
  on_block_used() { if (this.ab()) this.inflict('holy', 1); }
  end_turn() { if (this.angel > 0) this.angel -= 1; if (this.dm_turns > 0) this.dm_turns -= 1; }
  info() { const o = []; if (this.angel) o.push(`Angel Sword: +${this.angel_amt}`); if (this.dm_turns) o.push(`${MOVE_NAMES[this.dead_move]} deals 0 next turn`); return o; }
}

// ---------------------------------------------------------------- Magala line
class MagalaChaotic extends Char {
  static SPECIAL_NAMES = { L: ['Chaotic Laserbeam', '🤘'] };
  init() { this.rage = 0; this.lcd = 0; }
  specials() { return this.lcd === 0 && this.ab() ? [new Special('L', { beatsAll: true, dmg: 40, label: 'Chaotic Laserbeam', icon: '🤘' })] : []; }
  temp_bonus() { return this.ab() ? 5 * this.rage : 0; }
  on_attack_used(m) { if (m === 'L') this.lcd = 7; }
  on_win(m, dealt) { if (dealt > 0 && this.ab()) { this.rage += 1; this.opp.inflict('blacken', 1); } }
  end_turn() { if (this.lcd > 0) this.lcd -= 1; }
  info() { return [`Rage: +${5 * this.rage}`, this.lcd ? `Laserbeam: ${this.lcd}` : 'Laserbeam ready']; }
}
class MagalaShagaru extends Char {
  init() { this.t0 = this.g.turn; }
  phase() { return timer_stopped(this) ? 0 : (this.g.turn - this.t0) % 11; }
  temp_bonus(m) { const ph = this.phase(); if (ph === 10) return 50 - this.base[m] - this.bonus[m]; return ph > 5 ? 5 : 0; }
  start_turn() { this.sync(); }
  after_choices() { this.sync(); }
  sync() { if (this.phase() > 8) this.opp.block_disabled_by.add('shagaru'); else this.opp.block_disabled_by.delete('shagaru'); }
  info() { return [`Heaven's Wheel: turn ${this.phase()}/10`]; }
}
class MagalaFrenzied extends Char {
  init() { this.t0 = this.g.turn; this.hits = 0; this.blocks = 0; }
  on_win(m, dealt) { this.hits += 1; if (dealt > 0 && this.ab()) this.heal(15); }
  on_block_success() { this.blocks += 1; if (this.ab()) this.heal(5); }
  on_damaged(amt, src) { if (src === 'atk' && this.ab()) { this.opp.heal(15); this.opp.inflict('blacken', 2); } }
  start_turn() {
    if (this.g.turn - this.t0 >= 6 && !timer_stopped(this)) {
      if (this.hp >= 110 || this.hits >= 3 || this.blocks >= 3) this.become(MagalaShagaru, 'magala_shagaru', 100);
      else this.become(MagalaChaotic, 'magala_chaotic', 100);
      this.maxhp = 100;
    }
  }
  info() { return [`Ascension in ${Math.max(0, 6 - (this.g.turn - this.t0))}`, `Hits ${this.hits}/3, blocks ${this.blocks}/3`]; }
}
class Magala extends Char {
  static UNNEGATABLE = true;
  init() { this.frenzy = 0; }
  on_win(m) { this.frenzy += m === 'P' ? 2 : 1; }
  on_damaged(amt, src) { if (src === 'atk' && this.ab()) this.opp.inflict('blacken', 2); }
  canFrenzy() { return this.frenzy >= 5 && (this.g.turn <= 15 || timer_stopped(this)); }
  start_turn() { if (this.auto && this.canFrenzy()) this.become(MagalaFrenzied, 'magala_frenzied', this.hp); }
  choices() { return this.canFrenzy() ? [C('frenzy', 'Become Frenzied Magala', CARDS.magala_frenzied.text)] : []; }
  choose() { this.become(MagalaFrenzied, 'magala_frenzied', this.hp); }
  bonus_value(x, ox, outcome) { return outcome === 'hit' ? (x === 'P' ? 0.1 : 0.05) : 0; }
  info() { return [`Frenzy: ${this.frenzy}/5`]; }
}

// Malygos: human players buy upgrades from the list; the AI uses the simulator's plan.
const MALY = [
  ['blk', 4, 'Block cooldown -1 (once)'], ['heal', 5, 'Heal 10'], ['guard', 5, 'Take 10 less damage for 2 turns'],
  ['soak', 6, 'Inflict 2 Soak'], ['R', 6, 'Rock +15'], ['P', 6, 'Paper +15'], ['S', 6, 'Scissors +15'],
  ['poison', 7, 'Inflict 2 Poison'], ['burn', 7, 'Inflict Burn (2 turns)'], ['dR', 7, 'Disable their Rock (2 turns)'], ['dP', 7, 'Disable their Paper (2 turns)'], ['dS', 7, 'Disable their Scissors (2 turns)'],
  ['para', 8, 'Inflict Paralysis (2 turns)'], ['negate', 9, "Negate all incoming damage this turn; they can't block"], ['blacken', 9, 'Inflict Blacken (2 turns)'],
  ['nuke', 2, 'Deal 5 damage (2 crystals)'],
];
class Malygos extends Char {
  static UNNEGATABLE = true;
  init() { this.cr = 0; this.blocked_turn = false; this.cd_bought = false; this.boughtR = false; this.bought = new Set(); this.guard = 0; this.shield = false; }
  on_block_used() { this.blocked_turn = true; }
  on_attack_used(m) { if (m === 'R') this.cr += 1; if (m === 'S') this.cr = Math.max(0, this.cr - 1); }
  // Scissors costs 1 crystal, so it can't be played with 0 (always the case on turn 1)
  moves() { return super.moves().filter(m => !(m === 'S' && this.cr < 1)); }
  end_turn() {
    if (!this.blocked_turn) this.cr += 1;
    this.blocked_turn = false;
    if (this.guard > 0) { this.guard -= 1; if (!this.guard) this.dmg_reduction = 0; }
    if (this.shield) { this.shield = false; this.immune_damage = false; this.opp.block_disabled_by.delete('malygos'); }
  }
  start_turn() {
    if (!this.auto) return;
    const o = this.opp;
    if (Math.floor(this.cr / 2) * 5 >= o.hp) { const pairs = Math.ceil(o.hp / 5); this.cr -= 2 * pairs; this.g.damage(o, 5 * pairs, 'ability', this); return; }
    if (!this.cd_bought && this.cr >= 4) { this.cr -= 4; this.cd_bought = true; this.blk_base -= 1; return; }
    if (!this.boughtR && this.cr >= 6) { this.cr -= 6; this.boughtR = true; this.bonus.R += 15; return; }
    if (this.cr >= 12) { const pairs = Math.floor(this.cr / 2); this.g.damage(o, 5 * pairs, 'ability', this); this.cr -= 2 * pairs; }
  }
  choices() {
    return MALY.filter(([id, cost]) => this.cr >= cost && !(id === 'blk' && this.cd_bought) && !(['R', 'P', 'S'].includes(id) && this.bought.has(id)))
      .map(([id, cost, d]) => C(id, `${d} — ${cost} crystals`));
  }
  choose(id) {
    const [, cost, d] = MALY.find(u => u[0] === id), o = this.opp;
    this.cr -= cost; this.g.log(`${this.label} spends ${cost} crystals: ${d}`, 'big');
    switch (id) {
      case 'blk': this.cd_bought = true; this.blk_base -= 1; break;
      case 'heal': this.heal(10); break;
      case 'guard': this.guard = 2; this.dmg_reduction = 10; break;
      case 'soak': o.inflict('soak', 2); break;
      case 'R': case 'P': case 'S': this.bought.add(id); this.bonus[id] += 15; break;
      case 'poison': o.inflict('poison', 2); break;
      case 'burn': o.inflict('burn', 2); break;
      case 'dR': case 'dP': case 'dS': o.disabled[id[1]] = 2; break;
      case 'para': o.inflict('para', 2); break;
      case 'negate': this.shield = true; this.immune_damage = true; o.block_disabled_by.add('malygos'); break;
      case 'blacken': o.inflict('blacken', 2); break;
      case 'nuke': this.g.damage(o, 5, 'ability', this); break;
    }
  }
  info() { return [`Crystals: ${this.cr}`]; }
}


class Mercy extends Char {
  init() { this.valk = false; }
  canValk() { return !this.valk && this.cur_turn > 7 && !timer_stopped(this) && this.ab(); }
  start_turn() { if (this.auto && this.canValk()) this.valk = true; }
  choices() { return this.canValk() ? [C('valk', 'Activate Valkyrie', 'Rock and Paper +15')] : []; }
  choose() { this.valk = true; this.g.log(`${this.label} activates Valkyrie!`, 'big'); }
  temp_bonus(m) { return this.valk && 'RP'.includes(m) && this.ab() ? 15 : 0; }
  on_win(m, dealt) { if (dealt > 0 && this.ab()) { this.heal(10 * (this.holy > 0 ? 2 : 1)); } }
  on_block_used() { if (this.valk) this.inflict('holy', 2); }
  bonus_value(x, ox, outcome) { return outcome === 'hit' ? 10 / this.hp_eff() : 0; }
  info() { return [this.valk ? 'Valkyrie active' : this.cur_turn > 7 ? 'Valkyrie available' : 'Valkyrie after turn 7']; }
}

class Nemesis extends Char {
  init() { this.enh = false; }
  vs_block(m) { return m === 'R' && this.ab() ? this.atk('R') : null; }
  extra_events(x, y) {
    const ev = [];
    if (x === 'R' && y === 'B' && this.ab()) { ev.push(['call', () => this.opp.inflict('burn', 2)]); ev.push(['bonus', this, 20 / this.opp.hp_eff()]); }
    if (x === 'S' && y === 'B' && this.ab()) { ev.push(['heal', this, 10]); ev.push(['call', () => { this.opp.blk_cd = 0; }]); }
    return ev;
  }
  tie_events(m) { return m === 'P' && this.ab() ? [['abil', this, this.opp, 5]] : []; }
  block_events() { return this.enh && this.ab() ? [['abil', this, this.opp, 20]] : []; }
  on_block_used() { this.enh = true; }
  end_turn() { if (this.opp.last_move === 'B') this.enh = false; }
  info() { return this.enh ? ['Flame Boulder ready'] : []; }
}

class Osiris extends Char {
  static SPECIAL_NAMES = { C: ['Counter', '🤚'] };
  init() { this.counter_ready = true; }
  moves() { const ms = super.moves(); if (this.counter_ready && this.ab()) ms.push('C'); return ms; }
  on_block_used() { this.counter_ready = true; }
  special_clash(x, B, y) {
    if (x !== 'C') return null;
    if (B.is_block(y)) return [['abil', B, this, 25]];
    const amt = B.hands(y).length > 1 ? B.atk(B.hands(y)[0]) : B.atk(y);
    return [['blocked', this, B, y, amt], ['abil', this, B, amt]];
  }
  on_attack_used(m) { if (m === 'C') this.counter_ready = false; }
  info() { return [this.counter_ready ? 'Counter ready' : 'Counter recharges on block']; }
}

class Pikachu extends Char {
  init() { this.volt = false; this._was_volt = false; }
  temp_bonus() { return this.volt && this.ab() ? 10 : 0; }
  on_attack_used() { this._was_volt = this.volt; this.volt = false; }
  on_win(m, dealt) {
    if (this._was_volt && this.ab()) { if (m === 'R') this.opp.inflict('para', 2); if (m === 'S') this.opp.inflict('para', 1); }
    if (dealt > 0 && this.ab()) this.volt = true;
  }
  on_dodge() { if (this.ab()) this.volt = true; }
  info() { return this.volt ? ['Volt Tackle: +10'] : []; }
}

class Piranha extends Char {
  static SPECIAL_NAMES = { K: ['Spike Ball', '🦀'] };
  specials() { return this.ab() ? [new Special('K', { loses: ['R', 'P'], ties: ['S'], dmg: 0, label: 'Spike Ball', icon: '🦀' })] : []; }
  vs_block(m) { return m === 'K' ? 50 : null; }
  on_lose(m) { if (m === 'K') this.opp.inflict('poison', 1); }
}

class Sephiroth extends Char {
  end_turn() { if (this.g.turn >= 18 && !timer_stopped(this) && this.ab() && !this.dead) { this.won_by_ability = true; this.g.log('Supernova!', 'big'); } }
  wins_ties() { return this.hp <= 20 && this.ab(); }
  info() { return [`Supernova: turn ${Math.min(this.g.turn, 18)}/18`].concat(this.hp <= 20 ? ['One-Winged: wins ties'] : []); }
}

class Serh extends Char {
  on_win(m, dealt) { if (m === 'S' && dealt > 0 && this.ab()) this.heal(10); }
  extra_on_loss(m) { return m === 'S' && this.ab() ? 5 : 0; }
}
class Severah extends Char { tie_events(m) { return m === 'S' && this.ab() ? [['abil', this, this.opp, 10]] : []; } }

class RedKhion extends Char {
  static UNNEGATABLE = true;
  init() { this.t0 = this.g.turn; this.immune_damage = true; }
  end_turn() { if (this.g.turn - this.t0 >= 10 && !timer_stopped(this)) { this.lost_by_ability = true; this.g.log('Limiter reached!', 'big'); } }
  on_lose(m, om) { const o = this.opp; if (o.blk_cd > 0) { o.blk_cd -= 1; this.g.log(`Limiter: ${o.label}'s block cooldown -1`, 'status'); } }
  hp_eff() { return 400; }
  info() { return [`Limiter: ${this.g.turn - this.t0}/10 turns`, 'Takes no damage']; }
}
class Khion extends Char {
  static UNNEGATABLE = true;
  init() { this.ice = 0; }
  on_win(m, dealt) { if (dealt > 0) this.ice += 1; }
  on_dodge() { this.ice += 1; }
  start_turn() { if (this.auto && this.ice >= 7) this.redKhion(); }
  choices() { return this.ice >= 7 ? [C('red', 'Become Red Khion', CARDS.khion_red.text)] : []; }
  choose() { this.redKhion(); }
  // Switching removes all Frost from the opponent; Red Khion can apply it fresh.
  redKhion() {
    const o = this.opp;
    if (o.frost_stacks) this.g.log(`${o.label}'s Frost melts away`, 'status');
    o.frost_stacks = 0; o.frostbite = 0; this.ice_used = new Set();
    this.become(RedKhion, 'khion_red', this.hp);
  }
  bonus_value(x, ox, outcome) { return outcome === 'hit' ? 0.08 : 0; }
  info() { return [`Ice: ${this.ice}/7`]; }
}

class Sora extends Char {
  init() { this.wins = 0; this.lv = 0; }
  on_win() {
    this.wins += 1;
    if (this.wins % 2 === 0 && this.lv < 2 && this.ab()) { this.lv += 1; this.bonus.R += 15; this.bonus.P += 10; this.bonus.S += 5; this.g.log(`${this.label}: Confidence level ${this.lv}`, 'big'); }
  }
  bonus_value(x, ox, outcome) { return outcome === 'hit' && this.lv < 2 ? 0.06 : 0; }
  info() { return [`Confidence: ${this.lv}/2 (wins ${this.wins})`]; }
}

class Splitter extends Char {
  init() { this.hs = false; this._hs = false; }
  on_block_success() { if (this.ab()) this.hs = true; }
  temp_bonus(m) { return this.hs && this.ab() ? this.base[m] + this.bonus[m] : 0; }
  extra_on_loss() { return this.hs && this.ab() ? 15 : 0; }
  on_attack_used() { this._hs = this.hs; }
  end_turn() { if (this._hs && this.last_move !== 'B') { this.hs = false; this._hs = false; } }
  bonus_value(x, ox, outcome) { return outcome === 'blocked' ? 0.15 : 0; }
  info() { return this.hs ? ['Headshot: next attack x2'] : []; }
}

class Spyro extends Char {
  static SPECIAL_NAMES = { C: ['Charge Attack', '🤘'] };
  init() { this.boost = 0; }
  specials() { return this.ab() ? [new Special('C', { beats: ['R'], loses: ['P', 'S'], dmg: 20 + (this.boost ? 10 : 0), ignoreDodge: true, label: 'Charge Attack', icon: '🤘' })] : []; }
  vs_block(m) { return m === 'C' ? 20 + (this.boost ? 10 : 0) : null; }
  temp_bonus(m) { return m === 'S' && this.boost ? 10 : 0; }
  on_dodge() { if (this.ab()) this.boost = 3; }
  end_turn() { if (this.boost > 0) this.boost -= 1; }
  info() { return [`Dodges left: ${this.dodges_left}`].concat(this.boost ? ['Super Charge +10'] : []); }
}

class SubZero extends Char {
  init() { this.rocks = 0; }
  block_events() { return this.ab() ? [['abil', this, this.opp, 5]] : []; }
  on_win(m) {
    if (m === 'R' && this.ab()) {
      this.rocks += 1;
      if (this.rocks >= 3) { this.rocks = 0; this.opp.vulnerable = true; this.g.addFrost(this.opp, 3, 3, 'Freeze'); this.g.log(`Ice Ball! ${this.opp.label} is frozen`, 'big'); }
    }
  }
  bonus_value(x, ox, outcome) { return x === 'R' && outcome === 'hit' ? 0.12 : 0; }
  info() { return [`Ice Ball: ${this.rocks}/3 Rock wins`]; }
}

class ShadowMonarch extends Char {
  static UNNEGATABLE = true;
  init() { this.qs = 0; this.qs_used = false; }
  on_dodge() { this.opp.inflict('blacken', 3); }
  start_turn() { if (this.auto && !this.qs_used && this.hp <= 40) this.quicksilver(); }
  quicksilver() { this.qs_used = true; this.qs = 3; this.dodge_bonus = 0.15; for (const k of BASIC) this.bonus[k] -= 10; this.g.log(`${this.label}: Quicksilver!`, 'big'); }
  choices() { return !this.qs_used ? [C('qs', 'Quicksilver', '+15% dodge for 3 turns, but -10 damage')] : []; }
  choose() { this.quicksilver(); }
  end_turn() { if (this.qs > 0) { this.qs -= 1; if (this.qs === 0) { this.dodge_bonus = 0; for (const k of BASIC) this.bonus[k] += 10; } } }
  info() { return this.qs ? [`Quicksilver: ${this.qs}`] : []; }
}
class Sung extends Char {
  on_dodge() { if (this.ab()) this.g.damage(this.opp, 5, 'ability', this); }
  on_death() { this.become(ShadowMonarch, 'sung_monarch', 100); this.maxhp = 100; return true; }
  hp_eff() { return Math.max(1, this.hp + 100); }
  info() { return ['Shadow Monarch at 0 HP']; }
}

class Hunter extends Char {
  static SPECIAL_NAMES = { X: ['SAED', '🔥'] };
  init() { this.beat = { R: 0, P: 0, S: 0 }; this.broken = new Set(); this.phials = 0; }
  specials() { return this.phials >= 5 && this.ab() ? [new Special('X', { beats: ['P', 'S'], ties: ['R'], dmg: 45, label: 'SAED', icon: '🔥' })] : []; }
  temp_bonus() { return this.phials >= 6 ? -15 : 0; }
  on_win(m, dealt, om) {
    if (m !== 'X') this.phials = Math.min(6, this.phials + 1);
    if (BASIC.includes(om) && this.ab()) {
      this.beat[om] += 1;
      if (this.beat[om] >= 3 && !this.broken.has(om)) {
        this.broken.add(om);
        const o = this.opp; o.bonus[om] -= 5;
        const orig = o.extra_on_loss.bind(o);
        o.extra_on_loss = (mm, dmg) => orig(mm, dmg) + (mm === om ? 5 : 0);
        this.g.log(`Partbreaker: ${o.label}'s ${MOVE_NAMES[om]} is Broken`, 'big');
      }
    }
  }
  on_block_success() { this.phials = Math.min(6, this.phials + 1); }
  on_attack_used(m) { if (m === 'X') this.phials = 0; }
  bonus_value(x, ox, outcome) { return outcome === 'hit' || outcome === 'blocked' ? 0.04 : 0; }
  info() { return [`Phials: ${this.phials}/6`].concat(this.broken.size ? [`Broken: ${[...this.broken].map(m => MOVE_NAMES[m]).join(', ')}`] : []); }
}

class Thevarius extends Char {
  on_win(m, dealt) {
    if (dealt > 0 && this.ab()) {
      this.bonus.S += 5;
      this.bonus.R = Math.max(-this.base.R, this.bonus.R - 5);
      this.bonus.P = Math.max(-this.base.P, this.bonus.P - 5);
    }
  }
  on_block_used() { this.bonus = { R: 0, P: 0, S: 0 }; }
  on_block_success() { if (this.ab()) this.opp.inflict('para', 1); }
}

class Tifa extends Char {
  init() { this.star = false; this.star_used = false; }
  start_turn() {
    if (!this.star_used && this.hp <= 50 && this.ab()) {
      this.star_used = true; this.star = true; this.bonus.R += 15; this.bonus.P += 20; this.bonus.S += 5;
      this.g.log(`${this.label}: Starshower!`, 'big');
    }
  }
  forced_dodge(dmg) { return this.star && dmg > 0; }
  would_dodge(dmg) { if (this.star && dmg > 0) return 1.0; return super.would_dodge(dmg); }
  on_dodge() {
    if (this.star) { this.star = false; this.bonus.R -= 15; this.bonus.P -= 20; this.bonus.S -= 5; }
    if (this.ab()) this.bonus.R += 10;
  }
  info() { return this.star ? ['Starshower active'] : []; }
}

const RECALL_CD = 8;
class Tracer extends Char {
  init() { this.rcd = 0; this.snaps = []; }
  recent() { const t = this.g.turn; return [t - 1, t - 2, t - 3].reduce((a, k) => a + (this.taken_log[k] || 0), 0); }
  // What the opponent's effects on Tracer looked like at the start of each turn
  snap() {
    const s = { turn: this.g.turn, base: { ...this.base }, disabled: { ...this.disabled }, cursed: this.cursed,
      frost: this.frost_stacks || 0, frostbite: this.frostbite || 0, extra: this.extra_taken, blk: new Set(this.block_disabled_by) };
    for (const st of STATUSES) s[st] = this[st];
    this.snaps.push(s); if (this.snaps.length > 4) this.snaps.shift();
  }
  recall() {
    const t = this.g.turn, r = this.recent();
    this.g.log(`${this.label}: Recall!`, 'big');
    this.heal(r);
    for (const k of [t - 1, t - 2, t - 3]) this.taken_log[k] = 0;
    // statuses: all bad ones cleared (as before); other effects rolled back to 3 turns ago
    this.burn = this.para = this.blacken = this.poison = this.soak = this.negated = 0;
    const s = this.snaps.find(x => x.turn >= t - 3) || this.snaps[0];
    if (s) {
      for (const k of BASIC) if (s.base[k] > this.base[k]) this.base[k] = s.base[k];
      for (const k of Object.keys(this.disabled)) if (!(k in s.disabled)) delete this.disabled[k];
      if (!s.cursed) this.cursed = null;
      this.frost_stacks = Math.min(this.frost_stacks || 0, s.frost); if (!s.frostbite) this.frostbite = 0;
      this.extra_taken = Math.min(this.extra_taken, s.extra);
    }
    if (this.opp.undo_effects_on_opp) this.opp.undo_effects_on_opp(t - 3);
    this.rcd = RECALL_CD;
  }
  start_turn() {
    this.snap();
    if (this.auto) {
      const r = this.recent();
      if (this.rcd === 0 && this.ab() && (r >= 30 || (r >= 15 && this.hp <= 20))) this.recall();
    }
    if (this.rcd > 0) this.rcd -= 1;
  }
  choices() { return this.rcd === 0 && this.ab() && this.recent() > 0 ? [C('recall', `Recall (heal ${this.recent()}, undo effects of the last 3 turns)`)] : []; }
  choose() { this.recall(); this.rcd = RECALL_CD - 1; }
  info() { return [this.dodge_cd ? `Blink: ${this.dodge_cd}` : 'Blink ready', this.rcd ? `Recall: ${this.rcd}` : 'Recall ready']; }
}

class Reiju extends Char {
  init() { this.pp = 0; }
  on_dodge() { if (this.ab()) this.pp = 3; }
  on_win(m, dealt) { if (this.pp > 0 && this.ab() && dealt > 0) this.opp.inflict('poison', m === 'S' ? 1 : 2); }
  end_turn() { if (this.pp > 0) this.pp -= 1; }
  info() { return this.pp ? ['Poison Pink active'] : []; }
}

class WiiFit extends Char {
  init() { this.alt = 0; }
  moves() { const ms = super.moves(); if (ms.includes('B') && this.ab()) { ms.splice(ms.indexOf('B'), 1); ms.push('BR', 'BP', 'BS'); } return ms; }
  is_block(m) { return m.startsWith('B'); }
  special_clash(x, B, y) {
    if (!(x.startsWith('B') && x.length === 2)) return null;
    const h = x[1];
    if (y === h) return [['hit', B, this, y, B.atk(y), {}], ['blockfail', this]];
    if (B.is_block(y)) return [['bothblock'], ['call', () => this.go_alt()], ['bonus', this, 0.15]];
    const amt = BASIC.includes(y) ? B.atk(y) : 0;
    return [['blocked', this, B, y, amt], ['call', () => this.go_alt()], ['bonus', this, 0.15]];
  }
  go_alt() { this.alt = 4; this.base = { R: 50, P: 30, S: 15 }; this.blk_cd = 99; this.g.log(`${this.label}: Deep Breathing! R50 P30 S15 for 4 turns`, 'big'); }
  end_turn() { if (this.alt > 0) { this.alt -= 1; if (this.alt === 0) { this.base = { R: 35, P: 20, S: 5 }; this.blk_cd = this.blk_base + this.soak + 1; } } }
  moveLabel(m) { return m.length === 2 && m[0] === 'B' ? `Block + ${MOVE_NAMES[m[1]]}` : m; }
  moveIcon(m) { return m.length === 2 && m[0] === 'B' ? '🛡️' + MOVE_ICONS[m[1]] : '❔'; }
  info() { return this.alt ? [`Deep Breathing: ${this.alt} turn(s)`] : []; }
}

class X5R extends Char {
  on_dodge() { if (this.ab()) { for (const k of BASIC) this.bonus[k] += 5; this.g.damage(this, 5, 'ability'); } }
  info() { return this.bonus.R ? [`Hybrid Theory: +${this.bonus.R}`] : []; }
}

class Yoshi extends Char {
  init() { this.stored = 0; this._st = 0; }
  on_block_success(om, amt) { if (this.ab()) this.stored = amt; }
  temp_bonus() { return this.ab() ? this.stored : 0; }
  on_attack_used() { this._st = this.stored; }
  end_turn() { if (this.last_move !== 'B' && this._st) { this.stored = 0; this._st = 0; } }
  bonus_value(x, ox, outcome) { if (outcome === 'blocked') return BASIC.includes(ox) ? 0.6 * this.opp.atk(ox) / this.opp.hp_eff() : 0.1; return 0; }
  info() { return this.stored ? [`Swallowed: +${this.stored}`] : []; }
}

class Zelda extends Char {
  static SPECIAL_NAMES = { Z: ['Phantom Slash', '🤙'] };
  specials() { return this.ab() ? [new Special('Z', { beats: ['P', 'S'], loses: ['R'], dmg: 35, label: 'Phantom Slash', icon: '🤙' })] : []; }
  extra_on_loss(m, dmg) { return m === 'Z' ? dmg : 0; }
  block_events() { return this.ab() ? [['abil', this, this.opp, 5]] : []; }
}

class Zenitsu extends Char {
  init() { this.stored = 0; this.release = false; this.slept = false; }
  start_turn() {
    this.release = false;
    if (this.slept) { this.slept = false; this.release = true; this.g.log(`${this.label} wakes: Thunderclap ready (${this.stored})`, 'big'); return; }
    const o = this.opp;
    if (this.auto && this.ab() && this.stored >= 50 && o.best_atk() <= 30 && this.hp > o.best_atk() + 10) this.sleep();
  }
  sleep() { this.slept = true; this.vulnerable = true; this.g.log(`${this.label} falls asleep…`, 'big'); }
  choices() { return !this.release && !this.slept && this.ab() && this.stored > 0 ? [C('sleep', `Fall asleep (stored ${this.stored})`, 'Opponent gets a free hit; next turn a win deals the stored damage + 2 Paralysis, unblockable')] : []; }
  choose() { this.sleep(); }
  temp_bonus(m) { return this.release ? this.stored - this.base[m] - this.bonus[m] : 0; }
  unblockable() { return this.release; }
  tie_events() { return this.release ? [['abil', this, this.opp, Math.floor(this.stored / 2)], ['call', () => this.opp.inflict('para', 1)]] : []; }
  on_win() { if (this.release) this.opp.inflict('para', 2); }
  end_turn() { if (this.release) { this.stored = 0; this.release = false; } else if (!this.slept) this.stored += 10; }
  info() { return [`Thunderclap: ${this.stored}`].concat(this.release ? ['Releasing!'] : []); }
}



class Nyxara extends Char {
  // Ice element: Frost is handled by the engine (Game.iceHit), so it works for any Ice card.
  init() { this.instinct = 0; this.cornered = false; }
  start_turn() { this.checkCornered(); }
  checkCornered() {
    if (!this.cornered && this.hp <= 35 && this.ab()) {
      this.cornered = true; this.speed = ['chance', 0.6]; this.bonus.S += 5;
      this.g.log(`${this.label}: Cornered Beast! Dodge 60%, Scissors +5`, 'big');
    }
  }
  on_damaged() { this.checkCornered(); }
  temp_bonus() { return this.ab() ? 5 * this.instinct : 0; }
  on_dodge() { if (this.ab() && this.instinct < 3) { this.instinct += 1; this.g.log(`${this.label}: Instinct ${this.instinct}/3`, 'status'); } }
  on_win(m, dealt) { if (this.instinct > 0) this.instinct = 0; }
  bonus_value(x, ox, outcome) {
    // AI hint: a hit with an attack that hasn't applied Frost yet is worth a bit more
    if (outcome !== 'hit' || (this.ice_used && this.ice_used.has(x)) || (this.opp.frost_stacks || 0) >= 3) return 0;
    return 8 / this.opp.hp_eff();
  }
  info() {
    const o = [`Instinct: ${this.instinct}/3 (+${5 * this.instinct})`];
    const used = this.ice_used ? [...this.ice_used].map(k => MOVE_NAMES[k] || k).join(', ') : '';
    o.push(`Frost applied with: ${used || 'nothing yet'}`);
    if (this.cornered) o.push('Cornered Beast');
    return o;
  }
}

// ---------------------------------------------------------------- Selynis
class Selynis extends Char {
  init() { this.obl = false; }
  canObliterate() { const o = this.opp; return !this.obl && this.ab() && o.poison > 0 && (o.frost_stacks || 0) > 0; }
  start_turn() { if (this.auto && this.canObliterate()) this.obliterate(); }
  choices() { return this.canObliterate() ? [C('obl', 'Obliterate', 'Consume their Poison and Frost: your attack this turn deals 50 (25 into a block)')] : []; }
  choose() { this.obliterate(); }
  obliterate() {
    const o = this.opp;
    o.poison = 0; o.frost_stacks = 0; o.frostbite = 0; this.obl = true;
    this.g.log(`${this.label}: Obliterate! ${o.label}'s Poison and Frost are consumed`, 'big');
  }
  atk(m) { return this.obl && BASIC.includes(m) && this.ab() ? 50 : super.atk(m); }
  vs_block(m) { return this.obl && BASIC.includes(m) && this.ab() ? 25 : null; }
  on_win(m, dealt) {
    if (dealt <= 0 || !this.ab()) return;
    const o = this.opp;
    // Icy Touch: Frost from her never goes above 1
    if (m === 'R' && !o.STATUS_IMMUNE && (o.frost_stacks || 0) < 1) { o.frost_stacks = 1; this.g.log(`${o.label}: Frost 1/3 (Icy Touch)`, 'status'); }
    if (m === 'P') { const add = Math.max(0, Math.min(2, 2 - o.poison)); if (add) o.inflict('poison', add); }   // Plague Strike: 2 Poison, never above 2
  }
  end_turn() { if (this.obl) this.obl = false; }
  bonus_value(x, ox, outcome) {
    if (outcome !== 'hit') return 0;
    const o = this.opp;
    if (x === 'R' && !(o.frost_stacks > 0)) return 10 / o.hp_eff();
    if (x === 'P' && o.poison < 2) return 10 * (2 - o.poison) / o.hp_eff();
    return 0;
  }
  info() { const o = this.opp; return [this.obl ? 'Obliterate this turn' : (o.poison > 0 && o.frost_stacks > 0 ? 'Obliterate ready' : 'Obliterate needs Poison + Frost')]; }
}

// ---------------------------------------------------------------- Himiko Toga
const TOGA_TEMP = 20;
function togaMix(Cls) {
  if (Object.prototype.hasOwnProperty.call(Cls, '_togaMix')) return Cls._togaMix;
  if (Cls._isToga) return Cls;
  class TM extends Cls {
    static _isToga = true;
    get NAME() { return `Toga as ${CARDS[this.cardId].name}`; }
    absorb(dmg, src) {
      if (this.temp > 0 && dmg > 0) {
        const a = Math.min(this.temp, dmg); this.temp -= a; dmg -= a;
        this.g.log(`${this.pname} Toga's disguise absorbs ${a} (temporary HP ${this.temp})`, 'armor');
        if (this.temp <= 0) { this.toga_broken = true; this.g.log('The disguise breaks!', 'big'); }
      }
      if (dmg > 0) dmg = super.absorb(dmg, src);
      return dmg;
    }
    end_turn() { super.end_turn(); if (this.toga_broken) togaRevert(this); }
    become(C2, id, hp = null) {
      const t = this.temp, b = this.toga_broken, mh = this.maxhp;
      Char.prototype.become.call(this, togaMix(C2), id, hp);
      this.temp = t; this.toga_broken = b; this.maxhp = mh;
    }
    hp_eff() { return super.hp_eff() + (this.temp || 0); }
    info() { return [`Disguise: ${this.temp} temporary HP`].concat(super.info()); }
  }
  Object.defineProperty(Cls, '_togaMix', { value: TM, enumerable: false });
  return TM;
}
function togaRevert(p) {
  for (const k of [...p.opp.block_disabled_by]) if (!p._toga_blocks.has(k)) p.opp.block_disabled_by.delete(k);
  if (p.g.flags.has(TIMER_FLAG) && !(p.opp instanceof Chronos)) p.g.flags.delete(TIMER_FLAG);
  p.immune_damage = false; p.dmg_reduction = 0; p.extra_taken = 0; p.temp = 0; p.toga_broken = false;
  const hp = p.hp, mh = p._toga_maxhp;
  Char.prototype.become.call(p, Toga, 'toga', hp);
  p.maxhp = mh;
}
class Toga extends Char {
  init() { this.vials = 0; this.pending = false; this.temp = 0; this.toga_broken = false; }
  on_win(m, dealt) {
    if (dealt > 0 && this.ab()) {
      if (m === 'S') this.heal(5);
      this.addVial();
    }
  }
  on_block_success() { if (this.ab()) this.addVial(); }
  addVial() {
    this.vials = Math.min(3, this.vials + 1);
    if (this.vials >= 3 && !this.pending) { this.pending = true; this.g.log(`${this.label}: 3 blood vials. Transforms next turn`, 'big'); }
  }
  start_turn() { if (this.pending && this.ab()) this.transform(); }
  transform() {
    const o = this.opp;
    let Cls = o.constructor;
    if (o.borrowed) Cls = Object.getPrototypeOf(Cls);
    if (Cls._isToga) Cls = Object.getPrototypeOf(Cls);
    if (Cls === Toga) { this.g.log('Toga copies Toga… nothing changes', 'miss'); this.pending = false; this.vials = 0; return; }
    this._toga_blocks = new Set(o.block_disabled_by);
    this._toga_maxhp = this.maxhp;
    const hp = this.hp, oldId = o.cardId;
    this.pending = false; this.vials = 0;
    Char.prototype.become.call(this, togaMix(Cls), oldId, hp);
    this.maxhp = this._toga_maxhp;
    this.temp = TOGA_TEMP; this.toga_broken = false;
    if (o.weapon !== undefined && Cls === Beheaded) this.weapon = o.weapon;
    this.g.log(`${this.pname} Toga transforms into ${CARDS[oldId].name} with ${TOGA_TEMP} temporary HP!`, 'big');
  }
  bonus_value(x, ox, outcome) { return outcome === 'hit' ? 8 / this.opp.hp_eff() : 0; }
  info() { return [`Blood vials: ${this.vials}/3`].concat(this.pending ? ['Transforms this turn'] : []); }
}

// ---------------------------------------------------------------- registry
// Maps a card id to its ability class. A card without an entry plays with plain stats.
const CHAR_CLASSES = {
  a2: A2, acnologia: Acnologia, akaza: Akaza, alatreon: Alatreon, alfaune: Alfaune, amaterasu: Amaterasu, asta: Asta, asta_demon: AstaDemon,
  axuris: Axuris, azen3: Azen3, ban: Ban, beheaded: Beheaded, chronos: Chronos, codescar: CodeScar, darkrai: Darkrai, defect: Defect,
  destroyah: Destroyah, diabolos: Diabolos, rathalos: Rathalos, erza: Erza, erza_wheel: ErzaWheel, erza_ataraxia: ErzaAtaraxia, erza_clearheart: ErzaClearHeart,
  frey_sword: FreySword, frey_shield: FreyShield, frey_whip: FreyWhip, jack: Jack, godcat_creator: GodcatCreator, godcat_destroyer: GodcatDestroyer,
  goku: Goku, goku_ssj: GokuSSJ, grezhul: Grezhul, hantengu: Hantengu, iris: Iris, kena: Kena, kirby: Kirby, lara: Lara, legard: Legard, link: Link,
  lucy: Lucy, lucy_aquarius: Aquarius, lucy_aries: Aries, lucy_cancer: Cancer, lucy_loke: Loke, lucy_taurus: Taurus, lyra: Lyra,
  magala: Magala, magala_frenzied: MagalaFrenzied, magala_chaotic: MagalaChaotic, magala_shagaru: MagalaShagaru, malygos: Malygos, megaman: Megaman,
  mercy: Mercy, nemesis: Nemesis, osiris: Osiris, pikachu: Pikachu, piranha: Piranha, sephiroth: Sephiroth, serh: Serh, selynis: Selynis, severah: Severah,
  khion: Khion, khion_red: RedKhion, sora: Sora, splitter: Splitter, spyro: Spyro, subzero: SubZero, sung: Sung, sung_monarch: ShadowMonarch,
  hunter: Hunter, thevarius: Thevarius, toga: Toga, nyxara: Nyxara, tifa: Tifa, tracer: Tracer, reiju: Reiju, wiifit: WiiFit, x5r: X5R, yoshi: Yoshi, zelda: Zelda, zenitsu: Zenitsu,
};
function makeChar(id, game, auto) {
  const Cls = CHAR_CLASSES[id] || Char;
  return new Cls(id, game, auto);
}
