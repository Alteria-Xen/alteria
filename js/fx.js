// Visual effects: the animated arena background, the D20 dodge roll, damage numbers and hit flashes.
// Never uses Math.random: online games replace it with a shared seeded generator, and effects must not use it up.
'use strict';

const FX = (() => {
  // private random numbers for effects only
  let seed = (Date.now() ^ 0x5bd1e995) >>> 0;
  const rnd = () => { seed |= 0; seed = seed + 0x6D2B79F5 | 0; let t = Math.imul(seed ^ seed >>> 15, 1 | seed); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
  const reduced = window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;

  // ------------------------------------------------------------ background
  const cv = document.getElementById('bgfx');
  const ctx = cv.getContext('2d');
  let W = 0, H = 0, DPR = 1, mode = 'menu', t0 = performance.now();
  const parts = [];
  function resize() {
    DPR = Math.min(1.5, window.devicePixelRatio || 1);
    W = window.innerWidth; H = window.innerHeight;
    cv.width = Math.round(W * DPR); cv.height = Math.round(H * DPR);
    ctx.setTransform(DPR, 0, 0, DPR, 0, 0);
  }
  window.addEventListener('resize', resize); resize();

  function spawn(kind) {
    const torchX = rnd() < 0.5 ? W * 0.115 : W * 0.885;
    if (kind === 'ember') return { k: 'ember', x: torchX + (rnd() - .5) * 26, y: H * 0.36, vx: (rnd() - .5) * 18, vy: -(30 + rnd() * 50), life: 0, max: 1.6 + rnd() * 1.8, r: 1 + rnd() * 2 };
    const a = rnd() * Math.PI * 2, rr = 0.15 + rnd() * 0.85;
    return { k: 'mote', x: W / 2 + Math.cos(a) * W * 0.36 * rr, y: H * 0.80 + Math.sin(a) * H * 0.11 * rr, vx: (rnd() - .5) * 8, vy: -(10 + rnd() * 30), life: 0, max: 3 + rnd() * 4, r: 0.8 + rnd() * 2.2, hue: rnd() < 0.8 ? 205 + rnd() * 30 : 45 };
  }

  function pillar(x, w, t) {
    const top = H * 0.04, bot = H * 0.70;
    const g = ctx.createLinearGradient(x - w / 2, 0, x + w / 2, 0);
    g.addColorStop(0, '#1a1530'); g.addColorStop(0.45, '#3b3560'); g.addColorStop(1, '#141024');
    ctx.fillStyle = g; ctx.fillRect(x - w / 2, top, w, bot - top);
    ctx.fillStyle = '#2a2448'; ctx.fillRect(x - w * 0.65, top, w * 1.3, H * 0.03); ctx.fillRect(x - w * 0.65, bot - H * 0.03, w * 1.3, H * 0.03);
    ctx.strokeStyle = 'rgba(0,0,0,.25)'; ctx.lineWidth = 1;
    for (let k = 1; k < 4; k++) { ctx.beginPath(); ctx.moveTo(x - w / 2 + k * w / 4, top + H * 0.03); ctx.lineTo(x - w / 2 + k * w / 4, bot - H * 0.03); ctx.stroke(); }
    // banner
    const bw = w * 0.8, bx = x - bw / 2, by = H * 0.10, bh = H * 0.2;
    ctx.fillStyle = '#6e1426'; ctx.beginPath(); ctx.moveTo(bx, by); ctx.lineTo(bx + bw, by); ctx.lineTo(bx + bw, by + bh); ctx.lineTo(x, by + bh + H * 0.035 + Math.sin(t * 1.3 + x) * 3); ctx.lineTo(bx, by + bh); ctx.closePath(); ctx.fill();
    ctx.strokeStyle = '#d9a441'; ctx.lineWidth = 2; ctx.stroke();
    ctx.fillStyle = '#d9a441'; ctx.beginPath(); ctx.arc(x, by + bh * 0.45, bw * 0.16, 0, 7); ctx.fill();
    // torch
    const fy = H * 0.38, flick = 0.85 + 0.15 * Math.sin(t * 9 + x) * Math.sin(t * 5.3 + x * 2);
    const rg = ctx.createRadialGradient(x, fy, 2, x, fy, W * 0.16 * flick);
    rg.addColorStop(0, 'rgba(255,190,90,.55)'); rg.addColorStop(0.35, 'rgba(255,120,40,.18)'); rg.addColorStop(1, 'rgba(255,120,40,0)');
    ctx.fillStyle = rg; ctx.fillRect(x - W * 0.2, fy - W * 0.2, W * 0.4, W * 0.4);
    ctx.fillStyle = '#2b2236'; ctx.beginPath(); ctx.moveTo(x - 22, fy + 6); ctx.lineTo(x + 22, fy + 6); ctx.lineTo(x + 10, fy + 26); ctx.lineTo(x - 10, fy + 26); ctx.fill();
    const fg = ctx.createRadialGradient(x, fy - 6, 1, x, fy - 6, 22 * flick);
    fg.addColorStop(0, '#fff6c8'); fg.addColorStop(0.4, '#ffb238'); fg.addColorStop(1, 'rgba(255,80,20,0)');
    ctx.fillStyle = fg; ctx.beginPath(); ctx.ellipse(x, fy - 8, 12 * flick, 24 * flick, 0, 0, 7); ctx.fill();
  }

  function draw(now) {
    const t = (now - t0) / 1000;
    // sky / back wall
    const sky = ctx.createLinearGradient(0, 0, 0, H);
    sky.addColorStop(0, '#0d0b1e'); sky.addColorStop(0.45, '#241a4a'); sky.addColorStop(0.7, '#2c2058'); sky.addColorStop(1, '#0e0c1c');
    ctx.fillStyle = sky; ctx.fillRect(0, 0, W, H);
    // arch window light
    const cx = W / 2, beam = 0.75 + 0.25 * Math.sin(t * 0.8);
    const lg = ctx.createRadialGradient(cx, H * 0.30, 4, cx, H * 0.30, H * 0.55);
    lg.addColorStop(0, `rgba(190,200,255,${0.38 * beam})`); lg.addColorStop(0.3, `rgba(120,110,255,${0.16 * beam})`); lg.addColorStop(1, 'rgba(60,40,140,0)');
    ctx.fillStyle = lg; ctx.fillRect(0, 0, W, H);
    // arch silhouette
    ctx.strokeStyle = 'rgba(160,150,230,.18)'; ctx.lineWidth = 3;
    ctx.beginPath(); ctx.moveTo(cx - W * 0.2, H * 0.68); ctx.lineTo(cx - W * 0.2, H * 0.28); ctx.quadraticCurveTo(cx, H * 0.02, cx + W * 0.2, H * 0.28); ctx.lineTo(cx + W * 0.2, H * 0.68); ctx.stroke();
    // stars in the window
    for (let k = 0; k < 40; k++) {
      const sx = cx + Math.sin(k * 12.9898) * W * 0.17, sy = H * 0.16 + ((k * 0.618) % 1) * H * 0.42;
      const tw = 0.4 + 0.6 * Math.abs(Math.sin(t * (0.6 + (k % 5) * 0.3) + k));
      ctx.fillStyle = `rgba(220,225,255,${0.5 * tw})`; ctx.fillRect(sx, sy, 1.6, 1.6);
    }
    // pillars and torches
    const pw = Math.max(46, W * 0.06);
    pillar(W * 0.115, pw, t); pillar(W * 0.885, pw, t);
    // floor
    const fl = ctx.createLinearGradient(0, H * 0.66, 0, H);
    fl.addColorStop(0, '#2a2350'); fl.addColorStop(1, '#120f22');
    ctx.fillStyle = fl; ctx.fillRect(0, H * 0.66, W, H * 0.34);
    // tiles
    ctx.strokeStyle = 'rgba(140,130,210,.10)'; ctx.lineWidth = 1;
    for (let k = -12; k <= 12; k++) { ctx.beginPath(); ctx.moveTo(cx + k * W * 0.02, H * 0.66); ctx.lineTo(cx + k * W * 0.12, H); ctx.stroke(); }
    for (let k = 0; k < 7; k++) { const y = H * 0.66 + Math.pow(k / 7, 1.6) * H * 0.34; ctx.beginPath(); ctx.moveTo(0, y); ctx.lineTo(W, y); ctx.stroke(); }
    // rune circle
    const ry = H * 0.82, rx = W * 0.36, rv = H * 0.11, pulse = 0.7 + 0.3 * Math.sin(t * 1.7);
    const cg = ctx.createRadialGradient(cx, ry, 4, cx, ry, rx);
    cg.addColorStop(0, `rgba(255,236,180,${0.22 * pulse})`); cg.addColorStop(0.6, 'rgba(90,140,255,.06)'); cg.addColorStop(1, 'rgba(90,140,255,0)');
    ctx.save(); ctx.translate(cx, ry); ctx.scale(1, rv / rx);
    ctx.fillStyle = cg; ctx.beginPath(); ctx.arc(0, 0, rx, 0, 7); ctx.fill();
    ctx.shadowColor = '#4ea1ff'; ctx.shadowBlur = 18;
    ctx.strokeStyle = `rgba(110,180,255,${0.55 + 0.35 * pulse})`; ctx.lineWidth = 4;
    ctx.beginPath(); ctx.arc(0, 0, rx, 0, 7); ctx.stroke();
    ctx.lineWidth = 2; ctx.beginPath(); ctx.arc(0, 0, rx * 0.86, 0, 7); ctx.stroke();
    ctx.rotate(t * 0.15);
    ctx.lineWidth = 3;
    for (let k = 0; k < 24; k++) { const a = k * Math.PI / 12; ctx.beginPath(); ctx.moveTo(Math.cos(a) * rx * 0.88, Math.sin(a) * rx * 0.88); ctx.lineTo(Math.cos(a + 0.12) * rx * 0.97, Math.sin(a + 0.12) * rx * 0.97); ctx.stroke(); }
    ctx.rotate(-t * 0.35);
    ctx.strokeStyle = `rgba(255,210,120,${0.35 + 0.25 * pulse})`; ctx.shadowColor = '#ffc857';
    ctx.beginPath();
    for (let k = 0; k <= 6; k++) { const a = k * Math.PI * 2 / 6 * 2; const px = Math.cos(a) * rx * 0.6, py = Math.sin(a) * rx * 0.6; k ? ctx.lineTo(px, py) : ctx.moveTo(px, py); }
    ctx.stroke();
    ctx.restore();
    // particles
    if (!reduced) {
      const want = mode === 'battle' ? 60 : 110;
      while (parts.length < want) parts.push(spawn(rnd() < 0.35 ? 'ember' : 'mote'));
    }
    const dt = 1 / 60;
    ctx.globalCompositeOperation = 'lighter';
    for (let k = parts.length - 1; k >= 0; k--) {
      const p = parts[k];
      p.life += dt; p.x += p.vx * dt + Math.sin(p.life * 2 + k) * 0.2; p.y += p.vy * dt;
      if (p.life > p.max) { parts.splice(k, 1); continue; }
      const a = Math.sin(Math.PI * p.life / p.max);
      ctx.fillStyle = p.k === 'ember' ? `rgba(255,${150 + (k % 80)},60,${0.8 * a})` : `hsla(${p.hue},90%,70%,${0.7 * a})`;
      ctx.beginPath(); ctx.arc(p.x, p.y, p.r, 0, 7); ctx.fill();
    }
    ctx.globalCompositeOperation = 'source-over';
    // vignette, darker in battle so the cards stand out
    const vg = ctx.createRadialGradient(cx, H * 0.5, Math.min(W, H) * 0.3, cx, H * 0.5, Math.max(W, H) * 0.75);
    vg.addColorStop(0, 'rgba(0,0,0,0)'); vg.addColorStop(1, 'rgba(0,0,0,.65)');
    ctx.fillStyle = vg; ctx.fillRect(0, 0, W, H);
    if (mode === 'battle') { ctx.fillStyle = 'rgba(8,8,18,.3)'; ctx.fillRect(0, 0, W, H); }
    if (mode === 'select') { ctx.fillStyle = 'rgba(8,8,18,.25)'; ctx.fillRect(0, 0, W, H); }
  }
  let raf = 0;
  function loop(now) { raf = 0; if (!document.hidden) draw(now); if (!reduced) raf = requestAnimationFrame(loop); }
  function start() { if (!raf) raf = requestAnimationFrame(loop); }
  document.addEventListener('visibilitychange', () => { if (!document.hidden) start(); });
  start();
  function setMode(m) { mode = m; if (reduced) requestAnimationFrame(loop); }

  // ------------------------------------------------------------ D20
  // A front view of an icosahedron: an outer hexagon split into a centre face and the faces around it.
  const D20_SVG = (() => {
    const R = 100, cx = 110, cy = 112;
    const hex = [...Array(6)].map((_, k) => [cx + R * Math.cos(Math.PI / 6 + k * Math.PI / 3 - Math.PI / 2), cy + R * Math.sin(Math.PI / 6 + k * Math.PI / 3 - Math.PI / 2)]);
    // centre triangle (pointing up)
    const r2 = R * 0.58;
    const tri = [0, 1, 2].map(k => [cx + r2 * Math.cos(-Math.PI / 2 + k * 2 * Math.PI / 3), cy + r2 * Math.sin(-Math.PI / 2 + k * 2 * Math.PI / 3)]);
    const P = (pts) => pts.map(p => p.map(v => v.toFixed(1)).join(',')).join(' ');
    // hex: 0 top-right, 1 right, 2 bottom-right, 3 bottom-left, 4 left, 5 top-left (rotated so a vertex is at the top)
    const H6 = [...Array(6)].map((_, k) => [cx + R * Math.cos(-Math.PI / 2 + k * Math.PI / 3), cy + R * Math.sin(-Math.PI / 2 + k * Math.PI / 3)]);
    const [T, TR, BR, B, BL, TL] = H6, [ct, cr, cl] = tri;
    const faces = [
      [[T, TR, ct], 'f2'], [[TR, cr, ct], 'f3'], [[TR, BR, cr], 'f4'], [[BR, B, cr], 'f3'], [[B, cl, cr], 'f4'],
      [[B, BL, cl], 'f3'], [[BL, TL, cl], 'f2'], [[TL, ct, cl], 'f3'], [[TL, T, ct], 'f4'],
    ];
    const small = [[T, TR, ct, '8'], [TR, BR, cr, '14'], [B, cl, cr, '2'], [BL, TL, cl, '6'], [TR, cr, ct, '12'], [TL, ct, cl, '16']];
    const cen = (a, b, c) => [(a[0] + b[0] + c[0]) / 3, (a[1] + b[1] + c[1]) / 3];
    return `<svg viewBox="0 0 220 224" class="d20svg" aria-hidden="true">
      <defs>
        <linearGradient id="d20a" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#5fa8ff"/><stop offset="1" stop-color="#1b3fa8"/></linearGradient>
        <linearGradient id="d20b" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#3f7be8"/><stop offset="1" stop-color="#132e86"/></linearGradient>
        <linearGradient id="d20c" x1="1" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2b5fd0"/><stop offset="1" stop-color="#0c1f63"/></linearGradient>
        <linearGradient id="d20d" x1="0" y1="1" x2="1" y2="0"><stop offset="0" stop-color="#1d43a8"/><stop offset="1" stop-color="#0a1a52"/></linearGradient>
        <linearGradient id="gold" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff3b0"/><stop offset=".45" stop-color="#ffd24a"/><stop offset="1" stop-color="#b8741a"/></linearGradient>
        <filter id="glow" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="3" result="b"/><feMerge><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge></filter>
      </defs>
      <polygon points="${P(H6)}" fill="#0a1640" stroke="url(#gold)" stroke-width="5" stroke-linejoin="round"/>
      ${faces.map(([pts, f]) => `<polygon points="${P(pts)}" fill="url(#d20${f === 'f2' ? 'b' : f === 'f3' ? 'c' : 'd'})" stroke="url(#gold)" stroke-width="2.2" stroke-linejoin="round"/>`).join('')}
      <polygon points="${P(tri)}" fill="url(#d20a)" stroke="url(#gold)" stroke-width="3" stroke-linejoin="round"/>
      ${small.map(([a, b, c, n]) => { const [x, y] = cen(a, b, c); return `<text x="${x.toFixed(1)}" y="${(y + 5).toFixed(1)}" class="d20s">${n}</text>`; }).join('')}
      <text x="${cx}" y="${cy + 17}" class="d20n" filter="url(#glow)">20</text>
      <polygon points="${P(H6)}" fill="none" stroke="#fff6" stroke-width="1" transform="translate(-2,-2)"/>
    </svg>`;
  })();

  const ov = document.getElementById('d20');
  let skip = null;
  ov.addEventListener('click', () => { if (skip) skip(); });
  function d20(info) {
    const { who, roll, need, ok } = info;
    return new Promise((resolve) => {
      ov.innerHTML = `<div class="d20box"><div class="d20who"></div><div class="d20die">${D20_SVG}</div><div class="d20need"></div><div class="d20res"></div><div class="d20skip">click to skip</div></div>`;
      ov.querySelector('.d20who').textContent = `${who.NAME} tries to dodge!`;
      ov.querySelector('.d20need').textContent = `Needs ${need} or higher`;
      const num = ov.querySelector('.d20n'), die = ov.querySelector('.d20die'), res = ov.querySelector('.d20res');
      ov.className = 'd20ov on rolling';
      let done = false, timers = [];
      const finish = () => { if (done) return; done = true; timers.forEach(clearTimeout); clearInterval(spin); ov.className = 'd20ov'; skip = null; resolve(); };
      skip = finish;
      const spin = setInterval(() => { num.textContent = String(1 + Math.floor(rnd() * 20)); }, 70);
      const rollMs = reduced ? 200 : 1300;
      timers.push(setTimeout(() => {
        clearInterval(spin);
        num.textContent = String(roll);
        ov.className = 'd20ov on landed ' + (ok ? 'ok' : 'fail') + (roll === 20 ? ' crit' : roll === 1 ? ' fumble' : '');
        res.textContent = roll === 20 ? 'NATURAL 20! DODGED!' : ok ? 'DODGED!' : roll === 1 ? 'CRITICAL FAIL!' : 'FAILED!';
        die.classList.add('land');
      }, rollMs));
      timers.push(setTimeout(finish, rollMs + (reduced ? 900 : 1500)));
    });
  }

  // ------------------------------------------------------------ hit numbers
  const layer = document.getElementById('fxlayer');
  const queueAt = [0, 0];
  function float(i, text, cls, anchor) {
    const now = performance.now();
    const at = Math.max(now, queueAt[i]); queueAt[i] = at + 320;
    setTimeout(() => {
      const r = anchor && anchor.getBoundingClientRect();
      if (!r || !r.width) return;
      const d = document.createElement('div');
      d.className = 'dmgfloat ' + cls; d.textContent = text;
      d.style.left = (r.left + r.width / 2 + (rnd() - .5) * r.width * 0.3) + 'px';
      d.style.top = (r.top + r.height * 0.42) + 'px';
      layer.appendChild(d);
      if (cls === 'dmg') {
        const f = document.createElement('div'); f.className = 'hitflash';
        f.style.left = (r.left + r.width / 2) + 'px'; f.style.top = (r.top + r.height * 0.45) + 'px';
        layer.appendChild(f); setTimeout(() => f.remove(), 600);
      }
      setTimeout(() => d.remove(), 1500);
    }, at - now);
  }

  return { setMode, d20, float, rnd };
})();
