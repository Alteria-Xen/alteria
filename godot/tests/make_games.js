// Picks the matches for the parity test: every pickable card plays N matches in each mode
// against seeded random opponents. Usage: node tests/make_games.js <N> <seed>
const fs = require('fs'), path = require('path');
const dir = path.join(__dirname, '..', 'characters');
const order = JSON.parse(fs.readFileSync(path.join(dir, 'order.json'), 'utf8'));
const ids = order.filter(id => { const c = JSON.parse(fs.readFileSync(path.join(dir, id, 'card.json'), 'utf8')); return !c.form && c.R !== undefined; });
const N = +(process.argv[2] || 2); let s = +(process.argv[3] || 1);
const rnd = () => { s = (s * 1103515245 + 12345) % 2147483648; return s / 2147483648; };
const games = [];
for (const id of ids) for (let k = 0; k < N; k++) for (const mode of ['ai', 'hum', 'mix']) {
  const other = ids[Math.floor(rnd() * ids.length)];
  const seed = 1 + Math.floor(rnd() * 1e9);
  games.push(rnd() < 0.5 ? [id, other, mode, seed] : [other, id, mode, seed]);
}
process.stdout.write(JSON.stringify(games));
