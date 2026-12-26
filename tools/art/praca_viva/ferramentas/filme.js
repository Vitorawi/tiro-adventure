const { chromium } = require('playwright');
(async () => {
  const b = await chromium.launch();
  const p = await b.newPage({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 1.5 });
  const erros = [];
  p.on('pageerror', e => erros.push('ERRO ' + e.message));
  await p.goto('http://localhost:8765/index.html');
  await p.waitForFunction(() => !document.getElementById('carga'), null, { timeout: 30000 });
  await p.evaluate(() => { window.__manual = true; });
  await p.waitForTimeout(200);
  await p.evaluate(() => { for (let i = 0; i < 240; i++) window.__passo(1 / 30); });
  const S = (t) => t <= 0 ? 0 : t >= 1 ? 1 : t * t * (3 - 2 * t);
  // trechos da camera: [quadro inicial, quadro final, de, para]
  const A = [0, 420, 0.5], B = [0, 480, 1.0], C = [-33, 930, 1.0], D = [-570, 520, 0.85], E = [-137, 210, 0.9], F = [620, 390, 0.8];
  const trechos = [[0, 45, A, A], [45, 85, A, B], [85, 125, B, B], [125, 165, B, C], [165, 210, C, C], [210, 255, C, D], [255, 295, D, D], [295, 340, D, E], [340, 395, E, E], [395, 445, E, F], [445, 495, F, F], [495, 540, F, A], [540, 660, A, A]];
  const toca = (ix, iy) => p.evaluate(([ix, iy]) => { const P = window.__praca, c = P.cam, w = P.I(ix, iy); P.toque((w[0] - c.x) * c.z + 195, (w[1] - c.y) * c.z + 422); }, [ix, iy]);
  const acoes = {
    8: () => p.click('#b-vento'),
    92: () => toca(1819, 960),
    172: () => toca(1820, 1830),
    262: () => p.click('#b-vento'),
    300: () => toca(780, 1080),
    345: () => toca(1580, 350),
    452: () => toca(2849, 985),
    475: () => toca(2586, 930),
    544: () => p.click('#b-noi'),
    615: () => p.click('#b-dia'),
  };
  const t0 = Date.now();
  for (let f = 0; f < 660; f++) {
    if (acoes[f]) await acoes[f]();
    const tr = trechos.find(t => f >= t[0] && f < t[1]);
    const k = S((f - tr[0]) / (tr[1] - tr[0]));
    const c = tr[2].map((v, i) => v + (tr[3][i] - v) * k);
    await p.evaluate(([c]) => { const m = window.__praca.cam; m.x = c[0]; m.y = c[1]; m.z = c[2]; window.__passo(1 / 30); }, [c]);
    await p.screenshot({ path: '/tmp/praca/filme/f' + String(f).padStart(4, '0') + '.jpg', type: 'jpeg', quality: 90 });
  }
  console.log('ms por quadro', ((Date.now() - t0) / 660).toFixed(0), erros.join('\n') || 'sem erros');
  await b.close();
})();
