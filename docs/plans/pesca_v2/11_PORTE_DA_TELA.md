# 11 — Porte da tela: do laboratório para o jogo

**Concluída em 24/12/2026.** Fica como guia de quem mexer na tela: o que é de cada arquivo e como o canvas virou GDScript.

O Vitor aprovou o laboratório (`tools/lab_briga/`, página em canvas). Esta etapa levou a MESMA tela para o Godot.
**Não é para redesenhar**: mesmas medidas, tempos, cores, palavras e efeitos. Se algo do laboratório parecer estranho, porte igual e conte no relatório.
O que muda está só em "O que o jogo tem a mais".

Regras de sempre do Vitor: menos texto e mais imagem; toda palavra é um verbo do dedo; um texto por vez; nada em cima de nada;
o dedo nunca tampa o que importa; **quem anda no caminho é a isca, nunca o dedo** (mãozinha só no joystick).
Dourada = siga · Azul = toque rápido · Vermelha = solte / não toque.

## 1. Quem é quem

| Arquivo (`game/scripts/ui/`) | O que faz | De onde vem |
|---|---|---|
| `lake_game.gd` `LakeGame` | casca: cortina, rodadas, isca/ajuda, cartões, dedo, sair | pronto |
| `lake_scene.gd` `LakeScene` | nó que desenha; anda o relógio; leva o dedo; medidas; lições | pronto |
| `lake_pen.gd` `LakePen` | pincel no estilo do canvas | pronto |
| `lake_pup.gd` `LakePup` | o Tiro e a vara (`tiro.js`) | pronto |
| `lake_fx.gd` `LakeFx` | partículas, mãozinha, botão azul, anel do tempo, salto da palavra | pronto |
| `lake_art.gd` `LakeArt` | texturas, medidas e âncoras; `fish_piece/face_piece/swim_scale/fight_scale` | pronto |
| `lake_lagoon.gd` `LakeLagoon` | a lagoa (`lagoa.js` + `Rope`/`Camera` do `lago.js`) | **parte A** |
| `lake_bench.gd` `LakeBench` | a caixa de iscas (`banca.js`) | **parte A** |
| `lake_fight.gd` `LakeFight` | a briga, o placar e a régua (`tela.js`) | **parte B** |
| `lake_helps.gd` `LakeHelps`, `lake_demos.gd` `LakeDemos` | a folha das ajudas e as cenas animadas (`index.html`, `demos.js`) | **parte C** |
| `lake_hud.gd` `LakeHud`, `lake_result.gd`, `lake_tutorial.gd` | X, nível, almanaque; cartão do fim; a vovó | **parte C** |
| `fish_almanac*.gd` | o livro: "Para chamar" e "Para vencer" com o caminho e a briga de verdade | **parte D** |

Motor (`game/scripts/state/`, pronto, NÃO mexer): `LakeFishing.Run` (a pescaria: `run.lake` = `LakeCall`, `run.duel` = `LakeDuel`).
**Toda entrada do dedo passa pela `Run`** (`run.press()`, `run.stick(x, y)`, `run.move(dx, dy)`, `run.release()`, `run.tap()`, `run.tap_dog()`,
`run.poke(x, y)`, `run.reel()`, `run.drop()`), nunca direto no `lake`/`duel`: é ela que grava os toques. A tela só LÊ `run.lake` e `run.duel`.
Trocar isca/ajuda é com o `LakeGame` (`game.pick_bait(id)`, `game.pick_help(id)`), que valida no `GameState`.

Medidas em u (tela = 360 u de largura). `scene.surface` = linha d'água, `scene.mid` = meio do quadro da patinha, `scene.height`, `scene.top`,
`scene.safe_bottom`, `scene.clock`, `scene.reduced` (Menos animação), `scene.shake`, `scene.pen`, `scene.fx`, `scene.pup`, `scene.bench`.

## 2. JavaScript → GDScript

| Laboratório | Jogo |
|---|---|
| `ctx.save/restore/translate/rotate/scale/transform` | `pen.save/restore/move/turn/grow/warp` |
| `ctx.globalAlpha = a` | `pen.alpha = a` (vale para disc, ring, line, box, image, picture, text) |
| `piece(nome, x, y, larg, a, sx, sy, rot)` | `pen.piece(id, x, y, larg, a, sx, sy, rot, tint)`: `a` é absoluta e `pen.alpha` volta a 1, como lá |
| `glow(tipo, x, y, r, a)` | `pen.glow(...)` (também deixa `alpha` em 1) |
| `ctx.drawImage(IMG[n], x, y, w, h)` | `pen.image(id, x, y, w, h)` |
| desenho pela âncora, no tamanho natural | `pen.stamp(id, LakeArt.anchor(id, "ring"))` |
| pedaço de imagem | `pen.picture(id, Rect2 em px da textura, Rect2 em u)` |
| `circle` · `ring` · `path`+`stroke` · `ctx.ellipse` | `pen.disc` · `pen.ring` · `pen.line(PackedVector2Array, larg, cor)` / `pen.segment` · `pen.oval` |
| `box(...)` + fill/stroke, `panel` | `pen.box(x, y, w, h, r, cor, borda, cor_da_borda)` |
| `nine(nome, x, y, w, h, k)` | `pen.nine(id, x, y, w, h, k)` |
| recorte redondo (`clip` da janelinha) | `pen.window(id, x, y, w, h, r, zoom, foco)`; peixe cortado pela janela: `pen.piece_in(Rect2, id, x, y, larg, virado)` |
| recorte de retângulo (patinha enchendo) | `pen.piece_in` |
| `text`/`label`/`strokeText` | `pen.text(texto, x, y, px, cor, "center"/"left", contorno, cor_do_contorno, larg_max)`; `y` = meio da letra |
| `drawWordAt(texto, cor, y, pop, max)` | `pen.word(texto, cor, y, pop, max)` |
| `globalCompositeOperation = 'lighter'` | `tint` maior que 1, ex.: `Color(1.28, 1.28, 1.28)` |
| peixe em fatias que ondula (`swim`) | `pen.ribbon(id, borda_de_cima, borda_de_baixo, us)` numa chamada só |
| `redBath` | `pen.red_bath(topo, altura, a)` |
| textura de fora da lagoa | `pen.texture(tex, x, y, larg, ...)` |
| `add({kind, x, y, ...})` · `sparks` · `drops` · `chips` · `T.shiftParts` | `fx.add(kind, x, y, {...})` · `fx.sparks` · `fx.drops` · `fx.chips` · `fx.shift` |
| `ax` da faísca que voa | `aim` |
| `hand` · `buttonBase` · `timeRing` · `chevron` · conta do `pop` da palavra | `fx.hand(pen, ...)` · `fx.button_base(pen, ...)` · `fx.time_ring(pen, ...)` · `fx.chevron(pen, ...)` · `fx.word_pop(idade, alarme)` |
| `clamp/lerp/smooth/toward/backOut` | `clampf/lerpf/smoothstep/move_toward/LakeFx.back_out` |
| `spring(...)` devolve `[valor, vel]` | `LakePup.spring(valor, vel, alvo, dureza, freio, delta)` devolve `Vector2(valor, vel)` |
| `Math.random()` | `randf()` (enfeite; nunca no motor) |
| `T.reduced()` · `T.shake(s)` | `scene.reduced` · `scene.shake = maxf(scene.shake, s)` |

Cores: `LakePen.INK/CREAM/SUN/GOOD/BAD/SKY/DEEP`; as outras, `const` no topo do arquivo com `Color("...")` ou `Color8`.
Nada de `Color("...")` criado dentro do desenho de cada quadro.

### Nomes da arte (`LakeArt`, `game/data/lake_art.json`; medidas em px, 3 px = 1 u)

`bait_worm/dough/lure` iguais, e `golden_worm` · `peixe_<id>` → `LakeArt.fish_piece(id)`, `peixe_<id>_forca` → `LakeArt.fish_piece(id, true)` ·
`frente_<id>` → `LakeArt.face_piece(id)` · `olhos_abertos` → `eyes_dark` · `raiva` → `anger` · `vapor` → `steam` · `moeda` → `coin` · `orbe`/`orbe_off` → `orb_on`/`orb_off` ·
`pedra` → `boulder` · `regiao` → `arena` · `caixa` → `wood_box` · `cartao(_on)` → `wood_card(_on)` · `pilula` → `wood_pill` · `certo` → `wood_ok` · `disco(_on)` → `wood_disc(_on)` ·
`fechar` → `wood_close` · `janela_<fundo>` → `window_<fundo>` · `ajuda_<id>` → `piece_<id>`. Iguais: `hold`, `duel_*`, `fake`, `bubble`, `splash`, `spark`, `mark_x`, `mud`, `hand`, `paw_on/off`.
`ARTE[n].w/h` → `LakeArt.size(id)`; `ARTE[n].center/mouth/eye/ring/finger/loop` → `LakeArt.anchor(id, "center")` (já em u).

Ids dos peixes: `fish_lambari`, `fish_carp`, `fish_golden`..., `legend_vovo`... Nome: `Database.item_name(id)` (peixe) ou `Database.fishing.legends[id].name`;
ficha inteira (nick, zone, tip_call, tip_fight, says, piece, rarity): `LakeFishing.species_def(id)`. Fundo da briga: `LakeFishing.species_def(id).zone`.

### Motor da lagoa (`lake` → `run.lake`)

`bait.x/px/y/py` → `bait_x/bait_px/bait_y/bait_py` · `vel.x` → `vel_x` · `baitId` → `bait_id` · `call` → `dance` (null = ninguém) · `call.paw.x/px` → `dance.paw_x/paw_px` ·
`call.pts[i].x` → `dance.xs[i]`, `.y` → `dance.ys[i]` · `call.len` → `dance.lens` · `call.stops[i].at/.wait` → `dance.stops[i][0]`/`[1]` · `waitDur` → `wait_dur` · `phaseLeft/phaseDur` → `phase_left/phase_dur` ·
`onNow/nearNow` → `on_now/near_now` · `lake.danger` → `lake.danger()`, `call.danger` → `dance.danger` · `BASE.hang` → `float(lake.base.hang)` · `box.top/bottom` → `lake.top()/bottom()` ·
`rocks[i].x` igual (Vector2) · `prizes[i].x/y/got` igual, com o prêmio em `run.bubbles[i]` (`coins`, `items`, `chest`, `taken`).
Peixe (`lake.fish[i]`): mesmos nomes; `plan` = linha dele em `run.plan.fish` (tamanho, raridade).
Eventos (`lake.events`, esvaziar a cada passo): `plop {x, v}`, `out {x}`, `bait {id}`, `prize {x, y, n}`, `call {i, id}`, `wait`, `go`, `warn`, `red`, `safe`, `letgo`, `scare {i, gone}`,
`spit`, `lost {why, i}`, `bite {i, id}`, `hooked {i, id, perfect, clean}`, `look`, `stare`, `dodge`, `enter`, `reel`.

### Motor da briga (`d` → `run.duel`)

`paw.x` → `paw_x`, `pawPrev.x` → `paw_px` · `ring.x` → `ring_x` · `knotsMax` → `knots_max` · `pumpCount` → `pump_count` · `lastTaps` → `last_taps` · `phaseLeft/phaseDur` → `phase_left/phase_dur` · `d.danger` → `danger()` ·
`d.stars()` igual · `d.d.reach` → `d.d.reach` (dicionário `d`) · `goal` → `goal_on/goal_x/goal_r` · `m.inside / t.flip` → `goal_fill()` · `m.idle` → `still_for()` · `pullClock` → `pull_clock()` · `redHold` → `red_hold()` ·
`rock` → `[x, y]` ou `[]` · `charge` → `{n, lit, k}` ou `{}` · `prize` → `{x, y, px, py}` ou `{}` · `ghosts` `[{x, y, fake}]` · `clouds` `[{x, y, r}]` · `places` `[{x, y}]`.
Eventos: os mesmos do laboratório, com `prize_got`/`prize_gone` no lugar de `prizeGot`/`prizeGone`, `halt` = a parada de um truque (lá era `stop` sem `n`).

### O que a pessoa já aprendeu (`store` → `scene.knows/count/learn`)

| `localStorage` | chave |
|---|---|
| `lab.v5.desceu` · `lab.v5.chamou` · `lab.v5.seguiu` | `dropped` · `called` · `followed` |
| `lab.v5.chamadas` (conta) · `lab.v4.paradas` (conta) | `calls` · `stops` |
| `lab.v3.solte` · `lab.v3.toque` (lagoa) | `red_lake` · `blue_lake` |
| `lab.v2.lutou` · `lab.v2.toque` · `lab.v2.solte` (briga) | `fought` · `blue` · `red` |
| `lab.toques` (recorde de toques) | `taps` |

`scene.knows("called")`, `scene.count("calls")`, `scene.learn("called")`, `scene.learn("calls", n)`.

## 3. O que o jogo tem a mais

### Parte A — lagoa e caixa

1. **Passagem para a briga.** No evento `hooked`: chame `scene.game.hooked(run.hooked)`. A subida dura o mesmo do laboratório (o motor da briga fica PARADO, porque a `Run` só anda com `scene.step()`);
   no fim, `scene.start_fight({"x", "y", "size", "perfect", "clean"})` com o peixe na tela (em u).
2. **Iscas de verdade.** Cartões `bait_worm`, `bait_dough`, `bait_lure`; quantidade = `GameState.inventory.count(id)`; dá para usar = `GameState.lake_bait_error(id) == ""`.
   Sem a vara certa: janelinha escurecida (0,45 de `DEEP`) com o cadeado `res://assets/sprites/ui/home/farm_lock.png` no meio e sem quantidade. Com a vara e zero isca: "×0" em vermelho escuro e isca apagada (0,45).
   Tocar numa dessas não troca: o cartão treme e a caixa mostra por 2,2 s uma plaquinha creme logo acima dela com o que fazer (`LakeBench.tell(texto)`; texto de `TackleKit.where("bait", id).text`, ou `TackleKit.ROD_NEEDS` se falta a vara, ou "Só volta amanhã" se `GameState.bait_resting(id)`).
3. **Minhoca gorda** (`golden_worm`): só se a pessoa tem. É um disco dourado pequeno (raio 21) mordendo o canto de cima à esquerda da caixa, com a arte dela. Tocar troca: o primeiro cartão passa a mostrar a minhoca gorda ("Gorda", com o peixe dourado na janelinha) e o disco passa a mostrar a minhoca comum.
4. **Isca do pedido.** Se `GameState.lake_wish_bait()` for uma das três, o selo `res://assets/sprites/ui/home/mission_tab_badge.png` (18 u) fica no canto de cima à esquerda do cartão dela.
5. **Quem aparece na janelinha aberta:** as espécies diferentes de `run.plan.front[fundo]` seguidas das de `run.plan.queue[fundo]` (até 4). Espécie nunca vista (`LakeGame.seen(id)` falso) aparece como vulto (`tint` azul-escuro).
   Larguras do laboratório; para as outras, 0,28 da largura da arte (lendas e dourado: 48).
6. **Primeira vez que um peixe da frente aparece na tela:** `GameState.note_fish_sighted(id)` (nunca no teste: `scene.game.trial != ""`).
7. **Raros** (`run.plan.fish[f.plan].rarity` ≥ 2) na frente levam a conchinha `rare_2`/`rare_3` (17 u) boiando em cima do dorso, quando não estão dançando nem de frente.
8. **Bolhas de prêmio** pelo que têm dentro: moedas (`coin`), item (ícone de `Database.item_icon(id)`) ou o baú no fundo (`chest_closed`; ao pegar, `chest_open` com faíscas). Ao pegar: "+N" com a moeda, ou o ícone e "+1".
9. **A boia escolhida** (`LakeArt.float_piece(GameState.lake_float())`) balança onde a linha entra na água (18 u), só com a isca dentro d'água.
10. A vara desenhada é `str(run.plan.rod)`.
11. Tamanho de cada peixe na lagoa: `LakeArt.swim_scale(id)`.
12. Na primeira pescaria (`run.plan.tutorial`) a caixa de iscas e o "Trocar" não aparecem: ali embaixo fica o balão da vovó (parte C). O resto é igual.
13. Plano `tutorial` ou de teste pode ter fundos vazios: nada pode quebrar com listas vazias.

### Parte B — briga

1. O peixe é `run.plan.fish[run.hooked].id`; tamanho natural × `fishScale()` × `LakeArt.fight_scale(id)`.
2. Fim: no evento `won`/`lost`, `scene.mode = "over"` e `scene.game.fight_ended()` na hora; depois de 1,3 s de festa, `scene.game.fight_over()` (uma vez só).
3. `scene.start_fight({})` (teste) começa direto na briga, como o `start()` do laboratório; com `from` cheio, como o `enterFight()`.
4. Placar igual ao do laboratório; o X (do `LakeHud`) mora no canto esquerdo (x 8 a 52), então nada ali. Nome comprido encolhe para caber na placa. As moedas usam `fx.landed`.
5. O dedo: `down/move/up` recebem a posição em u. `scene.finger_at` e `scene.holding()` dizem onde ele está. Segundo dedo no azul: `down(at, false)` → `run.tap()`.

### Parte C — folha das ajudas, HUD, cartão do fim, vovó

**Folha das ajudas** (`LakeHelps` + `LakeDemos`). É a `#ajudas` do `index.html` com as cenas do `demos.js`, desenhada com o `LakePen` num Control em u
(mesma escala da cena: `position = game.to_screen(Vector2.ZERO) - game.global_position`, `scale = game.scale_u()`), mais botões transparentes por cima.

- Fundo `Color8(6, 26, 56)` a 60% cobrindo a tela toda; tocar nele fecha. Caixa `wood_box` presa embaixo, 6 u de cada lado, subindo em 0,32 s com um pulinho no fim (na hora com Menos animação).
  Título "Leve uma ajuda" (23 px), X `wood_close` mordendo o canto (alvo de 48 u).
- Seis cartões em 2 colunas: cena animada (156×74, cantos 9, borda `#8a5a33`), ícone 26 + nome (16,5 px) e a frase (13 px, até 2 linhas) de `Database.fishing.pieces[id]` (`text` do motor em `LakeFishing.data().helps[id].text`, que é mais curto).
  O escolhido: `wood_card_on` com o selo `wood_ok` no canto. Botão "Ir sem ajuda" embaixo, só se há ajuda escolhida.
- Tocar: o cartão fica dourado, 0,16 s depois a folha fecha e `game.pick_help(id, ponto_do_ícone_na_tela)`.
- Ajuda que a pessoa ainda não tem (`GameState.has_piece(id)` falso): a cena continua animada (é a vitrine), com o cadeado `res://assets/sprites/ui/home/farm_lock.png` no canto e, no lugar da frase, onde conseguir (`pieces[id].how`, em vermelho escuro). Tocar só treme.
- Abas "Ajudas | Boias" no topo da caixa, só se a pessoa tem mais de uma boia em `GameState.lake_floats()`. Boias: grade 4×2 com a arte (`LakeArt.float_piece(id)`), o nome (12 px) e, se falta, o cadeado e `how_text` (12 px); tocar usa `GameState.use_lake_float(id)`; ao abrir a aba, `GameState.see_lake_floats()`.
- Cabe em telas de 560 u de altura: se a caixa passar da altura livre, encolhe inteira (escala uniforme).
- Nós para teste: `HelpsClose`, `Help_<id>`, `HelpNone`, `HelpsTab_help`, `HelpsTab_float`, `Float_<id>`.

**HUD** (`LakeHud`). Só o necessário, e nada por cima do que importa:
- X `wood_close` (44 u) com o centro em (30, `top` + 22), sempre, menos com o cartão do fim. `LakeExit` → `game.ask_exit()`. Em cima dele, na briga, o placar já deixa o espaço livre.
- Livro: disco `wood_disc` (46 u) com `book` (30 u) em (330, `top` + 23), ponto vermelho se `FishAlmanac.any_new()`; `LakeBook` → `game.open_almanac()`. Só na lagoa, com ninguém dançando (some em 0,15 s na dança, na mordida e na briga; lá o placar usa esse canto).
- Só com a isca fora d'água (`run.lake.phase == "air"`): pílula creme no meio, `top` + 6 a + 38: estrela, "Nv. N" (16 px) e uma barrinha fina de XP até o próximo nível (`GameState.fishing.xp` e `Database.fishing.levels`); e embaixo dela o **desafio do dia** (`GameState.lake_challenge()`): "1/3 peixes na rede" em 13 px com o ícone; feito = `wood_ok` e "Desafio feito!". A ponta da vara está em y = `surface` − 172: nada pode encostar nela.
- Lenda na lagoa (`run.plan.legend` != ""): no lugar do desafio, por 4 s no começo, a pílula dourada com `rare_3` e "Uma lenda apareceu!".
- `blocks(ponto)` = o toque caiu num botão visível daqui (com 4 u de folga).

**Cartão do fim** (`lake_result.gd`). O "Pegou!" de hoje foi aprovado: mantenha o desenho e só adapte ao que mudou (`game.scene.surface`; botão "Pescar de novo"; "3 seguidos" como pílula azul se `out.streak` ≥ 2). Novo: **"Escapou!"** no MESMO molde (`LakeWindow`/`FrameCard`), quando `out.caught` é falso:
- vinheta da água com o peixe indo embora (de costas para o balão, entra e sai de leve), o balão com a fala dele e as conchinhas de raridade;
- uma linha só com o motivo: `out.reason` já vem pronto do `GameState` (senão `GameState.LAKE_WHY[out.why]`), com a patinha da cor certa ao lado (`hold`; `duel_paw_red` se `why == "red"`);
- se `out.help` != "": botão largo de papel com o ícone da ajuda, "Tente com: <nome>" e a frase dela → `game.again(out.help)` (`ResultTry`);
- "Tentar de novo" verde → `game.again()` (`ResultAgain`), o livro redondo (abre a página dele) e "+2 XP" pequeno.
Um verde só por cartão. No teste (`out.trial`) nada de ganhos.

**A vovó** (`LakeTutorial`): na primeira pescaria (`game.tutorial`), um balão de madeira com o rosto da vovó Bloblo no lugar da caixa de iscas (embaixo, altura ~100 u): "Vamos pescar! Leve a isca até um peixe."; some quando a isca entra na água. No cartão do primeiro peixe a fala é dela: "Seu primeiro peixe! Eu sabia!". Rosto: `ProgressionUi`/`NpcPortrait` já fazem isso no jogo (procure como a conversa monta o retrato da `bloblo`).
Nós: `GuideBalloon`. Nada mais: o gesto quem ensina é a cena.

### Parte D — almanaque

`fish_almanac_trick.gd` é reescrito; o resto do livro só se adapta.

- **"Para chamar"**: o caminho de verdade. `LakeCall.dance_shape(id, 1.0, 1.0)` devolve a forma (`xs`, `ys`, `stops`); encaixe no quadro (com folga), bolinhas douradas a cada ~9 u, aros onde ele para, a patinha `hold` correndo o caminho (para nas paradas), a isca certa logo atrás dela e o peixe ao lado, virado para a isca. Laço com uma pausa curta no fim. O fundo é a `window_<fundo>`.
- **"Para vencer"**: a briga de verdade em miniatura: um `LakeDuel` do peixe (`diff` 0, semente fixa) andando a 60 passos por segundo com um jogador-fantasma simples dentro do próprio arquivo (segura e leva a argola até a patinha com um atraso pequeno; solta no vermelho; bate no azul), desenhado com o `LakePen`: patinha dourada/vermelha/azul, argola (creme/verde/dourada), trilho, pedra, lodo, faíscas, verde do cabo de guerra. Comece já no jeito dele e mostre as rodadas em sequência; ao terminar, recomeça. Lendas idem (as rodadas já trocam de jeito).
- Com Menos animação: um quadro parado que ainda se entende.
- Textos ao lado: `tip_call` e `tip_fight` da ficha (`LakeFishing.species_def(id)`); as lendas têm os delas.
- `fish_almanac.gd`: tirar o que era da v2 (`likes`, `move`, `legend_phases`, `LEGEND_FIGHT`), a peça agora se chama **ajuda** (`Database.fishing.pieces[id]`: nome e frase novos), "Usar" só escolhe isca e ajuda (a vara é a melhor que a pessoa tem) e, se a lagoa está aberta, usa `LakeGame.current.pick_bait(id)` / `pick_help(id)`.
- Depois, apague de `lake_art.gd` o que só servia à v2 (`WANT_WORDS`, `HATE_WORDS`, `want_piece`, `want_word`, `hate_word`, `hand_offset`), conferindo com uma busca que ninguém usa.

## 4. Como conferir

Cada parte trabalha numa CÓPIA do jogo (a pasta que você recebeu), para uma não quebrar a outra. Godot: `$USERPROFILE/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe`.

- **Abre sem erro?** `TIRO_TEST_TAG=<sua parte> timeout 100 "$GODOT" --headless --path game -s res://tests/lake_compile.gd` → `COMPILA PASS`.
- **Folha de quadros do jogo** (SEM `--headless`), igual às do laboratório em `build/lab_ref/f_ref_*.jpg`:
  `TIRO_TEST_TAG=<sua parte> timeout 110 "$GODOT" --path game --resolution 390x844 -s res://tests/lake_film.gd -- --cena=briga --peixe=pacu`
  → `build/film/briga_pacu.jpg`. Cenas: `briga`, `chamar` (peixe), `lagoa` (`--isca=bait_worm|bait_dough|bait_lure`). Primeira vez: `--ensina`. Menos animação: `--calma`. Foto solta grande: `--solto --n=1 --de=<quadros>`.
  A briga com seed 5 e bot vitor é a MESMA partida da folha do laboratório: abra as duas e compare quadro a quadro.
- Olhe SEMPRE as imagens (ferramenta Read) antes de dizer que está pronto; amplie os detalhes. Confira também 360x780 e 412x915.
- Um Godot por vez em cada parte. Nada de `--import`, de suíte de testes, de commit, de push. Nada fora da sua pasta.
- GDScript **sempre tipado**, comentários em português, curtos, só onde ajudam. Sem código morto. Não criar arquivo além dos seus.
- Os arquivos "prontos" são de todos: não edite. Falta algo neles? Resolva no seu e conte no relatório o que faria falta.
- Desempenho (iPhone, Web): nada de criar textura, `StyleBox`, `Font` ou `Color("...")` por quadro; listas grandes em `Packed*Array`.
