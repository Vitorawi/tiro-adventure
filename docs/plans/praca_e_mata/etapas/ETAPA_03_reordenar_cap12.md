# Etapa 03 — Reordenar a história e jogar o capítulo 12

Plano: `README.md`. Desenho: `01_DESENHO.md` seções 1, 2, 3, 4, 7, 8, 10 (só requisitos) e 12 (linha `angling`).
Base: etapas 00–02 prontas (coragem, motor e tela do Passear junto).

## Objetivo

Trocar a fase depois do Dentinhos: os 30 passos novos (caps. 12–17) entram com ids, falas, objetivos
e prêmios finais; os capítulos antigos andam para 18–25 (ponte); Vila, moinho e queijaria saem do
caminho; a Praça passa a abrir pelo primeiro Passear junto; o capítulo 12 joga do início ao fim.
Os capítulos 13–17 ficam escritos, mas só ficam jogáveis nas etapas 04–08.

## Arquivos

`game/data/progression.json` (capítulos, upgrades, `shop_items`), `quests.json`, `worlds.json`,
`walks.json` (requisitos), `friends.json` (requisitos), `growth.json` (`chapter` das fases),
`crops.json` (trigo), `recipes.json` (leite e o que tiver `chapter`), `npcs.json`, `finds.json`,
`config.json` (o que tiver `chapter`), `items.json` (`first_leash`), `save_manager.gd` (`SAVE_VERSION` +1),
`game/scripts/ui/places.gd` (lugar `trail` pode esperar a 05), testes.

## Passo a passo

1. **Capítulos** (`progression.json → chapters`): substitua 12–17 pela tabela da seção 1 do
   desenho; insira 18 "A Vila"; 19–25 = antigos 14–20 (mesmos textos; o 19 é o antigo 14).
   Cap. 11 ganha `rewards.items {"first_leash": 1}`. Confira `final_chapter`.
2. **Item** `first_leash` (`items.json`, keepsake; ícone provisório: `outfit_blue_collar.png` tingido
   ou o próprio, registre em `PROVISORIOS.md`). Confira que keepsake dado por prêmio de capítulo
   aparece na Mochila "Para o Tiro" com o Dar (`week_delivered`).
3. **Passos novos** (`quests.json`): os 30 da seção 2, com `dialogue`, `goals`, `rewards`, `go`,
   `chapter`, `order`, `shared_with`. Reaproveite `main_4_bench`, `main_4_materials`,
   `lais_fish_stew`, `growth_6_explorer` (só mude o que o desenho diz). `go: {"leash": rota}` já é
   entendido pelo `Places` (etapa 02). Objetivos de contadores que ainda não existem
   (`friend_met:*`, `play_duo:*`, `cook_named:*`, `feed_named:*`, `cart_item:*`) ficam escritos: as
   etapas 04–08 criam os contadores.
4. **Passos antigos**: aplique a tabela da seção 3 (12 antigo → 18; 13 antigo some ou vira 15; 14
   antigo → 19 salvo os que foram para 16/17; ≥ 15 → +5). `lais_forest` e `main_4_nina_chest` saem da
   história (apague `lais_forest`; `main_4_nina_chest` sai, `bloblo_chest` fica na linha `nina`).
   Confira cada `shared_with` que apontava para um passo movido.
5. **Linhas**:
   - `nina`: `nina_meet` requisito `{"quests": ["park_first_walk"]}`; ordem nova: `nina_meet` 10,
     `nina_walk` 20, `nina_pipoca` 30 (objetivos passam a `friend_met:pipoca` 1 + `calm` 1 fresh,
     para casar com `park_pipoca`), `nina_trick` 40, `nina_routes` 50, `bloblo_chest` 60, `nina_friends` 70,
     `nina_roll` 80, `nina_petshop` 90, `nina_dress` 100 e `nina_sewing` 110 (estes dois com
     requisito `{"chapter": 18}`).
   - `guide`: `guide_meet` requisito `{"quests": ["trail_fred"]}`; nova `guide_pebbles` (ordem 21,
     `stat activity:pebbles` 1, prêmio 1 parafuso, fala "No riacho tem pedrinhas lisinhas.").
   - `angling`: `merchant_fishing` vira da vovó (seção 12).
   - `merchant`: `merchant_meet` requisito `{"chapter": 18}`.
   - `lais_kitchen` (`lais_blender`): requisito `{"chapter": 19}`.
   - Confira as linhas `storage` (`storage_first_planks` pede `main_4_bench`: continua certo).
6. **Mundos** (seção 4): Praça por `stats leash_walk:to_park`, Vila cap. 18, Natureza por
   `stats leash_walk:forest_trail`, `nature.places.village` → `park`, `village.places.gate` sai,
   lugares da Praça com os requisitos novos. Hints do mapa.
7. **Caminhos** (seção 7): requisitos de `park_loop`, `flower_street`, `sunset_walk` (sem `hours`),
   `forest_trail`, `park_lookout`, `creek_walk`, `village_fair`.
8. **Amigos** (seção 8): só os `requirements` (o resto é da 04/07).
9. **Construções e plantas** (seção 10, só requisitos): `workbench`, `warehouse`, `cow_barn`, `mill`,
   `dairy`, `petshop`, trigo, leite, `reel_rod_pack` → `{"chapter": 18}`. **Não** crie ainda os itens
   e receitas novos (06/07). `forest_open`/`meadow_open`/`cave_open` ficam como estão até a 05.
10. **Varredura de `"chapter": N`** (N ≥ 12) em todos os JSON (`grep -rn "\"chapter\": 1[2-9]\|\"chapter\": 2[0-9]" game/data`):
    para cada ocorrência decida pela regra da seção 3 e escreva a tabela (arquivo, chave, antes, depois)
    no registro da etapa. `growth.json`: `explorer` 17, `young` 22, `adult` 25.
11. **Crescimento antigo do Aventureiro**: fica como está até a 08 (lista antiga), mas com
    `chapter` 17. Confira que `walks` 3 do Aventureiro conta o Passear junto (a 01 conta `walk`).
12. **`SAVE_VERSION`** +1. Sem migração.
13. **Capítulo 12 jogável**: confira o caminho real: fim do cap. 11 dá a coleira → Mochila → Dar →
    passo 2 com "Ir" que abre o `LeashWalk` de `to_park` (tutorial) **de qualquer mundo** → volta com
    `EnterWorld` "Conhecer a Praça" → Nina com "!" → conversa (`talk:nina`) → passo 4 com Ir para o
    painel Passeios → duas voltas + coragem 6 → cartão do capítulo.
14. **Seletor de mundos**: depois do Dentinhos, só a Praça entra (e só depois do passo 2); Vila e
    Natureza trancadas com os hints novos. Confira `WorldSelector._shown`.

## Não fazer

- Não implementar Pipoca/Bolinha a dois/trilha/bancada/curral (etapas seguintes).
- Não apagar testes; ajuste-os à regra nova e liste no registro o que mudou e por quê.

## Armadilhas

- `ProgressionState` guarda caches de missões (`_quest_cache`): confira que nada fica velho nos testes que trocam `Database.quests`.
- Passos com `shared_with`: a principal só orienta; o prêmio é da linha. Não duplique moedas.
- Missão de linha que pedia um passo antigo removido (`lais_forest`, `main_2_order`, `main_4_nina_chest`) fica órfã: procure por todos (`grep -rn "lais_forest\|main_2_order\|main_4_nina_chest" game`) e troque.
- Testes antigos sobre a Vila no cap. 12 (`market_test`, `customers_test`, `park_test`, `journey_test`, `worlds_test`) precisam chegar ao cap. 18 por helper: crie/aproveite um atalho de teste que marca capítulos como concluídos (veja `tests/helpers/week_story_route.gd`).
- `content_day()` = capítulo: tudo que usa `story_day ≤ 11` não muda.

## Testes

Teste novo `game/tests/praca_story_test.gd` (suite + áreas `park`, `story`):

1. Integridade: cada capítulo de 1 a 25 tem ≥ 1 passo `main`; ordens únicas; todo id citado em
   `requirements.quests`, `shared_with` e objetivos `quest` existe; nenhum passo da fase nova pede algo
   de capítulo maior que o dele.
2. Save no fim do cap. 11 (pela rota real ou helper): ganha `first_leash`; Praça, Vila, Natureza fechadas.
3. Passo 1: Dar a coleira conclui; passo 2: `start_leash_walk("to_park")` + `finish` válido → Praça aberta.
4. Passos 3 e 4 com ações reais (`talk_to("nina")`, duas rodadas de `park_loop`, coragem ≥ 6) → cap. 13 ativo.
5. Vila, moinho, queijaria e curral não compráveis no cap. 12–13; `reel_rod_pack` fora da loja.
6. Mapa: só Casa, Sítio e Praça abrem; hints certos nos trancados.

Afetados (rode antes e depois; ajuste os que mudam por regra):
`powershell -ExecutionPolicy Bypass -File tools\test.ps1 -Level etapa -Exact -Tests praca_story_test,journey_test,week_story_test,ato3_chapters_test,growth_story_test,park_test,walks_test,worlds_test,world_selector_test,market_test,customers_test,nature_test,nature_routes_test,friends_test,content_test,texts_test,npc_lines_test,tasks_test,quest_reward_test,animals_chain_test,fishing_rod2_test,fishing_rod3_test,keys_test,treasure_test,bench_test,garden_picnic_test,festival_test,growth_test,leash_test,leash_ui_test,courage_test -KeepGoing`

## Capturas

`tests/praca_story_shots.gd` → `build/screenshots/praca_03/`: coleira na Mochila, passo 2 (pílula
e StepCard), tutorial do `to_park`, volta com "Conhecer a Praça", Praça com a Nina e "!", Missões
→ História no cap. 12 e no cap. 13, seletor de mundos com a Praça aberta e Vila/Natureza trancadas.
Três resoluções; abra e confira.

## Pronto quando

- Capítulos 12–25 na ordem nova; o cap. 12 joga do início ao fim com ações reais; nada da Vila no caminho.
- Tabela da varredura de `chapter` no registro; testes ajustados listados.
- Teste novo PASS; afetados PASS ou falha antiga anotada (as falhas esperadas por capítulos ainda não
  jogáveis — 13 a 17 — ficam anotadas com "até E0N"). Registros feitos. Sem commit.

## Prompt pronto

> Você vai executar a **etapa 03 (Reordenar a história e jogar o capítulo 12)** do plano "Praça e mata"
> do jogo Tiro Adventure (Godot 4.7.2, `C:\Users\Vitor\Documents\ClaudeGame`). As etapas 00–02 estão
> prontas. Leia primeiro: `CLAUDE.md`; `docs/plans/praca_e_mata/README.md` (seções 2, 3 e 4);
> `docs/plans/praca_e_mata/etapas/ETAPA_03_reordenar_cap12.md`; as seções 1, 2, 3, 4, 7, 8, 10 e 12 do
> `01_DESENHO.md`. É uma etapa grande de dados: faça a varredura com `grep`, escreva a tabela de
> capítulos no registro e ajuste os testes à regra nova (não apague nenhum). Rode os testes antes e
> depois, tire as capturas e **abra**. Sem commit, push ou publicação. Ao terminar: registros (README
> do plano, ROADMAP, `CLAUDE.md` = `AGENTS.md`) e resposta com o que ficou pronto, PASS/FAIL, testes
> ajustados e por quê, capturas e pendências.
