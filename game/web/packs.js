/* Pacotes de arte sob demanda (autoload Packs) e fotos do álbum (AlbumArt): guarda os arquivos no Cache Storage em segundo plano, um por vez e direto
   do fluxo de rede (sem trazê-los para a memória do jogo). O service worker serve os mesmos arquivos desses caches. */
(() => {
  'use strict';
  const CACHE = 'tiro-packs-v1';
  const ART_CACHE = 'tiro-art-v1';
  let queue = Promise.resolve();
  async function keep(file) {
    const url = new URL(file, location.href).href;
    const cache = await caches.open(file.startsWith('art/') ? ART_CACHE : CACHE);
    if (await cache.match(url, { ignoreVary: true })) return;
    // O cabeçalho avisa o service worker para não guardar de novo o que já vai ser guardado aqui.
    const response = await fetch(url, { headers: { 'X-Tiro-Prefetch': '1' } });
    if (response.ok) await cache.put(url, response);
  }
  window.TiroPacks = {
    prefetch(files) {
      if (!('caches' in window) || (navigator.connection && navigator.connection.saveData)) return;
      for (const file of files) queue = queue.then(() => keep(file)).catch(() => null);
    }
  };
})();
