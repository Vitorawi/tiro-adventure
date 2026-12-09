# 01 — Desenho: regras e números

Tudo aqui é conteúdo de JSON (exceto onde diz "código"). Números são proposta e a etapa 11 calibra.
Falas: uma linha, tom de cada personagem (Laís carinhosa, vovó Bloblo prática e engraçada, Nina
animada, Guia desconfiado e bondoso, Feirante falante).

---

## 1. Capítulos

`progression.json → chapters` (lista; posição = número). Os capítulos 12 a 17 são **substituídos**;
os antigos andam para a frente (seção 3).

| Cap. | `name` | `description` | Prêmio do capítulo | `unlocks_text` |
|---|---|---|---|---|
| 12 | A coleira | Ponha a coleira, passeie até a Praça e conheça a Nina. | 20 moedas | A Pipoca quer conhecer o Tiro. |
| 13 | A Pipoca | Acalme o Tiro, brinque com a Pipoca, aprenda Fala e passeie na Rua das flores. | 30 moedas | Tem uma trilha atrás do mirante... |
| 14 | A trilha | Conheça o Fred e o Guia e entre no Bosque pela trilha. | 30 moedas | A vovó tem ideias para essa madeira. |
| 15 | Mãos à obra | Monte a bancada e o armazém, faça o graveto, o caixote e a vara de molinete. | 40 moedas | Tábuas suficientes para um curral! |
| 16 | Leite fresquinho | Monte o curral, pegue leite e faça os primeiros pratos com leite. | 50 moedas | O mirante está esperando. |
| 17 | O mirante | Acalme o Tiro, aprenda Rola, suba ao mirante e veja o Tiro virar Aventureiro. | — (o crescimento premia) | Prado e Caverna esperam pela coragem. |

`chapters[10]` (cap. 11) ganha `rewards.items: {"first_leash": 1}`: a coleira chega com o fim do Dentinhos.

## 2. Passos da história (`quests.json`, `kind: "main"`)

Formato igual aos de hoje (`npc`, `name`, `dialogue`, `goals[{type,key,target,fresh,label}]`,
`rewards`, `go`, `chapter`, `order`, `shared_with`). `go` novo: `{"leash": "<rota>"}` = abrir o
Passear junto dessa rota (E03 cria em `Places.goal_target/run`).

### Capítulo 12 — A coleira

| order | id | npc | name | dialogue | goals | rewards | go |
|---|---|---|---|---|---|---|---|
| 10 | `park_leash` | lais | A primeira coleira | "Ele já tem dentinhos e quer ver o mundo. Trouxe uma coleira só dele!" | `week_delivered first_leash` 1 ("Pôr a coleira no Tiro") | 10 moedas | Mochila → Para o Tiro |
| 20 | `park_first_walk` | lais | Até a Praça | "Vamos juntos até a Praça? Se ele se assustar, segure a guia." | `stat leash_walk:to_park` 1 ("Passear junto até a Praça") | 15 moedas | `{"leash": "to_park"}` |
| 30 | `park_meet_nina` | nina | Uma amiga na Praça | "Oi! Eu sou a Nina. Que filhote lindo! Vem conhecer a Praça." | `stat talk:nina` 1 | 10 moedas | `npc:nina` | 
| 40 | `park_more_walks` | nina | Mais uma volta | "Ele gostou! Mais duas voltinhas e ele vai ficar Curioso." | `stat leash_walk:park_loop` 2 fresh; `courage curious` 6 | 15 moedas | `{"leash": "park_loop"}` |

`park_meet_nina` tem `shared_with: "nina_meet"`.

### Capítulo 13 — A Pipoca

| order | id | npc | name | dialogue | goals | rewards | go |
|---|---|---|---|---|---|---|---|
| 10 | `park_pipoca` | nina | A Pipoca | "Essa é a Pipoca! Ela é agitada, mas é um amor. Se o Tiro tremer, faz carinho." | `stat friend_met:pipoca` 1; `stat calm` 1 fresh | 15 moedas | `{"leash": "park_loop"}` (evento de história `pipoca_meet`) |
| 20 | `park_duo` | nina | Brincar junto | "Os dois querem a mesma bolinha. Joga para eles!" | `stat play_duo:pipoca` 1 | 15 moedas | amigo `pipoca` |
| 30 | `park_talk` | nina | Fala, Tiro! | "Vou ensinar um truque: Fala! Ele late quando você pede." | `stat trick_learned:talk` 1 | 15 moedas | `place:training` |
| 40 | `park_flowers` | nina | Rua das flores | "Aqui do lado tem uma rua cheia de flores. Vamos?" | `stat route:flower_street` 1; `courage little_brave` 16 | 20 moedas | `{"leash": "flower_street"}` |

`shared_with`: `park_pipoca → nina_pipoca`, `park_talk → nina_trick`, `park_flowers → nina_routes`.

### Capítulo 14 — A trilha

| order | id | npc | name | dialogue | goals | rewards | go |
|---|---|---|---|---|---|---|---|
| 10 | `trail_fred` | nina | O cachorro velho | "Aquele beagle de orelhão é o Fred. Ele conhece todos os cheiros da Praça." | `stat friend_met:fred` 1 | 15 moedas | amigo `fred` |
| 20 | `trail_guide` | guide | A placa | "Um filhote na trilha? Só até o Bosque, e com a Laís do lado." | `stat talk:guide` 1 | 15 moedas | `npc:guide` (na Praça) |
| 30 | `trail_walk` | lais | Até o Bosque | "A trilha começa atrás do mirante. Segura firme, tem galho estalando!" | `stat leash_walk:forest_trail` 1 | 20 moedas | `{"leash": "forest_trail"}` |
| 40 | `trail_wood` | guide | Madeira | "Madeira boa fica caída no chão do Bosque. Vamos juntar?" | `stat activity:lane` 1 | 15 moedas | `place:trees` (Natureza) |
| 50 | `trail_pebbles` | guide | Pedrinhas | "No riacho tem pedrinhas lisinhas. Sua avó vai gostar." | `stat activity:pebbles` 1; `courage valiant` 30 | 20 moedas | `place:trees` |

`shared_with`: `trail_guide → guide_meet`, `trail_wood → guide_wood`, `trail_pebbles → guide_pebbles` (nova, linha `guide`, ordem 21).

### Capítulo 15 — Mãos à obra

| order | id | npc | name | dialogue | goals | rewards | go |
|---|---|---|---|---|---|---|---|
| 10 | `main_4_bench` | bloblo | A bancada | "Quanta madeira! Com uma bancada eu faço tábua, tijolo e um mundo de coisas." | `owned workbench` | 20 moedas | `buy:workbench` |
| 20 | `build_planks` | bloblo | Tábuas | "Três madeiras viram uma tábua. Faz seis para a gente começar." | `stat produce:plank` 6 fresh | 15 moedas | estação `workbench` |
| 30 | `main_4_materials` | bloblo | O armazém | "Tanto material precisa de casa: vamos levantar um armazém." | `owned warehouse` | 15 moedas | `buy:warehouse` |
| 40 | `build_chew` | lais | Um graveto só dele | "Ele rói tudo! Que tal um graveto de mastigar feito em casa?" | `stat produce:stick_chew` 1; `week_delivered stick_chew` 1 | 15 moedas | estação `workbench` |
| 50 | `cart_crate` | merchant | Um caixote para a feira | "Carroça sem caixote não anda! Me faz um? Pago bem." | `stat produce:crate` 1; `stat cart_item:crate` 1 | 10 moedas | estação `workbench` |
| 60 | `build_reel_rod` | bloblo | Uma vara melhor | "Com tábua, graveto e linha nova eu faço uma vara que pega peixe grande." | `stat rod:reel_rod` 1 | 20 moedas | estação `workbench` |
| 70 | `park_mel` | nina | A Mel | "Essa é a Mel. Vive cheirando flor... e adora um passeio calmo." | `stat friend_met:mel` 1 | 15 moedas | `{"leash": "sunset_walk"}` |

`shared_with`: `build_reel_rod → merchant_fishing` (a linha `angling` passa a ser da vovó; ver seção 13).
Os ids `main_4_bench` e `main_4_materials` já existem: mude `npc`, `chapter`, `order`, `dialogue` e a ordem (bancada antes do armazém).

### Capítulo 16 — Leite fresquinho

| order | id | npc | name | dialogue | goals | rewards | go |
|---|---|---|---|---|---|---|---|
| 10 | `farm_cow_barn` | bloblo | O curral | "As tábuas deram! Agora dá para montar o curral." | `owned cow_barn` | 20 moedas | `buy:cow_barn` |
| 20 | `farm_first_cow` | bloblo | A primeira vaca | "Curral sem vaca é só cercado. Vamos escolher a primeira?" | `stat buy_animal:cow_barn` 1 | 15 moedas | loja de animais do curral |
| 30 | `farm_milk` | bloblo | Trigo e leite | "Ela come trigo e dá leite. Planta trigo e dá de comer para ela." | `stat harvest:wheat` 1; `stat produce:milk` 1 | 15 moedas | `crop:wheat` |
| 40 | `farm_milk_porridge` | bloblo | Mingau com leite | "Mingau de aveia com leite e banana, receita da minha avó. Quentinho!" | `stat cook_named:mingau_aveia_leite` 1; `stat feed_named:mingau_aveia_leite` 1 | 20 moedas | fogão |
| 50 | `lais_fish_stew` | lais | Ensopado de peixe | "Peixe grande pede prato de gente grande: ensopado com cenoura e batata!" | `stat produce:fish_stew` 1 fresh; `stat feed:fish_stew` 1 fresh | 20 moedas | fogão |
| 60 | `park_bolota` | nina | O Bolota | "O Bolota é medroso igual ao Tiro... e louco por picolé de banana com leite." | `stat friend_met:bolota` 1; `stat friend_gift:bolota` 1; `courage fearless` 48 | 20 moedas | amigo `bolota` |

`lais_fish_stew` já existe (cap. 14 antigo): só muda `chapter`, `order`, `dialogue`.

### Capítulo 17 — O mirante

| order | id | npc | name | dialogue | goals | rewards | go |
|---|---|---|---|---|---|---|---|
| 10 | `lookout_scare` | lais | O susto | "Uma bicicleta passou voando e ele fugiu. Vem, vamos acalmar ele." | `stat calm` 1 fresh | 15 moedas | `{"leash": "sunset_walk"}` (evento de história `bike`) |
| 20 | `lookout_roll` | nina | Rola, Tiro! | "Ele está tão corajoso que já pode aprender o Rola!" | `stat trick_learned:roll` 1 | 15 moedas | `place:training` |
| 30 | `lookout_walk` | lais | O mirante | "Lá de cima dá para ver a mata inteira. Vamos subir juntos?" | `stat leash_walk:park_lookout` 1; `courage adventurer` 70 | 20 moedas | `{"leash": "park_lookout"}` |
| 40 | `growth_6_explorer` | lais | Aventureiro | "Olha só quem perdeu o medo do mundo!" | `growth explorer` | — | painel de crescimento |

`shared_with`: `lookout_roll → nina_roll`. `growth_6_explorer` já existe: muda `chapter` 14 → 17, `order` 40.

Total: 30 passos (4 + 4 + 5 + 7 + 6 + 4).

## 3. Capítulos antigos (ponte provisória)

Regra: **cap. antigo N ≥ 15 → N + 5**. Os do 12, 13 e 14 antigos se espalham assim:

| Antigo | Passo | Vai para |
|---|---|---|
| 12 | `lais_village`, `first_sale`, `main_2_order` | **18** "A Vila" (ordem 10/20/30), Vila abre no 18 |
| 12 | `main_4_nina_chest` | sai da história; `bloblo_chest` segue na linha `nina` (opcional) |
| 13 | `lais_forest` | **sai** (substituído por `trail_walk`) |
| 13 | `main_4_materials`, `main_4_bench` | 15 (acima) |
| 14 | `main_5_pickaxe`, `stone_path`, `main_5_cooking`, `main_5_bricks`, `explorer_6_eggs` | **19** "Uma produção de verdade" (mesmas ordens) |
| 14 | `lais_fish_stew` | 16 (acima) |
| 14 | `growth_6_explorer` | 17 (acima) |
| 15 | `market_day`, `main_6_commerce`, `own_business` | 20 |
| 16 | `main_7_orchard`, `deep_earth`, `main_7_greenhouse`, `young_8_shampoo` | 21 |
| 17 | `main_8_fiber`, `main_8_building`, `atelier_open`, `young_9_milk`, `lais_shiny_coat`, `growth_9_young` | 22 |
| 18–20 | `community_*`, `growth_12_adult` | 23–25 |

Capítulos na lista de `progression.json → chapters`: 18 "A Vila" (novo: "Conheça a Vila, venda ao Feirante e atenda encomendas.", 40 moedas), 19 = antigo 14, 20 = antigo 15, 21 = antigo 16, 22 = antigo 17, 23–25 = antigos 18–20. `final_chapter` igual.
`growth.json`: `explorer.chapter` 17, `young.chapter` 22, `adult.chapter` 25.

Requisitos com `"chapter": N` nos JSON (`config.json`, `crops.json`, `finds.json`, `npcs.json`,
`recipes.json`, `worlds.json`, `progression.json`, `quests.json` das linhas): o que é da **Vila,
moinho, queijaria, ateliê, comércio** → 18 (ou mais, se o conteúdo for de capítulo antigo ≥ 15:
aplique +5); o que é **desta fase** segue o desenho (trigo e leite 16, Bosque pela trilha, Prado e
Caverna pela coragem). A E00 escreve a tabela completa no registro.

## 4. Mundos e lugares (`worlds.json`)

| Mundo | `requirements` hoje | Novo |
|---|---|---|
| `park` | `{quests:[main_2_order], growth: teething}` | `{"stats": {"leash_walk:to_park": 1}}`; `map_locked_hint`: "Passeie com a Laís até lá" |
| `village` | `{growth: teething}` | `{"chapter": 18}`; hint: "Depois que o Tiro virar Aventureiro" |
| `nature` | `{chapter: 13, growth: teething}` | `{"stats": {"leash_walk:forest_trail": 1}}`; hint: "Pela trilha atrás do mirante da Praça"; `npcs: ["guide"]` |

Lugares:

- `park.places.trail` (novo): "Entrada da trilha", ícone `item_wood`, `panel: "travel:nature"`, requisitos iguais aos do mundo `nature`. Objeto/zona no `rooms/park.json` (E05).
- `park.places.walk`: continua o painel Passeios.
- `park.places.petshop`: requisito `{"quests": ["park_flowers"]}` (depois do cap. 13, opcional).
- `park.places.friends` / `training` / `community`: requisito `{"quests": ["park_pipoca"]}` (o treino precisa existir no passo `park_talk`).
- `nature.places.village` (travel:village) → vira `park` ("Voltar para a Praça", `travel:park`).
- `village.places.gate` → sai (a Natureza não se abre mais pela Vila).
- NPC `guide`: entra também na Praça (`worlds.json → park.npcs` + ponto `npc_guide` no `rooms/park.json`, ao lado da trilha). Se o motor não aceitar um NPC em dois mundos, a placa `park_trail` abre `npc:guide` (E05 decide e registra).

## 5. Coragem (`data/courage.json`)

Número que **só sobe**. Guardado como contador `courage` (`progress.stats`), lido por `GameState.courage()`.

```json
{
  "schema": 1,
  "levels": [
    {"id": "shy",          "name": "Medroso",      "points": 0},
    {"id": "curious",      "name": "Curioso",      "points": 6},
    {"id": "little_brave", "name": "Corajosinho",  "points": 16},
    {"id": "valiant",      "name": "Valente",      "points": 30},
    {"id": "fearless",     "name": "Destemido",    "points": 48},
    {"id": "adventurer",   "name": "Aventureiro",  "points": 70}
  ],
  "beyond": [
    {"points": 90,  "text": "Prado"},
    {"points": 110, "text": "Caverna (com a lanterna)"}
  ],
  "sources": {
    "leash_walk": 3,
    "scare_held": 1,
    "scare_calmed": 1,
    "scare_cap": 2,
    "story_calm": 2,
    "free_walk": 1,
    "route_first": 3,
    "friend_first": 3,
    "trick_learned": 2
  },
  "level_moment": "brave",
  "level_notice": "O Tiro está {name}!"
}
```

| Fonte | Pontos | Quando conta |
|---|---|---|
| Passear junto (o 1º do período: manhã, tarde, noite) | 3 + sustos (segurou +1, acalmou +1, teto +2) | `leash_walk_finish` |
| Passear junto seguinte no mesmo período | 0 | só achados |
| Deixar passear (volta) | 1 | `return_due_walk` |
| Caminho novo pela 1ª vez (qualquer jeito) | 3 | 1ª vez de `route:<rota>` |
| Amigo novo (1º encontro) | 3 | 1ª vez de `friend_met:<id>` |
| Susto da história (Pipoca, bicicleta) | 2 fixo | evento de história no plano do passeio |
| Truque novo | 2 | `learn_trick` e 1ª conclusão de uma Aula (se fase ≥ `teething`) |

- O período é o mesmo dos desejos (manhã/tarde/noite; madrugada conta como noite). `ParkState.courage_period` guarda a chave do último período que pagou coragem cheia.
- Cada degrau novo: `_gain_moment("brave", "courage_level", false)` (1 momento de Coragem), contador `courage_level:<n>`, `Events.courage_level_up(n)` → aviso dourado `level_notice`. **Sem tela cheia**; só o degrau 5 tem cerimônia, a do Aventureiro (que já existe).
- `ParkState.level_seen` evita anunciar o mesmo degrau duas vezes.
- Requisitos novos: `{"courage": 90}` (pontos), `{"courage_level": 2}` (degrau). Objetivo de missão `{"type": "courage", "key": "<id do degrau>", "target": <pontos>}`: valor = `courage()`, Ir → painel Passeios na Praça, `TaskHelp.describe("courage", id)` explica "Passeie junto (uma vez por período), conheça caminhos e amigos".

## 6. Passear junto (`data/leash.json` + `walks.json → leash`)

Minijogo de lado, ~50 s. O Tiro vai na frente puxando a guia; a Laís vem atrás.

### Controles e regras

| Elemento | Regra |
|---|---|
| Guia | Dedo encostado em qualquer lugar = guia curta (ritmo desce); solto = guia longa (ritmo sobe) |
| Ritmo | Medidor 0–1. Sobe `rise` por segundo solto, desce `fall` por segundo segurando. Verde entre `green[0]` e `green[1]` |
| Puxão | Acima de `green[1]` por `pull_after` s: ele dá uma arrancada (pulinho, sem perder nada) e o ritmo volta a 0,6 |
| Emburrado | Abaixo de `green[0]` por `sulk_after` s: ele senta e só levanta quando você solta |
| Cheiro | Brilho no chão. Se o Tiro passa com ritmo ≥ `sniff_min` (guia solta), para `sniff_seconds` s e fareja: 1 achado da tabela da rota ou, na 1ª vez do dia, 1 momento de Coragem (via fonte de momento já existente) |
| Susto | "!" aparece `warn_seconds` antes. Dedo encostado na hora = **segurou** (+1, "Calma, Tiro"). Senão ele **foge**: corre para trás da Laís e trava; um anel aparece nele; segurar o dedo **sobre o Tiro** `calm_seconds` s (corações sobem) = **acalmou** (+1) e o passeio segue |
| Amigo | Se a rota tem amigo e ele está liberado, aparece em ~60% do caminho. Ritmo verde ao passar = cumprimentam (pulinho, `friend_greet:<id>`, 1º encontro = `friend_met:<id>`). Tocar no amigo também cumprimenta |
| Fim | Chega ao fim do caminho. Mostra o resultado (volta do passeio) |

Errar não tira nada: passeio ruim ainda dá **1 patinha** e a coragem base (se for o 1º do período).

### Patinhas

`1 + (verde ≥ green_ratio_for_paw) + (cheirou ≥ metade dos cheiros e não deixou fugir nenhum susto sem acalmar)`. Máximo 3. Melhor por rota em `ParkState.leash_best[rota]` (mostrado no painel).

### `data/leash.json`

```json
{
  "schema": 1,
  "duration": 50,
  "min_seconds": 25,
  "energy": 8,
  "rhythm": {"start": 0.5, "rise": 0.22, "fall": 0.38, "green": [0.3, 0.72], "pull_after": 2.0, "sulk_after": 2.5, "green_ratio_for_paw": 0.6},
  "sniff_min": 0.5, "sniff_seconds": 1.2,
  "warn_seconds": 1.0, "calm_seconds": 1.2,
  "friend_at": 0.6,
  "scares": {
    "pigeons":  {"name": "Pombos"},
    "sprinkler":{"name": "Regador"},
    "branch":   {"name": "Galho que estala"},
    "bike":     {"name": "Bicicleta"},
    "cat":      {"name": "Gato no muro"}
  },
  "story_events": {
    "pipoca_meet": {"quest": "park_pipoca", "friend": "pipoca", "scare": "friend_jump", "at": 0.35, "courage": 2, "forced_calm": true},
    "bike":        {"quest": "lookout_scare", "scare": "bike", "at": 0.45, "courage": 2, "forced_calm": true}
  },
  "tutorial": {"route": "to_park", "can_fail": false, "steps": ["hold", "release", "scent", "scare", "end"]},
  "buddies": {
    "pipoca": {"effect": "more_scents", "value": 1},
    "fred":   {"effect": "early_scents", "value": 0.15},
    "mel":    {"effect": "double_scent_finds", "value": 2},
    "bolota": {"effect": "longer_warn", "value": 0.6}
  },
  "buddy_hearts": 1,
  "buddy_level": 4
}
```

`forced_calm`: no evento de história o susto sempre faz o Tiro fugir (para o jogador aprender a acalmar), e acalmar vale os 2 pontos da história.

### Bloco por caminho (`walks.json → walks.<id>.leash`)

```json
"leash": {"scents": 4, "scares": ["pigeons"], "scare_count": 1, "friend": "pipoca",
          "bg": "park_loop", "finds": [["stick", 3], ["ribbon", 1], ["feather", 1]], "end_world": ""}
```

`finds` = pesos para `Loot.pick_weighted`. `end_world` = mundo onde o passeio termina (`"nature"` na
Trilha do Bosque, `"park"` no `to_park`; vazio = fica onde está).

### Plano da rodada (código, determinístico)

`start_leash_walk(rota)` gasta a energia e devolve `{id, route, seed, duration, events: [{t, kind, id?}], story}`
gerado por `Loot` com a semente: cheiros espalhados entre 0,12 e 0,9; sustos entre 0,25 e 0,8 (sem
cair a menos de 0,08 de um cheiro); amigo em `friend_at`; evento de história no `at` dele. O plano
fica em `ParkState.leash_open` (uma rodada por vez).

`leash_walk_finish(id, report)` com `report = {elapsed, green_ratio, sniffed: [índices], held: [índices], calmed: [índices], greeted: [ids]}`:
valida (id igual ao aberto; `elapsed ≥ min_seconds`; índices existem no plano e são do tipo certo;
cada susto em no máximo uma lista; `greeted` ⊂ amigos do plano; `green_ratio` entre 0 e 1), calcula
patinhas, coragem, achados (1 por cheiro, Mel dobra), aplica com `_grant_automatic("leash:<id>", ...)`
(o que não couber vira "Presentes para guardar"), conta tudo, limpa `leash_open`, emite
`Events.leash_walk_finished(result)` e devolve `result = {route, paws, best, courage, courage_before, items, met: [ids], first_route, level_up, end_world}`.
Relatório inválido → `{error: "..."}` e nada muda. `cancel_leash_walk(id)` devolve a energia.

Contadores: `leash_walk`, `leash_walk:<rota>`, `leash_paws` (+patinhas), `leash_scare_held` (+segurados), `calm` (+acalmados), `route:<rota>` (+1; 1ª vez → `routes` +1 e coragem `route_first`), `walk` **também** (para linhas antigas que contam passeios).

## 7. Caminhos

| id | Nome | Requisito (`requirements`) | Por tempo (`seconds`) | Susto | Amigo | Achados | `end_world` |
|---|---|---|---|---|---|---|---|
| `to_park` (novo, só Junto, `hidden_list`) | Até a Praça | passo `park_first_walk` ativo ou concluído | — | pombos | — | graveto | `park` |
| `park_loop` | Volta na praça | `{"quests": ["park_first_walk"]}` | 120 | pombos | pipoca | graveto, fita, pena | — |
| `flower_street` | Rua das flores | `{"courage_level": 1}` | 300 | regador | mel | fita, flor | — |
| `forest_trail` (novo) | Trilha do Bosque | `{"courage_level": 2, "quests": ["trail_guide"]}` | 600 | galho | fred | madeira, pedrinha | `nature` |
| `sunset_walk` | Pôr do sol | `{"courage_level": 3}`, **sem horário** | 900 | bicicleta | bolota | pena | — |
| `park_lookout` (novo) | Mirante da Praça | `{"courage_level": 4}` | 1200 | gato | (a turma: o amigo-parceiro escolhido) | pedrinha brilhante | — |
| `creek_walk` | Beira do riacho → caminho do **Prado** | `{"growth": "explorer", "courage": 90}` | igual | — | — | igual | — |
| `village_fair` | Feirinha da Vila | `{"chapter": 18}` | igual | — | — | igual | — |
| `bird_clearing`, `hill_view` | iguais | iguais | iguais | | | | |

Deixar passear (por tempo) continua igual, com estas mudanças: `park_loop` deixa de pedir
`nina_meet`; `flower_street` deixa de pedir "3 passeios"; o Pôr do sol perde `hours`; a volta dá
`free_walk` de coragem e conta `route:<rota>`. A foto do pôr do sol (`album.json`) mantém o horário.

`sunset_walk` termina o Passear junto também com evento de história `bike` quando `lookout_scare` está ativa.

## 8. Amigos (`friends.json`)

| id | `requirements` novo | `likes` | Aparece |
|---|---|---|---|
| `pipoca` | `{"courage_level": 1}` (`always: true` mantido) | `carrot_snack` | Volta na praça; sempre na Praça |
| `fred` | `{"courage_level": 2}` | `sweet_potato_chips` | Trilha do Bosque; visitante |
| `mel` | `{"courage_level": 3}` | `"dish:biscoito:aveia+leite"` (E07) | Rua das flores; visitante |
| `bolota` | `{"courage_level": 3, "quests": ["farm_milk_porridge"]}` | `"dish:petisco:banana+leite"` (E07) | Pôr do sol; visitante |

- Os passos `park_pipoca`, `trail_fred`, `park_mel`, `park_bolota` **forçam** o amigo do passo como visitante da janela atual enquanto o passo está ativo (para o "Ir" sempre achar o amigo).
- **Encontro:** `greet_friend(id)` conta `friend_greet:<id>` e, na 1ª vez, `friend_met:<id>` + coragem `friend_first` + `Events.friend_met`. Vale no passeio (cumprimento) **ou** ao tocar no amigo na Praça (abrir a bandeja). Cumprimentar **não dá coração**: corações seguem só pelo petisco (correção do doc).
- `likes` aceita item **ou** chave de prato `dish:<tipo>:<ingredientes>` (ingredientes do motor, ordem do motor). `give_friend` usa o prato do inventário que bate com a chave (melhor estrela primeiro). Contador `friend_gift:<id>` igual.
- **Bolinha a dois** (`play_duo`): Bolinha do quintal com o amigo correndo junto. Regras em `growth.json → week_play.ball` + bloco `duo` novo: o amigo pega ~1 em cada 3 arremessos que caem longe (`friend_catch`), o Tiro pega o resto; pontos normais do Tiro. 1 por amigo por janela de 3 h; dá 1 momento de Esperteza na 1ª do dia; conta `play_duo`, `play_duo:<id>`. Botão `PlayDuo_<id>` na bandeja do amigo.
- **Passeio em dupla** (degrau 4, `buddy_level`): no painel Passeios, um amigo com ≥ 1 coração pode ir junto; efeito em `leash.json → buddies` vale a rodada toda; o amigo aparece andando ao lado.

## 9. Natureza

- **`auto_grant`** (código genérico, E05): `progression.json → upgrades.<id>.auto_grant: {requisitos}`.
  `GameState._sync_auto_grants()` concede (sem cobrar) toda construção cujo `auto_grant` vale e que
  ainda não é sua, via o mesmo `_grant_upgrade` do pomar. Roda no tick de 1 s e ao carregar. A
  compra manual dessas construções some (`buy_upgrade_error` → "Abre sozinho: <auto_hint>").
- `forest_open.auto_grant`: `{"stats": {"leash_walk:forest_trail": 1}}`, `auto_hint`: "Passeie pela Trilha do Bosque".
- `meadow_open.auto_grant`: `{"growth": "explorer", "courage": 90}`, `auto_hint`: "Coragem 90 depois do Aventureiro".
- `cave_open.auto_grant`: `{"growth": "explorer", "courage": 110, "items": {"lantern": 1}}` (ter a lanterna; não consome), `auto_hint`: "Coragem 110 e uma lanterna".
- Atividade `pebbles`: `place` `creek` → `walk` (Bosque), requisito `{"owned": ["forest_open"]}`, `nature_sites.trees.resources` ganha `stone`. Marcador do riacho no `rooms/nature.json` passa a ficar na área do Bosque (o riacho já atravessa o Bosque no mapa: confira e mova o `route_markers` se preciso).
- Atividades com `"chapter": 13` passam a pedir só o `owned` da área.
- Linha `guide`: `guide_meet` requisito `{"quests": ["trail_fred"]}`; nova `guide_pebbles` (ordem 21, `activity:pebbles`, 1 parafuso); `guide_open_cave` ganha `go` para a lanterna; o resto igual, cada passo esperando sua área.

## 10. Construções e itens

`progression.json → upgrades`:

| id | Custo | `requirements` novo |
|---|---|---|
| `workbench` | 160 + madeira 6 (igual) | `{"quests": ["trail_pebbles"]}` |
| `warehouse` | 40 + madeira 4 + pedra 2 (igual) | `{"quests": ["main_4_bench"]}` |
| `cow_barn` | 420 + tábua 6 (igual) | `{"quests": ["cart_crate"], "owned": ["chicken_coop"]}` (sai `growth` e `produced egg`) |
| `mill` | igual | `{"chapter": 18, "owned": ["chicken_coop"]}` |
| `dairy` | igual | `{"chapter": 18, "owned": ["cow_barn"]}` |
| `petshop` | igual | `{"quests": ["park_flowers"]}` |
| `forest_open`, `meadow_open`, `cave_open` | custo vira 0 | `auto_grant` (seção 9) |

`crops.json → wheat.requirements`: `{"quests": ["farm_first_cow"], "owned": ["farm"]}`.
`recipes.json → milk.requirements`: `{"owned": ["cow_barn"]}`.

Itens novos (`items.json`, ícones provisórios até a E10):

| id | name | category | storage | sell_price | Nota |
|---|---|---|---|---|---|
| `first_leash` | Coleira | keepsake | — | — | "A primeira coleira do Tiro." |
| `fishing_line` | Carretel de linha | material | warehouse | 20 | comprado na banca da vovó |
| `crate` | Caixote de feira | product | warehouse | 30 | pedido de madeira |
| `stool` | Banquinho | product | warehouse | 28 | pedido de madeira |
| `birdhouse` | Casinha de passarinho | product | warehouse | 40 | pedido de madeira |
| `garden_fence` | Cerquinha de jardim | product | warehouse | 55 | pedido de madeira |
| `lantern` | Lanterna | keepsake | — | — | abre a Caverna (não consome) |

Receitas da bancada (`recipes.json`, `station: "workbench"`):

| id | inputs | saída | segundos | requisitos |
|---|---|---|---|---|
| `crate` | tábua 3 | crate 1 | 600 | `{"quests": ["main_4_materials"]}` |
| `stool` | tábua 2, graveto 2 | stool 1 | 480 | `{"quests": ["cart_crate"]}` |
| `birdhouse` | tábua 2, graveto 2, tijolo 1 | birdhouse 1 | 900 | `{"quests": ["farm_cow_barn"]}` |
| `garden_fence` | tábua 4, tijolo 2 | garden_fence 1 | 1200 | `{"quests": ["farm_cow_barn"]}` |
| `reel_rod` | tábua 2, graveto 4, carretel 1 | `output_rod: reel_rod` | 900 | `{"quests": ["cart_crate"], "fishing_level": 3}` |
| `lantern` | tábua 1, tijolo 2, pedrinha brilhante 1 | lantern 1 | 600 | `{"growth": "explorer"}` |

`plank`, `brick`, `cut_sticks`, `stick_chew` ficam iguais. Se a E06 medir que o jogador ainda não tem Pesca nível 3 no cap. 15, baixe `fishing_level` para 2 e registre.

Banca da vovó (`shop_items`): `fishing_line_pack` (`items {fishing_line: 1}`, preço 60, `requirements {"quests": ["cart_crate"]}`, `max` 1 por dia). `reel_rod_pack` do Feirante: requisito passa a `{"chapter": 18}` (fica para a Vila; quem já fez a vara não precisa).

## 11. Carroça: pedidos de itens

`cart_catalog.<id>` aceita `items: {item: qtd}` no lugar de `dishes` e `"kind": "wood"`.
`cart_order_ids()` passa a devolver 2 comuns + 1 especial (pratos, como hoje) **+ 1 de madeira** por
dia quando houver algum `wood` liberado (mesma semente do dia). Estrelas não se aplicam a itens; a
gorjeta do truque vale igual. Entregar conta `cart_item`, `cart_item:<item>` e `cart_wood`.

| id | name | items | coins | special | requisitos |
|---|---|---|---|---|---|
| `cart_wood_sticks` | Feixe de gravetos | graveto 6 | 50 | não | `{"quests": ["main_4_bench"]}` |
| `cart_wood_crate` | Caixote de feira | caixote 1 | 90 | não | `{"quests": ["cart_crate"]}` |
| `cart_wood_stool` | Banquinho | banquinho 1 | 80 | não | `{"quests": ["cart_crate"]}` |
| `cart_wood_birdhouse` | Casinha de passarinho | casinha 1 | 120 | não | `{"quests": ["farm_cow_barn"]}` |
| `cart_wood_fence` | Cerquinha de jardim | cerquinha 1 | 160 | sim | `{"quests": ["farm_cow_barn"]}` |

Pedidos de prato novos (`dishes` como hoje; `with` aceita os ingredientes novos):

| id | name | dishes | coins | special | requisitos |
|---|---|---|---|---|---|
| `cart_big_fish_soup` | Sopinha de peixe grande | sopinha com `peixe_grande` ×1 | 70 | não | `{"rod": "reel_rod"}` |
| `cart_fish_cakes` | Bolinhos para a estrada | biscoito com `peixe_grande` ×2 | 110 | não | `{"rod": "reel_rod"}` |
| `cart_special_stew` | Ensopado da lagoa | sopinha com `peixe_grande` ×2 | 150 | sim | `{"quests": ["lais_fish_stew"]}` |
| `cart_milk_porridge` | Mingau cremoso de leite | mingau com `leite` ×1 | 80 | não | `{"quests": ["farm_milk"]}` |
| `cart_milk_treats` | Petiscos cremosos | petisco com `leite` ×2 | 90 | não | `{"quests": ["farm_milk"]}` |

O "Ensopado de peixe" (receitas `fish_stew_carp/pacu/tambaqui`, `dish_type: sopinha`) conta como sopinha com peixe grande.

## 12. Vara de molinete e peixes

- Conseguida na bancada (seção 10). `give_rod("reel_rod")` ao recolher (mesmo caminho da `angler_rod`).
- `fishing.json` não muda: molinete pega carpa (14), pacu (16), tambaqui (20) com massa de milho; baú da lagoa igual.
- Linha `angling`: `merchant_fishing` → `npc: bloblo`, name "Uma vara melhor", requisito `{"quests": ["cart_crate"]}`, mesmo objetivo `rod:reel_rod` (é o alvo do `shared_with` de `build_reel_rod`). `bloblo_carp` igual (1ª carpa).

## 13. Motor de pratos (`dishes.json`)

### Ingredientes novos

```json
"categories": { ..., "laticinio": "Laticínio" },
"ingredients": {
  "peixe_grande": {"name": "Peixe grande", "items": ["fish_carp", "fish_pacu", "fish_tambaqui"],
    "category": "proteina", "taste": "cheiroso_de_mar", "n": {"forca": 2, "brilho": 3, "foco": 0, "animo": 0},
    "opens": 15, "source": "Lagoa (vara de molinete)", "sell": 16, "key_note": "Conta como prato com peixe", "key_group": "peixe"},
  "leite": {"name": "Leite", "items": ["milk"], "category": "laticinio", "taste": "cremoso",
    "n": {"forca": 2, "brilho": 1, "foco": 0, "animo": 1},
    "opens": 16, "source": "Curral", "sell": 12, "key_note": "Conta como prato com leite", "max_per_dish": 1}
}
```

- O sabor `cremoso` já existe em `tastes`; os ingredientes novos são o 14º (`leite`) e o 15º (`peixe_grande`).
- `key_group`: prato com peixe grande também conta como "prato com peixe" (requisito `dish_key peixe`, pedidos `with: peixe`, missão `lais_fish_mash`). Código em `DishRules`.
- `max_per_dish`: `DishRules.evaluate` bloqueia 2+ leites (estado `blocked`, nota "Só um leite por prato").
- `opens` usa o capítulo (`content_day()`), como os outros.

### Tipos que aceitam

| Tipo | Muda |
|---|---|
| papinha | `allow` + `{"ingredient": "leite"}` |
| mingau | `allow` + `{"ingredient": "leite"}` (a `need` grão + fruta continua) |
| sopinha | nada (sem leite em sopa; peixe grande entra por `proteina`) |
| biscoito, petisco | nada (`any`) |

### Duplas novas

| id | name | a | b | bonus |
|---|---|---|---|---|
| `cremoso_banana` | Cremoso de banana | banana | leite | animo +1 |
| `forte_da_lagoa` | Forte da lagoa | peixe_grande | batata | forca +1 |
| `cafe_da_roca` | Café da roça | aveia | leite | foco +1 |

### Pratos com nome (`named`)

| id | name | type | ingredients | `taught` | Origem |
|---|---|---|---|---|---|
| `mingau_aveia_leite` | Mingau de aveia com leite | mingau | aveia, leite, banana | 16 | vovó ensina (passo `farm_milk_porridge`) |
| `papinha_cremosa` | Papinha cremosa | papinha | batata, leite, abobora | — | Inventar |
| `arroz_doce` | Arroz-doce do Tiro | mingau | arroz, leite, maca | — | página do Livro de receitas |
| `biscoito_leite` | Biscoitinho de leite | biscoito | aveia, leite | — | a Mel ensina (1º petisco que ela ganha) |
| `picole_banana_leite` | Picolé de banana com leite | petisco | banana, leite | 16 | o Bolota pede (passo `park_bolota`) |
| `sopinha_peixe_grande` | Sopinha de peixe grande | sopinha | peixe_grande, batata_doce, cenoura | — | Inventar |
| `bolinho_peixe` | Bolinho de peixe | biscoito | peixe_grande, aveia | — | página do Livro de receitas |
| `papinha_do_lago` | Papinha do lago | papinha | peixe_grande, abobora | — | Inventar |

Ids dos ingredientes conforme `dishes.json` de hoje (confira `maca`, `batata_doce`, `abobora`, `arroz`, `aveia`, `banana`, `batata`, `cenoura`).
Contadores novos (código, ao cozinhar/dar um prato com nome): `cook_named:<id>`, `feed_named:<id>`,
`cook_with:<ingrediente>`, `feed_with:<ingrediente>`.

### Livro de receitas (`recipe_book.json`)

Duas páginas novas, abertas por capítulo: "Da lagoa funda" (cap. 15: `bolinho_peixe`, `sopinha_peixe_grande`, `papinha_do_lago`) e "Do curral" (cap. 16: `arroz_doce`, `papinha_cremosa`, `mingau_aveia_leite`). Pistas em uma linha ("Peixe grande e aveia viram um biscoito forte").

## 14. Curral e leite

- Curral chega **vazio** (regra das criações): a 1ª vaca é o passo `farm_first_cow` (preço `animal_prices` do curral, 80).
- Vaca come trigo 2 → leite 2 em 1800 s (igual). Cada vaca é um espaço próprio (já é assim).
- Rotina diária `milk` (se existir modelo de ovos, copie: "Pegue 2 leites", só com vaca).

## 15. Para crescer: Dentinhos → Aventureiro (`growth.json → phases.explorer.requirements`)

| id | type | detalhe | label | grupo na UI |
|---|---|---|---|---|
| `courage` | `courage` (novo) | degrau `adventurer` (70) | Coragem | Passeios |
| `leash_walks` | `stat` | `leash_walk` 8 | Passear junto | Passeios |
| `routes` | `stat` | `routes` 4 | Caminhos diferentes | Passeios |
| `friends` | `friends` (novo) | 3 amigos com ≥ 1 coração | Amigos | Passeios |
| `tricks` | `stat` | `trick_learned:talk` 1 e `trick_learned:roll` 1 (dois requisitos ou `stats` múltiplo; escolha o que o motor já aceitar) | Fala e Rola | Truques |
| `care_smart` | `moments` | smart 3 (igual) | Brincadeiras e descobertas | Cuidados |
| `meals` | `feed` | `growth_kibble` 3, `body_level` 4 (igual) | Ração de crescimento | Comida |
| `milk_meal` | `dish_key` | grupo `leite` 1 | Prato com leite | Comida |
| `fish_meal` | `feed` | `fish_stew` 1 | Ensopado de peixe | Comida |
| `days` | `days` | `well_fed_day` 5 **na fase** | Dias bem alimentados | Comida |
| `key` | `deliver` | `stick_chew` 1 (igual) | Graveto de mastigar | Presentes |

Sai `pillars` (brave 4): os degraus já dão momentos de Coragem. `chapter` 17. `unlocks_text`:
`["Prado e Caverna pela coragem · Passeio em dupla"]`. `rewards.coins` 100 (igual).

## 16. Tutoriais (`week_tutorials.json`)

Lições novas, presas a passos (`quest`/`after_quest`), no molde das que existem:

| id | Passo | O que mostra |
|---|---|---|
| `leash_first` | `park_first_walk` | dentro do minijogo (fases `hold`, `release`, `scent`, `scare`) — conduzido pelo próprio `LeashWalk` com `leash.json → tutorial` |
| `leash_panel` | `park_more_walks` | mão no `LeashGo_park_loop` do painel Passeios |
| `courage_bar` | 1º aviso de degrau | mão na `CourageStrip` ("Cada degrau abre um caminho novo") |
| `duo` | `park_duo` | mão no `PlayDuo_pipoca` |
| `trail` | `trail_walk` | mão na entrada da trilha / `LeashGo_forest_trail` |
| `wood_order` | `cart_crate` | mão no pedido de madeira na carroça |
| `milk_dish` | `farm_milk_porridge` | mão no leite no Inventar |

## 17. Economia (conferência)

Renda sem Vila: banca da vovó, carroça (pratos + madeira), ovos, pesca, achados.
Gasto obrigatório: bancada 160, armazém 40, carretel 60, curral 420, 1ª vaca 80 = **760**.
Caps. 12–14 quase não gastam (os passos pagam 20–20 por passo; capítulos 20–30). Do cap. 15 em diante:
1 pedido de madeira por dia (50–160) + 1 a 2 pedidos de prato de peixe grande (70–150). A E11 mede
com o robô e ajusta só números de JSON (preços dos pedidos, prêmios dos passos, pontos de coragem).

## 18. Fora deste plano (vai para `FUTURO.md` na E11)

Vila nova (restaurante, banca, ateliê, Festa); queijaria e moinho; coleiras coloridas no pet shop;
fotos novas do Álbum para os passeios; Banco e Piquenique; revisão dos capítulos 18–25.
