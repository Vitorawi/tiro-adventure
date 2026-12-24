'use strict';
// O que cada ajuda faz, em desenho animado e sem texto: primeiro SEM ela dá errado, ela cai na cena, e COM ela dá certo.
// Cada quadrinho tem w x h u e recebe o tempo em segundos. Só desenha; o motor não entra aqui.
{
const clamp = (v, a, b) => Math.min(b, Math.max(a, v));
const lerp = (a, b, k) => a + (b - a) * k;
const smooth = (a, b, v) => { const k = clamp((v - a) / (b - a), 0, 1); return k * k * (3 - 2 * k); };
const backOut = (k) => 1 + 2.7 * Math.pow(k - 1, 3) + 1.7 * Math.pow(k - 1, 2);
const TAU = Math.PI * 2, INK = '#4a2408', CREAM = '#fff3d6', SUN = '#ffd93b', BAD = '#ff5a45', GOOD = '#8df06f';
const LONG = 3.8, POP = 1.35, WITH = 1.75;               // dura, a ajuda aparece, a parte certa começa

self.Demos = function (T) {
  const { ARTE, IMG, ready, FONT } = T;
  let g = null, w = 0, h = 0;

  const pic = (name, x, y, wide, a = 1, rot = 0, sx = 1, sy = 1) => {
    if (a <= 0.01 || !ready(name)) return;
    const t = wide * ARTE[name].h / ARTE[name].w;
    g.save(); g.globalAlpha = Math.min(1, a); g.translate(x, y); if (rot) g.rotate(rot); g.scale(sx, sy); g.drawImage(IMG[name], -wide / 2, -t / 2, wide, t); g.restore();
  };
  const disc = (x, y, r, c, a = 1) => { g.globalAlpha = a; g.beginPath(); g.arc(x, y, r, 0, TAU); g.fillStyle = c; g.fill(); g.globalAlpha = 1; };
  const hoop = (x, y, r, wd, c, from = 0, to = TAU, a = 1) => { g.globalAlpha = a; g.beginPath(); g.arc(x, y, r, from, to); g.lineWidth = wd; g.strokeStyle = c; g.stroke(); g.globalAlpha = 1; };
  const line = (pts, wd, c, a = 1) => { g.globalAlpha = a; g.beginPath(); pts.forEach((p, i) => (i ? g.lineTo(p[0], p[1]) : g.moveTo(p[0], p[1]))); g.lineWidth = wd; g.strokeStyle = c; g.stroke(); g.globalAlpha = 1; };
  const halo = (x, y, r, c, a) => { const q = g.createRadialGradient(x, y, 0, x, y, r); q.addColorStop(0, c); q.addColorStop(1, 'rgba(0,0,0,0)'); g.globalAlpha = a; g.fillStyle = q; g.fillRect(x - r, y - r, r * 2, r * 2); g.globalAlpha = 1; };
  const gleam = (x, y, k) => { for (let i = 0; i < 6; i++) { const a = i * TAU / 6 + 0.4, r = 12 + 14 * k; disc(x + Math.cos(a) * r, y + Math.sin(a) * r, 2.3 * (1 - k), '#fff3a0', 1 - k * k); } };
  const mark = (ok, k, x = w - 15, y = 15) => { if (k > 0) pic(ok ? 'certo' : 'mark_x', x, y, 21 * backOut(clamp(k, 0, 1))); };
  const bait = (x, y, s = 0.36, a = 1) => { const b = ARTE.bait_worm; if (!ready('bait_worm')) return; g.save(); g.globalAlpha = a; g.translate(x, y); g.scale(s, s); g.drawImage(IMG.bait_worm, -b.w / 2, -b.h * 0.62, b.w, b.h); g.restore(); };
  const finger = (x, y, a = 1, s = 21) => pic('hand', x + 8, y + 11, s, a);

  // ---------------------------------------------------------------- as seis cenas (t desde o começo da parte; ok = com a ajuda)

  const SCENES = {
    /** Boinha: a mesma isca torta; a faixa fica larga e agora vale. */
    float(t, ok) {
      const at = (u) => [lerp(14, w - 22, u), h * 0.56 + Math.sin(u * 7.4) * h * 0.17], u = ok ? clamp(t / 1.5, 0, 1) : Math.min(t / 1.5, 0.44), fail = !ok && t > 0.66;
      const pts = Array.from({ length: 34 }, (_, i) => at(i / 33)), band = ok ? lerp(10, 34, backOut(clamp((t + 0.35) / 0.35, 0, 1))) : 10;
      line(pts, band + 3, '#ffe88c', 0.16); line(pts, band, SUN, fail ? 0.12 : 0.34);
      for (let i = 1; i <= 15; i++) if (i / 15 > u) { const p = at(i / 15); disc(p[0], p[1], 2.8, INK, fail ? 0.4 : 1); disc(p[0], p[1], 1.8, SUN, fail ? 0.4 : 1); }
      const p = at(u), off = Math.sin(u * 13) * 11 * smooth(0.02, 0.16, u), jump = fail ? Math.sin(t * 60) * 2 * Math.max(0, 1 - (t - 0.66) * 4) : 0;
      if (ok) halo(p[0], p[1] + off, 22, 'rgba(255,217,59,.9)', 0.6);
      bait(p[0] + jump, p[1] + off); if (ok) pic('ajuda_float', p[0] + 1, p[1] + off - 21, 7);
      if (ok && u >= 1) gleam(p[0], p[1] + off, clamp((t - 1.5) / 0.4, 0, 1));
      mark(ok, ok ? (t - 1.45) / 0.18 : (t - 0.66) / 0.18);
    },
    /** Chumbada: a patinha corria demais; agora vai devagar e a isca acompanha. */
    sinker(t, ok) {
      const pace = ok ? 2.5 : 8.4, late = ok ? 0.05 : 0.19, s = t + 0.2, at = (q) => [w * 0.48 + Math.sin(q * pace) * w * 0.29, h * 0.56 + Math.sin(q * pace * 2) * h * 0.15];
      const p = at(s), b = at(s - late);
      line(Array.from({ length: 41 }, (_, i) => [w * 0.48 + Math.sin(i * TAU / 40) * w * 0.29, h * 0.56 + Math.sin(i * TAU / 20) * h * 0.15]), 5, SUN, 0.22);
      if (ok) halo(p[0], p[1], 25, 'rgba(255,217,59,.9)', 0.8);
      if (!ok) for (let i = 1; i <= 3; i++) { const q = at(s - i * 0.035); pic('hold', q[0], q[1], 25, 0.22); }
      pic('hold', p[0], p[1], 26); bait(b[0], b[1] - (ok ? 9 : 3), 0.36); if (ok) pic('ajuda_sinker', b[0] + 1, b[1] - 27, 9);
      mark(ok, ok ? (t - 1.2) / 0.18 : (t - 0.62) / 0.18);
    },
    /** Anzol: o anel azul dura mais, cabem mais toques. */
    tiny_hook(t, ok) {
      const time = ok ? 1.75 : 0.72, left = clamp(1 - t / time, 0, 1), x = w * 0.4, y = h * 0.54, beat = 0.17, n = Math.min(Math.floor(Math.min(t, time) / beat), 99), down = left > 0 && (t % beat) < beat * 0.45;
      halo(x, y, 40, 'rgba(120,215,255,.9)', 0.55);
      hoop(x, y, 25, 8.4, INK); hoop(x, y, 25, 5, '#123f63'); g.lineCap = 'butt'; if (left > 0.01) hoop(x, y, 25, 5, ok ? '#fff' : left < 0.5 ? '#ff6b52' : '#fff', -TAU / 4, -TAU / 4 + TAU * left);
      g.lineCap = 'round'; disc(x, y + 3, 18, '#0c3f6b'); pic('duel_paw_tired', x, y - (down ? 0 : 3), 34);
      if (left > 0) finger(x + (down ? 0 : 5), y + (down ? 0 : 7), 1, 23);
      const pop = down ? 1.14 : 1; g.save(); g.translate(w * 0.76, y); g.scale(pop, pop); g.font = `700 30px ${FONT}`; g.textAlign = 'center'; g.textBaseline = 'middle'; g.lineJoin = 'round'; g.lineWidth = 6; g.strokeStyle = INK; g.strokeText(n, 0, 0); g.fillStyle = ok ? SUN : CREAM; g.fillText(n, 0, 0); g.restore();
      mark(ok, ok ? (t - 1.62) / 0.18 : (t - 0.74) / 0.18);
    },
    /** Vaga-lume: a patinha pisca antes de ficar vermelha; dá tempo de tirar o dedo. */
    glow(t, ok) {
      const x = w * 0.45, y = h * 0.54, blink = ok ? 0.35 : 9, red = ok ? 1.3 : 0.62, lift = ok ? smooth(0.85, 1.12, t) : 0;
      const bad = t > red, warn = t > blink && !bad, on = bad || (warn && Math.floor(t * 9) % 2 === 0), shake = !ok && bad ? Math.sin(t * 60) * 3 * Math.max(0, 1 - (t - red) * 2.4) : 0;
      if (ok) { const a = t * 3; halo(x, y, 46, 'rgba(236,255,120,.95)', warn ? 0.75 : 0.4); pic('ajuda_glow', x + Math.cos(a) * 34, y - 6 + Math.sin(a) * 14, 15); }
      halo(x, y, 34, on ? 'rgba(255,70,50,.95)' : 'rgba(255,210,60,.9)', bad ? 0.95 : 0.6);
      pic(on ? 'duel_paw_red' : 'hold', x + shake, y, 40);
      if (lift < 1) finger(x + shake + lift * 14, y + 2 + lift * 22, 1 - lift, 25);
      mark(ok, ok ? (t - 1.34) / 0.18 : (t - red - 0.08) / 0.18);
    },
    /** Girador: a argola cresce e cobre a patinha mesmo quando ela escapa um pouco. */
    swivel(t, ok) {
      const at = (q) => [w * 0.45 + Math.sin(q * 4.3) * 19, h * 0.54 + Math.sin(q * 6.1) * 7], p = at(t + 0.3), r = at(t + 0.08), size = ok ? lerp(35, 62, backOut(clamp((t + 0.35) / 0.32, 0, 1))) : 35, inside = ok;
      halo(p[0], p[1], 30, inside ? 'rgba(150,255,110,.9)' : 'rgba(255,255,255,.7)', inside ? 0.7 : 0.25);
      pic('hold', p[0], p[1], 32); pic(inside ? 'duel_ring_ok' : 'duel_ring', r[0], r[1], size);
      mark(ok, ok ? (t - 1.2) / 0.18 : (t - 0.6) / 0.18);
    },
    /** Linha de aço: ganha uma conta a mais no cordão e aguenta. */
    steel_line(t, ok) {
      const y = h * 0.55, n = ok ? 4 : 3, gap = 27, x0 = w * 0.47 - gap * (n - 1) / 2, falls = ok ? [[3, 1.15]] : [[2, 0.18], [1, 0.52], [0, 0.86]], shake = Math.sin(t * 50) * (ok ? 0.6 : 2.2);
      const cord = Array.from({ length: 15 }, (_, i) => { const x = lerp(6, w - 6, i / 14); return [x, y + Math.sin(i * 1.1) * shake * Math.sin(Math.PI * i / 14)]; });
      line(cord, 7.4, INK); line(cord, 4.2, ok ? '#c3d3df' : '#e9b26a'); if (ok) line(cord.map((q) => [q[0], q[1] - 1]), 1.2, '#fff', 0.9);
      for (let i = 0; i < n; i++) {
        const f = falls.find((q) => q[0] === i), k = f && t > f[1] ? t - f[1] : 0, born = ok && i === 3 ? backOut(clamp((t - 0.1) / 0.28, 0, 1)) : 1, x = x0 + i * gap + k * 16, yy = y - 34 * k + 150 * k * k, a = clamp(1 - k * 1.7, 0, 1);
        if (k > 0) hoop(x0 + i * gap, y, 6, 2.4, INK, 0, TAU, 0.45);
        if (born <= 0 || a <= 0) continue;
        if (ok && i === 3 && t < 0.7) halo(x, yy, 24, 'rgba(255,217,59,.95)', 0.8 * (1 - t / 0.7));
        disc(x, yy, 10.4 * born, INK, a); disc(x, yy, 8 * born, SUN, a); disc(x - 2.6, yy - 2.6, 2.4 * born, '#fff6c8', a);
      }
      mark(ok, ok ? (t - 1.5) / 0.18 : (t - 1.0) / 0.18);
    },
  };

  /** Desenha a cena `id` no contexto `to`, num quadrinho w x h, no instante `clock`. `calm`: só a parte que dá certo, parada. */
  function draw(to, id, clock, wide, tall, art, calm) {
    g = to; w = wide; h = tall;
    const t = calm ? WITH + 1.3 : clock % LONG, ok = t >= POP + 0.16;
    if (ready(`janela_${id === 'tiny_hook' || id === 'float' ? 'raso' : id === 'glow' ? 'fundo' : 'meio'}`)) {
      const name = `janela_${id === 'tiny_hook' || id === 'float' ? 'raso' : id === 'glow' ? 'fundo' : 'meio'}`, a = ARTE[name], k = Math.max(w / a.w, h / a.h);
      g.globalAlpha = 1; g.drawImage(IMG[name], (w - a.w * k) / 2, (h - a.h * k) * 0.4, a.w * k, a.h * k); g.fillStyle = 'rgba(6,40,80,.34)'; g.fillRect(0, 0, w, h);
    }
    g.lineCap = 'round'; g.lineJoin = 'round';
    SCENES[id](ok ? Math.max(0, t - WITH) : t, ok);
    // a ajuda caindo na cena entre as duas partes
    const k = (t - POP) / 0.4;
    if (!calm && k > 0 && k < 1) { const s = backOut(clamp(k / 0.45, 0, 1)) * (1 - smooth(0.72, 1, k)); halo(w / 2, h / 2, 46, 'rgba(255,230,120,1)', 0.9 * (1 - k * k)); const a = ARTE[art], m = 50 / Math.max(a.w, a.h); pic(art, w / 2, h / 2, a.w * m * s, 1, (1 - k) * 0.4); }
    if (!calm && t > LONG - 0.18) { g.globalAlpha = (t - LONG + 0.18) / 0.18; g.fillStyle = '#0b4a74'; g.fillRect(0, 0, w, h); g.globalAlpha = 1; }
    if (!calm && t < 0.18) { g.globalAlpha = 1 - t / 0.18; g.fillStyle = '#0b4a74'; g.fillRect(0, 0, w, h); g.globalAlpha = 1; }
  }
  return { draw, LONG };
};
}
