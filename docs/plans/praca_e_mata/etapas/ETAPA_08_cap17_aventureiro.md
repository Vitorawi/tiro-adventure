# Etapa 08 — Capítulo 17: o mirante, o Aventureiro e depois

Plano: `README.md`. Desenho: `01_DESENHO.md` seções 2 (cap. 17), 3, 6 (`bike`, `buddies`), 7 (`park_lookout`, `creek_walk`), 9, 10 (lanterna), 15.
Interface: A2 (`LeashBuddy`), A13. Base: etapa 07 pronta.

## Objetivo

O capítulo 17 joga até o Aventureiro: o susto da bicicleta, Rola, o Mirante da Praça, o Para crescer
novo (com o grupo Passeios), o passeio em dupla (degrau 4), e o que vem depois não trava: Prado e
Caverna pela coragem, lanterna, capítulos 18–25 (ponte) andando.

## Arquivos

| Arquivo | O que fazer |
|---|---|
| `game/data/growth.json` | `phases.explorer.requirements` da seção 15; `unlocks_text` |
| `game/autoload/game_state.gd` | tipos de requisito de crescimento `courage` e `friends`; `days` "na fase"; passeio em dupla (`buddy` no `start_leash_walk`) |
| `game/scripts/ui/growth_ui.gd` | grupo `walks` em `group_of`, ícones, `step_view` dos tipos novos (régua na janelinha) |
| `game/scripts/ui/task_help.gd` | `growth_req` dos tipos novos |
| `game/scripts/ui/walks_ui.gd` | `LeashBuddy` (degrau 4) |
| `game/scripts/ui/leash_walk.gd` | evento `bike`; amigo-parceiro andando junto; efeitos de `buddies` |
| `game/data/items.json`, `recipes.json` | `lantern` e receita (seção 10) |
| `game/data/walks.json` | `park_lookout` com `shiny_pebble` nos achados; `creek_walk` vira caminho do Prado (nome "Caminho do Prado") |

## Passo a passo

1. **Bicicleta**: com `lookout_scare` ativo, o plano do `sunset_walk` traz `bike` (já em `leash.json`);
   o Tiro sempre foge; acalmar conta `calm` e os 2 da história. A Laís: "Ufa! Foi só uma bicicleta."
2. **Rola**: confira `progression.json → tricks.roll` (requisitos que a travem antes do Aventureiro
   saem; deixe só `{"quests": ["lookout_scare"]}` ou equivalente) e o treino da Nina.
3. **Mirante**: `park_lookout` (degrau 4), susto `cat`, achado garantido de `shiny_pebble` na 1ª vez
   (`loot.first` ou bloco `leash.first_finds`), fim com a Laís: "Dá para ver a mata inteira!".
4. **Passeio em dupla** (`buddy_level` 4): `start_leash_walk(rota, buddy := "")` aceita um amigo com
   ≥ `buddy_hearts` corações; grava no plano; efeitos de `leash.json → buddies` aplicados no plano e no
   `finish` (`more_scents` +1 cheiro, `early_scents` cheiros aparecem antes, `double_scent_finds`
   achados em dobro, `longer_warn` aviso maior); o amigo anda ao lado na tela. `LeashBuddy` no painel.
5. **Para crescer** (seção 15): requisitos novos. Tipos novos no motor de crescimento (procure onde
   `moments`, `feed`, `stat`, `dish_key`, `days` são avaliados — `_growth_have`, `growth_info`):
   - `courage`: valor `courage()`, alvo = pontos do degrau `key`.
   - `friends`: conta amigos com `friend_hearts(id) ≥ hearts` (padrão 1), alvo `qty`.
   - `days` com `"phase": true` (ou o nome que o motor já usar para contar só na fase): dias bem
     alimentados desde o começo da fase atual.
   Grupo **Passeios** em `GrowthUi.group_of` (`courage`, `leash_walks`, `routes`, `friends`), ícones
   (medalhão, patinha, placa, rosto). `TaskHelp` explica cada um com Ir (Passeios, amigo).
6. **Cerimônia**: o Aventureiro usa a cerimônia de hoje; `unlocks_text` novo; o degrau 5 não toca o
   aviso dourado se a cerimônia está na fila (ou toca depois dela: confira a fila modal).
7. **Depois do Aventureiro**:
   - Prado: `meadow_open.auto_grant` (explorer + 90) — confira que abre sozinho; `creek_walk` vira o
     caminho do Prado.
   - Caverna: lanterna na bancada (explorer); `cave_open.auto_grant` (explorer + 110 + ter lanterna).
   - Cap. 18 (A Vila) começa: Vila abre, Feirante e encomendas como hoje.
   - Cap. 19 (`main_5_pickaxe` etc.): confira que o objetivo `guide_open_cave` (owned `cave_open`)
     tem "Ir"/ajuda explicando lanterna + coragem 110.
   - Rode a história até o cap. 20 com o helper e confira que nenhum passo fica impossível
     (requisito que nunca vale, item que nunca aparece).

## Não fazer

- Não redesenhar a Vila nem os capítulos 18–25 (só garantir que andam).
- Não criar tela cheia nova; o degrau 5 é a cerimônia que já existe.

## Armadilhas

- `growth_story_test`, `growth_test`, `growth_ui_test`, `growth_v2` capturas e o simulador
  (`economy_bot._pursue_growth`) conhecem os requisitos antigos do Aventureiro: ajuste à lista nova.
- O robô da campanha (`progression_test`) ainda não sabe passear junto: a etapa 11 ensina. Aqui,
  anote a falha esperada da campanha ("até E11"), não rode a campanha.
- `friend_hearts` depende da janela/visitante: um amigo que nunca foi visitante não pode ser exigido
  — os quatro aparecem na fase (Pipoca sempre; Fred/Mel/Bolota forçados nos passos).

## Testes

Teste novo `game/tests/praca_explorer_test.gd` (suite + áreas `park`, `growth`):

1. Bicicleta: plano com `bike`, acalmar conta `calm` e 2 de coragem uma vez.
2. Mirante: 1ª vez dá `shiny_pebble`; lanterna só depois do Aventureiro.
3. Passeio em dupla: amigo sem coração recusa; com coração aplica o efeito (Mel: achados em dobro).
4. Para crescer: cada requisito novo sobe com a ação real; com tudo feito aparece Crescer!; `grow` → Aventureiro.
5. Depois: coragem 90 → Prado abre sozinho; lanterna + 110 → Caverna abre; cap. 18 abre a Vila.
6. História até o cap. 20 pelo helper sem passo impossível.

Rodar (antes e depois):
`powershell -ExecutionPolicy Bypass -File tools\test.ps1 -Level etapa -Exact -Tests praca_explorer_test,praca_milk_test,praca_trail_test,growth_test,growth_story_test,growth_ui_test,hud_growth_test,ceremony_test,tricks_test,nature_test,nature_routes_test,market_test,customers_test,walks_test,leash_test,leash_ui_test,content_test,texts_test -KeepGoing`

## Capturas

`build/screenshots/praca_08/`: bicicleta e acalmar, mirante, `LeashBuddy` escolhido, Mel andando
junto, Para crescer com o grupo Passeios (meio e pronto), janelinha da coragem, cerimônia do
Aventureiro, Prado aberto, Caverna trancada com o motivo, Vila aberta no cap. 18. Três resoluções.

## Pronto quando

- Chega ao Aventureiro pelos passeios, amigos, coragem, leite e peixe; o resto da história anda.
- Teste novo PASS; afetados PASS ou falha antiga anotada; capturas conferidas. Registros. Sem commit.

## Prompt pronto

> Você vai executar a **etapa 08 (Capítulo 17: o mirante, o Aventureiro e depois)** do plano "Praça e
> mata" do jogo Tiro Adventure (Godot 4.7.2, `C:\Users\Vitor\Documents\ClaudeGame`). As etapas 00–07
> estão prontas. Leia primeiro: `CLAUDE.md`; `docs/plans/praca_e_mata/README.md` (seções 3 e 4);
> `docs/plans/praca_e_mata/etapas/ETAPA_08_cap17_aventureiro.md`; seções 2, 3, 6, 7, 9, 10 e 15 do
> `01_DESENHO.md`; A2 e A13 do `02_INTERFACE_E_ARTE.md`. Antes, leia como o `growth.json` e o
> `GrowthUi` tratam os requisitos (`group_of`, `step_view`). Rode os testes antes e depois, tire as
> capturas e **abra**. Não rode a campanha. Sem commit, push ou publicação. Ao terminar: registros
> (README do plano, ROADMAP, `CLAUDE.md` = `AGENTS.md`) e resposta com o que ficou pronto, PASS/FAIL,
> capturas e pendências.
