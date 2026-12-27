// Filma o protótipo com o relógio na mão: node filmar.js <pasta dos quadros> <parte> <partes>
const { chromium } = require('playwright'), path = require('path');
const [out, part, parts] = [process.argv[2], +process.argv[3], +process.argv[4]], FPS = 30, END = 32.5;
// [segundo, o que o dedo toca]
const TAPS = [
  [2.4, "nextB"], [4.2, "nextB"], [6.0, "tiles.papinha.c"], [8.0, "view.now.box"], [10.6, "backBtn"], [12.2, "shelf.ovo.c"], [14.6, "[...view.cells.values()][2]"], [16.6, "goButton()"], [18.2, "document.getElementById('screen')"],
  [28.6, "tiles.mingau.c"], [30.6, "tiles.petisco.c"],
];
(async () => {
  const b = await chromium.launch(), p = await b.newPage({ viewport: { width: 360, height: 780 }, deviceScaleFactor: 2 });
  p.on('pageerror', e => console.log('ERR', e.message));
  await p.addInitScript(() => { window.FILM = 1; let s = 7; Math.random = () => (s = (s * 16807) % 2147483647) / 2147483647; });
  await p.goto('file://' + path.join(__dirname, 'livro.html')); await p.waitForTimeout(800);
  await p.evaluate(() => {
    window.nodes = () => [...document.querySelectorAll('#stage *, body *')];
    window.goButton = () => nodes().filter(n => n._tap && n.classList.contains('btn') && n.offsetParent && n.getBoundingClientRect().top < 520)[0];
    const f = document.createElement('div'); f.style.cssText = 'position:fixed;width:44px;height:44px;margin:-22px;border-radius:50%;background:rgba(255,255,255,.55);border:3px solid rgba(90,44,18,.75);z-index:99999;opacity:0;pointer-events:none'; document.body.append(f); window.dot = f;
  });
  let next = 0;
  const from = Math.floor(FPS * END * part / parts), to = Math.floor(FPS * END * (part + 1) / parts);
  for (let i = 0; i < to; i++) {
    const t = i / FPS, tp = TAPS[next];
    if (tp && t >= tp[0] - .4) {
      const ok = await p.evaluate(([code, k]) => { const n = eval(code); if (!n) return false; const r = n.getBoundingClientRect(); dot.style.left = r.left + r.width / 2 + 'px'; dot.style.top = r.top + r.height * .6 + 'px'; dot.style.opacity = Math.min(1, k * 3); dot.style.transform = `scale(${k > .7 ? .75 : 1.25 - k * .3})`; if (k >= 1) { let m = n; while (m && !m._tap) m = m.parentNode; if (m) m._tap(); else n.click(); } return true; }, [tp[1], (t - tp[0] + .4) / .4]);
      if (!ok && t >= tp[0]) console.log('sem alvo', t, tp[1]);
      if (t >= tp[0]) next++;
    } else await p.evaluate(() => { dot.style.opacity = Math.max(0, dot.style.opacity - .15); });
    await p.evaluate(m => tick(m), i * 1000 / FPS);
    if (i >= from) await p.screenshot({ path: path.join(out, String(i).padStart(5, '0') + '.jpg'), type: 'jpeg', quality: 90 });
  }
  await b.close();
})();
