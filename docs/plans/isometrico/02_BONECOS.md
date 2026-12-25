# Parte 2: Tiro e Laís ilustrados, montados por peças

O desenho inteiro (parado) é a verdade: o boneco parado tem de ser **idêntico** a ele. As peças existem só para poder
mexer, e o movimento sai de conta a 60 quadros por segundo, não de quadros prontos.

## 1. Arte

Folhas em `tools/art/casa_iso/fonte/` (Scenario, gpt-image): `filhote_pecas_1`, `jovem_poses_1`, `adulto_poses_1` (a mesma
folha do jovem com outra pelagem) e `lais_pecas_1`. Medidas dos recortes: `tools/art/casa_iso/figuras.json`.

`tools/iso_figuras_art.py` (só PIL) gera:

- `game/assets/sprites/characters/iso/<corpo>.png`, um atlas por corpo (no máximo 1024×1024): `puppy`, `young`,
  `mocinho` (mistura 50% de `young` e `adult`), `adult`, `lais`. O cachorro parado fica com ~240 px de altura.
- `game/data/iso_figures.json`: retângulos, encaixes, eixos, ordem e tipo de cada peça.

Regras do recorte:

- Emenda sempre no pelo, com 3 px de esfumado, e a camada de baixo guarda os pixels originais por baixo da emenda.
- Debaixo da cabeça e do rabo o corpo é preenchido estendendo o pelo vizinho (só aparece alguns pixels).
- Perna perto: camada na frente do corpo; o corpo perde a perna abaixo da linha `body_cut`. Perna longe: camada atrás;
  quando está escondida no desenho, é a perna perto deslocada e mais escura.
- Olhos fechados: jovem e adulto têm o desenho inteiro de olhos fechados (sai do mesmo recorte da cabeça); no filhote,
  só os olhos vêm da cabeça de olhos fechados, por transformação afim dos três pontos dados.
- Cor escondida sob transparência zerada (a folha guarda halo claro sob alfa 0).

## 2. Boneco (`scripts/world/iso_figure.gd`, `class_name IsoFigure extends Node2D`)

Origem nos pés. Desenha sombra, peças rígidas (corpo, cabeça, orelhas, rabo, braços) e **tiras** (pernas): malha 2×6 que
dobra. Um `_draw` por quadro com `RenderingServer.canvas_item_add_triangle_array`; filtro linear com mipmaps.

- `setup(body: String)`, `set_height(units: float)` (altura do desenho parado em unidades de sala).
- `walk(facing: StringName, heading: Vector2, travelled: float, ratio: float)` a cada quadro andando;
  `stand(facing)` parado; `pose(name, facing)` para `sit`, `lie`, `sleep`, `sniff`, `sit_back`, `belly`, `wave`, `crouch`.
- `react(kind)`: `hop`, `wag`, `shake`, `tilt`. `head_top() -> Vector2` para balões e chapéu.
- `advance(delta)` faz respirar, piscar, abanar; com `Motion.reduced`, só anda e pisca.

### Andar

`φ = travelled / passada` (medida no chão). Trote: perna da frente perto e de trás longe juntas; as outras duas meio
ciclo depois (+0,02 nas de trás). Apoio = 58% do ciclo.

- Apoio: o pé vai de +½ a −½ do comprimento de apoio (`passada × 0,58`) na direção em que o personagem anda no chão,
  projetada na tela (`y × squash`). Assim o pé **fica plantado** enquanto o corpo passa.
- Ar: volta de −½ a +½ com `t²(3−2t)` e sobe `sin(πt) × altura`.
- A perna é uma tira: em cima (`top`) não se mexe, do `paw` para baixo se mexe inteira, no meio `smoothstep`. No ar o
  joelho avança um pouco (30% da subida, para a frente).
- Tudo multiplicado por `smoothstep(0, 0,35, ratio)`, para sair e parar sem tranco.
- Corpo sobe e desce duas vezes por ciclo; a cabeça segue com atraso de 0,1 ciclo e inclina ±1,6°; orelha caída ±7° com
  atraso, orelha em pé ±2,5°; rabo ±9° a 2,2 Hz.

| Corpo | Altura (un.) | Passada (un.) | Subida do pé | Corpo sobe |
|---|---|---|---|---|
| Recém-nascido / Filhotinho | 58 / 64 | 30 | 4,5 | 1,5 |
| Dentinhos / Aventureiro | 70 / 75 | 36 | 5 | 1,5 |
| Mocinho / adulto | 80 / 84 | 42 | 5,5 | 1,4 |
| Laís | 122 | 56 | 6 | 1,6 |

Laís: pernas alternadas (meio ciclo), braços ao contrário das pernas (±16° no ombro), joelho com mais dobra (45% da
subida), tronco inclina 1°.

### Parado

Respira (corpo escala 1 ± 0,010 em 2,6 s, cabeça acompanha), pisca a cada 2,2 a 5,5 s por 0,12 s, abana o rabo devagar e
às vezes em rajada, de vez em quando inclina a cabeça.

### Trocas

- Esquerda/direita: espelho, com a largura passando por 25% em 0,14 s. Frente/costas: troca de desenho no meio do mesmo
  aperto.
- De uma pose para outra: aperta para 88% da altura, troca, passa a 104% e assenta, em 0,18 s.

## 3. Ligação

`DogWorld` usa o boneco em todos os mundos (o corpo vem da fase); `NpcWorld` usa quando o personagem tem `iso` em
`npcs.json` (por enquanto só a Laís). Os outros personagens seguem em pixel até a vez deles.

## 4. Pronto quando

Parado = desenho original (diferença média < 2 por canal nos pixels opacos, fora das emendas); pé plantado escorrega menos
de 0,6 unidade durante o apoio; custo ≤ 0,12 ms por boneco andando neste PC; nenhuma fresta visível em 200%.
