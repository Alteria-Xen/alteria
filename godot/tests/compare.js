// Compares the two parity outputs game by game and reports the first difference in each game.
const fs = require('fs');
const split = (f) => { const games = []; let cur = null; for (const l of fs.readFileSync(f, 'utf8').split('\n')) { if (l.startsWith('G ')) { cur = { head: l, lines: [] }; games.push(cur); } else if (cur && l) cur.lines.push(l); } return games; };
const W = split(process.argv[2]), G = split(process.argv[3]);
let bad = 0;
for (let i = 0; i < W.length; i++) {
  const w = W[i], g = G[i];
  if (!g) { console.log(`missing game ${w.head}`); bad++; continue; }
  const n = Math.max(w.lines.length, g.lines.length);
  for (let k = 0; k < n; k++) if (w.lines[k] !== g.lines[k]) {
    bad++;
    console.log(`DIFF ${w.head} (line ${k})\n  web:   ${w.lines[k]}\n  godot: ${g.lines[k]}\n  before: ${w.lines.slice(Math.max(0, k - 3), k).join(' / ')}`);
    break;
  }
}
console.log(`${W.length - bad}/${W.length} games identical`);
process.exit(bad ? 1 : 0);
