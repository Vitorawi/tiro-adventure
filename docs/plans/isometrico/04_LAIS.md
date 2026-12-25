# Parte 5 — Laís desenhada quadro a quadro

Pedido do Vitor (24/12/2026): "Melhor a Laís ela andando, as pernas estão estranhas e para virar também. Se precisar
pode criar sprites… pede para fazer um guia de sprites completo pra ela."

O boneco de peças (`IsoFigure`) dobra tiras de perna: serve para cachorro, não para gente. Uma versão que entortava o
desenho pronto para fabricar as outras vistas foi **recusada** ("tá toda torta"): nunca fabricar vista torcendo desenho.
Agora cada pose é um desenho de verdade.

**Estado (25/12/2026):** pronto no jogo (só a Casa usa), em commit local, ainda não publicado; publicar só com um OK novo
do Vitor. Scenario: cerca de 220 CU gastos, dentro dos 200 a 250 combinados. O que ficou diferente deste contrato está na
seção 7.

## 1. Arte (pronta, não mexer)

| Arquivo | O que é |
|---|---|
| `tools/art/casa_iso/lais/guia.webp` | Prancha de cinco vistas que guiou tudo |
| `tools/art/casa_iso/lais/quadros.webp` + `quadros.json` | 131 recortes com contorno, origem no chão embaixo do corpo, fase e pés |
| `tools/iso_pessoa_art.py [--debug]` | Monta o atlas e os dados |
| `game/assets/sprites/characters/iso/lais_quadros.png` (2048×3004) | Atlas do jogo |
| `game/data/iso_person.json` | Dados do jogo (gerado) |

`img/lais_passos.webp` mostra os 140 quadros do andar com a linha do chão. Coordenadas do JSON em px do atlas, contadas
da origem (y negativo = para cima); altura em pé = `height_px`. "Altura" (H) abaixo é a altura em pé.

- `views` (`s`, `se`, `e`, `ne`, `n`): 28 quadros por ciclo de dois passos. Quadro `k` = fase `k/28`; **fase 0 = o pé
  direito dela toca o chão, 0,5 = o esquerdo**. `l`/`r` = pé esquerdo/direito DELA naquele desenho (bico e sola). `flip`
  = desenhar espelhado em volta de x = 0 (o `rect` é o mesmo do quadro original; `at`, `l` e `r` já vêm espelhados).
  Na vista: `l`/`r` = onde cada pé está no meio do apoio; `head` = topo da cabeça médio.
- `turn`: 13 poses de pé, uma a cada 15° de giro (0 = de frente, 90 = de lado, 180 = de costas). 0, 45, 90, 135 e 180
  são as poses paradas; as outras são passinhos do giro.
- `blink`: olhos fechados para pôr por cima das poses paradas 0, 45 e 90.
- `poses`: `wave`, `crouch`, `sit` (olham para a direita).
- Números do andar: `stance` (parte do ciclo com o pé no chão), `mid` (momento do apoio com o pé embaixo do corpo),
  `stride` (passada de um ciclo, em H, por giro), `bend` (a perna dobra entre estas alturas, em H), `grip` (quanto o pé
  segue o chão, x e y), `reach` (maior puxão, em H), `bob` (amplitude em H e fase do ponto mais alto da cabeça).

## 2. `IsoPerson` (`game/scripts/world/iso_person.gd`, `class_name IsoPerson extends Node2D`)

Mesma API que a sala já usa na `IsoFigure` (`has_body`, `setup(body, seed)`, `set_height`, `height`, `stride`, `walk`,
`stand`, `pose`, `react`, `current_pose`, `set_lift`, `head_top`, `head_skull`, `advance`, `body_name`, `auto_advance`,
`floor_squash`). Origem nos pés; tudo em unidades locais (`_scale = altura / height_px`). Desenha com
`RenderingServer.canvas_item_add_triangle_array` e `TEXTURE_FILTER_LINEAR_WITH_MIPMAPS`, vetores reaproveitados; sombra
por `IsoFigure.draw_shadow` (largura 0,36 da altura). Sem `Tween`, sem nós filhos, determinístico com `advance(delta)`.

### Giro e vista

- `yaw = rad_to_deg(atan2(heading.x, heading.y))` com `heading` no chão (x para a direita, y para quem olha): 0 de
  frente, +90 para a direita da tela, ±180 de costas, −90 para a esquerda.
- Vista andando por `|yaw|`: limites 26, 66, 112 e 156 entre `s`, `se`, `e`, `ne`, `n`; para sair da vista atual precisa
  passar 5° do limite e ter ficado 0,12 s nela. `se`, `e` e `ne` com `yaw < 0` são **espelhadas**; `s` e `n` nunca.
- Espelhada: x troca de sinal, o pé esquerdo dela é o `r` do quadro com x trocado (e vice-versa) e o quadro usa a fase
  + 0,5. A fase do ciclo (`_phase`, a dela) não muda quando a vista muda.

### Andar

`walk(facing, heading, travelled, ratio)`: `ds` = diferença de `travelled` (no chão), limitada a 1/4 da passada.

- Passada do momento `S = stride(|yaw|) · altura · ajuste`; `_phase += ds / S`; `_ground += heading · ds`.
- Quadro = `roundi(fase_do_desenho · 28) % 28`.
- **O corpo desliza a 60 qps**: o desenho muda ~20 vezes por segundo, então o corpo inteiro ganha
  `y = (bob(fase) − bob(fase do quadro)) · altura`, `bob(p) = −(A/2)·cos(4π(p − pico))`.
- **O pé fica pregado no chão.** Para cada pé (direito: deslocamento 0; esquerdo: 0,5), `p = fposmod(fase − desl., 1)`:
  - `cont` = posição do pé entre os dois quadros vizinhos da fase exata (interpolação linear); `meio` = `l`/`r` da vista.
  - Apoio (`p < stance`): ao pousar, guarda `ancora = _ground + chao(meio) + heading·(mid − p)·S`
    (`chao(v) = (v.x, v.y / squash)`). Depois, `alvo = tela(ancora − _ground)`, `tela(v) = (v.x, v.y · squash)`, e
    `correcao = ((alvo − cont) · grip).limit_length(reach · altura)`.
  - No ar: a correção vai da última do apoio até a prevista para o próximo pouso, com `smoothstep`.
  - `pe_final = cont + correcao`; puxão da perna = `pe_final − pé do quadro − deslocamento do corpo`.
  - Troca de vista no meio do apoio: a âncora fica; a diferença de `pe_final` some em ~0,1 s (exponencial).
- **Só as pernas mexem.** A malha é: um quad rígido de cima até `bend[0]`; daí até `bend[1]` seis linhas com peso
  `smoothstep(0..1)`; abaixo do tornozelo peso 1. Cada linha tem quatro colunas: borda, `xm − b`, `xm + b`, borda. À
  esquerda de `xm` vale o puxão do pé que está mais à esquerda no desenho, à direita o outro. `xm` vai de 0 (quadril)
  ao meio dos dois pés do quadro (tornozelo); `b = max(0,012·H, (|xL − xR| − 0,09·H)·0,3)`.
  Em `se`, `e`, `ne`, com os pés quase no mesmo x (separação de 0,16·H até 0,06·H) o puxão do pé no ar vira o do pé
  apoiado, para não rasgar os tênis quando se cruzam. Em `s`/`n` não.
- **Começo e fim limpos.** Começa na fase 0,30 ou 0,80 (alterna), a de pés juntos. `set_remaining(d)` recebe o que falta
  do caminho no chão: com menos de 1,2 ciclo, `ajuste` (0,75 a 1,3) faz a fase chegar em 0,30 ou 0,80 junto com o fim.
- Troca de vista e entrada/saída do andar: troca suave de 0,10 s com os dois desenhos vivos (primeira metade: o antigo
  inteiro e o novo aparecendo por cima; segunda metade: o novo inteiro e o antigo sumindo por baixo; nunca os dois
  transparentes). `Motion.reduced`: troca seca.

### Parada, giro e gestos

- `stand_heading(heading, look_front := false)`: gira no lugar até o múltiplo de 45° mais perto (limites das vistas),
  pelo lado mais curto, a 420°/s, passando pelas poses de `turn` (`round(|yaw|/15)`; espelhada se `yaw < 0`, menos em 0
  e 180). Com `look_front`, 0,35 s depois de parar com `|yaw| > 50` ela se vira para ±45 (nunca fica de costas).
- `turn_time(heading) -> float`: tempo que falta para virar até lá (0 se já está a menos de 30°).
- `stand(facing)` = `stand_heading` da diagonal.
- Parada: respiração de 0,8% na vertical (2,8 s) e piscada (0,12 s a cada 2,2–5,5 s) nas poses 0, 45 e 90.
- `pose(nome, facing)`: vira para ±45 e troca suave de 0,14 s para o desenho; ao sair, volta para ±45. Pose que não
  existe usa `sit`. `react("hop")` = pulinho.
- `head_top()`: `head` do desenho atual (andando: o da vista + `bob`), já com espelho, escala e `set_lift`.

## 3. Encaixe no `NpcWorld`

- `_build_figure()`: `IsoPerson` se tem o corpo, senão `IsoFigure`. `npcs.json → lais.iso` ganha `"speed": 70` (unidades
  de chão por segundo); a velocidade de passeio dela vem daí (`SPEED` continua para os outros). No carinho: de `speed` a
  95.
- `_start_walk`: depois do `mover.start`, `mover.hold(_figure.turn_time(mover.heading))` — ela vira e só então sai.
- `_pose_figure`: andando, `set_remaining(mover.remaining())` (nova consulta do `WalkMover`: chão que falta) e `walk`;
  parada no meio de um caminho, `stand_heading(mover.heading)`; parada de vez, `stand_heading(mover.heading, true)`. O
  `mover.face("s…")` que a virava de frente sai para quem é `IsoPerson`.
- Selo, toque, `body_size`, gestos, carinho e caminhos não mudam.

## 4. Limpeza

- `tools/iso_figuras_art.py`, `figuras.json`, `iso_figures.json` e `iso_figure.gd` deixam de ter a Laís (o arquivo dos
  cachorros tem de sair **idêntico**). `lais_pecas_1.png` fica como fonte das três poses e da prancha.
- Testes e capturas do boneco (`iso_figure_test`, `iso_figure_shots`) perdem a Laís; ela ganha os dela.

## 5. Testes (`game/tests/iso_person_test.gd`, em `suite` e na área da `iso_figure_test`)

1. Dados: 28 quadros por vista, `rect` dentro do atlas, fase a menos de 0,02 de `k/28`, 13 poses de giro em ordem, 3
   piscadas, 3 gestos.
2. Pé pregado: linha reta a 70 u/s, `delta` 1/60, 16 direções. Em cada apoio (`p` de 0,06 a 0,54) o pé desenhado (o
   vértice da malha, não a conta) não anda mais que 2 unidades de sala no chão nas direções 0/45/90/135/180 e 7 nas
   outras; o puxão nunca passa de `reach`.
3. Corpo liso: o topo da cabeça na tela nunca pula mais que 1,2 unidade entre dois quadros (fora o deslocamento).
4. Vistas: girando devagar de 0 a 360° e voltando, cada vista troca uma vez por limite; tremendo ±4° em cima do limite,
   nenhuma troca. A fase não pula.
5. Parada: caminhos de 90 a 400 unidades terminam a menos de 0,06 da fase 0,30/0,80.
6. Giro: 0 → 180 passa pelas poses em ordem em até 0,5 s; de 170 a −170 vai por 180; `turn_time` bate.
7. Gestos, `current_pose`, `head_top` de cada estado, `Motion.reduced`.
8. Custo médio de `advance` abaixo de 0,25 ms no PC.

`iso_world_test`: a Laís agora é `iso_person.gd`; ela vira antes de sair (fica parada enquanto gira) e, parada, nunca
fica de costas.

## 6. Capturas (`game/tests/iso_person_shots.gd`, sem `--headless`)

`build/screenshots/iso_person/`: `direcoes.png` (16 direções × 6 fases sobre um piso com losangos de 28 unidades e a
marca da âncora de cada pé), `giro.png`, `gestos.png`, e com `--quadros=<pasta> --cena=<reta|curva|giro>` um JPG por
quadro (60 por segundo): `reta` = as 8 direções uma depois da outra sobre o piso, câmera parada; `curva` = um oito; `giro`
= vira para todos os lados e sai andando.

## 7. O que ficou diferente na prática (25/12/2026)

O texto acima é o contrato original; onde ele discorda daqui, vale esta seção.

- **Divisa entre as pernas.** A faixa reta `xm ± b` rasgava e borrava a calça. A `tools/iso_pessoa_art.py` agora acha em
  cada desenho por onde uma perna se separa da outra (vão, contorno escuro ou, na calça inteira, uma faixa que estica) e
  grava 18 linhas por quadro em `game/data/iso_person_legs.json`. Cada perna é um pedaço da malha e a mais perto de quem
  olha é desenhada por último. `--debug` mostra a divisa em verde na prancha de `build/iso_pessoa/`.
- **Pé.** O `grip` vertical vale 1 no código (o 0,7 dos dados deixava o pé patinar de frente e de costas), e o meio do
  apoio é deslocado só o bastante para o puxão caber no `reach`.
- **Calça sem rasgo.** `_close_legs` limita quanto as pernas se abrem quando ela anda torta em relação ao desenho, e
  `_level_legs` limita, de lado, a diferença de altura entre o pé no ar e o apoiado. O preço: a ±157,5° o pé escorrega
  até 8,3 unidades por apoio (o contrato pedia 7; o teste aceita 8,5). Nas outras direções tortas fica abaixo de 7 e nas
  oito principais, abaixo de 1,1.
- **Troca de vista.** A diferença de lugar do pé some em 0,2 s, começando e acabando devagar (era ~0,1 s exponencial), e
  o pé no ar acompanha o apoiado.
- **Giro.** Oito das 13 poses de passinho tinham a origem deslocada nos dados; `_center_turns` as centraliza no código.
- **Cabeça.** Metade do balanço que sobra nos desenhos é tirada (`HEAD_CALM`).
- Visto só de muito perto: pontinhos de 1 a 2 px no contorno do tênis quando um passa atrás do outro, e os dois desenhos
  sobrepostos por ~0,1 s na troca entre andar e parar.
