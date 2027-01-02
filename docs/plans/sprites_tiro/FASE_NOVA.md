# Fazer uma fase nova do Tiro, passo a passo

Foi assim que saiu o Dentinhos, e é assim que se faz Aventureiro, Mocinho e Adulto. Troque `<fase>` pelo nome da pasta (ex.: `aventureiro`).
Os textos prontos para o Scenario estão em [PROMPTS.md](PROMPTS.md); como o jogo usa os desenhos, em [README.md](README.md).

## Antes de começar

1. **Uma imagem aprovada pelo Vitor manda em tudo:** o retrato sentado, de frente, da fase. Sem ela, não começar.
2. Cabeça, corpo e patas vêm SEMPRE desse retrato. Desenho antigo ou de outra fase só ensina a pose, e sempre cinza e borrado.
3. Movimento é sempre quadro desenhado. Nunca esticar, torcer, inclinar ou "respirar" mudando o tamanho.
4. Mostrar uma animação ao Vitor antes de fazer as outras.

**Quanto custa:** cerca de 400 créditos a fase inteira, se quase nada precisar ser refeito.

| Parte | Créditos |
|---|---|
| Home: seis movimentos de 4 s e a barriga | 128 |
| Joguinhos: 21 folhas | uns 120 |
| Truques e clipes: sete vídeos (os outros três são os da home) | 112 |
| Rostos, leitor do Caderno, tela do crescer | uns 15 |
| Roupas: duas folhas | 10 |

## Onde fica cada coisa

| Pasta | O que tem |
|---|---|
| `tools/art/tiro/referencias/<fase>/` | as imagens que vão para o Scenario: `retrato`, `retrato_4x3`, `retrato_3x4`, `poses_da_home`, `sentado`, `costas`, `guia_cinza` |
| `tools/art/tiro/home/<fase>/fonte/` | os vídeos da home (`.mp4`) e `roupas/{acessorios,corpo}.webp` |
| `tools/art/tiro/home/<fase>/ajustes.json` | só o que for diferente dos números do Dentinhos (opcional) |
| `tools/art/tiro/jogo/<fase>/fonte/` | as 21 folhas de poses e `clipes/` (vídeos + `clipes.json`) |
| `tools/art/tiro/jogo/<fase>/ajustes.json` | tamanho de cada folha e pontos acertados à mão |
| `tools/art/tiro/figuras/<fase>/` | `rostos`, `leitor`, `sentado` |
| `game/assets/sprites/dogs/tiro/<fase>/{home,wear,game,ui}/` | o que o jogo usa. GERADO: não editar |
| `game/data/dog_{home,wear,tiro}_<fase>.json` | as fichas. GERADAS: não editar |

## Os passos

### 1. Referências
Pôr o retrato aprovado em `referencias/<fase>/retrato.webp` e a versão alargada com fundo liso (4:3) em `retrato_4x3.webp`. Movimento que põe algo em cima da cabeça (a espuma do banho) usa `retrato_3x4.webp`, com folga no alto: sem espaço, o modelo achata o cachorro. Depois de gerar, compare a largura dele com a do quadro parado. As outras nascem no caminho:
`poses_da_home` é uma prancha com quadros bons dos vídeos do passo 2; `sentado`, a folha `sit` do passo 4; `costas`, a folha `back`.

### 2. Movimentos da home
Onze vídeos em `home/<fase>/fonte/`, com estes nomes: `idle_breathe`, `head_tilt`, `close_eyes`, `sad`, `lick_paw`, `pet_head` (4 s), `belly` (8 s, 4:3)
e os cuidados, todos em 4:3: `eat` (6 s), `bath` (4 s), `play_ball` (4 s) e `sleep` (8 s).
Todos começam e terminam no retrato, por isso as patas batem entre eles. Depois:

```
python3 tools/tiro_home_art.py <fase>
```

Conferir: patas paradas, uma piscada só na respiração, e os quadros de deitar e levantar da barriga (os números `PARTS` e `ROLL` são do vídeo do
Dentinhos; em outro vídeo mudam, e vão no `ajustes.json`).

### 3. Roupas
As folhas `acessorios` e `corpo` em `home/<fase>/fonte/roupas/`, com as peças na mesma ordem do Dentinhos. Depois:

```
python3 tools/tiro_roupas_art.py <fase> --conferir /tmp/roupas
```

Abrir as pranchas e acertar tamanho e lugar em `ajustes.json -> roupas.ITEMS`. Nada se anima de novo por causa de roupa.

### 4. Poses dos joguinhos
Fazer o guia cinza, com até três folhas de uma vez (blocos A, B e C), e pedir uma folha por bloco:

```
python3 tools/tiro_jogo_pranchas.py /tmp/guia.png sit front lake_a
```

Começar por `sit`: aprovada, ela vira `sentado.webp` e vai junto em todas as outras. Cada folha é 4×2, na ordem da tabela, e mora em `jogo/<fase>/fonte/<folha>.webp`.

| Folha | Poses, na ordem |
|---|---|
| `run`, `front`, `back`, `sit`, `roll`, `spin`, `jump`, `talk`, `down` | `<folha>_0` a `_7` |
| `paw` | `paw_0` a `_5`, `paw_7`, `look_up` |
| `faces` | `stay_0`, `stay_1`, `stay_toss`, `puzzled`, `chew`, `bow`, `clumsy`, `dizzy` |
| `stand` | `idle_0`, `idle_1`, `open`, `ouch`, `joy`, `pour`, `turn`, `run_slow` |
| `yard` | `watch_0` a `_3`, `scratch_0`, `scratch_1`, `flop`, `ready_0` |
| `leap` | `leap_0` a `_3`, `cross` |
| `chef_a` | `chef_idle`, `_blink_1`, `_blink_2`, `_tilt`, `_happy`, `_laugh`, `_party_1`, `_party_2` |
| `chef_b` | `chef_sniff_1`, `_sniff_2`, `_lick_1`, `_lick_2`, `_oops`, `_shy`, `_point`, `_wave` |
| `lake_a` | `lake_wag`, `_curious`, `_watch`, `_alert`, `_joy`, `_proud`, `_sad` |
| `lake_b` | `lake_pull_0` a `_3`, `lake_super`, `lake_drag` |
| `run_back2` | as oito poses da corrida de três pistas (`run2_*`), de costas |
| `tail`, `blink` | oito posições do rabo; olhos fechados das poses listadas em `piscar.json` |

Copiar `ajustes.json` e `piscar.json` do Dentinhos como ponto de partida e rodar:

```
python3 tools/tiro_jogo_fases.py <fase> --folha /tmp/conferir
```

`--folha` mostra o bebê e a fase nova lado a lado, com boca, chapéu, lenço e rabo marcados. Ponto fora do lugar se acerta em `ajustes.json -> pontos`;
folha grande ou pequena demais, em `escala` e `tamanho` (1 = ele sentado de frente).

### 5. Truques e clipes
Vídeos em `jogo/<fase>/fonte/clipes/`: `wag`, `hop`, `sitdown`, `give`, `lie`, `turn` e `bark`. `look`, `bliss` e `belly` usam os vídeos da home.
Em `clipes.json`, copiar o do Dentinhos e escolher os `quadros` de cada vídeo:
- `"regua": -1` mede a altura pelo último quadro. Use nos vídeos 4:3, que começam achatados, e não escolha os quadros do começo.
- `pontos`: chapéu, boca e lenço em alguns quadros; `"back"` = está de costas.
- Todo clipe começa e termina sentado, no mesmo lugar. Nunca fazer laço com poses desenhadas à parte: ele "samba".

Rodar de novo o `tiro_jogo_fases.py`.

### 6. Rostinho, carinhas e leitor
`figuras/<fase>/rostos.webp` (2×2: rostinho, gostou, mais ou menos, não gostou), `leitor.webp` (oito bustos lendo, patas no mesmo lugar) e `sentado.webp`:

```
python3 tools/tiro_figuras_art.py <fase>
```

### 7. Ligar no jogo
```
godot --headless --path game --import
python3 tools/web_lossy_imports.py
godot --headless --path game --import
```

Em `game/data/dogs.json`: criar `bodies.<fase>` copiando `bodies.dentinhos` e trocando os caminhos, e em `phases.<fase do jogo>` pôr
`game`, `clips` e `wear`. Não muda nenhum joguinho, tela ou missão: todos perguntam ao `DogArt`.
Nomes das fases no jogo: `explorer` (Aventureiro), `young` (Mocinho), `adult` (Adulto).

### 8. Conferir
- Testes: `dog_art_test` (acusa pose ou arquivo que falta), `dentinhos_home_test`, `dentinhos_wear_test`, `growth_visual_test`, `ceremony_test`,
  `packs_test`, `content_test`. Os dois do Dentinhos servem de molde para a fase nova.
- Fotos com a fase escolhida: `SHOT_PHASE=<fase do jogo>` antes de `cook_together_shots`, `lake_film`, `yard_ball_game_shots`, `yard_rain_shots`,
  `yard_run_shots`, `trick_game_shots`, `trick_box_shots`, `tricks_hand_shots`. Chapéus nos truques: `trick_hat_sheet.gd -- --phase=<fase do jogo>`.
- Refazer o almanaque (`SHOT_PHASE=<fase>` com `tests/dog_almanac_shots.gd`, depois `tools/tiro_almanaque.py`) e **abrir as fotos**, uma por vez. Foi na tela de Missões e nos pedidos da cozinha
  que o rostinho antigo tinha sobrado.

### 9. Passeio de coleira (uns 50 créditos)
1. `lado.webp` em `referencias/<fase>/`: ele inteiro, de lado, andando, de coleira vermelha. Conferir a cara com o Vitor antes do resto: é dela que sai tudo.
2. Dois vídeos a partir dela, `corrida.mp4` e `andar.mp4`, e duas folhas, `acoes.webp` (4x4) e `paradas.webp` (4x2), em
   `tools/art/tiro/passeio/<fase>/fonte/`. Textos em PROMPTS.md.
3. `ajustes.json` na pasta da fase: começo e tamanho do laço de cada vídeo (a passada tem de voltar ao mesmo desenho), escalas, e onde procurar a argola.
4. `python3 tools/tiro_passeio_fases.py <fase> --folha /tmp/prancha.png` e abrir a prancha: o ponto azul tem de cair na argola.
5. Em `dogs.json`, `bodies.<fase>.walk`: `run` e `other` apontam para `dogs/tiro/<fase>/walk/` e `data` para `dog_walk_<fase>.json`.
6. Conferir com `tests/leash_trail_film.gd` e `leash_old_film.gd` (os dois jeitos de passeio) e `walk_box_shots.gd` (o menu).

## Ainda não tem receita
- **O pequeno do mapa:** o Dentinhos usa o do bebê, mais alto. Um próprio tem receita em
  `docs/plans/isometrico/05_TIRO_BEBE.md`.
