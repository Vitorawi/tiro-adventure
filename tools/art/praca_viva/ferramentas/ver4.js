// capturas com toques: lista de passos {nome,z,x,y,noite,n,toque:[wx,wy],botao:'#id'}
const { chromium } = require('playwright');
(async () => {
  const b = await chromium.launch();
  const p = await b.newPage({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 1.5 });
  const erros = [];
  p.on('console', m => { if (m.type() === 'error' || m.type() === 'warning') erros.push(m.type() + ': ' + m.text()); });
  p.on('pageerror', e => erros.push('ERRO ' + e.message + '\n' + e.stack));
  await p.goto('http://localhost:8765/index.html');
  await p.waitForFunction(() => !document.getElementById('carga'), null, { timeout: 30000 });
  await p.evaluate(() => { window.__manual = true; });
  const passo = async (n, dt) => p.evaluate(([n, dt]) => { for (let i = 0; i < n; i++) window.__passo(dt); }, [n, dt]);
  const vistas = JSON.parse(process.argv[2] || '[]');
  await passo(150, 1 / 30);
  for (const v of vistas) {
    await p.evaluate((v) => { const P = window.__praca, c = P.cam; if (v.z) { c.z = v.z; c.x = v.x; c.y = v.y; P.limita(); } if (v.noite !== undefined) P.noite(v.noite);
      if (v.toque) { const w = P.I(v.toque[0], v.toque[1]); P.toque(innerWidth / 2 + (w[0] - c.x) * c.z, innerHeight / 2 + (w[1] - c.y) * c.z); }
      if (v.botao) document.querySelector(v.botao).click(); }, v);
    await passo(v.n || 20, 1 / 30);
    if (v.nome) await p.screenshot({ path: '/tmp/praca/ver/' + v.nome + '.jpg', type: 'jpeg', quality: 82 });
  }
  console.log(erros.join('\n') || 'sem erros');
  await b.close();
})();
