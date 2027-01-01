// Motor do pomar: frutas que se encaixam. Puro: roda na página e no robô.
const KINDS = [{ n: "mirtilo", r: 22 }, { n: "limão", r: 30 }, { n: "ameixa", r: 40 }, { n: "laranja", r: 51 }, { n: "maçã", r: 63 }, { n: "maçã dourada", r: 68 }];
const PINE = 9, PINE_R = 21, G = 1500, LEVELS = [
  { bag: [8, 9, 9, 7], w: 276, h: 318 },
  { bag: [8, 10, 9, 7], w: 276, h: 296 },
  { bag: [9, 10, 9, 6], w: 276, h: 290, pines: 4, text: "Junte do lado da pinha e ela estoura!" },
  { bag: [9, 10, 9, 6], w: 222, h: 318, text: "Hoje o caixote é pequeno!" },
  { bag: [10, 10, 9, 6], w: 250, h: 290, pines: 3, text: "Pequeno e com pinhas!" }];
const radius = k => k === PINE ? PINE_R : KINDS[k].r;
function rng(seed) { let s = seed >>> 0 || 1; return () => { s ^= s << 13; s >>>= 0; s ^= s >>> 17; s ^= s << 5; s >>>= 0; return s / 4294967296; }; }
class Box {
  constructor(level, seed) {
    this.L = LEVELS[level]; this.w = this.L.w; this.h = this.L.h; this.rand = rng(seed * 7919 + level * 131 + 17); this.b = []; this.id = 1; this.t = 0; this.cool = 0; this.apples = 0; this.events = []; this.over = null; this.still = 0; this.high = 0; this.shakes = 1; this.chain = 0; this.chainT = 0;
    // a sacola tem sempre a mesma conta, só muda a ordem: dá sempre para conseguir tudo
    const bag = []; this.L.bag.forEach((n, k) => { for (let i = 0; i < n; i++) bag.push(k); });
    for (let i = bag.length - 1; i > 0; i--) { const j = Math.floor(this.rand() * (i + 1)); [bag[i], bag[j]] = [bag[j], bag[i]]; }
    for (let i = 2; i < bag.length; i++) if (bag[i] === bag[i - 1] && bag[i] === bag[i - 2]) { const j = (i + 7) % bag.length; [bag[i], bag[j]] = [bag[j], bag[i]]; }
    this.q = bag;
    for (let i = 0; i < (this.L.pines || 0); i++) this.add(PINE, this.w * (i + .5) / this.L.pines, this.h - PINE_R);
  }
  add(k, x, y, small) { const o = { id: this.id++, k, x, y, px: x, py: y, R: radius(k), r: small ? radius(k) * .6 : radius(k), a: 0, va: 0, born: this.t, touch: 0, sq: 0 }; this.b.push(o); return o; }
  get goal() { return 3; }
  drop(x) { if (this.over || this.cool > 0 || !this.q.length) return null; const k = this.q.shift(), r = radius(k); this.cool = .42; const o = this.add(k, Math.max(r, Math.min(this.w - r, x)), -r - 14); o.py = o.y - 2.2; this.still = 0; return o; }
  shake() { if (this.over || !this.shakes) return false; this.shakes--; for (const o of this.b) { o.px = o.x - (this.rand() - .5) * 7; o.py = o.y + 3.2 + this.rand() * 3.4; } this.still = 0; this.events.push({ e: "shake" }); return true; }
  step(dt) {
    if (this.over) return; this.t += dt; this.cool -= dt; this.chainT -= dt; if (this.chainT <= 0) this.chain = 0;
    const b = this.b, damp = Math.pow(.35, dt);
    for (const o of b) {
      let vx = (o.x - o.px) * damp, vy = (o.y - o.py) * damp; const m = 11; vx = Math.max(-m, Math.min(m, vx)); vy = Math.max(-m, Math.min(m, vy)); if (o.touch) { vx *= .965; vy *= .985; }
      o.px = o.x; o.py = o.y; o.x += vx; o.y += vy + G * dt * dt; if (o.r < o.R) o.r = Math.min(o.R, o.r + o.R * dt * 2.4); o.was = o.touch; o.touch = 0;
      o.va += (-o.a * 30 - o.va * 3.5) * dt + vx * .018; o.a += o.va * dt; o.sq *= Math.pow(.002, dt);
    }
    const near = [];
    for (let it = 0; it < 5; it++) {
      for (let i = 0; i < b.length; i++) for (let j = i + 1; j < b.length; j++) {
        const p = b[i], q = b[j], R = p.r + q.r, dx = q.x - p.x, dy = q.y - p.y; if (Math.abs(dx) > R || Math.abs(dy) > R) continue; const d2 = dx * dx + dy * dy; if (d2 >= R * R) continue;
        const d = Math.sqrt(d2) || .01, over = R - d, mp = p.r * p.r, mq = q.r * q.r, s = mp + mq, nx = dx / d, ny = dy / d, c = Math.min(over, 2.4) * .85;
        p.x -= nx * c * mq / s; p.y -= ny * c * mq / s; q.x += nx * c * mp / s; q.y += ny * c * mp / s;
        if (!it) { p.touch = q.touch = 1; if (p.k === q.k && p.k !== PINE && p.k < this.top && !p.dead && !q.dead) near.push([p, q]); }
      }
      for (const o of b) { if (o.x < o.r) { o.x = o.r; o.touch = 1; } if (o.x > this.w - o.r) { o.x = this.w - o.r; o.touch = 1; } if (o.y > this.h - o.r) { o.y = this.h - o.r; o.touch = 1; o.px += (o.x - o.px) * .1; } }
    }
    for (const o of b) if (o.touch && !o.was && this.t - o.born > .05 && o.y - o.py > 1.5) { o.sq = Math.min(1, (o.y - o.py) / 6); this.events.push({ e: "land", o }); }
    for (const [p, q] of near) { if (p.dead || q.dead) continue; this.merge(p, q); }
    for (const o of b) if (o.pick && this.t > o.pick) { o.dead = 1; this.apples++; this.events.push({ e: "apple", x: o.x, y: o.y, k: o.k, n: this.apples }); this.still = 0; }
    this.b = b.filter(o => !o.dead);
    let moving = false, high = false; for (const o of this.b) { const v = Math.abs(o.x - o.px) + Math.abs(o.y - o.py); if (v > .25 || o.pick || o.r < o.R) moving = true; if (o.y - o.r < 0 && this.t - o.born > 1.1) high = true; }
    this.high = high ? this.high + dt : Math.max(0, this.high - dt * 2); this.still = moving ? Math.max(0, this.still - dt) : this.still + dt;
    if (this.apples >= this.goal && !this.b.some(o => o.pick)) this.end("win"); else if (this.high > 2.2) this.end("full"); else if (!this.q.length && this.cool < -.8 && (this.still > .7 || this.cool < -6) && !this.b.some(o => o.pick)) this.end("out");
  }
  get top() { return 5; }
  merge(p, q) {
    p.dead = q.dead = 1; const k = p.k + 1, x = (p.x + q.x) / 2, y = (p.y + q.y) / 2, o = this.add(k, x, y, true); o.sq = -.8; this.chain++; this.chainT = 1.1; this.still = 0;
    if (k === this.top) o.pick = this.t + .55;
    this.events.push({ e: "merge", x, y, k, chain: this.chain, o });
    for (const c of this.b) if (c.k === PINE && !c.dead && Math.hypot(c.x - x, c.y - y) < c.r + o.R + 12) { c.dead = 1; this.events.push({ e: "pine", x: c.x, y: c.y }); }
  }
  end(why) { this.over = why; this.events.push({ e: "end", why }); }
  copy() { const c = Object.create(Box.prototype); Object.assign(c, this); c.b = this.b.map(o => Object.assign({}, o)); c.q = this.q.slice(); c.events = []; c.rand = () => .5; return c; }
  get stars() { return Math.min(3, this.apples); }
}
if (typeof module !== "undefined") module.exports = { Box, LEVELS, KINDS, PINE, radius };
