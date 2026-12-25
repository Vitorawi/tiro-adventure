# M1 — As regras: completa sozinho, o prêmio espera o toque

Leia antes: `docs/plans/missoes/README.md` (seções "Completou!", "Abriu coisa nova" e "As regras novas"). Esta etapa é **só motor e dados**:
nenhuma tela muda. A faixa dourada, a caixinha e a tela nova vêm na M1b, M2 e M3 e usam os nomes daqui, então **não troque nomes**.

Duas partes, uma por agente: **parte A** = seções 1 a 6 e 8 (motor, dados, robôs, `quest_prizes_test`); **parte B** = seção 7 (`QuestBoard` e
`quest_board_test`), depois da A pronta.

Pedido do Vitor: "Vamos passar isso com bastante cuidado (...) foca nos primeiros capítulos e no segundo dentinho, principalmente de forma mais
genérico (...) mantendo sempre o mesmo padrão (...) o mais clean possível, mais user-friendly."

## 0. A ideia em uma frase

O passo **completa na hora** em que o objetivo é cumprido (a história anda, o próximo já começa a contar) e o **prêmio vira do jogador, mas
espera um toque** numa lista guardada no save. Nada se perde, nada trava, e as moedas por dia continuam as mesmas.

## 1. Lista de prêmios

Arquivo novo `game/scripts/state/prize_queue.gd`:

```gdscript
class_name PrizeQueue
extends RefCounted
## Prêmios que já são do jogador e esperam o toque (a faixa dourada "Completou!"). Só dados: quem põe e quem paga é o GameState.
## Cada um: {id, kind, npc, title, quest, bone, main, chapter, rewards}
##   id      identidade estável e chave do recibo em `economy.granted` ("quest:week_eggs", "today:w:20812", "chapter:4")
##   kind    "quest" | "today" | "recipe" | "weekly" | "challenge" | "badge" | "chapter"
##   npc     quem entrega ("lais", "bloblo", ..., "tiro")
##   title   frase própria quando não é "Completou!" (medalhas: "Três sabores!"; "today" parcial: "Prêmio de ontem!"); senão ""
##   quest   id da missão ("" se não vem de missão)
##   bone    este prêmio leva um ossinho para a trilha (fecha um passo da história)
##   main    id do passo principal fechado; chapter = capítulo dele (0 se não é da história)
##   rewards congelado na hora em que completou (mudar o JSON depois não muda o que já foi ganho)
var list: Array[Dictionary] = []
```

Métodos: `reset()`, `has(id)`, `find(id)` (cópia ou `{}`), `add(entry) -> bool` (false se já está), `remove(id) -> Dictionary`,
`ids(boxes := false) -> Array[String]`, `to_array()`, `from_array(data: Variant)` (ignora entrada sem `id`/`rewards`), e
`static total(entries: Array) -> Dictionary` = `{"coins", "items", "collections", "skill_xp", "bones"}` somando tudo.

`GameState.prizes := PrizeQueue.new()`, guardado em `to_dict`/`from_dict`/`reset` na chave opcional `"prizes"`. **Não suba `SAVE_VERSION`** (47):
save sem a chave = lista vazia.

## 2. Funções do GameState (seção `# --- Prêmios esperando o toque ---`, logo antes de `# --- Missões ---`)

```gdscript
func prize_done(id: String) -> bool            # já pago (economy.granted) ou já na lista
func prize_waiting(id: String) -> bool
func prizes_waiting() -> Array[Dictionary]     # cópias, na ordem em que ficaram prontos, SEM as caixinhas
func prizes_total(ids: Array = []) -> Dictionary
func take_prizes(ids: Array = []) -> Dictionary   # [] = todos menos caixinhas. {} se não havia nada
func chapter_box() -> Dictionary               # a caixinha da vez, ou {} (também {} enquanto houver ossinho daquele capítulo para pegar)
func open_chapter_box() -> Dictionary
func story_road() -> Dictionary                # {"chapter", "have", "need", "box": bool}
func news_now() -> Dictionary                  # {"key", "text", "icon", "go"} ou {}; icon ("" ) e go ({}) só quando o JSON diz (o GameState não conhece telas)
func dismiss_news(key: String) -> void
```

- `_queue_prize(entry)`: ignora se `prize_done(entry.id)`. Se não tem nada para dar (sem moeda, item, coleção, `skill_xp`, `rods`, `pieces`,
  `unlocks`, `upgrades`, `needs`) **e** não tem `bone` **e** não é `chapter`: grava o recibo direto com `_grant_automatic(id, {})`, sem lista.
  Senão põe na lista e emite `Events.prize_ready(entry)`.
- `take_prizes`: para cada id, tira da lista e paga com `_grant_automatic(id, rewards)` (o que não cabe vira "Presentes para guardar", como já é hoje;
  **nunca** dá erro de espaço). Devolve `PrizeQueue.total(...)` + `"entries"` (cada uma com `stored` e `pending`). Emite
  `Events.prizes_taken(result)` **antes** do `_changed()`.
- `_receipt_label`: "quest" = nome da missão, "today" = "Hoje no Sítio", "recipe" = "Ingrediente do dia", "weekly" = nome da semanal.
- `story_road`: capítulo mostrado = o da caixinha esperando, senão o do primeiro prêmio com `bone`, senão `progress.chapter_index()`. `need` =
  `progress.main_quests(chapter).size()`; `have` = recebidas daquele capítulo menos os `bone` dele que ainda esperam.

Sinais novos em `events.gd`: `prize_ready(entry: Dictionary)`, `prizes_taken(result: Dictionary)`, `chapter_box_opened(result: Dictionary)`.

## 3. Completar

`_auto_claim_quests()` vira `_complete_quests()` (mesmo lugar no `_changed_inner`, laço de até 12): para cada passo ativo
(`progress.active_steps()`), se `quest_objectives_error(id) == ""` e a missão **não tem objetivo `deliver`**, `_finish_quest(id)` e
`_sync_shared_quests()`. Missão com `deliver` nunca completa sozinha: entregar é o toque.

`_finish_quest(id, grant_reward := true, instant := false)`:

1. marca `claimed_quests`, conta `quests` e o XP interno, `Events.quest_completed`, `_album_event`, `_week_story_milestone`, tudo **na hora de completar**
   (iguais a hoje, inclusive não contar nada disso para o passo `shared_with` fechado por `_sync_shared_quests`);
2. prêmio: passo **quieto** (`auto_claim`) ou `instant` paga na hora (`_apply_rewards`; o quieto com moeda/item ainda emite `items_gained` como hoje);
   os outros vão para `_queue_prize` com `kind: "quest"`, `npc` da missão, `bone`/`main`/`chapter`;
   - `bone` é verdade se a missão é principal **ou** se o passo principal atual tem `shared_with` igual a ela (aí `main` é o passo principal);
3. capítulo novo: `_album_event("chapter_done")`, `Events.chapter_completed(chapter)` e a caixinha
   `{"id": "chapter:N", "kind": "chapter", "chapter": N, "npc": npc do último passo, "rewards": prêmio do capítulo}` pela `_queue_prize`
   (com `instant`: paga direto por `_grant_automatic`, sem caixinha e com as novidades já vistas).

As ferramentas DEV (`_dev_complete_quest` e quem a usa) passam `instant = true`: testes e atalhos continuam recebendo tudo na hora e sem caixinha.
Os `_migrate_*` seguem marcando direto, sem prêmio.

`_changed_inner` pode completar vários passos de uma vez: guarde os ids em `_just_completed: Array[String]` (zerado no começo de cada chamada de fora).

**Dar já é o toque.** Depois do `_changed()` de `deliver_growth(item)`: se algum passo recém-completado tem objetivo `week_delivered` desse item, chame
`take_prizes` só dele. O mesmo vale para `claim_quest` de missão com `deliver`: entrega, completa e paga numa chamada.

## 4. Compatibilidade (muita coisa chama estes nomes)

- `quest_error(id)`: `""` se o prêmio dela espera (`prize_waiting("quest:" + id)`); senão `quest_objectives_error(id)`. **Não olha mais espaço.**
- `quest_reward_shortage(id)`: sempre `{}` (a função fica, com um comentário; sai na M5).
- `claim_quest(id)`: se o prêmio espera, `take_prizes(["quest:" + id])` e `""`. Se é missão com `deliver` pronta, entrega e paga. Senão o motivo de sempre.
- `ready_quest_count()`: prêmios esperando (sem caixinha) + caixinha da vez + missões ativas com `deliver` prontas para entregar.
- `ready_routine_count()`: 0 (tudo entra na lista). `routine_error`/`claim_routine`: "" se o prêmio dela espera (e `claim_routine` pega).
- `week_growth_error`: some o ramo "Pegue o prêmio do passo" (não existe mais passo pronto parado).
- `claim_quest_fx` (`progression_ui.gd`), `_claim_and_grow` (`growth_ui.gd`), `cook_together.gd` (perto da linha 482) e quem mais chama `claim_quest`
  continuam compilando e funcionando; não refaça telas aqui.

## 5. Hoje, semanais, ingrediente, desafio e medalhas

Tudo o que hoje se paga sozinho em silêncio ou pede um toque numa lista passa pela mesma fila.

**Hoje** (`kind: "today"`, npc `"tiro"`): as coisas do dia são **um prêmio só, igual à soma**.
- `today_request() -> Dictionary`: `{}` se ainda não existe, senão `{"key", "rows": [{id, label, target, value, done, rewards, go}], "rewards": soma, "done": quantas, "paid": bool}`.
  Linhas = `week_daily_rows()` quando não vazias (chave `"w:<dia civil>"`); senão as `routine_ids("daily")` menos `recipe_ingredient` (chave
  `"d:<período>"`). Só existe depois de `food_lesson_done()` e `ato2_done()`.
- `week.routine["today"] = {"key", "earned": {id da linha: rewards}, "paid": bool}`. A cada `_changed`, linha feita entra em `earned` (uma vez; conta
  `routines` e o XP dela). Linha feita antes do `ato2_done()` entra com `{}` (como hoje: não paga).
- **Atualizou o jogo no meio do dia:** linha que já tem o recibo antigo `week_daily:<civil>:<id>` em `economy.granted` (ou a diária já em `claimed`) entra em
  `earned` com `{}`: já foi paga, não paga de novo.
- As três feitas: `_queue_prize({"id": "today:" + key, "kind": "today", ...})`, `paid = true`.
- **Virou o dia** (a chave mudou ou sumiu) com alguma feita e não paga: a soma do que foi feito entra na lista com `title: "Prêmio de ontem!"`. Nada se perde.
- `_sync_week_dailies` deixa de pagar `week_daily:*`; o selo `week_daily_seal:<civil>` continua (o cartão Boa noite o lê).

**Semanais** (`kind: "weekly"`): completou, `claimed[id] = true` e entra na lista com id `"weekly:<período>:<id>"`; npc vem do campo novo `npc` em
`routines.json` (big_harvest, big_fish, many_fish: `bloblo`; chef_week: `lais`; orders_week: `merchant`).

**Ingrediente do dia** (`recipe_ingredient`): `kind: "recipe"`, npc `bloblo`, id `"recipe:<dia>"`, assim que o prato inédito é feito.

**Desafio da vovó** (`week_challenge`): `kind: "challenge"`, npc `bloblo`, mesmo id de hoje (`week_challenge:<dia>`). `week_challenge().paid` =
`prize_done(id)`. Campos novos em `week_story.json → days[]`: `chapter` (quando faz sentido mostrar) e `go`:
três estrelas 2 `{"world":"house","place":"stove"}` · quatro ovos 4 `{"world":"farm","place":"chicken_coop"}` · peixe médio 6
`{"world":"farm","place":"fishing"}` · inventar dois 8 `{"world":"house","place":"cookbook:invent","spot":"stove"}` · duas encomendas 4
`{"world":"farm","place":"week_cart"}` · show 10 `{"world":"farm","place":"week_training"}` · oito pratos 11 `{"growth":true}`.
`week_challenge_open() -> bool`: há desafio, `content_day() >= chapter`, e (para o dos ovos) há galinha. O pagamento não muda: quem cumprir ganha.

**Medalhas** (`week_line:*`): `kind: "badge"`, npc = campo novo `npc` em `week_routine.json → lines` (grandma: `bloblo`; friends e clock: `tiro`),
`title` = nome + "!" ("Três sabores!"). Sem prêmio, recibo direto; a pista (`hint`) e o evento de álbum continuam na hora de completar. Onde hoje se lê
`economy.granted.has("week_line:...")` leia `prize_done(...)`. No desafio com `shared_receipt`, a conta de hoje continua igual (já pago pelo show = `{}`).

O presente da manhã do dia 2 (`week_morning`) fica como está.

## 6. Dados das missões

`quests.json`: `auto_claim: true` ("passo quieto") fica **só** em `lais_feed`, `lais_bath`, `lais_bed`, `lais_farm`, `bloblo_meet`, `place_stove`, `first_kitchen`,
`first_meal`, `lais_growth`, `growth_1_puppy`, `growth_3_teething`, `growth_6_explorer`, `growth_9_young`, `growth_12_adult`. Ponha onde falta e tire de todas
as outras (`welcome` e `lais_play` ficam como estão: a sessão da home cuida). O campo `claim_sheet` sai de todas. Edite o texto do JSON linha a linha: **não
reescreva o arquivo inteiro** (outra sessão mexe nele; a diferença tem de ser só essas linhas).

`progression.json → chapters[i].opens` (o que a caixinha daquele capítulo revela; `go` ausente = o destino do primeiro passo do capítulo seguinte):

| Capítulo terminado | text | icon (`res://assets/sprites/ui/missions/…`) | go |
|---|---|---|---|
| 1 | A banca abriu! | `open_banca.png` | |
| 2 | O Tiro tem um desejo! | `open_desejo.png` | |
| 3 | O galinheiro abriu! | `open_galinheiro.png` | |
| 4 | Biscoito novo! ("O palco abriu!" virou o `opens` do passo `week_sit`, 25/12/2026) | `biscuit.png` | |
| 5 | A lagoa abriu! | `open_lagoa.png` | |
| 6 | O pomar abriu! | `open_pomar.png` | |
| 7 | Dá para inventar! | `open_inventar.png` | |
| 8 | Pedidos especiais! | `open_carroca.png` | |
| 9 | O quintal abriu! | `open_quintal.png` | |
| 10 | Dentinhos chegando! | `open_mordedor.png` | |
| 11 | A coleira chegou! | `open_coleira.png` | |
| 12 | A Pipoca chegou! | `open_pipoca.png` | `{"world":"park","place":""}` |
| 13 | O Fred chegou! | `open_fred.png` | |
| 14 | A bancada chegou! | `open_bancada.png` | |
| 15 | O curral chegou! | `open_curral.png` | |
| 16 | Truque novo: Rola! | `open_rola.png` | |
| 17 | A Vila abriu! | `open_vila.png` | |

Do 18 em diante sem `opens`: o texto é o nome do capítulo seguinte + "!" e o ícone `open_vila.png` (genérico; o Vitor pediu para não gastar com os capítulos
distantes). Os PNG já estão na pasta quando você começar (outra pessoa os gera); se algum faltar, siga e deixe o teste apontar.

`progression.json → news`:

```json
"news": {
  "text": {
    "place:park/petshop": "O pet shop abriu!",
    "walk:sunset_walk": "Caminho novo: Pôr do sol",
    "walk:village_fair": "Caminho novo: Feirinha",
    "walk:creek_walk": "Caminho novo: Prado",
    "walk:bird_clearing": "Caminho novo: Clareira",
    "walk:hill_view": "Caminho novo: Morro",
    "place:park/bench": "O banco da Praça!",
    "place:village/community": "A Nossa vila abriu!",
    "place:village/festival": "Vai ter festa!",
    "npc:artisan": "A Artesã chegou!",
    "feature:dress": "Dá para vestir o Tiro!",
    "feature:walk_diary": "Diário de passeios!",
    "feature:legendary_walks": "Achados lendários!",
    "personality:revealed": "O jeito dele apareceu!"
  }
}
```

**Só o que está em `text` é anunciado.** O resto de `new_unlocks()` é marcado como visto em silêncio. `GameState.news: Array[String]` guarda a fila (chave opcional
`"news"` no save): `"chapter:N"` (posto por `open_chapter_box`) e as chaves de `text`. `_sync_news()` roda no fim do `_changed_inner` **só quando
algo relevante mudou** (assinatura: tamanhos de `claimed_quests` e `owned`, fase, degrau de coragem, contador `walk`), nunca antes de `ato2_done()`; tem de
custar menos de 1 ms quando nada mudou (`perf_budget_test` mede). `news_now()` monta `{key, text, icon, go}`: para `chapter:N` pelo `opens` (sem `go` no JSON, `{}`); para as
outras só o texto, com `icon` "" e `go` `{}`. Quem completa desenho e destino é `QuestBoard.news()` (parte B): **`game_state.gd` nunca chama `Places`,
`ProgressionUi` nem outra classe de tela**.

`open_chapter_box()`: tira a caixinha, paga com `_grant_automatic("chapter:N", ...)`, põe `"chapter:N"` na fila de novidades se existe capítulo N+1, emite
`Events.chapter_box_opened(result)` antes do `_changed()`; `result` = `{"chapter", "coins", "items", "pending", "opens": {...}}`.

`Database`: valide isso tudo onde já se validam os capítulos (capítulos 1 a 17 têm `opens` com texto de até 22 letras e ícone existente; toda chave de `news.text` existe;
semanais e linhas têm `npc` conhecido; desafios têm `chapter` e `go`). `content_test` passa a cobrar.

## 7. O quadro de pedidos (parte B)

Arquivo novo `game/scripts/ui/quest_board.gd`: uma leitura só, usada depois pela faixa, pela tela nova e pela conversa no mapa. **Nunca muda o jogo e não conhece
texturas** (os desenhos ficam para a M2).

```gdscript
class_name QuestBoard
extends RefCounted

const PEOPLE: Array[String] = ["lais", "bloblo", "nina", "merchant", "guide", "artisan", "tiro"]

static func requests() -> Array[Dictionary]      # todos os abertos, na ordem de mostrar
static func people() -> Array[String]            # quem tem pedido aberto, na ordem de PEOPLE (quem não está na lista vem antes do Tiro)
static func of(npc: String) -> Array[Dictionary]
static func request(key: String) -> Dictionary
static func story() -> Dictionary
static func current() -> Dictionary              # o seguido; senão a história; senão o primeiro que dá para entregar; senão o primeiro; senão {}
static func follow(key: String) -> void          # só na memória da sessão; "" volta para a história
static func following() -> String
static func target(request: Dictionary, step := -1) -> Dictionary   # destino do Ir do passo (-1 = o da vez)
static func news() -> Dictionary                 # GameState.news_now() com icon (Texture2D) e go completados por Places.unlock_view / primeiro passo do capítulo
static func talk(text: String) -> Array[String]  # fala partida em pedaços
```

Cada pedido: `{key, kind, npc, quest, title, bone, steps: [{index, text, have, need, done, goal}], now, rewards, talk, give, clock}`.
- `key`: `"quest:<id>"`, `"today"`, `"recipe"`, `"challenge"`, `"weekly:<id>"`. `kind`: `"story"`, `"extra"`, `"today"`, `"recipe"`, `"challenge"`, `"weekly"`.
- História = `progress.displayed_main_quest()` (a missão do personagem quando há `shared_with`); os outros passos ativos de linha são `extra`.
- `text` = `label` do objetivo (ou da linha). `now` = primeiro passo pendente. `give` = há `deliver` e está tudo na mão, ou o passo da vez é `week_delivered` e o item está em
  `deliverable_gifts()`.
- `clock` = segundos que faltam (`today`, `recipe`, `challenge`: até a virada das 6h; `weekly`: `routine_seconds_left("weekly")`), 0 sem prazo.
- Ordem na mesma pessoa: história, os que dá para entregar, os outros na ordem do `quests.json`, ingrediente, desafio (só se `week_challenge_open()` e não pago), semanais.
- Hoje já pago some; semanal já ganha some.
- `talk`: corta em frases e junta até 95 letras por pedaço; uma frase maior que isso quebra na vírgula mais perto do meio; nunca corta palavra.
- Teste novo `game/tests/quest_board_test.gd` (suite, área `story`): pessoas, ordem, passos, `current`, `follow`, desafio fechado não aparece, Hoje pago some, novidade com desenho e destino
  para **toda** chave de `news.text` e para os capítulos 1 a 17, e falas partidas (nenhum pedaço com mais de 95 letras e nenhuma palavra cortada, em **todas** as missões).
- `news()`: `{}` sem novidade; `icon` do JSON carregado, senão o de `Places.unlock_view(key)`; `go` do JSON, senão o `target` do `unlock_view`; em `chapter:N` sem `go`, o
  destino do primeiro passo do capítulo N+1 (`Places.quest_target` da missão mostrada).
- Quando só faltam as patinhas (`only_paws_left()`), `current()` devolve o desafio aberto; sem ele, Hoje; sem os dois, a história.

## 8. Robôs e testes

- Helpers: `week_story_route.gd` (`claim`: o passo já está em `claimed_quests`; pega o prêmio se espera; abre a caixinha se houver), `week_session_route.gd`,
  `praca_session_route.gd`, `economy_sim.gd`, `economy_bot.gd`: a cada volta do laço, `take_prizes()` e `open_chapter_box()` (um toque em "história").
- **Teste novo** `game/tests/quest_prizes_test.gd` (registre em `tools/test_areas.json`: suite, áreas `story`, `saves` e onde fizer sentido):
  1. passo da história cumprido: recebido na hora, próximo passo ativo, moedas iguais às de antes, prêmio na lista com ossinho; pegar soma as moedas uma vez; pegar de novo não faz nada;
  2. passo quieto paga na hora e não entra na lista;
  3. história + pedido + Hoje prontos juntos: `take_prizes()` paga os três; `prizes_total` = soma;
  4. par `shared_with`: um prêmio só, com ossinho e o passo principal certo;
  5. missão com `deliver` não completa sozinha; `claim_quest` tira os itens uma vez, completa e paga;
  6. dar a coleira/mordedor/graveto (`deliver_growth`) paga o passo na mesma chamada;
  7. prêmio que não cabe vira presente para guardar, sem erro;
  8. salvar e carregar com lista, caixinha e novidades; carregar duas vezes não duplica;
  9. save sem as chaves novas e com passo pronto: completa ao carregar;
  10. `fresh`: o passo seguinte conta desde que o anterior completou, mesmo sem pegar o prêmio;
  11. fim de capítulo: a caixinha só aparece depois do último ossinho; abrir paga uma vez e põe a novidade; `story_road` antes, durante e depois;
  12. Hoje: três feitas, soma; virou o dia com duas, "Prêmio de ontem!" com a soma das duas; nenhuma feita, nada; feita antes do Ato 2 não paga;
  13. semanal, ingrediente, desafio e medalha: entram com o dono certo; sem prêmio, recibo direto;
  14. novidades: só as da tabela, uma por vez, `dismiss_news` passa para a próxima, as outras viram vistas;
  15. DEV (`dev_complete_main_step`) paga na hora e não deixa nada esperando;
  16. atualizar no meio do dia: com o recibo antigo `week_daily:<civil>:sun`, as três feitas pagam só as outras duas.
- Testes de motor que mudam de expectativa: `keys_test`, `growth_story_test`, `care_story_test`, `no_day_gates_test`, `week_story_test`, `week_routine_test`,
  `week_economy_test`, `economy_sim_test`, `ato1_test`, `yard_unlock_test`, `journey_test`, `chest_test`, `warehouse_test`, `tricks_test`, `leash_training_test`,
  `secret_stew_test`, `friends_club_test`, `fishing_story_test`, `fishing_book_test`, `economy_transactions_test`, `pending_gifts_test`, `saves_test`, `dev_tools_test`,
  `growth_week_test`, `praca_story_test` e `praca_ch12` a `ch17` (as linhas que conferem `auto_claim` e moedas). **Mude a expectativa só quando a regra nova pede**: se o teste
  falhar por outro motivo, é erro do seu código.
- Testes de **tela** que dependem de tocar em Pegar vão falhar até a M1b. Não os conserte nem apague: faça a lista (nome e primeira linha da falha) no relatório.
- Economia: `tools\economy_simulate.ps1 -Until week -Profile regular -Seed 1 -OutRoot build/economy/missoes/m1` (e `muito`). Régua de antes em
  `build/economy/missoes/antes/`: regular vira Dentinhos no **dia 10**, renda banca 127, carroça 683, história 95, outros 342; muito no **dia 6**. O dia não pode mudar;
  a soma por dia pode variar um pouco (o prêmio de Hoje sai junto), nunca mais que 5%.

## 9. O que não fazer

Não mexa em `next_step.gd`, `speaker_strip.gd`, `quest_guide.gd`, `main.gd`, `worlds_screen.gd`, `tasks_screen.gd`, `week_tutorial.gd`, `tutorial_guide.gd`, `lesson_guide.gd` nem em
`week_tutorials.json` (outra sessão está neles). Não apague funções antigas ainda usadas. Sem commit, sem push, sem `git stash`. Não rode `git checkout` em arquivo que você não mudou.
Não mude preços, prêmios nem metas.

## 10. Pronto quando

`quest_prizes_test`, os testes de motor da lista e o nível rápido (`content_test`, `texts_test`, `scripts_check`) passam; as duas medidas de economia batem; o relatório traz a lista dos testes
de tela que ficaram para a M1b. A parte B termina com `quest_board_test` e o nível rápido passando.
