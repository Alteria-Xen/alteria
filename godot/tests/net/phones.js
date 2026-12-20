// Two phones join the Godot room, pick characters and play random moves until game over,
// then press Rematch once and play again. Usage: node phones.js <code file> <shots dir>
const { chromium } = require('playwright');
const fs = require('fs');
const sleep = (ms) => new Promise(r => setTimeout(r, ms));
(async () => {
  const codeFile = process.argv[2], dir = process.argv[3];
  let code = '';
  for (let i = 0; i < 100 && !code; i++) { try { code = fs.readFileSync(codeFile, 'utf8').trim(); } catch (e) { } if (!code) await sleep(300); }
  console.log('code', code);
  const b = await chromium.launch();
  const picks = ['destroyah', 'khion'];
  const pages = [];
  for (let i = 0; i < 2; i++) {
    const p = await b.newPage({ viewport: { width: 390, height: 844 } });
    p.on('pageerror', e => console.log('PAGEERR', i, e.message));
    await p.goto(`http://localhost:8000/pad.html?r=${code}&peer=localhost:9000`);
    pages.push(p);
    await sleep(1500);
  }
  for (let i = 0; i < 2; i++) {
    const p = pages[i];
    await p.waitForSelector('#vSelect.on', { timeout: 20000 });
    await p.fill('#pSearch', picks[i]);
    await p.click('#pGrid .ptile');
    await p.click('#sheetBody .pbtn.primary');
    await sleep(800);
    if (i === 0) await p.screenshot({ path: dir + '/phone_wait.jpg', quality: 80, type: 'jpeg' });
  }
  let overs = 0, steps = 0, shotN = 0;
  const seen = new Set();
  while (overs < 2 && steps < 1500) {
    steps++;
    for (let i = 0; i < 2; i++) {
      const p = pages[i];
      const info = await p.evaluate(() => {
        const a = document.querySelector('#act'); if (!a || !document.querySelector('#vBattle.on')) return null;
        const h = a.querySelector('h3'); const res = a.querySelector('.result');
        const bs = [...a.querySelectorAll('button:not([disabled])')].map(b => b.innerText.split('\n')[0]);
        return { h: h ? h.innerText : '', res: res ? res.innerText : '', bs };
      });
      if (!info) continue;
      const key = i + ':' + info.h + (info.res ? ':' + info.res : '');
      if (!seen.has(key) && shotN < 14) { seen.add(key); await p.screenshot({ path: `${dir}/phone${i}_${String(shotN++).padStart(2, '0')}.jpg`, quality: 80, type: 'jpeg' }); }
      if (!info.bs.length) continue;
      let pick;
      if (info.res) {
        if (i !== 0) continue;
        overs++; console.log('GAME OVER', info.res);
        if (overs >= 2) break;
        pick = info.bs.indexOf('Rematch');
      } else pick = Math.floor(Math.random() * info.bs.length);
      const btns = await p.$$('#act button:not([disabled])');
      if (btns[pick]) { await btns[pick].click().catch(() => {}); }
    }
    await sleep(250);
  }
  console.log('steps', steps, 'overs', overs);
  await b.close();
})();
