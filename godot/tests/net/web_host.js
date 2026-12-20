// The web game joins a Godot-hosted room and plays random keys until the game ends.
const { chromium } = require('playwright');
const fs = require('fs');
const sleep = (ms) => new Promise(r => setTimeout(r, ms));
(async () => {
  const codeFile = process.argv[2];
  const b = await chromium.launch();
  const p = await b.newPage({ viewport: { width: 1400, height: 900 } });
  p.on('pageerror', e => console.log('PAGEERR', e.message));
  await p.goto(`http://localhost:8000/index.html?peer=localhost:9000`);
  await sleep(1000);
  await p.click('#btOnline');
  await p.click('#onCreate');
  await p.waitForFunction(() => document.querySelector('#onCode').textContent.length > 3, null, { timeout: 30000 });
  fs.writeFileSync(codeFile, (await p.evaluate(() => document.querySelector('#onCode').textContent)).toLowerCase());
  await p.waitForFunction(() => document.querySelector('#select.on'), null, { timeout: 30000 });
  await p.evaluate(() => NET.pickChar('axuris', 0));
  for (let k = 0; k < 2000; k++) {
    const st = await p.evaluate(() => ({ ph: S.phase, on: document.querySelector('#battle.on') !== null, ask: S.asking ? (S.asking.p === S.game.a ? 0 : 1) : -1, kind: S.asking ? S.asking.q.kind : '', pred: S.predStep[0], locked: S.locked[0] }));
    if (k % 25 === 0) console.log('ST', JSON.stringify(st), JSON.stringify(await p.evaluate(() => NET.dbg())));
    if (!st.on) { await sleep(200); continue; }
    if (st.ph === 'over') {
      const r = await p.evaluate(() => ({ turn: S.game.turn, a: S.game.a.hp, b: S.game.b.hp, picks: S.picks, log: S.game.logs.map(l => l.s).join('\n') + '\n' }));
      console.log(`WEB OVER ${r.picks.join(' vs ')} turn=${r.turn} hp=${r.a}/${r.b} log=${require('crypto').createHash('md5').update(r.log).digest('hex')}`);
      await p.screenshot({ path: '/tmp/web_over.jpg', type: 'jpeg', quality: 80 });
      break;
    }
    if (st.ph === 'ask' && st.ask === 0) {
      if (st.kind === 'choose' || st.kind === 'freehit') await p.evaluate(() => { const b = document.querySelectorAll('#stage button'); if (b.length) b[Math.floor(Math.random() * b.length)].click(); });
      else await p.keyboard.press(Math.random() < 0.5 ? 'y' : 'n');
    } else if (st.ph === 'input' && st.locked === null) {
      await p.keyboard.press('asdf'[Math.floor(Math.random() * 4)]);
      if (st.pred) await p.keyboard.press('asdf'[Math.floor(Math.random() * 4)]);
    } else if (st.ph === 'choices' || st.ph === 'reveal') await p.keyboard.press(' ');
    await sleep(150);
  }
  await b.close();
})();
