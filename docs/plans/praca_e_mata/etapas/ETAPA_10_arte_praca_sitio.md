# Etapa 10 — Arte da Praça, itens e pratos (Scenario)

Plano: `README.md`. Arte: `02_INTERFACE_E_ARTE.md` parte B (folhas **P6**, **P8**, **P9**), A7.
Base: etapa 09 pronta. Molde do mapa: `tools/build_farm_figma.py` (Sítio) e `farm_walk_test`.

## Objetivo

Praça ilustrada no padrão do Sítio (cena única com mirante, entrada da trilha, pet shop, costura,
treino, banco, piquenique e portão dos passeios), com chão andável e o Tiro passando atrás do que é
alto; ícones dos itens novos e dos pratos com leite/peixe grande; vacas, se ainda estiverem em pixel.
No fim, `PROVISORIOS.md` vazio (ou com cada sobra aprovada pelo Vitor).

## Arquivos

| Arquivo | O que fazer |
|---|---|
| `tools/art/praca_e_mata/fonte/P6*.png`, `P8*.png`, `P9*.png` + `prompts.md` | fontes e prompts |
| `tools/praca_mata_art.py` | recorte das folhas P6/P9 |
| `tools/build_park.py` (novo) | gera `game/data/rooms/park.json` a partir da cena e das peças (molde `build_farm_figma.py`) |
| `game/assets/sprites/areas/park/` | `park_cena.webp`, peças (`park_petshop.png`, `park_sewing.png`, `park_bench_*.png`, `park_picnic*.png`, `park_gate.png`, `park_trail.png`, `park_lookout.png`), recortes do que é alto |
| `game/data/rooms/park.json` | gerado (guarde o antigo em `tools/art/praca_e_mata/park_antigo.json`) |
| `game/tests/park_walk_test.gd` (novo) | caminhada da Praça (molde `farm_walk_test`) |
| `game/assets/sprites/ui/icons/item_*.png`, `food_*.png` | itens e pratos (P6) |
| miniaturas do seletor `ui/worlds/park*.png` | refazer com `tools/world_thumbs.gd` |

## Passo a passo

1. **Piloto P6** (itens e pratos), 2 saídas, referências da B3. **Pare** e devolva ao Claude principal
   para o Vitor escolher. Depois recorte (64 px nos ícones; pratos também no tamanho dos `food_*`).
   Ligue os pratos com nome ao ícone próprio (se o `dishes.json → named` ainda não tiver `icon`,
   acrescente o campo e faça `Database.ensure_dish` usá-lo; registre).
2. **P8 Praça**: cena única 1536×1536 high (B3), com a referência `areas/farm/figma_cena.webp` e o
   `park.png` atual (para manter a disposição que os jogadores conhecem: portão à direita, pet shop e
   costura à esquerda). Mostre ao Vitor antes de cortar peças. Depois, uma folha de objetos com as
   peças (mesma luz e escala). Fundo sem as peças compráveis (elas aparecem pela compra/obra).
3. **`tools/build_park.py`**: no molde de `tools/build_farm_figma.py` (leia o docstring e a seção
   "Sítio igual ao Figma" do `CLAUDE.md`): escala para a sala, chão andável por contorno + BFS com só
   a maior região, obstáculos com a silhueta, recortes do que é alto (árvores, pet shop, mirante,
   arco da trilha) com `pass_tap` e `sort_shift`, objetos com `upgrade`/`project`/`project_sprites`,
   zonas (`walk_gate`, `friends`, `training`, `place:trail`), pontos (`dog_start`, `npc_nina`,
   `npc_guide`, `npc_dog_pipoca`, `walk_marker`, `friend_1`), `zoom_cover`, `main_floor_only`,
   `navigation_full_cell`. Guarde o JSON antigo; `--debug` escreve `build/park_debug.png`.
4. **`park_walk_test`** (molde `farm_walk_test`): chão conectado, destinos alcançáveis, camada certa
   atrás/na frente, 20 s de passeio do Tiro e da Nina sem pisar em nada; `-- --shots` grava rastros.
5. **P9 Vacas**: confira se `areas/farm/cow*.png` já são ilustrações (arte da primeira fase). Se sim,
   pule. Se não, gere e recorte.
6. **Miniaturas** do seletor (`tools/world_thumbs.gd`) para a Praça.
7. **Custo**: acima de 70 CU nesta etapa, pare e avise.

## Não fazer

- Não mudar regra, preço, missão. Não mexer no Sítio.
- Não deformar PNG (escala uniforme; NinePatch só em regiões lisas).

## Armadilhas

- O `RoomView` usa `point_in_polygon` próprio e `_sort_walkers` com a escala: recortes precisam de
  base no chão (`*_BASE_PX`), como no Sítio.
- Testes que tocam a Praça (`park_test`, `friends_test`, `bench_test`, `garden_picnic_test`,
  `festival_test`, `world_view_test`) usam pontos e objetos do `park.json`: mantenha os ids.
- Depois de regenerar o `park.json` e a cena: `--import` com código 0, senão o jogo usa a cena velha.

## Testes

`powershell -ExecutionPolicy Bypass -File tools\test.ps1 -Level etapa -Exact -Tests park_walk_test,park_test,friends_test,bench_test,garden_picnic_test,festival_test,world_view_test,world_selector_test,navigation_test,praca_trail_test,recipe_book_test,cook_invent_test,content_test -KeepGoing`

## Capturas

`build/screenshots/praca_10/`: Praça inteira afastada, cada lugar de perto, Tiro atrás do pet shop e
do mirante, trilha antes/depois, ícones novos na Mochila, pratos no livro e no Inventar, seletor com
a miniatura nova. Três resoluções. Prancha `build/screenshots/prancha/praca_mapa.png`.

## Pronto quando

- Praça ilustrada andável, itens e pratos ilustrados, `PROVISORIOS.md` vazio ou aprovado pelo Vitor.
- Testes PASS; `prompts.md` completo; registros feitos. Sem commit.

## Prompt pronto

> Você vai executar a **etapa 10 (Arte da Praça, itens e pratos pelo Scenario)** do plano "Praça e mata"
> do jogo Tiro Adventure (Godot 4.7.2, `C:\Users\Vitor\Documents\ClaudeGame`). As etapas 00–09 estão
> prontas. Leia primeiro: `CLAUDE.md` (inclusive "Sítio igual ao Figma 'Fazenda 2'");
> `docs/plans/praca_e_mata/README.md`; `docs/plans/praca_e_mata/etapas/ETAPA_10_arte_praca_sitio.md`;
> a parte B do `02_INTERFACE_E_ARTE.md` (P6, P8, P9) e a A7; `tools/build_farm_figma.py` e
> `game/tests/farm_walk_test.gd`. **Pare depois do piloto P6** e depois da cena P8 (antes de cortar as
> peças) e me devolva as imagens para o Vitor escolher. Se o Scenario pedir `task_id`, pare e me
> pergunte. Sem commit, push ou publicação.
