# Etapa 06 — Capítulo 15: bancada, pedidos de madeira, vara de molinete e peixe grande

Plano: `README.md`. Desenho: `01_DESENHO.md` seções 2 (cap. 15), 10, 11, 12, 13 (só `peixe_grande`), 17.
Interface: `02_INTERFACE_E_ARTE.md` A9, A10, A11, A12. Base: etapa 05 pronta.

## Objetivo

O capítulo 15 joga do início ao fim: bancada, tábuas, armazém, graveto de mastigar, itens de
madeira, pedidos de itens na carroça (um de madeira por dia), carretel na banca da vovó, vara de
molinete feita na bancada, o ingrediente **Peixe grande** no motor de pratos com seus pratos e
pedidos, e a Mel.

## Arquivos

| Arquivo | O que fazer |
|---|---|
| `game/data/items.json` | `fishing_line`, `crate`, `stool`, `birdhouse`, `garden_fence` (seção 10; ícones provisórios) |
| `game/data/recipes.json` | `crate`, `stool`, `birdhouse`, `garden_fence`, `reel_rod` (`output_rod`) |
| `game/data/progression.json` | `shop_items.fishing_line_pack` na banca da vovó; `cart_catalog` de madeira e de peixe grande (seção 11) |
| `game/data/dishes.json` | ingrediente `peixe_grande` com `key_group`; pratos com nome de peixe grande; dupla `forte_da_lagoa` |
| `game/data/recipe_book.json` | página "Da lagoa funda" (cap. 15) |
| `game/scripts/state/dish_rules.gd` | `key_group` (prato com peixe grande conta como prato com peixe) |
| `game/autoload/game_state.gd` | `cart_order_ids` (slot de madeira), `_cart_plan` e `fulfill_order` para `items`; contadores `cart_item*`, `cart_wood`, `cook_named`/`feed_named`/`cook_with`/`feed_with` |
| `game/scripts/ui/orders_ui.gd` (`build_cart`) | cartão e tábua de pedido de itens (`WoodSeal`) |
| `game/scripts/ui/cook_panel.gd` | categorias da bancada (A9) |

## Passo a passo

1. **Itens e receitas** da seção 10. A vara usa `output_rod: "reel_rod"` (mesmo caminho da
   `angler_rod`: recolher chama `give_rod`; `Database.recipe_unique` some com a receita depois).
   Confira `fishing_level` 3: meça com o save do teste do fim do cap. 14 qual nível de pesca o
   jogador tem; se for < 3, use 2 e registre.
2. **Banca da vovó**: `fishing_line_pack` (60 moedas, 1 por dia, requisito `cart_crate`). Confira que
   aparece na aba Comprar do Sítio (`SellUi`).
3. **Pedidos de itens na carroça**:
   - `cart_catalog.<id>.items` + `"kind": "wood"` (tabela da seção 11).
   - `cart_order_ids()` (`game_state.gd:3716`): depois dos 2 comuns + 1 especial, acrescenta 1 de
     madeira sorteado entre os `wood` liberados (mesma semente do dia, só se houver algum).
   - `_cart_plan(def)` (`:3782`): para `items`, devolve as linhas `{item, count, have}`; sem estrelas.
   - `fulfill_order` (`:3929`) consome os itens, paga `coins` (+ gorjeta do truque se houver), conta
     `cart_delivery`, `cart_item`, `cart_item:<item>` e, se `kind == wood`, `cart_wood`.
   - `OrdersUi.build_cart` (A10): selo `WoodSeal`, linhas com o ícone do item ×N, `Need_<i>`, sem
     `StarBonus`; madeira por último na lista. Peixe grande/leite mostram o ingrediente-chave (`WithIcon`).
4. **Peixe grande** (`dishes.json`, seção 13): ingrediente com `items` dos três peixes, `opens` 15,
   `key_group: "peixe"`. Em `DishRules` (`count_for_day`/`evaluate`/chaves de grupo), um prato com
   `peixe_grande` conta para tudo que pede `peixe` (requisito `dish_key peixe`, `with: peixe` dos
   pedidos, `lais_fish_mash`). Pratos com nome `sopinha_peixe_grande`, `bolinho_peixe`,
   `papinha_do_lago`; dupla `forte_da_lagoa`. As receitas `fish_stew_*` continuam (o Ensopado).
5. **Pedidos de peixe grande**: `cart_big_fish_soup`, `cart_fish_cakes` (seção 11).
6. **Contadores de prato** (código, onde o motor registra o prato feito/comido, ex.: `_note_fed_dish`):
   `cook_with:<ingrediente>` e `feed_with:<ingrediente>` para cada ingrediente do prato;
   `cook_named:<id>` e `feed_named:<id>` quando a combinação é um prato com nome.
7. **Livro**: página "Da lagoa funda" no `recipe_book.json` (formato das páginas que existem,
   `open_chapter` 15).
8. **Bancada** (A9): categorias por tipo de saída (Materiais, Para vender, Para o Tiro, Ferramentas);
   confira que a vara aparece como ferramenta com o ícone da vara.
9. **Mel** (`park_mel`): encontro (amigo forçado + Pôr do sol ou bandeja). Ela ainda não tem petisco
   possível (favorito com leite é da etapa 07) — confira que o painel dela mostra o favorito trancado
   sem quebrar.
10. **Lição** `wood_order` (mão no pedido de madeira no passo `cart_crate`).

## Não fazer

- Não mexer em leite, curral ou favoritos (etapa 07).
- Não mudar `fishing.json` (peixes e iscas ficam como estão).

## Armadilhas

- A gorjeta/truque da carroça (`trick`, `tip`) usa estrelas em alguns lugares: confira que pedido de
  item não quebra (`cart_line_stars` vazio).
- `cart_order_ids` é usado em muitos testes (`cart_test`, `week_economy_test`): o slot de madeira só
  aparece com `main_4_bench` concluído, então a primeira semana não muda.
- Armazém cheio: fazer caixote precisa caber o produto (`transaction_error`); a vara não vai a depósito.
- Prato com peixe grande **não** pode contar duas vezes para "prato com peixe" (um prato = uma chave).

## Testes

Teste novo `game/tests/praca_workshop_test.gd` (suite + áreas `park`, `market`, `dishes`, `fishing`):

1. Bancada: tábua, caixote, banquinho; casinha/cerquinha trancadas até `farm_cow_barn`.
2. Vara: sem carretel bloqueia com motivo; com carretel (comprado na banca) faz, recolhe dá `rod:reel_rod`, receita some.
3. Carroça: com `main_4_bench` há 4 pedidos (o último de madeira); entregar caixote paga 90 e conta `cart_item:crate`/`cart_wood`.
4. Peixe grande: prato `sopinha_peixe_grande` com carpa → nome certo, `cook_named`/`feed_named`, conta como prato com peixe para `dish_key peixe`.
5. Pedido `cart_big_fish_soup` aceita a sopinha de peixe grande e recusa uma sopinha sem peixe.
6. Cap. 15 inteiro com ações reais → cap. 16 ativo.

Rodar (antes e depois):
`powershell -ExecutionPolicy Bypass -File tools\test.ps1 -Level etapa -Exact -Tests praca_workshop_test,praca_trail_test,cart_test,week_economy_test,shop_test,fishing_rod2_test,fishing_test,dish_engine_test,cook_dishes_test,cook_invent_test,recipe_book_test,cook_panel_test,station_tray_test,warehouse_test,keys_test,content_test,texts_test -KeepGoing`

## Capturas

`build/screenshots/praca_06/`: bancada com as categorias, vara de molinete no detalhe, banca com o
carretel, carroça com o pedido de madeira (lista e tábua), entrega, Inventar com Peixe grande,
página "Da lagoa funda", aviso da Mel. Três resoluções; abra e confira.

## Pronto quando

- O Sítio cresce com o material da mata; vara de molinete feita em casa; peixe grande vira prato e pedido.
- Teste novo PASS; afetados PASS ou falha antiga anotada; capturas conferidas. Registros. Sem commit.

## Prompt pronto

> Você vai executar a **etapa 06 (Capítulo 15: bancada, pedidos de madeira, vara de molinete e peixe
> grande)** do plano "Praça e mata" do jogo Tiro Adventure (Godot 4.7.2,
> `C:\Users\Vitor\Documents\ClaudeGame`). As etapas 00–05 estão prontas. Leia primeiro: `CLAUDE.md`;
> `docs/plans/praca_e_mata/README.md` (seções 3 e 4); `docs/plans/praca_e_mata/etapas/ETAPA_06_cap15_bancada.md`;
> seções 2, 10, 11, 12, 13 e 17 do `01_DESENHO.md`; A9–A12 do `02_INTERFACE_E_ARTE.md`. Leia
> `scripts/state/dish_rules.gd` e as funções `cart_*` do `game_state.gd` antes de editar. Rode os
> testes antes e depois, tire as capturas e **abra**. Sem commit, push ou publicação. Ao terminar:
> registros (README do plano, ROADMAP, `CLAUDE.md` = `AGENTS.md`) e resposta com o que ficou pronto,
> PASS/FAIL, capturas e pendências.
