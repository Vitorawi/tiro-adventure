# Etapa 07 — Capítulo 16: curral, leite e os pratos com leite

Plano: `README.md`. Desenho: `01_DESENHO.md` seções 2 (cap. 16), 8 (favoritos), 10 (curral, trigo,
leite), 11 (pedidos com leite), 13 (leite, pratos, livro), 14. Interface: A5, A12. Base: etapa 06 pronta.

## Objetivo

O capítulo 16 joga do início ao fim: curral pelo preço de hoje, primeira vaca, trigo, leite; leite
como 14º ingrediente do motor (no máximo 1 por prato); cinco pratos com leite; pedidos da carroça com
leite; Ensopado de peixe; Bolota e os favoritos com leite da Mel e do Bolota.

## Arquivos

| Arquivo | O que fazer |
|---|---|
| `game/data/dishes.json` | categoria `laticinio`, ingrediente `leite` (`max_per_dish` 1), `allow` de papinha e mingau, duplas `cremoso_banana` e `cafe_da_roca`, pratos com nome de leite |
| `game/scripts/state/dish_rules.gd` | `max_per_dish` (estado `blocked`, nota "Só um leite por prato") |
| `game/scripts/ui/cook_invent.gd`, `cook_invent_picker.gd` | leite apagado com a nota quando já há um no prato |
| `game/data/recipe_book.json` | página "Do curral" (cap. 16) |
| `game/data/friends.json` | `likes` de Mel e Bolota como chave de prato |
| `game/autoload/game_state.gd` | `give_friend_error/give_friend` aceitam `likes` = `dish:<tipo>:<ingredientes>`; `_friend_like_item(id)` escolhe o item do inventário |
| `game/scripts/ui/friend_ui.gd` | `FriendLikes_<id>` com o ícone do tipo + gota de leite (provisório) |
| `game/data/progression.json` | `cart_milk_porridge`, `cart_milk_treats`, `cart_special_stew` |
| `game/data/routines.json` | diária de leite (se houver modelo de ovos, copie) |

## Passo a passo

1. **Curral**: confira o caminho real: `farm_cow_barn` → compra (420 + 6 tábuas) → chega vazio →
   `farm_first_cow` abre a loja do curral (`AnimalShopUi`) → 1ª vaca 80 → `farm_milk` (trigo pelo
   requisito `farm_first_cow`, colher, alimentar a vaca) → recolher leite.
2. **Leite no motor** (`dishes.json`, seção 13): `categories.laticinio`, `ingredients.leite` (`opens` 16,
   `max_per_dish` 1, `key_note`), `allow` de papinha e mingau com `{"ingredient": "leite"}`.
   `DishRules.evaluate`: contar cada ingrediente; se algum passa de `max_per_dish` → `blocked` com a
   nota. `count_for_day`/combinações (`DishRules.combinations`) não podem listar combinações bloqueadas.
3. **Pratos com nome** de leite: `mingau_aveia_leite` (`taught` 16), `papinha_cremosa`, `arroz_doce`,
   `biscoito_leite`, `picole_banana_leite` (`taught` 16). Confira o que `taught` faz hoje (prato
   conhecido no livro/fogão) e use do mesmo jeito.
4. **Duplas** `cremoso_banana`, `cafe_da_roca`.
5. **Inventar** (A12): com um leite no prato, os outros espaços mostram o leite apagado + nota; o
   cartão grande mostra `blocked` se forçado por código.
6. **Livro**: página "Do curral" com `arroz_doce` (pista "Arroz, leite e maçã viram doce"),
   `papinha_cremosa`, `mingau_aveia_leite`.
7. **Favoritos com prato** (seção 8): `likes` aceita `dish:<tipo>:<ingredientes ordenados como o
   motor ordena>`. `_friend_like_item(id)`: se `likes` começa com `dish:`, procura no inventário o item
   de prato cuja chave (`GameState.dish_of_item`) é igual, melhor estrela primeiro; senão é o item.
   `give_friend_error` diz "Falta Picolé de banana com leite" (nome do prato com nome). Mel →
   `dish:biscoito:aveia+leite`; Bolota → `dish:petisco:banana+leite` (confira a ordem real das
   chaves no motor e escreva certo).
8. **Bolota** (`park_bolota`): amigo forçado; encontro + 1 petisco (o picolé) + coragem 48.
9. **Ensopado** (`lais_fish_stew`): receitas `fish_stew_*` já pedem `reel_rod`; confira o passo no cap. 16.
10. **Pedidos com leite e o especial do ensopado** (seção 11).
11. **Rotina diária** de leite (só com vaca), se o catálogo tiver a de ovos como molde.
12. **Lição** `milk_dish` (mão no leite no Inventar no passo `farm_milk_porridge`).

## Não fazer

- Não abrir queijaria nem moinho; o `milk_porridge` antigo (leite + farinha) continua esperando o moinho.
- Não dar leite como bebida; não criar item novo de leite.

## Armadilhas

- Os pratos dinâmicos têm id com estrelas (`dish_<tipo>_<ing+ing>_<estrelas>`): a chave do favorito
  ignora as estrelas.
- `friends_test` e os cartões de amigo usam `likes` como item para ícone e nome: use
  `Database.item_name` só quando não for chave de prato.
- `opens` do leite é o capítulo 16: no Inventar, antes disso ele não aparece nem com leite no inventário.
- Curral vazio: confira `animals_slots_test` (regras das criações) — nada de vaca de presente.

## Testes

Teste novo `game/tests/praca_milk_test.gd` (suite + áreas `park`, `dishes`, `farm`, `friends`):

1. Curral: compra, loja, 1ª vaca, trigo, leite (tudo por ações reais).
2. Motor: papinha batata + leite + abóbora = "Papinha cremosa"; dois leites = `blocked` com a nota;
   sopinha com leite = não aceita.
3. `mingau_aveia_leite` cozido e dado conta `cook_named`/`feed_named` e o passo `farm_milk_porridge`.
4. Bolota: sem picolé → "Falta Picolé de banana com leite"; com o picolé (2 estrelas) → coração, conta `friend_gift:bolota`.
5. Mel aceita o biscoitinho de leite.
6. Pedidos com leite aceitam os pratos certos.
7. Cap. 16 inteiro com ações reais → cap. 17 ativo.

Rodar (antes e depois):
`powershell -ExecutionPolicy Bypass -File tools\test.ps1 -Level etapa -Exact -Tests praca_milk_test,praca_workshop_test,animals_test,animals_slots_test,animals_chain_test,dish_engine_test,cook_dishes_test,cook_invent_test,recipe_book_test,friends_test,cart_test,week_routine_test,content_test,texts_test -KeepGoing`

## Capturas

`build/screenshots/praca_07/`: curral com a vaca, Inventar com leite (e a nota de um só), página "Do
curral", bandeja do Bolota com o favorito, petisco dado, carroça com pedido de leite. Três
resoluções; abra e confira.

## Pronto quando

- Leite vira prato do Tiro e petisco de amigo; cap. 16 completo.
- Teste novo PASS; afetados PASS ou falha antiga anotada; capturas conferidas. Registros. Sem commit.

## Prompt pronto

> Você vai executar a **etapa 07 (Capítulo 16: curral, leite e os pratos com leite)** do plano "Praça e
> mata" do jogo Tiro Adventure (Godot 4.7.2, `C:\Users\Vitor\Documents\ClaudeGame`). As etapas 00–06
> estão prontas. Leia primeiro: `CLAUDE.md`; `docs/plans/praca_e_mata/README.md` (seções 3 e 4);
> `docs/plans/praca_e_mata/etapas/ETAPA_07_cap16_leite.md`; seções 2, 8, 10, 11, 13 e 14 do
> `01_DESENHO.md`; A5 e A12 do `02_INTERFACE_E_ARTE.md`. Rode os testes antes e depois, tire as
> capturas e **abra**. Sem commit, push ou publicação. Ao terminar: registros (README do plano,
> ROADMAP, `CLAUDE.md` = `AGENTS.md`) e resposta com o que ficou pronto, PASS/FAIL, capturas e pendências.
