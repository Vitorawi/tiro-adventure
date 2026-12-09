# Etapa 04 — Capítulo 13: a Pipoca, cumprimentar e Bolinha a dois

Plano: `README.md`. Desenho: `01_DESENHO.md` seções 2 (cap. 13), 5 (fontes), 6 (`story_events`), 8.
Interface: `02_INTERFACE_E_ARTE.md` A5, A6. Base: etapa 03 pronta (cap. 12 jogável).

## Objetivo

O capítulo 13 joga do início ao fim: o encontro com a Pipoca dentro do Passear junto (susto da
história e acalmar), cumprimentar amigos (encontro conta e dá coragem), Bolinha a dois na bandeja do
amigo, Fala com a Nina e a Rua das flores com o degrau Corajosinho.

## Arquivos

| Arquivo | O que fazer |
|---|---|
| `game/autoload/game_state.gd` | `greet_friend(id)`, `friend_met(id) -> bool`, `_forced_friend()`, Bolinha a dois (`play_duo_error/start_duo/duo_finish`), contadores |
| `game/data/friends.json` | `settings.duo` (`window_hours` 3, `friend_catch` 0,33), `greet` por amigo (frase curta) |
| `game/data/growth.json → week_play.ball.duo` | regras do amigo na Bolinha |
| `game/scripts/ui/friend_ui.gd` | `PlayDuo_<id>`, `FriendLikes_<id>`; abrir a bandeja chama `greet_friend` |
| `game/scripts/ui/yard_play.gd` | opção `duo` |
| `game/scripts/ui/leash_walk.gd` | evento de história `pipoca_meet`; cumprimento chama o resultado (a ação conta no `finish`) |
| `game/autoload/events.gd` | `friend_met(id: String)` |
| `game/data/week_tutorials.json` | lições `leash_panel`, `courage_bar`, `duo` (seção 16 do desenho) |

## Passo a passo

1. **Encontro** `greet_friend(id) -> String`: amigo existe e está liberado (`friend_unlocked`);
   conta `friend_greet:<id>`; na 1ª vez conta `friend_met:<id>`, `_gain_courage("friend_first")`,
   `Events.friend_met.emit(id)` e um aviso info "Conheceu a <nome>!" com o rosto. **Não** mexe em
   corações. Chamado por: `leash_walk_finish` (lista `greeted`) e `FriendUi.tray` ao abrir.
2. **Amigo forçado**: enquanto um passo ativo tem objetivo `friend_met:<id>` ou `friend_gift:<id>`
   e o amigo está liberado, `_friend_visitor()` devolve esse amigo (só para visitantes; a Pipoca já é
   `always`). Assim o "Ir" sempre o encontra na Praça.
3. **Pipoca no Passear junto**: com `park_pipoca` ativo, o plano de `park_loop` traz o evento
   `pipoca_meet` (etapa 01 já o lê de `leash.json`). Na tela (`LeashWalk`): a Pipoca entra correndo e
   pula no Tiro (susto `friend_jump`, provisório: o sprite dela crescendo); o Tiro **sempre** foge
   (`forced_calm`); a Laís diz "Calma, é só a Pipoca!"; acalmar = `calmed` com o índice do evento;
   depois os dois se cheiram (cumprimento automático: `greeted.append("pipoca")`). O `finish` dá o
   `story_calm` (2) uma vez e conta `calm`.
4. **Bolinha a dois**:
   - `play_duo_error(id)`: amigo liberado e presente; não jogou com esse amigo nesta janela
     (`friend_state.entry(id).duo_window` = `friend_window()`); não está passeando/dormindo; o quintal
     não está aberto.
   - `start_duo(id)` reaproveita `start_yard_round("ball")` (veja `game_state.gd:1332`) guardando
     `duo: id` na rodada; `duo_finish(round_id, score, friend_score)` reaproveita `yard_arcade_finish`
     (mesma validação pelo tempo) e: grava `duo_window`, conta `play_duo`, `play_duo:<id>`, e na 1ª do
     dia `_moment_source` de Esperteza (como a Bolinha faz). Prêmio da Bolinha igual ao de hoje.
   - `YardPlay` com `options.duo`: o amigo (sprite `characters/dog_<id>`, escala inteira) senta ao
     lado; nos arremessos cujo pouso passa de 60% do campo, sorteia (`friend_catch`) se o amigo
     chega antes: ele corre, pega e volta; placar "Tiro N · <amigo> M" no topo.
   - Bandeja do amigo: botão `PlayDuo_<id>` "Brincar" (verde quando o passo `park_duo` está ativo,
     senão amarelo; bloqueado com o motivo e o tempo da janela).
5. **Fala** (`park_talk` ↔ `nina_trick`): o treino da Nina já ensina `talk`. Confira os requisitos do
   truque em `progression.json → tricks.talk` (nada de capítulo/fase que o trave no cap. 13) e que o
   lugar `training` da Praça abre com `park_pipoca`.
6. **Rua das flores**: confira `route:flower_street` contando no Passear junto **e** no Deixar passear,
   e o objetivo `courage little_brave` 16 ao fim. O amigo da rota é a Mel: antes do degrau 3 ela não
   aparece (plano só põe amigo liberado).
7. **Lições** em `week_tutorials.json` (molde das existentes; presas a passo com `quest`):
   `leash_panel` (mão no `LeashGo_park_loop` no passo `park_more_walks` — isto é do cap. 12, mas a
   lição entra agora), `courage_bar` (no 1º `courage_level_up`, mão na `CourageStrip`), `duo` (mão no
   `PlayDuo_pipoca`).

## Não fazer

- Não dar coração por cumprimento. Não mexer nos favoritos (etapa 07).
- Não criar sprites novos (09); provisórios no `PROVISORIOS.md`.

## Armadilhas

- `friend_window()` usa blocos de 3 h com `window_index` que só avança: use-o, não o relógio cru.
- A Bolinha do quintal tem limites de prêmio por período (`yard_rules`): a Bolinha a dois não pode
  virar um jeito de ganhar o dobro; ela usa o **mesmo** limite da Bolinha.
- `FriendUi.tray` é aberto pelo toque no cachorro na Praça (`RoomView.open_friend_tray`): o
  `greet_friend` ali não pode tocar aviso toda vez (só na 1ª, o resto é contador silencioso).

## Testes

Teste novo `game/tests/praca_friends_test.gd` (suite + áreas `park`, `friends`):

1. `greet_friend` 1ª vez: `friend_met`, +3 coragem, sinal; 2ª vez: só `friend_greet`.
2. Amigo trancado: erro, nada conta.
3. Passear junto com `park_pipoca` ativo: plano tem `pipoca_meet`; terminar acalmando dá `calm` 1,
   +2 da história uma vez só, Pipoca conhecida.
4. Bolinha a dois: começa, termina, conta `play_duo:pipoca`; segunda vez na mesma janela bloqueia;
   próxima janela libera.
5. Cap. 13 inteiro com ações reais: `park_pipoca` → `park_duo` → `park_talk` (treino real) →
   `park_flowers` (rota + coragem 16) → cap. 14 ativo.
6. Amigo forçado: com `trail_fred` ativo (fixture), Fred é o visitante da janela.

Rodar (antes e depois):
`powershell -ExecutionPolicy Bypass -File tools\test.ps1 -Level etapa -Exact -Tests praca_friends_test,praca_story_test,friends_test,tricks_test,trick_lesson_test,leash_test,leash_ui_test,courage_test,puppy_ball_test,play_week_test,week_tutorial_test,content_test,texts_test -KeepGoing`

## Capturas

`build/screenshots/praca_04/`: a Pipoca pulando no Tiro, Tiro travado com o anel, os dois se
cheirando, volta com "Conheceu a Pipoca!", bandeja da Pipoca com `PlayDuo_pipoca`, Bolinha a dois
(começo e o amigo pegando), aviso "Conheceu o Fred!", lição `duo`. Três resoluções; abra e confira.

## Pronto quando

- Cap. 13 joga do início ao fim com ações reais; encontro dá coragem uma vez; Bolinha a dois limitada.
- Teste novo PASS; afetados PASS ou falha antiga anotada; capturas conferidas. Registros. Sem commit.

## Prompt pronto

> Você vai executar a **etapa 04 (Capítulo 13: a Pipoca, cumprimentar e Bolinha a dois)** do plano
> "Praça e mata" do jogo Tiro Adventure (Godot 4.7.2, `C:\Users\Vitor\Documents\ClaudeGame`). As etapas
> 00–03 estão prontas. Leia primeiro: `CLAUDE.md`; `docs/plans/praca_e_mata/README.md` (seções 3 e 4);
> `docs/plans/praca_e_mata/etapas/ETAPA_04_cap13_pipoca.md`; seções 2, 5, 6 e 8 do `01_DESENHO.md`; A5
> e A6 do `02_INTERFACE_E_ARTE.md`. Antes de mexer na Bolinha, leia `scripts/ui/yard_play.gd` e as
> funções `yard_*` do `game_state.gd`. Rode os testes antes e depois, tire as capturas e **abra**.
> Sem commit, push ou publicação. Ao terminar: registros (README do plano, ROADMAP, `CLAUDE.md` =
> `AGENTS.md`) e resposta com o que ficou pronto, PASS/FAIL, capturas e pendências.
