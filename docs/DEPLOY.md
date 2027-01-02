# Build e deploy

O app de iPhone (TestFlight) tem página própria: `docs/IPHONE.md`.

## Build local
```powershell
powershell -ExecutionPolicy Bypass -File tools\export_web.ps1
powershell -ExecutionPolicy Bypass -File tools\serve_local.ps1   # http://localhost:8000  (dev: /dev/)
```
`export_web.ps1 -Channel both|prod|dev` (padrão `both`: prod em `build/web/`, dev em `build/web/dev/`).
O export usa o preset **"Web"** de `game/export_presets.cfg` e gera `build/web/`:
`index.html`, `index.js`, `index.wasm`, `index.pck`, `index.manifest.json`,
`index.service.worker.js` e ícones.

## Preset Web (resumo)
- `variant/thread_support=false` — single-thread, sem necessidade de headers COOP/COEP.
- `progressive_web_app/enabled=true` — gera manifest + service worker (instalável e offline).
- `progressive_web_app/display=1` (standalone), `orientation=2` (retrato).
- Ícones: `res://assets/icons/icon_{144,180,512}.png`.

## Carregamento ilustrado

`game/web/shell.html` substitui o HTML padrão; `loading.js` escolhe a arte antes
de iniciar o motor. **Primeira vez** (`newborn`): o quarto da home escurecido com a
caixinha fechada (`loading/room.webp` e `box.webp`) no lugar exato do jogo; a caixa
treme (CSS) e o quarto já leva a cor do entardecer ou da noite (`loading-tint`, as mesmas
horas e cores do `PetScreen`). Voltando (`arrived`, `puppy`): `loading/puppy.webp`; de Dentinhos em
diante, `loading/farm.webp`. As contas de `loading.js` usam a unidade do jogo
(`u = min(largura/360, altura/780)`) e repetem `PetBackdrop`/`paws_y()`: se o lugar
do quarto, das patas ou da caixa mudar no jogo, mude lá também. Ao terminar, a barra
desce, o logo sobe e: na primeira vez a camada some sobre o mesmo quadro (0,74 s); na
volta a ilustração aproxima o rostinho até a cabeça do Tiro na home (1,18 s). O toque
passa para o jogo na hora; com `prefers-reduced-motion` a troca é direta.
A porcentagem vem do download real; depois dele aparece "Preparando…" até
`Main._finish_web_loading` sinalizar o primeiro quadro desenhado. Sem splash
intermediário do Godot. Erro de rede/motor oferece Tentar novamente.

`SaveManager` atualiza uma dica de fase em `localStorage`, sempre do **slot
padrão de entrada**, também ao trocar o padrão ou excluir slots. A chave
`tiro:loading:v1:<pasta da página>/` separa `/` de `/dev/` e normaliza `index.html`.
Sem dica, fase desconhecida ou armazenamento indisponível, usa a caixinha;
o save continua exclusivamente no IndexedDB. Não há mudança no formato do save.

O app de iPhone repete esta tela em `tools/ios/Abertura.swift`: mudou aqui, mude lá.

Fontes PNG/prompts em `tools/art/loading/`; derivados leves em `game/web/loading/`
(os sete WebPs somam cerca de 780 KiB). `tools/prepare_loading_art.py` requer
Pillow e só precisa rodar se a arte mudar; preserva as fontes, recorta margens
transparentes das peças e gera WebP. Os derivados já ficam versionados.

Após exportar, **tanto o script local quanto o CI** executam
`tools/package_web_loading.py <pasta de saída>` (Python padrão): copia JS/artes
ao lado do HTML e os inclui no cache offline do PWA. Exportar só pelo editor
exige executar esse passo depois. `web/*` fica fora do PCK.

Verificação no navegador: `py -X utf8 tools/loading_test.py` (requer Playwright,
Chrome e um export em `build/web`, que ele copia para uma pasta temporária com os
arquivos atuais de `game/web/`). Testa fases, armazenamento indisponível, canais
separados, progresso, erro, o lugar do quarto e da caixa em quatro tamanhos, a saída
e a partida Web real, inclusive sem rede (`--sem-jogo` pula essa parte). Fotos em
`build/screenshots/loading/`.

## Deploy automático (GitHub Pages)
`.github/workflows/deploy.yml` roda a cada push na `main` (ou manualmente em Actions):
1. Baixa Godot 4.7.2 Linux + export templates (com cache).
2. `--import` e dois `--export-release "Web"`: **prod** em `build/web/` e **dev** em `build/web/dev/`
   (cada um com seu `data/version.json` → `channel`).
3. Ajusta os service workers (ver abaixo e "Versão dev") e publica com `actions/deploy-pages`.

Configuração única no GitHub: **Settings → Pages → Source: GitHub Actions**.

URL: `https://<usuario>.github.io/<repositorio>/`

## Atualizar a versão do Godot
O empacotador `tools/package_web_loading.py` aplica `tools/web_memory.py` ao
carregador gerado: o PCK é baixado diretamente para uma alocação de tamanho conhecido,
e o MEMFS recebe posse desse buffer imutável em vez de copiá-lo. Outros arquivos,
incluindo saves, conservam a cópia normal. Mudanças no template que invalidem os
ganchos interrompem a exportação e exigem revisão. O URL do JS recebe um hash do
conteúdo e é incluído assim no cache offline, permitindo recuperar clientes com um
motor antigo em cache ao abrir um link HTML com query nova.

Validação: `py tools/loading_test.py` cobre downloads completos/truncados/excedentes,
progresso, partida real, memória JS na primeira tela e recarga offline. Em 08/11/2026,
o mesmo pacote de 375.664.924 bytes passou de ~761 MB para ~389 MB de heap JS na
abertura em Chrome. Essa medição não inclui memória gráfica/nativa e não substitui
o teste físico no iPhone.

Imagens ilustradas grandes (álbum e clipes Animaref do bebê) entram no pacote como WebP com perda 0,9 (`tools/web_lossy_imports.py`; a respiração aprovada e as referências seguem sem perda). Em 08/11/2026 isso levou o `.pck` de 375 para 89 MB e o heap JS da abertura para ~107 MB. Arte nova grande deve seguir o mesmo padrão; rode a ferramenta com `--check`.

Em 24/12/2026 o pacote tinha voltado a 242 MB (minijogos novos sem compressão) e o jogo reiniciou no iPhone do Vitor no meio de um jogo; a causa provável é a memória, sem reprodução no computador. A ferramenta agora cobre também as pastas da lista `ART` (minijogos, cozinha, home, Sítio, Casa; peças menores que 128×128 e pixel art ficam sem perda): 242 → 129 MB. O deploy roda a ferramenta antes do `--import`, então arte nova nessas pastas já sai comprimida; **pasta nova de ilustração precisa entrar em `ART`**.

**Fonte da Praça de perto (26/12/2026).** É uma página pequena que abre por cima do jogo, não faz parte do `index.pck`. `tools/package_web_loading.py` copia `game/web/fonte/` para `art/fonte/<nome>.<hash>` (3,3 MB), escreve esses nomes dentro do `fonte.js` e os põe na lista do cache `tiro-art-v1`. O jogo pede os arquivos em segundo plano quando a pessoa entra na Praça.

**Fotos do álbum fora do pacote (24/12/2026).** `tools/build_album_art.py` roda depois do import e antes do export: tira do `.ctex` o WebP de cada foto do catálogo (sem recodificar), grava `art/album/<caminho>.<hash>.webp` e o mapa `data/album_files.json` (`{}` no git). O jogo baixa uma por vez quando a foto aparece (`scripts/ui/album_art.gd`, cache de 24 texturas); o service worker e `web/packs.js` guardam no cache `tiro-art-v1`. Sem internet e nunca vista, a carta fica no papel com a patinha. Teste `album_art_test`.

1. Instalar a nova versão localmente + export templates.
2. Mudar `GODOT_VERSION` no workflow e o caminho padrão em `tools/export_web.ps1`.
3. Abrir o projeto no editor, testar, commitar.

## Atualizações no celular
O service worker do Godot serve o jogo **do cache primeiro**. Uma versão nova é baixada em
segundo plano mas fica esperando o app fechar de vez — o que quase nunca acontece num PWA
no iPhone. Por isso existe o autoload `PwaUpdater` (`game/autoload/pwa_updater.gd`):
- compara a versão que está rodando com o `version.json` do site (copiado para o lado do
  `index.html` por `tools/package_web_loading.py`, nunca no cache do SW) ao abrir, sempre que o app
  volta para a tela (`visibilitychange`/`pageshow`/`focus`/`online`) e a cada 5 min, com até 3
  novas tentativas se a rede ainda não acordou. O Godot não avisa a volta do app na Web e o sinal do
  service worker falha logo depois de uma atualização, por isso a comparação direta (23/12/2026);
- quando há versão nova, emite `Events.update_available` e a tela principal mostra a faixa
  **"Nova versão! Tocar para atualizar"** (escondida durante os minijogos de tela cheia);
- o toque salva o jogo e chama `PwaUpdater.apply_update()` (ver "Aplicar a atualização").

Teste de ponta a ponta no Chrome: `py tools/update_test.py` (precisa de `build/web` exportado).

Dois ajustes no build (no workflow e em `tools/export_web.ps1`):
- **Service worker sem cache HTTP:** o SW do Godot instala a versão nova com
  `cache.addAll(CACHED_FILES)`, que pode pegar arquivos antigos do cache HTTP do navegador
  (o Pages manda guardar por 10 min) — a "atualização" vinha com o jogo velho. O build troca
  por `new Request(f, { cache: 'reload' })`.
- **Versão visível:** o deploy grava `game/data/version.json` (commit + data/hora de Brasília),
  mostrado em cinza na barra superior. Local: `vdev`. Use para confirmar o que está rodando.

O save (IndexedDB) não é afetado. **Nunca** orientar o jogador a remover o app da tela inicial
para atualizar: no iPhone isso apaga o save junto.

### Aplicar a atualização
`JavaScriptBridge.pwa_update()` **não funciona no iPhone**: o service worker do Godot ignora a mensagem quando `event.origin` vem vazio (Safari). `PwaUpdater.apply_update()` faz o próprio processo: salva, espera 1 s (sincronizar IndexedDB), remove o service worker e os caches, baixa os arquivos com `cache: 'reload'` e recarrega. Atalho de emergência: **tocar no número da versão** na barra superior.

## Versão dev
Mesmo commit, duas builds no mesmo site:

| | Publicada (prod) | Dev |
|---|---|---|
| Endereço | `https://vitorawi.github.io/tiro-adventure/` | `https://vitorawi.github.io/tiro-adventure/dev/` |
| `data/version.json` → `channel` | `prod` | `dev` |
| Save | `user://save.json` | `user://save_dev.json` (o real nunca é tocado) |
| Barra superior | normal | selo vermelho **DEV** → Ferramentas DEV (`docs/PROGRESSION.md`) |
| Nome na tela inicial | Tiro Adventure | Tiro DEV |
| Prefixo do cache do SW | `Tiro Adventure-sw-cache-` | `Tiro Adventure DEV-sw-cache-` |

- O canal é lido por `BuildInfo.channel()` (`game/scripts/util/build_info.gd`). Rodando pelo
  executável do Godot (editor, testes, screenshots) é sempre **dev**; `-- --prod` força prod.
- O `version.json` versionado é `{ "version": "local", "channel": "dev" }`; o deploy e o
  `export_web.ps1` gravam o deles na hora do export (o script local restaura o arquivo depois).
- **Por que separar save e cache:** as duas builds ficam na mesma origem (`vitorawi.github.io`),
  então dividem o mesmo IndexedDB e o mesmo Cache Storage. Sem nomes diferentes, a dev
  sobrescreveria o save real, e ao ativar um service worker ele apagaria o cache do outro
  (o SW do Godot remove caches com o mesmo prefixo). O deploy troca o prefixo na build dev, e
  `PwaUpdater.apply_update()` só remove o service worker da própria página e os caches do próprio canal.
- O service worker da prod (escopo `/tiro-adventure/`) também cobre `/dev/` até a dev registrar o
  seu próprio. Isso só afeta o cache, não o jogo.
- Para testar com o progresso real: Ferramentas DEV → Save → "Copiar o save da versão publicada"
  (mesmo aparelho e navegador/app; no iPhone o app da tela inicial e o Safari têm armazenamentos separados).

## Gravar desempenho no iPhone (versão dev)

Para descobrir onde o jogo trava (principalmente no Sítio cheio):

1. Abra a versão dev (`.../tiro-adventure/dev/`, ou o app da tela inicial da dev).
2. Toque no selo **DEV** → aba **Desempenho** → **Gravar**. Uma pílula vermelha "● REC 00:00" aparece no topo.
3. Jogue normalmente, indo aos lugares que travam. Quando travar, toque na pílula vermelha ("Marcado!"): isso diz ao relatório onde olhar. A gravação para sozinha em 10 minutos.
4. Reabra o **DEV → Desempenho** e toque em **Parar** ("Arquivo salvo."). Ficam guardadas as 5 gravações mais novas.
5. Na lista, toque em **Enviar** na gravação: abre a folha de compartilhar do iPhone (AirDrop, Mensagens, Arquivos...). Se o aparelho não aceitar compartilhar arquivos, o arquivo é baixado.
6. No computador: `py -X utf8 -I tools\perf_report.py caminho\perf_AAAAMMDD_HHMMSS.json` gera `build/perf/<nome>.md` com FPS, piores quadros e o que rodou neles, trechos que mais gastam, onde trava (mundo/aba/folha), marcações, tendências de memória/nós (vazamentos) e saves.

O gravador só existe na versão dev, não escreve no save e, parado, não custa nada. Os dados ficam em `user://perf/` (no navegador, IndexedDB do canal dev). Em testes ou depuração, o console do navegador tem `window.tiroPerf.start()`, `.stop()`, `.read()` (texto em `window.__tiroPerfText`) e `.share()`.
Em app nativo o mesmo gravador funciona; só os extras da Web (rAF, dados do navegador, compartilhar) ficam de fora e o arquivo fica na pasta de dados do app.
