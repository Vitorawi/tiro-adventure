# Etapa 02 — Passear junto: tela, painel e volta

Plano: `README.md`. Interface: `02_INTERFACE_E_ARTE.md` A2, A3, A4. Desenho: seção 6.
Base: etapas 00 e 01 prontas. **Não mexe na história**: nesta etapa o Passear junto abre pelo
painel Passeios da Praça (que hoje já abre no Dentinhos) e pelo DEV.

## Objetivo

O minijogo jogável por toque, com arte provisória, nos caminhos `park_loop`, `flower_street`,
`sunset_walk`, `forest_trail`, `park_lookout` e `to_park` (este com o tutorial); o painel Passeios
com os dois jeitos de passear; a volta do passeio com patinhas e régua de coragem.

## Arquivos

| Arquivo | O que fazer |
|---|---|
| `game/scripts/ui/leash_walk.gd` (novo, `class_name LeashWalk`) | o minijogo |
| `game/scripts/ui/walks_ui.gd` | botões `LeashGo_<rota>`/`StartWalk_<rota>`, `LeashBest_<rota>`, `CourageStrip`, `CourageReady`, bloqueios |
| `game/scripts/ui/walk_result_sheet.gd` | blocos `LeashPaws`, `CourageGain`, `FirstRoute`, `CourageUsed`, `EnterWorld` |
| `game/scripts/ui/places.gd` | ação `leash:<rota>` em `run`/`goal_target` (abre o `LeashWalk`); `go: {"leash": rota}` em `quest_target` |
| `game/main.gd` | `LeashWalk` na lista do que bloqueia cartões/avisos (como `CookTogether`/`YardPlay`); aba/Esc cancelam |
| `game/scripts/ui/notice.gd` | `in_minigame` cobre o `LeashWalk` |
| `game/scripts/ui/dev_panel.gd` | aba Praça: "Abrir Passear junto: <rota>" para cada rota |
| `game/tests/leash_ui_test.gd` (novo) e `game/tests/leash_shots.gd` (capturas) | |

## Passo a passo

1. **Esqueleto** igual ao `YardPlay` (`scripts/ui/yard_play.gd`): `LeashWalk.open(host, route, options)`
   chama `GameState.start_leash_walk`; erro → aviso e não abre. `z_index` 4,
   `main.set_row2_blocker("leash_walk", true)`, `main.set_hud_hidden("leash_walk", true)`;
   `cancel()` = `cancel_leash_walk` + fechar; fechar sempre desfaz os bloqueios.
2. **Tempo**: o caminho dura `leash.duration` s de "andar"; o relógio só corre com o Tiro andando
   (sentado emburrado, cheirando ou travado de medo, o caminho para). `progress` 0–1 avança pela
   velocidade (`speed` = 1/duration na velocidade normal; guia curta anda a 0,6). Eventos do plano
   disparam quando `progress ≥ t`.
3. **Desenho provisório** (registre tudo em `PROVISORIOS.md`): fundo em três faixas coloridas por
   rota (céu/meio/chão, cores do `Palette`) com formas simples rolando em velocidades diferentes; o
   Tiro = quadros do quintal (`ui/yard/anim/run_*` andando, `catch_*` para cheirar, `back_*` para
   fugir), espelhados quando precisar; a Laís = `ui/stage/char_lais.png` reduzida, balançando; guia
   = `Line2D` marrom com curva; sustos = ícones existentes (pombo: o mesmo ícone de pena tingido;
   bicicleta/gato/regador/galho: disquinho com cor + forma simples); amigo = `characters/dog_<id>`
   (pixel, escala inteira). Cheiro = 3 partículas douradas.
4. **Controles**: `_gui_input`/toque na tela toda. Dedo encostado = `holding`. Ritmo sobe/desce
   (`rise`/`fall`), puxão e emburrado como no desenho. Tiro travado: só o toque **dentro** do
   retângulo do Tiro conta como acalmar (`CalmRing` enche em `calm_seconds`; soltar antes zera).
5. **Eventos**: cheiro → se ritmo ≥ `sniff_min`, para e cheira (`sniffed.append(i)`), ícone do
   achado não é mostrado ainda (o achado sai no `finish`; mostre só um brilho); susto → "!"
   `warn_seconds` antes; no instante, `holding` → `held.append(i)` + balão "Calma, Tiro"; senão foge
   e trava até acalmar (`calmed.append(i)`). Evento de história com `forced_calm`: sempre foge.
   Amigo → passa andando; ritmo verde no cruzamento ou toque nele → `greeted.append(id)`.
6. **Fim**: monta `report` (seção 6 do desenho) e chama `leash_walk_finish`. Erro (não deveria) →
   aviso + `cancel`. Sucesso → fecha o minijogo e abre a volta do passeio (`WalkResultSheet`) com o
   `result`. Se `end_world` ≠ mundo atual, o botão verde vira `EnterWorld` e leva lá
   (`Events.world_requested.emit(end_world, "")`, que já faz as nuvens).
7. **Tutorial** (`to_park` com `plan.tutorial`): o jogo pausa em cada passo de `leash.json → tutorial.steps`,
   mostra o balão de madeira da Laís (`LeashTutorial`, use `TutorialGuide`/`LessonGuide` se servir; senão
   balão próprio no molde do `AnglerTutorial`) com a mão animada do quintal (`ui/yard/hand.png`) e só
   segue quando o jogador faz a ação (segurar, soltar, deixar cheirar, segurar no susto). Grave o passo
   em `park.leash_tutorial` por uma ação do `GameState` (`advance_leash_tutorial(step)`).
8. **Painel Passeios** (`WalksUi.build`): régua `CourageStrip` no topo (`CourageUi.bar`), em cada
   cartão as patinhas `LeashBest_<rota>` e os botões `LeashGo_<rota>` (verde só no primeiro liberado)
   e `StartWalk_<rota>` (amarelo, "Deixar · 2 min"). Bloqueado: `Locked_LeashGo_<rota>` com o motivo
   de `leash_walk_error` (ex.: "Coragem: Curioso"). `CourageReady` quando a coragem cheia do período
   ainda está disponível. Rotas `leash_only` não aparecem na lista. Mantenha os nós de hoje
   (`WalkCard_<id>`, `WalkFinds`, `WalkStatus`...).
9. **Volta do passeio**: em `WalkResultSheet`, quando o resultado vem do Passear junto: `LeashPaws`
   (três patinhas, entrando uma a uma), `CourageGain` (texto + `CourageUi.bar(largura, courage_before)`),
   `FirstRoute`, `FriendMet_<id>` (se a etapa 04 ainda não existir, mostre só o rosto),
   `CourageUsed` quando `courage == 0`. Um verde só.
10. **Menos animação**: velocidade 0,75×, sem partículas; o resto igual.

## Não fazer

- Não mexer na história, nos mundos nem nos amigos (só ler `friend_unlocked`).
- Não gerar arte (etapa 09). Não criar tela cheia além do próprio minijogo.

## Armadilhas

- Toque em teste `-s`: `root.size = Vector2i(360, 780)` e `root.push_input` (veja `cook_together_test`).
- O `LeashWalk` não pode ficar sob a barra de abas nem sobre o HUD escondido de forma que um toque
  vaze: copie a geometria do `YardPlay`.
- Fechar por aba no meio do susto: `cancel` tem de rodar e limpar `leash_open`.
- O painel `WalksUi` é usado em `walks_test`, `park_test`, `walk_return_ui_test`, `walks_wood_shots`:
  preserve os nós antigos.

## Testes

Teste novo `game/tests/leash_ui_test.gd` (suite + áreas `park`, `walks`):

1. Painel Passeios: `LeashGo_park_loop` existe e é o único verde; rota bloqueada mostra o motivo.
2. Abrir pelo botão: o `LeashWalk` aparece, HUD escondido, linha 2 bloqueada.
3. Toque real (push_input): segurar baixa o ritmo, soltar sobe; marcador se mexe.
4. Rodada inteira simulada por toque (segurar nos sustos, soltar nos cheiros) termina e mostra a volta
   com 3 patinhas e `CourageGain`.
5. Deixar o susto passar: Tiro trava; toque fora não acalma; segurar sobre ele acalma e segue.
6. Aba no meio → `cancel`, energia devolvida, `leash_open` vazio, HUD de volta.
7. `to_park`: tutorial pausa em cada passo e só segue com a ação; termina com `EnterWorld`.
8. `forest_trail` (via DEV) termina com `EnterWorld` "Entrar na mata".

Rodar (antes e depois):
`powershell -ExecutionPolicy Bypass -File tools\test.ps1 -Level etapa -Exact -Tests leash_ui_test,leash_test,courage_test,walks_test,park_test,walk_return_ui_test,notice_test,ui_style_test,texts_test,text_budget_test -KeepGoing`

## Capturas

`tests/leash_shots.gd` → `build/screenshots/praca_02/`: painel Passeios (início, com bloqueio),
minijogo andando (ritmo verde), cheirando, "!" do susto, Tiro travado com o anel, amigo passando,
tutorial (passos 1 e 4), volta com 3 patinhas e degrau novo, volta com coragem já usada. Três
resoluções; abra e confira (nada cortado, alvos ≥ 44, texto ≥ 12). Grave também um GIF curto
de uma rodada (quadros a ~20 fps, molde `tools/tiro_anim_gif.py`) para o Vitor sentir o ritmo.

## Pronto quando

- Joga por toque nas três resoluções; painel com os dois jeitos; volta com régua e patinhas.
- Teste novo PASS; afetados PASS ou falha antiga anotada; capturas e GIF conferidos.
- `PROVISORIOS.md` lista todo desenho provisório. Registros feitos. Sem commit.

## Prompt pronto

> Você vai executar a **etapa 02 (Passear junto: tela)** do plano "Praça e mata" do jogo Tiro
> Adventure (Godot 4.7.2, `C:\Users\Vitor\Documents\ClaudeGame`). As etapas 00 e 01 estão prontas.
> Leia primeiro: `CLAUDE.md`; `docs/plans/praca_e_mata/README.md` (seções 3 e 4);
> `docs/plans/praca_e_mata/etapas/ETAPA_02_passear_tela.md`; A2, A3 e A4 do `02_INTERFACE_E_ARTE.md`;
> seção 6 do `01_DESENHO.md`. Estude o `scripts/ui/yard_play.gd` antes de começar: o minijogo segue
> o mesmo molde. Arte provisória, registrada em `PROVISORIOS.md`. Rode os testes antes e depois, tire
> as capturas e o GIF e **abra** para conferir. Sem commit, push ou publicação. Ao terminar: registros
> (README do plano, ROADMAP, `CLAUDE.md` = `AGENTS.md`) e resposta com o que ficou pronto, PASS/FAIL,
> caminhos das capturas/GIF e pendências.
