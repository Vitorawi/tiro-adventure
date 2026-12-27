// O rio e a lagoa: água que corre, espuma na beira, pontes, píer, patos, peixe que pula e o barquinho.
const MARGEM_AGUA = 20; // a água fica um degrau abaixo da grama: somar isto em x e z põe o desenho no nível dela
const PONTE_EM = PONTES.map(([x, desde]) => ({ x, desde, z: LEITO.reduce((a, b) => Math.abs(b.x - x) < Math.abs(a.x - x) ? b : a).z }));
const noLeito = (u, l = 0) => { const n = Math.max(0, Math.min(.9999, u)) * 260, i = n | 0, k = n - i, p = LEITO[i], q = LEITO[i + 1], m = (a, b) => a + (b - a) * k, w = m(p.w, q.w), dx = m(p.dx, q.dx), dz = m(p.dz, q.dz); return { x: m(p.x, q.x) + dz * w * l, z: m(p.z, q.z) - dx * w * l, dx, dz, w }; };

// ---------- a água ----------
function aguaViva(s) {
  const N = 14, pos = [], rio = [], id = []; let caminho = 0;
  LEITO.forEach((p, i) => { if (i) caminho += Math.hypot(p.x - LEITO[i - 1].x, p.z - LEITO[i - 1].z); for (let j = 0; j <= N; j++) { const l = j / N * 2 - 1; pos.push(p.x + p.dz * p.w * l, AGUA_Y + .6, p.z - p.dx * p.w * l); rio.push(caminho, l, p.w); if (i && j) { const a = i * (N + 1) + j, b = a - N - 1; id.push(a, b, b - 1, a, b - 1, a - 1); } } });
  const g = new T.BufferGeometry(); g.setAttribute("position", new T.Float32BufferAttribute(pos, 3)); g.setAttribute("aRio", new T.Float32BufferAttribute(rio, 3)); g.setAttribute("normal", new T.Float32BufferAttribute(pos.map((_, i) => i % 3 === 1 ? 1 : 0), 3)); g.setIndex(id);
  const mat = new T.MeshLambertMaterial({ side: T.DoubleSide }); mat.onBeforeCompile = sh => {
    sh.uniforms.uVento = chaoVivo.vento;
    sh.vertexShader = sh.vertexShader.replace("#include <common>", "#include <common>\nattribute vec3 aRio; varying vec3 vRio,vLugar;").replace("#include <begin_vertex>", "#include <begin_vertex>\nvRio=aRio; vLugar=position;");
    sh.fragmentShader = sh.fragmentShader.replace("#include <common>", `#include <common>
      varying vec3 vRio,vLugar; uniform vec4 uVento; float brilhoDaAgua;
      vec2 ao(vec2 p){ p=fract(p*vec2(.1031,.1030)); p+=dot(p,p.yx+33.33); return fract((p.xx+p.yx)*p.xy); }
      float liso(vec2 p){ vec2 i=floor(p),f=fract(p); f=f*f*(3.-2.*f); return mix(mix(ao(i).x,ao(i+vec2(1,0)).x,f.x),mix(ao(i+vec2(0,1)).x,ao(i+1.).x,f.x),f.y); }
      float malha(vec2 p,float t){ vec2 n=floor(p),f=fract(p); float a=8.,b=8.; for(int j=-1;j<=1;j++) for(int i=-1;i<=1;i++){ vec2 g=vec2(i,j),o=ao(n+g); o=.5+.38*sin(t+6.28*o); float d=length(g+o-f); if(d<a){b=a;a=d;} else b=min(b,d); } return b-a; }`)
      .replace("#include <map_fragment>", `
      if(vLugar.x<${LADO.x0 + 1}.||vLugar.x>${LADO.x1 - 1}.) discard;
      float t=uVento.x, d=vRio.z*(1.-abs(vRio.y)), solto=smoothstep(95.,190.,vRio.z); vec2 q=vec2(vRio.x-t*mix(34.,9.,solto),vRio.y*vRio.z);
      q+=vec2(liso(q/70.+t*.1),liso(q/70.-t*.12+9.))*26.;
      vec3 c=mix(vec3(.60,.91,.84),vec3(.27,.71,.76),smoothstep(4.,58.,d)); c=mix(c,vec3(.17,.58,.69),smoothstep(90.,230.,d)*.75); c*=.94+.12*liso(q/120.);
      float m=malha(vec2(q.x*.7,q.y)/40.,t*.9); c+=vec3(.16,.20,.17)*(1.-smoothstep(.0,.05+.14*liso(q/50.+7.),m))*smoothstep(.25,.75,liso(q/90.+3.))*mix(1.,.55,smoothstep(20.,160.,d));
      float o=sin(vRio.x*.045+t*.9)*2.6+sin(vRio.x*.13-t*1.3)*1.8, e=1.-smoothstep(3.+o,8.+o,d), r=15.+5.*sin(t*.8+vRio.x*.02)+o; e+=.6*(1.-smoothstep(.6,2.2,abs(d-r)))*smoothstep(.35,.6,liso(vec2(vRio.x*.05-t*.3,3.)));
      c=mix(c,vec3(.97,1.,.94),clamp(e,0.,1.)*.9);
      vec2 u=vec2((vLugar.x-vLugar.z)*.7071,(vLugar.x+vLugar.z)*.4082); float g=liso(vec2(u.x/34.+t*.25,u.y/4.2-t*.5))*liso(vec2(u.x/90.-t*.1,u.y/30.+t*.07));
      brilhoDaAgua=smoothstep(.52,.72,g)*smoothstep(6.,24.,d); diffuseColor.rgb=pow(clamp(c,0.,1.),vec3(2.2))*.84;`)
      .replace("#include <opaque_fragment>", "outgoingLight+=vec3(1.,.80,.46)*brilhoDaAgua*.8;\n#include <opaque_fragment>");
  };
  const m = new T.Mesh(g, mat); m.receiveShadow = true; m.frustumCulled = false; s.add(m);
}

// ---------- pontes, píer e o que mora na beira ----------
for (const p of PONTE_EM) peca(p.x, p.z, p.desde, 2, g => { const o = new Obra(), e = { k: .492, ax: .548, ay: 303 }; desenho(o, "ponte", 0, 0, { ...e, ord: 50, sa: .22 }); desenho(o, "ponte_frente", 0, 0, { ...e, ord: 180, sa: 0 }); g.add(o.malha()); });
const PIER = [1482, -55], BARCO = [1580, -300];
peca(PIER[0], PIER[1], 1, 2, g => { const o = new Obra(); desenho(o, "pier", 0, 0, { k: .52, ax: .211, ay: 290, sa: 0, ord: -110, vira: true }); g.add(o.malha()); });
const RIO_VIVO = (() => {
  const beira = [], ninfeias = [[1448, -350, 1], [1505, -420, 0], [1424, -276, 0], [1236, -824, 1], [1300, -776, 0], [1884, -196, 1], [1862, -104, 0], [1908, -136, 0], [1790, -330, 1]], gotas = [], ondas = [];
  { // pedras, taboas e íris alternadas, com vãos limpos: a água precisa aparecer
    let s = 11; const sor = () => (s = s * 16807 % 2147483647) / 2147483647, livre = (x, z) => x > LADO.x0 + 70 && x < LADO.x1 - 60 && !PONTES.some(([p]) => Math.abs(x - p) < 118) && Math.hypot(x - PIER[0], z - PIER[1]) > 130 && Math.hypot(x - 230, z + 1110) > 90;
    for (const l of [1, -1]) for (let i = 8; i < 252; i += 3 + (sor() * 7 | 0)) { const p = noLeito(i / 260, l * 1.0), r = sor(); if (!livre(p.x, p.z)) continue; const pr = (n, q, u, v, e) => beira.push({ n, x: p.x - p.dz * l * v + p.dx * u, z: p.z + p.dx * l * v + p.dz * u, k: q * (.85 + sor() * .3), vira: sor() < .5, f: sor() * 9, ...e });
      if (r < .34) { pr("taboa", .42, 0, 6, { vento: 1.1 }); if (sor() < .6) pr("pedra2", .4, 34, 10); } else if (r < .5) { pr("iris", .4, 0, 0, { vento: .9 }); pr("pedra2", .36, -26, 12); } else if (r < .78) pr(sor() < .5 ? "pedra0" : "pedra1", .42, 0, 30, { na: 1 }); else pr("pedra2", .5, 0, 24, { na: 1 }); }
  }
  // a família de patos sobe e desce o rio; quem vai atrás repete o caminho de quem vai na frente
  const FILA = 4, ANDA = 46; let rastro = 0;
  const pato = c => { const T0 = 1500, v = ((c % (2 * T0)) + 2 * T0) % (2 * T0), ida = v < T0, d = ida ? v : 2 * T0 - v; return [.27 + d / T0 * .27, ida]; };
  const splash = (x, z, q) => { for (let i = 0; i < 9 * q; i++) { const a = Math.random() * 6.28, v = 20 + Math.random() * 50; gotas.push({ x, z, y: 2, vx: Math.cos(a) * v, vz: Math.sin(a) * v, vy: 90 + Math.random() * 90 * q, r: 2 + Math.random() * 2.6 }); } for (let i = 0; i < 2; i++) ondas.push({ x, z, t: -i * .25, q: q * 1.1 }); };
  const peixe = { espera: 2, u: 1 }, cardume = Array.from({ length: 5 }, (_, i) => ({ f: i * 1.9, r: 70 + i * 24, x: 1680 + (i % 3 - 1) * 50, z: -230 + (i % 2) * 70, v: .22 + .05 * (i % 3) }));
  const onda = (l, x, z, k, a, ord = 0) => l.pe("onda", x, z, { k, ay: 40, a, ord: ord - 60 });
  return { splash, pata: [0, 0], desenhar(l, t, dt, f) {
    const M = MARGEM_AGUA;
    for (const b of beira) { const m = b.na ? M : 0, X = b.x + m, Z = b.z + m; if (b.na) for (let i = 0; i < 2; i++) { const u = (t * .22 + b.f + i * .5) % 1; onda(l, X + 3, Z + 3, b.k * (1 + u * .7), .42 * (1 - u) * Math.min(1, u * 5)); } l.pe(b.n, X, Z, { k: b.k, vira: b.vira, vento: b.vento, ay: SITIO.q[b.n][3] - (b.vento ? 8 : 16) }); }
    for (const c of cardume) { const a = t * c.v + c.f, x = c.x + Math.cos(a) * c.r, z = c.z + Math.sin(a) * c.r * .8, vx = -Math.sin(a), vz = Math.cos(a) * .8, U = vx - vz, V = -(vx + vz) * .577; l.pe("peixe", x + M, z + M, { k: .26, ay: 48, cor: [.05, .24, .3], a: .26, giro: Math.atan2(V, U) - .75 + Math.sin(t * 7 + c.f) * .08, ord: -300 }); }
    ninfeias.forEach(([x, z, flor], i) => { const s = Math.sin(t * .8 + i * 1.7), X = x + s * 3 + M, Z = z - s * 3 + M; onda(l, X, Z, .5 + .05 * s, .2); l.pe(flor ? "ninfeia" : "folha", X, Z, { k: (flor ? .44 : .38) * (1 - (i % 3) * .1), vira: i % 2, y: s * .6, ay: flor ? 62 : 48, giro: s * .03, ord: -40 }); });
    rastro += ANDA * dt * (.75 + .25 * Math.sin(t * .5));
    for (let i = 0; i < FILA; i++) { const [u, ida] = pato(rastro - i * (i ? 34 : 0) - (i ? 24 : 0)), p = noLeito(u, .12 + Math.sin(t * .35 - i * .5) * .22), y = Math.sin(t * 2.3 + i * 1.3) * 1.3, X = p.x + M, Z = p.z + M, n = i ? "patinho" : "pata", k = i ? .4 : .52; if (!i) this.pata = [X, Z];
      for (let j = 0; j < 2; j++) { const v = (t * .55 + i * .3 + j * .5) % 1; onda(l, X - (ida ? 8 : -8) * v * 2, Z, k * (.6 + v * .9), .5 * (1 - v)); } l.pe(ida ? n : n + "_volta", X, Z, { y: 0, dy: y, k, ay: SITIO.q[n][3] - 12, giro: Math.sin(t * 2.3 + i * 1.3 + .8) * .045, ord: -MARGEM_AGUA * 2 }); }
    if (f >= 1) { const s = Math.sin(t * 1.2); for (let j = 0; j < 2; j++) { const v = (t * .3 + j * .5) % 1; onda(l, BARCO[0] + M, BARCO[1] + M, .95 + v * .35, .3 * (1 - v), -40); } l.pe("barco", BARCO[0] + M, BARCO[1] + M, { k: .52, ay: 225, dy: s * 1.8, giro: Math.sin(t * .9) * .028, ord: -20 }); }
    if (f >= 1) for (let i = 0; i < 4; i++) { // libélulas: param no ar e disparam para o lado
      const p = i * 1.9, u = t * .5 + p, k = Math.floor(u), e = suave(Math.min(1, (u - k) * 3)), onde = n => [[230, -1110], [1000, -1020], [1620, -400], [230, -1110]][i].map((v, j) => v + (j ? Math.cos(n * 3.1 + p) * 60 : Math.sin(n * 2.3 + p) * 190)), A = onde(k), B = onde(k + 1), x = A[0] + (B[0] - A[0]) * e, z = A[1] + (B[1] - A[1]) * e, y = 46 + Math.sin(t * 6 + p) * 2;
      l.bola(x + M, 0, z + M, 11, ESCURO, .16, { sy: .5, ord: -200 }); l.pe("libelula" + (t * 14 + i | 0) % 2, x, z, { y, k: .4, ay: 30, vira: B[0] - A[0] < B[1] - A[1], cor: i % 2 ? [.8, .85, 1.1] : [1, 1, 1], ord: 60 });
    }
    // de tempos em tempos um peixe pula na lagoa
    if ((peixe.espera -= dt) < 0 && peixe.u >= 1) { peixe.u = 0; peixe.x = 1720 + Math.random() * 60; peixe.z = -140 - Math.random() * 70; peixe.lado = Math.random() < .5 ? 1 : -1; splash(peixe.x + M, peixe.z + M, .7); }
    if (peixe.u < 1) { const u = peixe.u = Math.min(1, peixe.u + dt * 1.15), e = (u - .5) * 92 * peixe.lado * Math.SQRT1_2; l.pe("peixe", peixe.x + M + e, peixe.z + M - e, { y: 4 * 88 * u * (1 - u), k: .5, ay: 50, vira: peixe.lado < 0, giro: (peixe.lado > 0 ? 1 : -1) * (.5 - u * 2), a: Math.min(1, u * 9, (1 - u) * 9), ord: 10 }); if (u >= 1) { splash(peixe.x + M + e, peixe.z + M - e, 1); peixe.espera = 5 + Math.random() * 6; } }
    for (let i = ondas.length; i--;) { const o = ondas[i]; o.t += dt * .8; if (o.t > 1) { ondas.splice(i, 1); continue; } if (o.t > 0) onda(l, o.x, o.z, o.q * (.2 + o.t * .9), .75 * (1 - o.t)); }
    for (let i = gotas.length; i--;) { const g = gotas[i]; g.x += g.vx * dt; g.z += g.vz * dt; g.y += g.vy * dt; g.vy -= 420 * dt; if (g.y < 0) { gotas.splice(i, 1); continue; } l.bola(g.x, g.y, g.z, g.r, [.92, 1, .98], .9, { duro: .6, ord: 20 }); }
  } };
})();
