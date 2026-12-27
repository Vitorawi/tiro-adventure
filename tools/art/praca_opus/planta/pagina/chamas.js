// O que dá para tocar chama sozinho, sem mexer no desenho: um balãozinho que dá pulinhos em cima,
// uma luz dourada que abre no chão, e uma seta na beirada quando o lugar está fora da tela.
{
const TINTA = "#6b3a1c", Q = (c, d, w = 0) => `<path d="${d}" fill="${c}"${w ? ` stroke="${TINTA}" stroke-width="${w}" stroke-linejoin="round" stroke-linecap="round"` : ""}/>`;
const FIGURA = {
  fonte: `<circle cx="16" cy="16" r="15" fill="#bfe6f2"/>${Q("#3f9fce", "M16 5.5c4 5.2 7 8.700 7 12.600a7 7 0 0 1-14 0C9 14.200 12 10.700 16 5.500Z", 2)}${Q("none", "M12.600 18.500c.2 1.900 1.400 3 3 3.300").replace(`fill="none"`, `fill="none" stroke="#fff" stroke-width="2" stroke-linecap="round"`)}`,
  portao: `<circle cx="16" cy="16" r="15" fill="#ffd98a"/>${Q("#8a4a22", "M16 15.300c3.600 0 6.200 3 6.200 5.700 0 2.300-1.700 3.200-3.400 2.900-1-.2-1.900-.5-2.800-.5s-1.800.3-2.800.5c-1.700.3-3.400-.6-3.400-2.900 0-2.700 2.600-5.700 6.200-5.700Z")}<g fill="#8a4a22"><ellipse cx="9" cy="14.200" rx="2.100" ry="2.800" transform="rotate(-24 9 14.200)"/><ellipse cx="13.300" cy="10" rx="2.200" ry="3"/><ellipse cx="18.700" cy="10" rx="2.200" ry="3"/><ellipse cx="23" cy="14.200" rx="2.100" ry="2.800" transform="rotate(24 23 14.200)"/></g>`,
  trilha: `<circle cx="16" cy="16" r="15" fill="#d9ecb4"/>${Q("#8a4a22", "M14.500 20h3v6.500h-3z", 1.5)}${Q("#5f9f3e", "M16 5l5.200 7h-2.700l4.700 5.400h-3L24.500 22h-17l4.300-4.600h-3L13.500 12h-2.700Z", 2)}`,
};
// nome, altura do balão (na tela, a partir do chão), centro e tamanho da luz no chão; `chega`: de quão longe a seta da beirada aponta, em larguras de tela
const LUGAR = [
  { id: "fonte", nome: "Fonte", x: 0, z: 0, sobe: 232, luz: [0, 0, 250], f: 0 },
  { id: "portao", nome: "Passear", x: 580, z: 872, sobe: 196, luz: [580, 905, 150], f: 1.2, chega: .3 },
  { id: "trilha", nome: "Trilha", x: -1120, z: -440, sobe: 330, luz: [-1085, -470, 190], f: 2.4, chega: .95 },
];
window.Chamas = class {
  constructor(s, caixa, faz, naTela) {
    this.t = 0; this.lista = LUGAR.map(l => {
      const b = document.createElement("button"); b.className = "chama"; b.style.setProperty("--f", l.f + "s"); b.setAttribute("aria-label", l.nome);
      b.innerHTML = `<span class="ch"><b><svg viewBox="0 0 32 32" aria-hidden="true">${FIGURA[l.id]}</svg>${l.nome}<svg class="seta" viewBox="0 0 16 16" aria-hidden="true"><path d="M5 2.500 12 8l-7 5.500Z" fill="#f3a712" stroke="#8d4f25" stroke-width="2.200" stroke-linejoin="round"/></svg></b></span>`;
      b.addEventListener("click", faz[l.id]); caixa.append(b); const [X, Y] = naTela(l.x, 0, l.z); return { ...l, b, X, Y: Y + l.sobe, seta: b.querySelector(".seta"), larg: 60 };
    });
    // a luz no chão fica por baixo de tudo o que está em pé
    const g = new T.PlaneGeometry(2, 2); g.rotateX(-Math.PI / 2); this.luzes = this.lista.map(l => {
      const m = new T.Mesh(g, new T.ShaderMaterial({ uniforms: { uT: { value: 0 }, uA: { value: 0 } }, transparent: true, depthTest: false, depthWrite: false, blending: T.AdditiveBlending,
        vertexShader: `varying vec2 vU; void main(){ vU=uv*2.-1.; gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.); }`,
        fragmentShader: `uniform float uT,uA; varying vec2 vU; void main(){ float r=length(vU), a=0.; for(int i=0;i<2;i++){ float p=fract(uT/3.6+float(i)*.5), d=(r-(.42+.55*p))/.055; a+=exp(-d*d)*smoothstep(0.,.15,p)*(1.-smoothstep(.45,1.,p)); } a=a*.55+.24*exp(-r*r*3.4)*(.75+.25*sin(uT*1.75)); gl_FragColor=vec4(1.,.78,.34,a*uA*(1.-smoothstep(.93,1.,r))); }` }));
      m.position.set(l.luz[0], 1.5, l.luz[1]); m.scale.setScalar(l.luz[2]); m.renderOrder = .4; s.add(m); return m;
    });
  }
  passo(dt, o) {
    this.t += dt; const { vista: v, W, H } = o, cima = 40, baixo = H - o.sobra - 34;
    this.lista.forEach((l, i) => {
      if (!l.medido && l.b.offsetWidth) { l.larg = l.b.offsetWidth; l.medido = 1; }
      const x = (l.X - v.x) * v.z + W / 2, y = o.meio - (l.Y - v.y) * v.z - 30, m = l.larg / 2 + 8, dentro = x > m * .55 && x < W - m * .55 && y > cima - 14 && y < baixo + 20;
      const px = Math.max(m, Math.min(W - m, x)), py = Math.max(cima, Math.min(baixo, y));
      // a seta da beirada só vale para o que está logo ali; olhando a serra, nada atrapalha
      const mostra = !!(o.calma && o.escolhido !== l.id && (dentro || l.chega && !o.escolhido && Math.hypot(x - px, y - py) < W * l.chega)); l.b.classList.toggle("viva", mostra); l.b.style.pointerEvents = mostra ? "" : "none";
      if (l.beira !== !dentro) { l.beira = !dentro; l.b.classList.toggle("beira", !dentro); }
      if (!dentro) { const a = Math.atan2(y - py, x - px), c = Math.cos(a), n = Math.sin(a), k = Math.min((l.larg / 2 + 1) / Math.max(.01, Math.abs(c)), 24 / Math.max(.01, Math.abs(n))); l.seta.style.transform = `translate(${(c * k).toFixed(1)}px,${(n * k).toFixed(1)}px) rotate(${a.toFixed(2)}rad)`; }
      l.b.style.transform = `translate(${px.toFixed(1)}px,${py.toFixed(1)}px) translate(-50%,-50%)`;
      const u = this.luzes[i].material.uniforms; u.uT.value = this.t + l.f; u.uA.value += ((o.escolhido === l.id ? .5 : 1) * (1 - .45 * o.noite) - u.uA.value) * Math.min(1, dt * 3);
    });
  }
};
}
