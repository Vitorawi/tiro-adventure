# Parte 5: o Tiro bebê quadro a quadro

Pedido do Vitor (25/12/2026): "fazermos igual fizemos as sprites da Laís que estão muito boas agora, o andar, girar
etc. e faz dele também, a primeira fase bebê dele ainda. E gosto que, igual a Laís, ele tenha algumas animações
bonitinhas, e pensa que vai ter do Sítio também, como ele se interage por lá."

O Tiro das fases **Recém-chegado** e **Filhotinho** (corpo `puppy`) deixa o boneco de peças e passa a ser desenhado
quadro a quadro, como a Laís. As outras fases continuam como estavam (boneco de peças na Casa, pixel nos outros mundos)
até ganharem os próprios quadros.

## 1. O que ele faz

| Onde | O que |
|---|---|
| Andar | Passinho de filhote em 8 direções (5 desenhadas + espelho). O passo segue o chão: um ciclo a cada meia altura andada, no máximo 2,2 ciclos por segundo (correndo, ou pequeno como no Sítio, a passada estica em vez de as patas dispararem). O corpo gira até o rumo do caminho a 450° por segundo: numa quina ele passa pela vista do meio (0,2 s numa quina de 90°) e, saindo parado, começa do lado para onde olhava. Entre duas vistas a troca é uma passagem de 0,1 s, nunca um corte. |
| Parar e virar | Para na direção em que vinha, espera um instante e vira para a diagonal da frente com passinhos (um desenho a cada 15°). De costas ele fica como parou; a sala pede a frente depois de 2 s. |
| Parado | Respira. De frente-lado abana o rabo e pisca de vez em quando. Quando comemora, late de boca aberta com a patinha no ar e dá os pulinhos de sempre. |
| Casa | Senta (carinho da Laís, espera da receita), deita e dorme (chão, sofá, caminha), fareja (comida pronta, fogão). |
| Sítio | Fareja a horta quando o jogador colhe, **cava** de verdade no montinho do faro (patas alternando), senta nas obras e nos lugares de parar. |

Os gestos têm **entrada** (ele senta, deita, abaixa a cabeça) e **laço**; para sair, a entrada toca de trás para a
frente, mais depressa. Sair andando de um gesto não espera levantar (passagem de 0,14 s). Deitado → dormindo continua
de onde está. Com "Menos animação": sem passagens, sem entradas e sem vida parado.

O que ficou de fora: barriga para cima (o clipe saiu com a barriga branca e a orelha pontuda; o bebê nunca usou esse
gesto) e sentar de costas (cai no sentar de frente, como já era no boneco de peças).

## 2. Como a arte foi feita (Scenario)

Mesmo caminho da Laís (`04_LAIS.md`), com três diferenças: não houve interpolação (o clipe já dá de 15 a 20 desenhos por
ciclo, o bastante para a velocidade dele), o pé não é pregado no chão por malha (quatro patas curtas, o escorregão não
aparece) e cada clipe começa **e termina** na mesma imagem.

1. **Guia** (`tools/art/casa_iso/tiro_bebe/guia.webp`): `model_openai-gpt-image-2-5-sunburst`, 5 vistas em pé (frente,
   frente-lado, lado, costas-lado, costas) sobre verde `#00B140`, com a arte do bebê da tela inicial e as peças do
   boneco como referência. 10 CU (duas opções; ficou a B).
2. **Andar** (`model_kling-v3-omni-video`, 1:1, 720p, 3 s, sem áudio, 31 CU por clipe): um clipe por vista, com
   `startImage` = `endImage` = a vista em pé (figura com 600 px numa tela de 960). O pedido que deu certo: "walks in
   place at a calm steady pace… short quick baby steps, about two steps per second… no running, no galloping, no
   jumping… body stays level… At the very end he stops walking and stands still again exactly like the last image… Keep
   the character design exactly like the first image in every frame… chest stays tan, never white". Sem a imagem do fim
   e com a figura pequena ele galopava e mudava de pelo (dois testes jogados fora).
3. **Giro**: um clipe com `startImage` = frente e `endImage` = costas, "turns around in place… constant speed, like a
   turntable… a few tiny natural puppy steps". Dele saem só os oito desenhos entre as vistas (15°, 30°, 60°, 75°, 105°,
   120°, 150°, 165°); de lado o clipe alonga o corpo, por isso as vistas inteiras usam o desenho em pé do guia.
4. **Gestos** (vista frente-lado, mesma receita): parado (abana, pisca, late), sentar, deitar e dormir (este sem imagem
   do fim), farejar e cavar. A sombra verde-escura e os grãos de terra do cavar saem no recorte.
5. **Recorte e escolha** (`tools/art/casa_iso/tiro_bebe/scripts/`): `quadros.py` tira os quadros do MP4, `chaveia.py`
   recorta o verde pelo tom, `ciclo.py` e `laco.py` acham onde o movimento se repete, `monta.py` escolhe os quadros,
   acerta a origem (o chão embaixo do corpo: meio das patas, um pouco acima da pata mais baixa), tira a deriva do
   laço, põe o contorno marrom e grava `quadros.webp` + `quadros.json`.
6. **Atlas do jogo**: `py -X utf8 tools/iso_pet_art.py` → `game/assets/sprites/characters/iso/tiro_bebe_quadros.png`
   (2048 × 2592, 192 desenhos, 168 px de altura em pé) + `game/data/iso_pet.json`. Depois, `--import` do Godot com
   `mipmaps/generate=true` no `.import`.

Custo no Scenario: guia 10, andar e giro 6 × 31, gestos 6 × 31, testes jogados fora 62 (galope) + 31 (barriga) =
**444 CU**.

### Números do andar

| Vista | Desenhos por ciclo | Quadro em que a pata dianteira direita pousa |
|---|---|---|
| frente (s) | 17 | 35,5 |
| frente-lado (se) | 20 | 35,5 |
| lado (e) | 19 | 31 |
| costas-lado (ne) | 15 | 45 |
| costas (n) | 16 | 30,5 |

O passo é um trote (patas em diagonal juntas). A fase 0 de todas as vistas é a pata dianteira direita pousando, assim a
troca de vista no meio do andar não muda o passo; no espelho soma-se meia volta. Passada medida de lado: 0,51 da
altura por ciclo (patas apoiadas andando 16 px por quadro numa figura de 591 px); o jogo usa 0,5 em todas as vistas.

## 3. No jogo

- `IsoPet` (`game/scripts/world/iso_pet.gd`, `extends IsoFigure` para o `DogWorld` usar pela mesma porta): `walk`,
  `stand`, `pose`, `react`, `set_lift`, `head_top`, `advance`. `IsoPet.has_pet(corpo)` diz se o corpo tem quadros;
  `pet_state()` mostra o que está desenhado (testes). Sem malha: só troca de recorte, com o desenho anterior sumindo
  por baixo do novo (o corpo nunca fica transparente no meio da passagem).
- `DogWorld`: `_setup_body()` monta `IsoPet` quando o corpo tem quadros, em **qualquer** sala (`_wants_figure`); nas
  salas sem `iso_figures` a altura é `DogLook.figure().height × FIGURE_FLAT (1,0) × dog_scale` (Sítio: 45 unidades).
  O vídeo que o Vitor viu tinha 0,8 (36 unidades, o tamanho do sprite antigo) e ele pediu "um pouco maior no Sítio". Ao crescer com a sala aberta ele troca de desenhista no mesmo lugar (`_refresh_look`). Cavar com
  `IsoPet` dura pelo menos `PET_DIG_SECONDS` (1,5 s) para a entrada e o laço aparecerem.
- O passo: `walk` só soma o chão andado; `advance` transforma em fase com a passada (`stride`, 0,5 da altura) ou, se
  isso desse mais de `PET_CADENCE` (2,2) ciclos por segundo, com uma passada maior. No Sítio (ele tem 45 unidades e anda
  a ~55 por segundo) é o teto que vale: sem ele as patas davam 2,4 ciclos por segundo, e 3 nos mundos menores.
- A virada: `walk` guarda o rumo (`_aim`) e `_walk_step` gira `_turned` até ele (`PET_WALK_TURN`), escolhendo a vista
  pelo giro atual, com folga (`PET_SLACK`) e no mínimo `PET_VIEW_SECONDS` em cada vista. O `walk_engine_test` acusa
  quina viva em 8 de 120 caminhos do Sítio (já era assim antes desta parte); com o giro, a quina não aparece mais como
  troca seca de lado no bebê. Com "Menos animação" ele vira na hora.
- Gestos pedidos que o bebê não tem (`sit_back`, `belly`) caem nos parecidos (`PET_FALLBACKS`). `react("dig")` troca o
  laço de farejar pelo de cavar; `react("bark")` espera ele estar de frente (e vira, se estava de costas).
- Dados: `game/data/iso_pet.json` (`views.<vista>.stand/walk/offset`, `turn[]`, `clips.<gesto>.enter/frames/fps/loop/
  after`, `stride`, `rest`). Regras dos gestos (`CLIPS`) e a altura do atlas ficam em `tools/iso_pet_art.py`.

## 4. Conferência

- Teste `iso_pet_test` (áreas `world` e `house`): dados e recortes, passo que segue o chão nas 8 direções e o teto do
  passo correndo, vistas na ordem e sem piscar no limite, quina de 90° e meia-volta pelas vistas do meio, parar e virar, vida parado, gestos (entrada, laço, sair,
  deitado → dormindo, cavar), Menos animação, a cabeça (espelha de um lado para o outro, sobe com `set_lift`) e o
  `DogWorld` na Casa e no Sítio (inclusive crescendo e voltando).
- `iso_world_test` confere as patas e a cabeça só dos corpos de peças (Dentinhos em diante) e que cada fase usa o
  desenhista certo (`iso_pet.gd` no bebê, `iso_figure.gd` nas outras).
- Filme do jogo de verdade: `game/tests/tiro_bebe_video.gd` (`--cena=casa` e `--cena=sitio`; sem `--headless`, com
  `--resolution 720x1560 --fixed-fps 60` e `-- --quadros=<pasta>`; a câmera segue o Tiro e o balão do pedido fica
  escondido). Conferido quadro a quadro em 25/12/2026: andar nas 8 direções, parar e virar, latir, farejar, sentar,
  cavar, carinho da Laís e dormir na caminha (Casa); horta, montinhos, banca e quintal (Sítio).

### Resolução (pedido do Vitor em 25/12/2026: só a resolução que faz sentido)

Os clipes foram gerados em 720p (não no máximo) com a figura a 600 px. No jogo o bebê aparece com no máximo ~180 px de
tela (Casa, zoom de perto, celular 3x), por isso o atlas guarda 168 px em pé (a Laís, mais alta na tela, guarda 288).
A fonte em `tools/art/casa_iso/tiro_bebe/quadros.webp` fica a 240 px, com perdas (3,7 MB). Para as próximas fases:
manter 720p e a mesma conta (altura na tela × 3).

## 5. Para as próximas fases

O mesmo caminho serve para Dentinhos/Aventureiro (`young`), Mocinho e adulto: guia de 5 vistas da fase, 5 clipes de
andar, 1 de giro e os de gesto, `monta.py` com os números de cada clipe e um corpo novo em `iso_pet.json` (a ferramenta
hoje grava só `puppy`). Falta também levar os amigos e a Laís do Sítio para o mesmo desenho.
