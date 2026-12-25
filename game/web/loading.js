/* Tela anterior ao motor. O save continua no IndexedDB; aqui há só uma dica visual.
   Primeira vez: o quarto escuro e a caixinha (o mesmo quadro que o jogo mostra ao abrir).
   Voltando a jogar: a ilustração, que no fim aproxima o rostinho até a cabeça do Tiro na home. */
(() => {
  'use strict';
  // 'arrived' = ainda recém-chegado, mas já saiu da caixa.
  const phases = ['newborn', 'arrived', 'puppy', 'teething', 'explorer', 'young', 'adult'];
  const scope = location.pathname.replace(/index\.html$/, '').replace(/\/$/, '') + '/';
  const key = 'tiro:loading:v1:' + scope;
  const scene = document.getElementById('loading-scene');
  const overlay = document.getElementById('loading');
  const meter = document.getElementById('loading-meter');
  const fill = document.getElementById('loading-fill');
  const label = document.getElementById('loading-label');
  let value = 0;
  let finished = false;
  function normalize(phase) { return phases.includes(phase) ? phase : 'newborn'; }
  function read() {
    try { return normalize(localStorage.getItem(key)); } catch (_) { return 'newborn'; }
  }
  const phase = read();
  const home = phase === 'newborn';
  const stage = document.getElementById('loading-stage');
  const logo = document.getElementById('loading-logo');
  const bottom = document.getElementById('loading-bottom');
  const box = document.getElementById('loading-box');
  const shadow = document.getElementById('loading-shadow');
  const dim = document.getElementById('loading-dim');
  const art = ['arrived', 'puppy'].includes(phase) ? 'puppy' : 'farm';
  const size = home ? [900, 1613] : [941, 1672]; // imagem do fundo
  const face = art === 'puppy' ? [646, 868] : [640, 943]; // rostinho na ilustração
  const still = () => matchMedia('(prefers-reduced-motion: reduce)').matches;
  overlay.dataset.phase = phase;
  overlay.classList.add(home ? 'home' : 'art');
  scene.src = 'loading/' + (home ? 'room' : art) + '.webp';
  if (home) {
    box.src = 'loading/box.webp';
    // Palette.PET_SUNSET / PET_NIGHT, nas horas do PetScreen: o quarto não muda de cor quando o jogo aparece.
    const hour = new Date().getHours();
    document.getElementById('loading-tint').style.background =
      hour >= 19 || hour < 6 ? 'rgb(107,133,189)' : (hour >= 17 ? 'rgb(255,212,168)' : 'none');
  }
  // As mesmas contas do jogo: a tela vale 360x780 "unidades" ou mais (stretch expand).
  function screenUnits() {
    const u = Math.min(overlay.clientWidth / 360, overlay.clientHeight / 780);
    const w = overlay.clientWidth / u;
    // extra = quanto a barra de abas cresce em tela larga (PetBackdrop.tab_extra).
    return {u, w, h: overlay.clientHeight / u, extra: Math.max(0, Math.round(w * 311 / 1080) - 104)};
  }
  function place(el, left, top, width, height) {
    Object.assign(el.style, {left: left + 'px', top: top + 'px', width: width + 'px', height: height + 'px'});
  }
  function fit() {
    const {u, h, extra} = screenUnits();
    overlay.style.setProperty('--u', u + 'px');
    // Fundo cobrindo tudo, com corte centralizado.
    const sw = stage.clientWidth, sh = stage.clientHeight;
    const z = Math.max(sw / size[0], sh / size[1]);
    place(scene, (sw - size[0] * z) / 2, (sh - size[1] * z) / 2, size[0] * z, size[1] * z);
    if (!home) return;
    const base = h - 192 - extra; // base da caixa = patas - 10
    place(box, sw / 2 - 161.5 * u, (base - 317.4) * u, 323 * u, 328 * u);
    place(shadow, sw / 2 - 136 * u, (base - 19) * u, 272 * u, 36 * u);
    dim.style.background = `radial-gradient(circle at ${sw / 2}px ${(base - 90) * u}px, rgba(52,18,36,0) ${90 * u}px, rgba(52,18,36,.7) ${350 * u}px)`;
  }
  fit();
  addEventListener('resize', () => { if (!finished) fit(); });
  // Saída: a barra desce, o logo sobe e o jogo aparece. Devolve quanto tempo leva.
  function leave() {
    const {u, h, extra} = screenUnits();
    bottom.animate([{transform: 'none', opacity: 1}, {transform: `translateY(${60 * u}px)`, opacity: 0}],
      {duration: 320, easing: 'ease-in', fill: 'forwards'});
    logo.animate([{transform: 'none'}, {transform: `translateY(${14 * u}px) scale(1.03)`, offset: .3}, {transform: `translateY(${-210 * u}px)`}],
      {duration: 520, easing: 'ease-in', fill: 'forwards'});
    if (home) {
      box.style.animation = 'none';
      setTimeout(() => overlay.classList.add('finished'), 520);
      return 740;
    }
    const z = scene.offsetWidth / size[0];
    const x = stage.clientWidth / 2, y = (h - 364 - extra) * u; // rostinho do Tiro na home
    const to = (s) => `translate(${x - scene.offsetLeft - face[0] * z * s}px, ${y - scene.offsetTop - face[1] * z * s}px) scale(${s})`;
    scene.animate([{transform: 'none', opacity: 1}, {transform: to(1.85), opacity: 1, offset: .72}, {transform: to(1.85 * 1.06), opacity: 0}],
      {delay: 260, duration: 900, easing: 'cubic-bezier(.5,0,.3,1)', fill: 'forwards'});
    return 1180;
  }
  window.TiroLoading = {
    remember(phase) {
      try { localStorage.setItem(key, normalize(phase)); } catch (_) { /* Navegação privada/sem espaço. */ }
    },
    progress(current, total) {
      if (finished) return;
      if (total > 0) {
        // O download pode terminar antes da inicialização. Não inventa porcentagem nessa etapa.
        value = Math.max(value, Math.min(1, current / total));
        // Perto do fim o download já acabou e o motor começa a montar o jogo: a página fica ocupada por alguns
        // segundos e não atualiza mais o número. Em vez de parar em "98%", enche a barra e mostra o brilho
        // (animação de CSS, que continua andando mesmo com a página ocupada).
        if (value >= 0.97) {
          value = 1;
          meter.classList.add('preparing');
        }
        fill.style.clipPath = `inset(0 ${(1 - value) * 100}% 0 0)`;
        meter.setAttribute('aria-valuenow', String(Math.round(value * 100)));
        label.textContent = value === 1 ? 'Preparando o cantinho do Tiro…' : 'Carregando… ' + Math.round(value * 100) + '%';
      } else {
        label.textContent = 'Preparando o cantinho do Tiro…';
        meter.removeAttribute('aria-valuenow');
        meter.classList.add('preparing');
      }
    },
    ready() {
      if (finished) return;
      finished = true;
      fill.style.clipPath = 'inset(0 0 0 0)';
      meter.setAttribute('aria-valuenow', '100');
      // O toque já passa para o jogo enquanto a camada sai.
      overlay.classList.add('leaving');
      setTimeout(() => overlay.remove(), still() ? 0 : leave());
    },
    fail(error) {
      if (finished) return;
      console.error(error);
      label.textContent = 'Não foi possível abrir o jogo. Confira a conexão e tente novamente.';
      document.getElementById('loading-retry').hidden = false;
      meter.hidden = true;
    }
  };
  document.getElementById('loading-retry').onclick = () => location.reload();
})();
