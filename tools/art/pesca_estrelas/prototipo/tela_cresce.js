// ---------------------------------------------------------------- o peixe cresce (emenda do protótipo)
let grow = null, growOf = null, growShown = 0, growPop = 0, growBurst = null, growTags = [], growCm = 0, growDrop = 0, growLv = 0;
const TAM = self.Tamanho, growStars = (q) => TAM.starsOf(q, growLv).reduce((a, b) => a + b, 0);
function growReset() { grow = new self.Tamanho.Growth(duel); growOf = duel; growLv = self.Estrelas?.nivel(duel.id) || 0; growShown = 0; growPop = growDrop = 0; growBurst = null; growTags = []; growCm = growCmOf(0); }
const growCmOf = (k) => { const c = self.Estrelas?.faixa(duel.id) || [10, 30]; return Math.round(c[0] + (c[1] - c[0]) * TAM.sizeOf(k, growLv)); };
function growStep() {
  if (growOf !== duel) growReset();
  const before = growStars(grow.k), k0 = grow.k; grow.look(duel);
  const now = growStars(grow.k);
  if (now > before && duel.state === 'fight') { growBurst = { t: 0, text: now === 3 ? 'Gigante!' : 'Pescou bem!', n: now }; sparks(fx.fishX, fx.fishY, SUN, 18, 40, 190); }
  if (grow.k < k0 - 0.02) { growDrop = 0.5; growTags.push({ t: 0, text: 'encolheu', bad: true }); }
  const cm = growCmOf(grow.k); if (cm > growCm) { growPop = 1; growTags.push({ t: 0, text: `+${cm - growCm} cm` }); } growCm = cm;
}
const growScale = () => 0.66 + 0.68 * TAM.sizeOf(growShown, growLv) + (reduced ? 0 : 0.05 * Math.max(0, growPop) * Math.sin(growPop * 9));
/** Placa de cima: nome, tamanho agora e a barra de pescar bem. A estrela do gigante só aparece para quem já pescou bem esse peixe. */
function drawSize(top) {
  if (!grow || growOf !== duel) growReset();
  const x = 86, w = 160, y = top - 2, x0 = x + 13, x1 = x + w - 13, X = (k) => lerp(x0, x1, TAM.lugar(k, growLv)), by = y + 41;
  panel(x, y, w, 56, 14);
  ctx.save(); ctx.textBaseline = 'middle';
  let px = 17; ctx.font = `700 ${px}px ${FONT}`; const cm = `${growCm} cm`, cw = ctx.measureText(cm).width, nx = self.Estrelas?.raro ? 25 : 11;
  while (ctx.measureText(duel.fish.name).width > w - cw - 17 - nx && px > 12) ctx.font = `700 ${--px}px ${FONT}`;
  ctx.textAlign = 'left'; ctx.fillStyle = INK; ctx.fillText(duel.fish.name, x + nx, y + 17);
  const s = 1 + 0.25 * growPop; ctx.textAlign = 'right'; ctx.translate(x + w - 11, y + 17); ctx.scale(s, s); ctx.font = `700 17px ${FONT}`; ctx.fillStyle = growDrop > 0 ? '#d8402a' : '#c96a00'; ctx.fillText(cm, 0, 0);
  ctx.restore();
  ctx.lineCap = 'round'; path([[x0, by], [x1, by]]); stroke(11, INK); stroke(7.5, '#e9d3a6');
  if (growShown > 0.01) { path([[x0, by], [X(growShown), by]]); stroke(7.5, growDrop > 0 ? '#f0705a' : '#ffb21e'); }
  for (const i of growLv ? [1, 2] : [1]) { const on = growStars(grow.k) > i || (growLv && i === 1), b = growBurst && growBurst.n === i + 1 ? 1 + 0.9 * Math.max(0, 1 - growBurst.t * 2) : 1; piece(on ? 'e_star_on' : 'e_star_off', X(i === 1 ? TAM.WELL : TAM.GIANT_Q), by - 1, (i === 1 ? 25 : 30) * b); }
  if (self.Estrelas?.raro) piece('e_rare_3', x + 6, y + 14, 30);
}
/** Junto do peixe: quanto cresceu e o estouro ao ganhar a estrela. */
function drawGrow(dt) {
  if (!grow || growOf !== duel) return;
  growShown += (grow.k - growShown) * Math.min(1, dt * 7); growPop = Math.max(0, growPop - dt * 3.4); growDrop = Math.max(0, growDrop - dt);
  for (let i = growTags.length - 1; i >= 0; i--) {
    const g = growTags[i]; g.t += dt; if (g.t > 0.9) { growTags.splice(i, 1); continue; }
    ctx.globalAlpha = Math.min(1, (0.9 - g.t) * 3); outlined(g.text, fx.fishX + 46, fx.fishY - 34 - g.t * 34, 19, g.bad ? '#ff8a76' : '#ffe27a'); ctx.globalAlpha = 1;
  }
  if (growBurst) {
    growBurst.t += dt; const t = growBurst.t; if (t > 1.15) { growBurst = null; return; }
    const s = reduced ? 1 : t < 0.18 ? lerp(0.3, 1.2, t / 0.18) : 1.2 - 0.2 * Math.min(1, (t - 0.18) * 6);
    ctx.globalAlpha = Math.min(1, (1.15 - t) * 4); piece('e_star_on', 180, geo.S + 46, 66 * s, ctx.globalAlpha); ctx.globalAlpha = Math.min(1, (1.15 - t) * 4); outlined(growBurst.text, 180, geo.S + 92, 32 * s, '#ffe27a'); ctx.globalAlpha = 1;
  }
}
function outlined(text, x, y, px, color) {
  ctx.font = `700 ${px}px ${FONT}`; ctx.textAlign = 'center'; ctx.textBaseline = 'middle'; ctx.lineJoin = 'round';
  ctx.strokeStyle = INK; ctx.lineWidth = px * 0.24; ctx.strokeText(text, x, y); ctx.fillStyle = color; ctx.fillText(text, x, y);
}
