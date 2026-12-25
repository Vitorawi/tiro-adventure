# Parte 3 — Casa grande, com a porta e os enfeites, e os bonecos ligados

Depende das partes 1 (`WalkMover`, `walk_path`, `rest_point`) e 2 (`IsoFigure`), já no código.

## 1. O que já está pronto (não refazer)

- **Arte** em `game/assets/sprites/areas/house/casa/` (2 px por unidade da sala, por isso `"scale": 0.5` nos
  objetos), gerada por `tools/casa_iso_art.py` das folhas do Scenario em `tools/art/casa_iso/fonte/`.
- **`house.json`** gerado por `tools/build_house.py` (rode sem argumentos para gravar o do jogo). Mexeu em posição?
  Mude lá e rode de novo; nunca edite o JSON à mão. Coordenada = unidade contada do canto do fundo + (500, 300).
- Medidas: chão de 892 × 515 unidades (o de hoje tem 509 × 314), paredes a 30° (`floor_squash` 0,577).
- **Abertura de perto** (pedido do Vitor, 24/12): zoom 0,88 em 360 px (`framing_width` 410), com o fogão e o tapete
  redondo no meio da tela. Fogão, geladeira, tigela, caminha, baú, liquidificador e o tapete cabem inteiros sem mexer
  na câmera; o sofá e a parede de lembranças ficam à direita, a porta à esquerda (arrastar).

- Os desenhos do chão têm 8 unidades de sobra embaixo e dos lados com a sombra assada; por isso `pos` fica 8 abaixo do pé
  de verdade e `sort_shift: 8` devolve a ordem por Y. `footprint`, `approach` e pontos estão no lugar real.

Não apague a arte antiga (`areas/house/*.png`, `areas/house/apartment/`): outras telas usam parte dela.

## 2. `room.gd`

1. **`zoom_cover_inset: [cima, baixo]`** (pixels de tela): em `_cover_zoom()`, a altura que a pintura precisa cobrir é
   `size.y - cima - baixo`. Em cima sobra céu da mesma cor da pintura (`backdrop.sky`); embaixo é a barra de abas.
   Em 360×780 o menor zoom fica perto de 0,45 (dá para ver 800 das 1.030 unidades de largura).
2. **`busy_sprite`** (caminho de PNG do mesmo tamanho): enquanto a estação produz, o móvel troca de desenho; quando
   para, volta. Mesmo gatilho do `busy_frames`, que continua existindo. Com `busy_sprite`, o liquidificador ainda treme
   de leve (rotação ±0,012 rad a 14 Hz, parado com `Motion.reduced`): campo `"busy_shake": true`.
3. **`busy_steam: [x, y]`** (ponto da sala): fumacinha enquanto produz. `CPUParticles2D` filho do `_world` no `z` do
   móvel, 6 partículas, vida 1,6 s, sobe 26 unidades, cresce de 5 para 13 unidades e some; textura = círculo suave
   gerado uma vez em código (cache estático), cor creme com alfa 0,55. Desligada com a sala escondida ou `Motion.reduced`.
4. **Objetos com `scale` ≠ 1**: tudo que usa `texture.get_height()`/`get_size()` para achar um ponto da sala tem de
   multiplicar pela escala. Confira com `grep`: âncora dos balões (`minf(-48, -altura - 16)`), `PurchaseMarker`,
   `sort_shift` (o `offset` compensa em pixels do PNG: `sort_shift / escala`), etiqueta, alfinete do "Ir" (`WorldPin`),
   toque por pixel opaco, `touch_minimum`, `_raise_for_tray`, `object_anchor`, lição do guia (`week_tutorial_rect`).
   Um balão sobre o fogão tem de ficar 16 unidades acima do desenho dele, igual antes.
5. **Ficar por perto**: `rest_point` sem `near` e `random_floor_point` sorteiam, em 4 de cada 5 vezes, um ponto dentro
   da parte da sala que está na tela (margem de 30 unidades, tirando o HUD e as abas). Se não houver ponto, vale o
   chão todo.
6. **`iso_figures: true`** na sala liga os bonecos ilustrados (só a Casa por enquanto; os outros mundos continuam com
   os sprites atuais até o Vitor aprovar).

## 3. Bonecos na sala

`DogWorld` e `NpcWorld` ganham `_figure: IsoFigure` quando a sala tem `iso_figures` e existe corpo:

- Tiro: fase → corpo e altura (unidades na escala da Casa): `newborn` puppy 58 · `puppy` puppy 64 · `teething`
  young 70 · `explorer` young 75 · `young` mocinho 80 · `adult` adult 84. Função única `DogLook.figure()`; a altura
  local é `altura / 1.35` (o nó é escalado por `dog_scale`).
- Laís: `npcs.json → lais.iso: "lais"`, altura 122.
- Visitas de amigos (`friend_visit`): classe pequena `IsoFriend` (`scripts/world/iso_friend.gd`), com as mesmas funções
  da `IsoFigure` que a sala usa, desenhando `ui/leash/friend_<id>_{sit,sniff,walk_0,walk_1}.png` (já no traço novo).
  Anda alternando `walk_0`/`walk_1` a cada 13 unidades percorridas, com subidinha de 1,5 unidade e giro de ±1,5°;
  parado mais de 1,2 s, senta (respira ±1,2% na altura); vira espelhando (`e`/`w`), com o aperto rápido da figura.
  Alturas sentado: pipoca 68, bolota 62, fred 76, mel 76, nuvem 90, pacoca 58. A visita da Pipoca dormindo usa `sit`.
- Sem figura (outros mundos), nada muda.

O ponto único de troca é `_play(action, direction)`; o resto do código não sabe quem desenha:

| ação | figura |
|---|---|
| `walk` | `walk(mover.facing, direção do movimento, mover.travelled, mover.ratio)` todo quadro |
| `idle` | `stand(mover.facing)` |
| `sit` | `pose("sit")`; se o Tiro está de costas (`ne`/`nw`), `pose("sit_back")` |
| `sleep` | `pose("sleep")` |
| `eat`, `sniff` | `pose("sniff")` |
| `dig` | `pose("sniff")` + `react("dig")` |
| `bark` | `stand` + `react("bark")` |
| pulinhos de alegria | `react("hop")` |
| cochilo parado (`spots.do = "lie"`) | `pose("lie")` (acordado, deitado); `nap` = `pose("sleep")` |

- `spots.do`: `sit`, `lie`, `nap`, `sniff`, `look`. De vez em quando (1 em 6) um `lie` do adulto vira `belly`.
- A sombra é a da figura: `_draw` não desenha a oval antiga quando há figura.
- `hit_test`, `DOG_BODY`/`NPC_BODY`, balão do pedido, fala, chapéu de festa, coração, selo do personagem e
  `head_point()` usam a altura da figura (`head_top()`), não os números fixos do sprite de 64 px.
- Pulinho para subir no sofá/caminha e o tropeço mexem em `_body().position.y` (figura ou sprite).
- Dormindo no sofá/caminha a figura fica no ponto `sleep`/`bed_sleep` com `pose("sleep")` virada para `se`; o corpo não
  pode passar da borda da caminha.
- Troca de fase com a sala aberta: `_refresh_look` refaz o corpo com `Motion.pop_in`.
- Laís parada olha para a frente (`se`/`sw`), acena (`pose("wave")`, 1,2 s) quando ganha selo novo ou é tocada, e de vez
  em quando (1 em 5 paradas perto do Tiro, a até 60 unidades) agacha e faz carinho: `pose("crouch")` virada para ele por
  2,5 s, o Tiro senta e solta um coraçãozinho. Só visual, sem contador nem prêmio.

## 4. `HouseDecor` nas paredes novas

Os desenhos de parede (`wall: "left" | "right"`) são imagens de frente estreitadas (0,866) e inclinadas. Um ponto
`(fx, fy)` do desenho de frente, em pixels do PNG, cai no nó por:

    s = +1 na parede da direita, -1 na da esquerda; W, H = tamanho do PNG
    origem = (-W/2, -H)                    na direita
    origem = (-W/2, -H + round(0.577 * W)) na esquerda
    Transform2D(Vector2(0.866, s * 0.5), Vector2(0, 1), origem)

- `slots` (`photo_wall`, `gold_frame`): `[centro x, centro y, largura, altura, giro]`. A foto escolhida é desenhada direto
  com `draw_texture_rect` da arte da carta, pedida por `AlbumArt.request` (no jogo publicado ela é baixada e chega
  depois), cortada em quadrado se preciso; sem foto, ou enquanto ela não chega, fica a janelinha vazia do desenho.
  Nada de `PhotoCard`/`Control` dentro da sala.
- `shelf: [x0, y, x1]`: linha de cima da tábua. As lembranças ficam **em pé, sem inclinar**, com 20 unidades de altura,
  espaçadas por igual de `x0` a `x1`, apoiadas na linha (use `UiKit.fit_rect` e `UiKit.filter_for`).
- `ruler: [x0, y_base, x1]`: um risco por fase vivida **na altura de verdade do Tiro naquela fase** (`DogLook.figure`:
  58, 64, 70, 75, 80, 84 unidades = o dobro em pixels do PNG), 3 px, `Palette.ALERT_INK`, o último mais forte. Sem
  nomes nem datas na parede (o toque abre o Crescimento).
- Filtro suave com mipmaps. `SLOPE` antigo e o desenho das moldurinhas em código saem.
- `game/data/house.json → shelf[arrival_box].icon` e a câmera passam para `casa/arrival_box.png` e `casa/old_camera.png`.

## 5. Importação

`areas/house/casa` entra em `ART` de `tools/web_lossy_imports.py` (rode a ferramenta e o `--import`). `room.webp` importa
como o do `apartment` (sem recomprimir em cima). Todos os PNG com mipmaps.

## 6. Testes

- Novo `house_room_test` (área `house`, `world` e suíte), com fixtures: começo, fogão + geladeira + caminha, tudo.
  1. Chão: uma região só; toda `approach`, `spots`, `points` (menos `sleep`/`bed_sleep`) em célula livre e ligada.
  2. Nenhum `footprint` encosta em outro nem nos `obstacles` (tapetes não têm).
  3. Câmera: em 360×780, 390×844 e 412×915, no zoom mínimo e nos quatro cantos, a pintura cobre tudo entre
     84 px do topo e o começo da barra de abas; no zoom de abertura fogão, geladeira, liquidificador, caminha, baú,
     tigela e tapete redondo estão inteiros entre o HUD e as abas, e o fogão tem pelo menos 65×90 px de tela.
  4. Cada enfeite aparece com a sua regra e só com ela; tocar chama a ação dele; a porta leva ao Sítio.
  5. Tiro com figura na Casa e sprite no Sítio; corpo certo em cada fase; parado depois de cozinhar ele não tapa o
     fogão; tocar no fogão com o Tiro na frente abre a Cozinha.
  6. `busy_sprite` liga e desliga; fumaça só com a sala à vista.
  7. Balão do fogão 16 unidades acima do desenho (vale para qualquer `scale`).
  8. `segment_free` ao longo de 60 caminhos sorteados; nenhum quadro fora do chão em 30 s simulados.
- Afetados: `house_test`, `walk_engine_test`, `iso_figure_test`, `navigation_test`, `world_life_test`,
  `world_view_test`, `balloon_test`, `effects_layer_test`, `blender_position_touch_test`, `personality_test`,
  `friends_club_test`, `week_tutorial_test`, `ato1_test`, `ato2_test`, `content_test`, `perf_budget_test`,
  `album_test`, `farm_walk_test`. Teste com número da Casa antiga: troque o número, não a intenção.
- Capturas com `tests/house_iso_probe.gd` (`--out=casa_nova`): `a_comeco`, `b_meio`, `c_tudo`, `d_afastado` (zoom
  mínimo), `e_porta` (câmera na porta), `f_lembrancas` (câmera na parede da direita, com 3 fotos, moldura e 4 lembranças),
  `g_sofa`, `h_caminha`, `i_fogao_aceso`, `j_visita` (Pipoca), nas três resoluções. E uma sequência de 6 s do Tiro andando a 20 quadros por
  segundo em `build/screenshots/casa_nova/andar/` para virar vídeo.

## 7. Pronto quando

- Testes acima PASS (falha antiga só com prova de que já existia no commit `6363094b`).
- Nas capturas: nada flutuando, cortado ou por cima de outra coisa; Tiro, Laís e a visita nítidos; nenhum pixel art
  desenhado no mundo da Casa.
- `room.ready` da Casa no PC ≤ o de hoje + 20%; `room.process` parado ≤ 0,3 ms.
