/* A fonte da Praça de perto: a mesma cena da prévia aprovada (tools/art/praca_opus/previa), aberta por cima do jogo.
   O jogo fala com ela por FountainCloseUp (scripts/world/park/fountain_close_up.gd). A cena mora num quadro próprio,
   que sai inteiro ao fechar: nada dela fica na memória enquanto a pessoa joga. */
(() => {
  'use strict';
  const ARQUIVOS = {}; // preenchido por tools/package_web_loading.py: nome -> arquivo com o hash do conteúdo
  const ESPERA = 15000; // ms até desistir de abrir
  const DESISTE = 2500; // depois disto, um toque na tela desiste de esperar
  let caixa = null, avisa = null, relogio = 0;

  // A cena devolve a memória de vídeo antes de o quadro sair. Sem isso cada visita deixava um resto para trás.
  function solta(velha) {
    const quadro = velha.querySelector('iframe');
    try { if (quadro.contentWindow.PRACA) quadro.contentWindow.PRACA.acaba(); } catch (_) { /* ainda não tinha aberto */ }
    quadro.removeAttribute('srcdoc');
    velha.remove();
  }

  function termina(como) {
    if (!caixa) return;
    const velha = caixa, quem = avisa;
    caixa = null; avisa = null; clearTimeout(relogio); window.TiroFonte.ponte = null;
    velha.style.pointerEvents = 'none';
    velha.style.opacity = '0';
    setTimeout(() => solta(velha), como === 'saiu' ? 420 : 0);
    const jogo = document.getElementById('canvas');
    if (jogo) jogo.focus({ preventScroll: true });
    if (quem) quem(como);
  }

  window.TiroFonte = {
    ponte: null,
    pode: () => !!ARQUIVOS['cena.html'] && typeof WebGL2RenderingContext !== 'undefined',
    guarda() { if (window.TiroPacks) window.TiroPacks.prefetch(Object.values(ARQUIVOS)); },
    aberta: () => !!caixa,
    fecha() { termina('saiu'); },
    // `aviso` recebe 'pronta' (já cobre o jogo), 'saiu' (começou a sumir) ou 'falhou'.
    // `chegada`: ms da câmera do jogo chegando perto. A cena só começa a ser montada depois, para o movimento sair liso.
    abre(calmo, dica, chegada, aviso) {
      if (caixa) return;
      avisa = aviso;
      caixa = document.createElement('div');
      caixa.id = 'fonte-de-perto';
      caixa.style.cssText = 'position:fixed;inset:0;z-index:5;opacity:0;transition:opacity .4s ease;background:#3b2440';
      const minha = caixa, inicio = performance.now();
      // Enquanto carrega, o dedo não abre mais nada na Praça. Se demorar, um toque desiste.
      minha.onclick = () => { if (performance.now() - inicio > DESISTE) termina('saiu'); };
      this.ponte = {
        calmo, dica,
        pronta() {
          if (caixa !== minha) return;
          clearTimeout(relogio);
          minha.onclick = null; minha.style.opacity = '1';
          setTimeout(() => { if (caixa === minha && avisa) avisa('pronta'); }, 420);
        },
        falhou() { if (caixa === minha) termina('falhou'); },
        sair() { if (caixa === minha) termina('saiu'); },
      };
      const quadro = document.createElement('iframe');
      quadro.title = 'A fonte de perto';
      quadro.style.cssText = 'position:absolute;inset:0;width:100%;height:100%;border:0';
      const voltar = document.createElement('button');
      voltar.setAttribute('aria-label', 'Voltar para a praça');
      voltar.style.cssText = 'position:absolute;left:6px;top:calc(14px + env(safe-area-inset-top));width:126px;height:60px;padding:0;border:0;cursor:pointer;touch-action:manipulation;-webkit-tap-highlight-color:transparent;transition:transform .12s ease;background:center/contain no-repeat url("' + ARQUIVOS['voltar.webp'] + '")';
      voltar.onpointerdown = () => { voltar.style.transform = 'scale(.94)'; };
      voltar.onpointerup = voltar.onpointercancel = voltar.onpointerleave = () => { voltar.style.transform = ''; };
      voltar.onclick = () => termina('saiu');
      caixa.append(quadro, voltar);
      document.body.append(caixa);
      relogio = setTimeout(() => { if (caixa === minha) termina('falhou'); }, ESPERA);
      // Texto dentro do quadro, e não endereço: assim o service worker do jogo não o confunde com a página do jogo.
      const chegou = new Promise((ok) => setTimeout(ok, chegada));
      fetch(ARQUIVOS['cena.html']).then((r) => { if (!r.ok) throw new Error(r.status); return r.text(); })
        .then((texto) => chegou.then(() => { if (caixa === minha) quadro.srcdoc = texto; }))
        .catch(() => { if (caixa === minha) termina('falhou'); });
    },
  };
})();
