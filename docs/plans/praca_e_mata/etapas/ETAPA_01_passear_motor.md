# Etapa 01 — Passear junto: motor

Plano: `README.md`. Desenho: `01_DESENHO.md` seções 5, 6 e 7. Base: etapa 00 pronta (coragem, `ParkState`).
Sem tela nesta etapa (a 02 faz). **Não mexe na história.**

## Objetivo

Regras do Passear junto em JSON, plano da rodada determinístico por semente, validação do relatório
que a tela vai mandar, patinhas, coragem cheia uma vez por período, achados, eventos de história e
contadores. Tudo testável sem tela.

## Arquivos

| Arquivo | O que fazer |
|---|---|
| `game/data/leash.json` (novo) | conteúdo da seção 6 do desenho |
| `game/data/walks.json` | bloco `leash` nos caminhos `park_loop`, `flower_street`, `sunset_walk`; caminhos novos `to_park`, `forest_trail`, `park_lookout` **só com os dados** (requisitos da seção 7; `forest_trail`/`park_lookout` com `seconds` 600/1200 e `loot` copiado de `park_loop` provisoriamente; `to_park` com `"leash_only": true`) |
| `game/autoload/database.gd` | `Database.leash`, `leash_problems()` (rotas citadas existem, sustos citados existem em `scares`, `story_events.*.quest` existem em `quests.json` **ou** o evento é ignorado com aviso até a etapa 03) |
| `game/scripts/state/leash_rules.gd` (novo, `class_name LeashRules`, puro e estático) | `plan(route_def, rules, seed, story) -> Dictionary`, `paws(plan, report, rules) -> int`, `validate(plan, report, rules) -> String`, `period_key(hora) -> String` |
| `game/autoload/game_state.gd` | seção `# --- Passear junto ---` com as ações |
| `game/autoload/events.gd` | `leash_walk_finished(result: Dictionary)` |
| `game/scripts/ui/dev_panel.gd` | aba Praça: "Passeio junto perfeito (rota)" e "Passeio junto ruim (rota)" que chamam `start` + `finish` com relatório montado do plano |
| `tools/test_areas.json` | teste novo em `suite` e áreas `park` e `walks` |

## Passo a passo

1. **`leash.json`** como no desenho. `walks.json → leash` em cada caminho (tabela da seção 7).
   `to_park`: `scents` 2, `scares ["pigeons"]`, `scare_count` 1, `end_world "park"`, `leash_only`.
   `forest_trail`: `end_world "nature"`, susto `branch`, amigo `fred`.
2. **`LeashRules.plan`**: com `Loot`/`RandomNumberGenerator` semeado, gera `events` ordenados por `t`
   (0–1): `scents` cheiros entre 0,12 e 0,9 sem dois a menos de 0,08; `scare_count` sustos entre 0,25
   e 0,8 longe ≥ 0,08 dos cheiros; amigo em `friend_at` se a rota tem amigo **e** `friend_unlocked`;
   evento de história (se houver) no `at` dele, substituindo o susto mais próximo. Cada evento:
   `{i, t, kind: "scent"|"scare"|"friend"|"story", id}`. Mesma semente → mesmo plano.
3. **Período**: `LeashRules.period_key(hora)` devolve a mesma chave dos desejos (manhã/tarde/noite;
   madrugada = noite do dia anterior). Use a função que os desejos já usam, se houver; se não, copie a
   regra dela e deixe as duas chamando a mesma.
4. **`leash_walk_error(route) -> String`**: rota existe e tem `leash`; requisitos da rota
   (`requirement_error`); não está numa viagem do Deixar passear (`walking()`); não está dormindo;
   energia ≥ `leash.energy` (mesma regra do `walk_error`); não há outra rodada aberta
   (`park.leash_open` vazio — ou a aberta é mais velha que 10 min: descarte).
5. **`start_leash_walk(route) -> Dictionary`**: se erro, `{error}`. Gasta energia, sorteia a semente,
   detecta o evento de história ativo (`story_events` cuja `quest` está **ativa**), monta o plano,
   guarda em `park.leash_open = {id, route, seed, started_at, plan, energy, story}` e devolve o plano
   (com `id` único). Não dá nada ainda.
6. **`leash_walk_finish(id, report) -> Dictionary`**: `LeashRules.validate` (seção 6 do desenho;
   `elapsed` medido pela tela **e** conferido com `now() - started_at ≥ min_seconds - 2`). Inválido →
   `{error}` e nada muda (a rodada continua aberta para `cancel`). Válido:
   - patinhas `LeashRules.paws`; `park.leash_best[rota] = max`.
   - coragem: se `park.courage_period != período atual` → base `leash_walk` + sustos (`held` e
     `calmed`, cada um +1, teto `scare_cap`) e grava o período; senão 0. Evento de história acalmado →
     +`story_calm` (sempre, uma vez por evento: `park.calm_story[evento] = true`).
   - achados: 1 sorteio de `leash.finds` por cheiro cheirado (semente + índice); cheiro na 1ª rodada
     do dia que não deu item → `_moment_source` de Coragem (veja como o faro chama momentos).
   - amigos cumprimentados: `greet_friend(id)` **se existir** (a etapa 04 cria; aqui guarde a lista no
     resultado).
   - `_grant_automatic("leash:%s" % id, {"items": itens})` (o que não couber vira presente para guardar).
   - contadores: `leash_walk`, `leash_walk:<rota>`, `leash_paws` (+patinhas), `leash_scare_held`
     (+segurados), `calm` (+acalmados), `walk` e `walk:<rota>` (+1, para as linhas antigas),
     `_note_route(rota)` da etapa 00.
   - `park.leash_open = {}`; `Events.leash_walk_finished.emit(result)`; `_changed()`.
   - `result = {route, paws, best, courage, courage_before, items, greeted, first_route, level_up, end_world, story}`.
7. **`cancel_leash_walk(id) -> String`**: devolve a energia gasta, limpa a rodada, sem contadores.
8. **Tutorial**: se `rota == leash.tutorial.route` e `park.leash_tutorial < passos`, o plano marca
   `tutorial: true` e `validate` aceita relatório incompleto (o tutorial não falha). O passo da
   tutorial é da tela (etapa 02); aqui só o campo.
9. **DEV** (guarda `is_dev`): `dev_leash_walk(rota, perfeito: bool)` monta o relatório a partir do
   plano (perfeito = cheira tudo, segura tudo, verde 0,9; ruim = nada, verde 0,2) e chama as ações reais.

## Não fazer

- Nada de tela, painel ou história. Não alterar o Deixar passear além do que a etapa 00 já fez.
- Não confiar no relatório: tudo é conferido contra o plano guardado.

## Armadilhas

- O plano precisa sobreviver a salvar/carregar (está no `ParkState`); a semente não pode depender de `randi()` sem seed.
- `walk` e `walk:<rota>` são contados por linhas antigas (`nina_walk`, Para crescer de hoje): conte
  **uma** vez por passeio, nunca nas duas ações.
- Energia: use a mesma checagem e o mesmo recurso do `start_walk` (`game_state.gd:530`).

## Testes

Teste novo `game/tests/leash_test.gd` (suite + áreas `park`, `walks`):

1. Mesmo `route` + mesma semente → mesmo plano; cheiros/sustos nos limites e afastados.
2. Rota sem `leash`, requisitos faltando, dormindo, sem energia, viagem em andamento → erro certo.
3. Rodada perfeita: 3 patinhas, coragem 3 + 2 (teto) + 3 (rota nova) = 8, achados = cheiros, contadores todos.
4. Segunda rodada no mesmo período: coragem 0 (fora `route_first`, que já foi), achados ainda vêm.
5. Mudando o relógio para o período seguinte: coragem cheia de novo.
6. Rodada ruim: 1 patinha, coragem base 3, nada de achado.
7. Relatório com índice inexistente, susto nas duas listas, `elapsed` curto, id errado → `{error}` e nada muda.
8. Evento de história (fixture em memória com uma missão ativa): aparece no plano, acalmar dá 2 uma vez só.
9. `cancel_leash_walk` devolve energia e não conta nada.
10. Depósito cheio: os achados viram "Presentes para guardar" (`economy.pending`), nada se perde.
11. Salvar com rodada aberta, carregar, terminar: funciona.

Rodar (antes e depois):
`powershell -ExecutionPolicy Bypass -File tools\test.ps1 -Level etapa -Exact -Tests leash_test,courage_test,walks_test,walk_return_test,park_test,pending_gifts_test,content_test,dev_tools_test -KeepGoing`

## Capturas

Nenhuma (sem tela). Registre no README do plano um exemplo de plano gerado (JSON) para conferência.

## Pronto quando

- Motor completo e determinístico, relatório validado, coragem por período certa, tudo contado.
- `leash_test` PASS; afetados PASS ou falha antiga anotada. Registros feitos. Sem commit.

## Prompt pronto

> Você vai executar a **etapa 01 (Passear junto: motor)** do plano "Praça e mata" do jogo Tiro
> Adventure (Godot 4.7.2, `C:\Users\Vitor\Documents\ClaudeGame`). A etapa 00 (coragem) já está pronta.
> Leia primeiro: `CLAUDE.md`; `docs/plans/praca_e_mata/README.md` (seções 3 e 4);
> `docs/plans/praca_e_mata/etapas/ETAPA_01_passear_motor.md` inteira; seções 5, 6 e 7 do
> `01_DESENHO.md`. Rode os testes da etapa antes (linha de base) e depois. Sem tela e sem mexer na
> história. Sem commit, push ou publicação. Ao terminar: registro na seção 7 do README do plano,
> linha no ROADMAP e no `CLAUDE.md` = `AGENTS.md`; responda com o que ficou pronto, PASS/FAIL de cada
> teste (falhas antigas marcadas), um plano de exemplo gerado e as pendências.
