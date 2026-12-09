# Etapa 00 — Régua de coragem

Plano: `docs/plans/praca_e_mata/README.md`. Desenho: `01_DESENHO.md` seção 5. Interface: `02_INTERFACE_E_ARTE.md` A1.
Base: jogo de hoje (`SAVE_VERSION` 42). **Não mexe na história** (isso é da etapa 03).

## Objetivo

Criar a coragem: número que só sobe, cinco degraus com nome, fontes que já existem no jogo
(Deixar passear, caminho novo, truque novo), requisito e objetivo de missão por coragem, aviso
dourado a cada degrau, e a régua `CourageUi` pronta para as outras telas usarem.

## Arquivos

| Arquivo | O que fazer |
|---|---|
| `game/data/courage.json` (novo) | conteúdo da seção 5 do desenho |
| `game/autoload/database.gd` | carregar `courage` (`Database.courage`) e `courage_problems()` (degraus em ordem crescente, nomes não vazios, fontes ≥ 0) chamado onde os outros `*_problems` são checados |
| `game/scripts/state/park_state.gd` (novo, `class_name ParkState`) | `courage_period: String`, `level_seen: int`, `routes: Dictionary` (rota → vezes), `leash_best: Dictionary`, `leash_open: Dictionary`, `leash_tutorial: int`, `calm_story: Dictionary`; `reset/to_dict/from_dict` |
| `game/autoload/game_state.gd` | `park: ParkState` no estado e no save (chave `park`); funções da coragem; requisito/objetivo; fontes |
| `game/autoload/events.gd` | `courage_changed(points: int, gained: int, source: String)`, `courage_level_up(level: int)` |
| `game/autoload/save_manager.gd` | `SAVE_VERSION` 42 → 43 |
| `game/scripts/ui/courage_ui.gd` (novo) | `CourageUi.bar/medal/level_text` |
| `game/scripts/ui/task_help.gd` | `describe("courage", id)` |
| `game/scripts/ui/places.gd` | `goal_target` do objetivo `courage` → painel Passeios na Praça (`{"world": "park", "place": "walk"}`) |
| `game/scripts/ui/progression_ui.gd` | `goal_row` do objetivo `courage` (ícone do medalhão + `n/m`) |
| `game/main.gd` (ou onde `Events` vira aviso) | `courage_level_up` → `Notice` dourado |
| `game/scripts/ui/dev_panel.gd` | aba **Praça** (`DevTab_park`): "+5 coragem", "Zerar coragem", rótulo com pontos/degrau |
| `tools/test_areas.json` | área nova `park` com o teste novo; teste em `suite` |

## Passo a passo

1. **Dados.** Escreva `courage.json` exatamente como o desenho (seção 5). Ids dos degraus:
   `shy, curious, little_brave, valiant, fearless, adventurer`.
2. **Estado.** `ParkState` com os campos acima (todos só dados + consultas puras). Entra no
   `GameState` como `park` ao lado de `friend_state`/`walk_state` (veja como `walk_state` é criado,
   salvo em `to_dict` e lido em `from_dict`). Save zerado: suba `SAVE_VERSION`; nada de migração.
3. **Consultas** no `GameState` (perto das de crescimento):
   - `courage() -> int` = `progress.stat("courage")`.
   - `courage_level(points := -1) -> int`: maior índice de `levels` com `points ≤ valor`.
   - `courage_name(n) -> String`, `courage_points_for(level_id_or_index) -> int`.
   - `courage_info() -> Dictionary`: `{points, level, name, next_level, next_name, next_points, fraction (0–1 até o próximo), beyond_next}`.
4. **Ganho.** `_gain_courage(source: String, amount: int = -1) -> int` (privada): `amount < 0` lê
   `courage.json → sources[source]`; se 0, devolve 0. Lembra o degrau antes, faz
   `_count("courage", amount)`, `Events.courage_changed`. Para **cada** degrau novo alcançado
   (podem ser dois de uma vez): `_count("courage_level:%d" % n)`, `_gain_moment("brave", "courage_level", false)`
   (confira a assinatura em `game_state.gd:7108`), e, se `n > park.level_seen`, `park.level_seen = n` e
   `Events.courage_level_up.emit(n)`. Chama `_changed()` uma vez. Toda coragem do jogo passa por aqui.
5. **Fontes que já existem** (as outras entram nas etapas 01 e 04):
   - Volta do Deixar passear (`return_due_walk`, no ponto em que aplica as recompensas **uma vez**):
     `_gain_courage("free_walk")` e o registro de caminho (abaixo).
   - Caminho: função `_note_route(id: String)`: `_count("route:" + id)`; `park.routes[id] += 1`; na
     1ª vez, `_count("routes")` e `_gain_courage("route_first")`. Caminho com `"leash_only": true`
     (a viagem `to_park`, criada na etapa 01) conta só `route:<id>`, sem `routes` nem coragem. Chamada pela volta do passeio por
     tempo (agora) e pelo Passear junto (etapa 01).
   - Truque novo: em `learn_trick` (Nina) e na 1ª conclusão de cada truque da Aula do Tiro (procure
     onde `trick_learned:<id>` é contado), se `growth` está na fase `teething` ou depois:
     `_gain_courage("trick_learned")`. Antes disso não dá (a primeira semana não muda).
6. **Requisitos.** Em `requirement_error` (`game_state.gd:3578`): `"courage": N` → se `courage() < N`,
   "Coragem: faltam N"; `"courage_level": n` → se `courage_level() < n`, "Coragem: <nome do degrau>".
   Mantenha a mensagem curta (vira o motivo dos botões bloqueados).
7. **Objetivo de missão** `{"type": "courage", "key": "<degrau>", "target": pontos}`: valor =
   `courage()` (procure onde `goal_value` trata `"stat"`/`"growth"`, `game_state.gd:~4257`);
   `ProgressionUi.goal_row`/`quest_goal_strip` mostram o medalhão + `pontos/alvo`; `Places.goal_target`
   → Praça/Passeios (se a Praça ainda estiver fechada, devolve vazio: o "Ir" some); `TaskHelp.describe("courage", id)`:
   título "Coragem: <nome>", linhas de fonte com os pontos do JSON ("Passear junto, 1 por período: 3",
   "Caminho novo: 3", "Amigo novo: 3", "Truque novo: 2", "Deixar passear: 1").
8. **Régua.** `CourageUi` (A1): barra, cinco medalhões provisórios (disco `cv_tab` + número; registre
   em `PROVISORIOS.md`), texto, animação de `antes` → agora, Menos animação = sem animação.
9. **Aviso.** `Events.courage_level_up` → `Notice` dourado com `level_notice` ("O Tiro está Valente!")
   e o medalhão. Na tela do Tiro, pulinho + brilho (provisório, registre).
10. **DEV.** Aba Praça com os botões (todos com a guarda `BuildInfo.is_dev()` no `GameState`:
    `dev_add_courage(n)`, `dev_reset_courage()`).
11. Crie `docs/plans/praca_e_mata/PROVISORIOS.md` (cabeçalho `arquivo/nó | hoje | substituído por`).

## Não fazer

- Não mudar história, mundos, passeios ou amigos (etapas 03+).
- Não criar tela cheia de degrau; não mexer no pilar `brave` além de chamar `_gain_moment`.
- Não guardar a coragem em dois lugares: o valor é o contador `courage`.

## Armadilhas

- `_gain_moment` pode ter teto por fonte/dia: use `capped = false` como diz o desenho, e confira que
  dois degraus de uma vez dão dois momentos.
- `return_due_walk` roda também ao carregar o save: a coragem tem de entrar **só uma vez** por volta
  (use o mesmo lugar onde moedas/XP são aplicados uma vez — `rewards_applied`).
- Requisito novo precisa funcionar também em `ProgressionState.requirement_error` se ele delegar
  (veja como `rod` foi feito na pesca).

## Testes

Teste novo `game/tests/courage_test.gd` (suite + área `park`):

1. Save novo: `courage()` 0, degrau 0 ("Medroso").
2. `_gain_courage` via fontes reais: volta de um Deixar passear (avance o relógio como em
   `walk_return_test`) dá 1 e conta `route:park_loop` + `routes` 1 + `route_first` (total 4).
3. Segunda volta do mesmo caminho: +1 só.
4. Pular de 4 para 20 (DEV) passa por dois degraus: dois `courage_level_up`, dois momentos `brave`.
5. `level_seen` impede repetir o aviso; recarregar o save (to_dict/from_dict) mantém pontos e `level_seen`.
6. Requisitos `courage`/`courage_level` bloqueiam e liberam com a mensagem certa.
7. Objetivo `courage` numa missão de teste (fixture em memória) mostra `valor/alvo` e completa.
8. Truque aprendido com o Tiro em `teething` dá 2; em `puppy` não dá.
9. `CourageUi.bar` monta sem erro nas três larguras (300, 340, 380) e os medalhões ficam dentro.

Rodar (antes de editar = linha de base; depois):
`powershell -ExecutionPolicy Bypass -File tools\test.ps1 -Level etapa -Exact -Tests courage_test,walks_test,walk_return_test,park_test,tricks_test,trick_lesson_test,moments_test,content_test,dev_tools_test,saves_test,texts_test -KeepGoing`

## Capturas

`tests/courage_shots.gd` (sem `--headless`) → `build/screenshots/praca_00/`: régua em 0, 5, 16, 47, 70
pontos; aviso dourado; "Como fazer" do objetivo `courage`. Três resoluções. Abra e confira.

## Pronto quando

- Coragem sobe só por `_gain_courage`, degraus anunciados uma vez, requisitos e objetivo funcionando.
- `courage_test` PASS; afetados PASS ou falha antiga anotada; capturas conferidas.
- Registro na seção 7 do README, ROADMAP e `CLAUDE.md` = `AGENTS.md`. Sem commit.

## Prompt pronto

> Você vai executar a **etapa 00 (Régua de coragem)** do plano "Praça e mata" do jogo Tiro Adventure
> (Godot 4.7.2, pasta `C:\Users\Vitor\Documents\ClaudeGame`). Leia primeiro, nesta ordem: `CLAUDE.md`;
> `docs/plans/praca_e_mata/README.md` (regras da seção 3 e contrato de nomes da seção 4);
> `docs/plans/praca_e_mata/etapas/ETAPA_00_coragem.md` inteira; a seção 5 do `01_DESENHO.md` e a A1
> do `02_INTERFACE_E_ARTE.md`. Rode a lista de testes da etapa **antes** de editar (linha de base),
> siga o passo a passo, rode de novo, tire as capturas e **abra os PNGs** para conferir. Não mexa na
> história nem em outras etapas. Não faça commit, push nem publicação. Ao terminar, escreva o registro
> na seção 7 do README do plano e uma linha no `docs/ROADMAP.md` e no `CLAUDE.md` = `AGENTS.md`, e me
> responda com: o que ficou pronto, cada teste com PASS/FAIL (marcando as falhas antigas), o caminho
> das capturas e o que ficou pendente.
