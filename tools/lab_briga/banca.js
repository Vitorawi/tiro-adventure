'use strict';
// A caixa de pesca, embaixo da lagoa: três iscas e uma ajuda. A isca escolhida abre e mostra, na água da fundura dela, quem vem comer.
// Só desenho e toque: quem troca a isca é a lagoa. Medidas em u.
{
const clamp = (v, a, b) => Math.min(b, Math.max(a, v));
const lerp = (a, b, k) => a + (b - a) * k;
const smooth = (a, b, v) => { const k = clamp((v - a) / (b - a), 0, 1); return k * k * (3 - 2 * k); };
const backOut = (k) => 1 + 2.7 * Math.pow(k - 1, 3) + 1.7 * Math.pow(k - 1, 2);

const BAITS = {
  worm: { name: 'Minhoca', deep: 'Raso', band: 'raso', art: 'bait_worm' },
  dough: { name: 'Massa', deep: 'Meio', band: 'meio', art: 'bait_dough' },
  lure: { name: 'Isquinha', deep: 'Fundo', band: 'fundo', art: 'bait_lure' },
};
const ORDER = ['worm', 'dough', 'lure'];
const TRAY = { h: 127, x: 3, w: 354 }, CARD = { h: 102, open: 133, shut: 58, gap: 5, x: 12 }, HELP = { x: 311, r: 30 };
// lugares dos peixes na janelinha aberta: a partir da isca, em duas fileiras
const SPOTS = { 2: [[68, 20], [90, 47]], 3: [[60, 17], [93, 33], [62, 51]], 4: [[57, 16], [96, 28], [59, 45], [97, 53]] };
const FISH_W = { lambari: 40, tilapia: 48, carpa: 42, pacu: 39, tambaqui: 41, cascudo: 41, traira: 46, pintado: 48, poraque: 48 };

self.Banca = function (T) {
  const { ctx, ARTE, IMG, ready, piece, glow, circle, path, stroke, view, geo, INK, CREAM, SUN, FONT } = T;
  const HELPS = self.Ajudas, FISH = self.Lago.FISH;
  const guests = {};
  for (const id of ORDER) guests[id] = Object.keys(FISH).filter((f) => FISH[f].band === BAITS[id].band && !FISH[f].extra);
  const P = { on: 'worm', wide: { worm: CARD.open, dough: CARD.shut, lure: CARD.shut }, vel: { worm: 0, dough: 0, lure: 0 }, age: 9, press: '', pressK: 0, help: '', helpAge: 9, clock: 0 };

  function reset(bait, help) {
    Object.assign(P, { on: bait, age: 9, press: '', pressK: 0, help: help || '', helpAge: 9 });
    for (const id of ORDER) { P.wide[id] = id === bait ? CARD.open : CARD.shut; P.vel[id] = 0; }
  }
  const top = () => view.H - geo.safeBottom - 5 - TRAY.h;
  /** Os quatro lugares de tocar, já com a largura do momento. */
  function boxes(drop = 0) {
    const y = top() + 12 + drop, list = [];
    let x = CARD.x;
    for (const id of ORDER) { list.push({ id, x, y: y - (id === P.on ? 4 : 0), w: P.wide[id], h: CARD.h }); x += P.wide[id] + CARD.gap; }
    list.push({ id: 'help', x: HELP.x - 35, y, w: 72, h: CARD.h });
    return list;
  }
  function at(x, y) { return boxes().find((b) => x >= b.x - 3 && x <= b.x + b.w + 3 && y >= b.y - 8 && y <= b.y + b.h + 14)?.id || null; }
  /** De onde a isca (ou a ajuda) sai voando. */
  function spot(id) { const b = boxes().find((q) => q.id === id); return id === 'help' ? [HELP.x, b.y + 36] : [b.x + Math.min(b.w / 2, 27), b.y + 38]; }

  function update(dt, bait, help) {
    P.clock += dt; P.age += dt; P.helpAge += dt;
    if (bait !== P.on) { P.on = bait; P.age = 0; }
    if (help !== P.help) { P.help = help; P.helpAge = 0; }
    P.pressK += ((P.press ? 1 : 0) - P.pressK) * Math.min(1, dt * 24);
    for (const id of ORDER) {
      const goal = id === P.on ? CARD.open : CARD.shut;
      if (T.reduced()) { P.wide[id] = goal; continue; }
      for (let left = Math.min(dt, 0.1); left > 1e-6; left -= 1 / 60) { const h = Math.min(left, 1 / 60); P.vel[id] += (goal - P.wide[id]) * 330 * h; P.vel[id] *= Math.exp(-24 * h); P.wide[id] += P.vel[id] * h; }
    }
  }

  // ---------------------------------------------------------------- desenho

  /** Peça de madeira esticada só no meio; `k` diminui as bordas junto. */
  function nine(name, x, y, w, h, k = 1) {
    if (!ready(name)) return;
    const a = ARTE[name], img = IMG[name], px = img.naturalWidth / a.w, m = a.margins[0], n = Math.min(m * k, w / 2, h / 2);
    const xs = [0, m, a.w - m, a.w], ys = [0, m, a.h - m, a.h], dx = [x, x + n, x + w - n, x + w], dy = [y, y + n, y + h - n, y + h];
    for (let i = 0; i < 3; i++) for (let j = 0; j < 3; j++) {
      if (dx[i + 1] - dx[i] < 0.05 || dy[j + 1] - dy[j] < 0.05) continue;
      ctx.drawImage(img, xs[i] * px, ys[j] * px, (xs[i + 1] - xs[i]) * px, (ys[j + 1] - ys[j]) * px, dx[i], dy[j], dx[i + 1] - dx[i] + 0.35, dy[j + 1] - dy[j] + 0.35);
    }
  }
  function text(t, x, y, px, weight, color, max = 999, halo = '') {
    ctx.font = `${weight} ${px}px ${FONT}`; ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
    const w = ctx.measureText(t).width;
    if (w > max) { px *= max / w; ctx.font = `${weight} ${px}px ${FONT}`; }
    if (halo) { ctx.lineJoin = 'round'; ctx.lineWidth = 3.4; ctx.strokeStyle = halo; ctx.strokeText(t, x, y); }
    ctx.fillStyle = color; ctx.fillText(t, x, y);
  }
  function round(x, y, w, h, r) { ctx.beginPath(); ctx.moveTo(x + r, y); ctx.arcTo(x + w, y, x + w, y + h, r); ctx.arcTo(x + w, y + h, x, y + h, r); ctx.arcTo(x, y + h, x, y, r); ctx.arcTo(x, y, x + w, y, r); ctx.closePath(); }

  /** A janelinha: a água daquela fundura, a isca pendurada e, na escolhida, os peixes chegando. */
  function windowOf(id, x, y, w, h, on, gone) {
    const b = BAITS[id], name = `janela_${b.band}`, still = T.reduced();
    ctx.save(); round(x, y, w, h, 9); ctx.clip();
    if (ready(name)) { const a = ARTE[name], k = Math.max(CARD.open / a.w, h / a.h), dw = a.w * k, dh = a.h * k; ctx.drawImage(IMG[name], x + w / 2 - dw / 2, y + (h - dh) * 0.35, dw, dh); }
    if (!on) { ctx.fillStyle = 'rgba(255,243,214,.16)'; ctx.fillRect(x, y, w, h); }
    const bx = x + lerp(w / 2, 24, clamp((w - 42) / 50, 0, 1)), sway = still ? 0 : Math.sin(P.clock * 1.9 + x * 0.05) * (on ? 0.12 : 0.05), a = ARTE[b.art], s = on ? 0.86 : 0.8;
    if (on) {
      const list = guests[id], spots = SPOTS[list.length] || SPOTS[4];
      list.forEach((f, i) => {
        const e = still ? 1 : smooth(0, 1, (P.age - 0.1 - i * 0.07) / 0.42), art = `peixe_${f}`, wide = FISH_W[f] || 40;
        if (e <= 0 || !ready(art)) return;
        const fx = x + spots[i][0] + (1 - e) * 80 + (still ? 0 : Math.sin(P.clock * 1.1 + i * 2) * 2.4), fy = y + spots[i][1] + (still ? 0 : Math.sin(P.clock * 1.7 + i * 1.6) * 1.8);
        glow('white', fx, fy, wide * 0.62, 0.3 * e);
        piece(art, fx, fy, wide, 1, -1, 1, still ? 0 : Math.sin(P.clock * 2.3 + i) * 0.05);
      });
    }
    if (!gone && ready(b.art)) {
      ctx.lineCap = 'round'; path([[bx, y - 4], [bx + sway * 12, y + 9]]); stroke(2.6, INK); path([[bx, y - 4], [bx + sway * 12, y + 9]]); stroke(1.3, '#fff3d6');
      if (on) glow('gold', bx, y + 32, 34, 0.45);
      ctx.save(); ctx.translate(bx + sway * 12, y + 8); ctx.rotate(-sway); ctx.scale(s, s); ctx.drawImage(IMG[b.art], -a.ring[0], -a.ring[1], a.w, a.h); ctx.restore();
    }
    ctx.restore();
    round(x, y, w, h, 9); stroke(1.8, on ? '#a8640f' : '#8a5a33');
  }

  function draw(drop, o = {}) {
    if (drop > TRAY.h + 24) return;
    const y = top() + drop, stock = o.stock || {};
    glow('shade', 180, y + TRAY.h, 230, 0.35);
    nine('caixa', TRAY.x, y, TRAY.w, TRAY.h + 1);
    const list = boxes(drop);
    for (const b of [...list.filter((q) => q.id !== P.on), list.find((q) => q.id === P.on)]) {
      const press = P.press === b.id ? 1 - 0.045 * P.pressK : 1;
      ctx.save(); ctx.translate(b.x + b.w / 2, b.y + b.h / 2); ctx.scale(press, press); ctx.translate(-b.x - b.w / 2, -b.y - b.h / 2);
      if (b.id === 'help') drawHelp(b, o.gone === 'help');
      else {
        const on = b.id === P.on, bait = BAITS[b.id], pop = on && !T.reduced() && P.age < 0.3 ? 1 + 0.05 * Math.sin(Math.PI * P.age / 0.3) : 1;
        if (pop !== 1) { ctx.translate(b.x + b.w / 2, b.y + b.h / 2); ctx.scale(pop, pop); ctx.translate(-b.x - b.w / 2, -b.y - b.h / 2); }
        if (on) glow('gold', b.x + b.w / 2, b.y + b.h / 2, 84, 0.5);
        nine(on ? 'cartao_on' : 'cartao', b.x, b.y, b.w, b.h, on ? 0.9 : 0.85);
        windowOf(b.id, b.x + 6, b.y + 6, b.w - 12, 66, on, o.gone === b.id);
        const mid = b.x + b.w / 2, wideK = clamp((b.w - CARD.shut) / (CARD.open - CARD.shut), 0, 1);
        text(bait.name, mid, b.y + 86, lerp(13, 17, wideK), 700, INK, b.w - 8);
        const n = stock[b.id];
        if (n !== undefined) { const px = b.x + 9, py = b.y + 55; nine('pilula', px, py, 27, 15, 0.5); text(`×${n}`, px + 13.5, py + 8, 12, 700, INK); }
        if (on && wideK > 0.6) { ctx.globalAlpha = smooth(0.6, 1, wideK); text(bait.deep, b.x + b.w - 25, b.y + 15, 12.5, 700, CREAM, 60, 'rgba(6,30,58,.75)'); ctx.globalAlpha = 1; const k = T.reduced() ? 1 : backOut(clamp((P.age - 0.12) / 0.22, 0, 1)); if (k > 0) piece('certo', b.x + b.w - 19, b.y + b.h - 16, 23 * k); }
      }
      ctx.restore();
    }
  }

  /** A ajuda mora num botão redondo, separado das iscas. Vazio, pede uma com o "+". */
  function drawHelp(b, gone) {
    const h = HELPS[P.help], x = HELP.x, y = b.y + 38, still = T.reduced();
    const pop = h && !still && P.helpAge < 0.3 ? 1 + 0.12 * Math.sin(Math.PI * P.helpAge / 0.3) : 1;
    if (h) glow('gold', x, y, 48, 0.5);
    piece(h ? 'disco_on' : 'disco', x, y, 62 * pop);
    if (h && !gone && ready(h.art)) { const a = ARTE[h.art], k = 38 / Math.max(a.w, a.h), r = still ? 0 : Math.sin(P.clock * 2) * 0.08; ctx.save(); ctx.translate(x, y); ctx.rotate(r); ctx.scale(k * pop, k * pop); ctx.drawImage(IMG[h.art], -a.w / 2, -a.h / 2, a.w, a.h); ctx.restore(); }
    else if (!h) { const s = 10 + (still ? 0 : 0.8 * Math.sin(P.clock * 3.2)); ctx.lineCap = 'round'; for (const [w, c] of [[8.4, INK], [4.6, SUN]]) { path([[x - s, y], [x + s, y]]); stroke(w, c); path([[x, y - s], [x, y + s]]); stroke(w, c); } }
    text(h ? h.name : 'Ajuda', x, b.y + 86, 14, 700, INK, 76);
  }

  return { BAITS, reset, update, draw, at, spot, top, nine, text, press(id) { P.press = id || ''; }, get height() { return TRAY.h; } };
};
}
