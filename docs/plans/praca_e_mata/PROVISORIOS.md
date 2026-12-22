# Provisórios do plano Praça e mata — LISTA DE ARTE FUTURA

Decisão do Vitor (09/12/2026): a etapa 10 foi fechada SEM arte nova (cota do Scenario esgotada; nada no
PixelLab nem no Figma). Tudo abaixo funciona no jogo com asset reaproveitado; a arte final entra numa
passada única depois, pelas folhas P6/P7/P8/P9 de `02_INTERFACE_E_ARTE.md` (parte B).

## Resumo por folha

- **P6 (itens e pratos)**: ícones `item_crate/stool/birdhouse/garden_fence/fishing_line/lantern/first_leash`
  (todos têm arquivo próprio em `ui/icons/`, mas são pixel de 32 px feito em código ou recolorido; o
  `first_leash` é a coleira azul da Coleção virada vermelha por `tools/praca_leash_icon.py`), pratos com leite e
  peixe grande (`dishes.json → named` não tem `icon`: `Database.ensure_dish` usa o ícone do tipo; `banana_mash`
  reaproveita o `item_milk_porridge.png`), selo de madeira, páginas "Da lagoa funda" e "Do curral".
  Ao gerar, salvar como `item_<id>.png` (64 px) e, se quiser prato próprio, acrescentar `icon` em
  `dishes.json → named` e fazer `ensure_dish` ler (hoje só registrar, não mexer no motor).
- **P7 (cenários dos caminhos)**: camada do MEIO (`bg_<rota>_mid.png`, transparente, em `ui/leash/`) de
  `flower_street` (flores), `forest_trail` (bosque), `sunset_walk` (pôr do sol), `park_lookout` (mirante) e
  `to_park` (só o portão do Sítio). O jogo já a desenha se o arquivo existir.
- **P8 (Praça ilustrada)**: a Praça segue com `park.png` + peças antigas (`petshop`, `sewing_table`, `bench_*`,
  `picnic_*`, `trail_gate`); falta a cena única no padrão do Sítio (mirante, entrada da trilha, portão dos
  passeios, pet shop, costura, treino, banco, piquenique), `tools/build_park.py`, `park_walk_test` e as
  miniaturas `ui/worlds/park*.png` (`tools/world_thumbs.gd`). Manter ids de objetos/zonas/pontos do `park.json`.
- **Bancada do Sítio**: `figma_bancada.png` é um telheiro provisório (18/12/2026); arte final em `tools/build_farm_figma.py → BENCH_SRC`.
- **P9 (vacas)**: nada a fazer, `areas/farm/cow*.png` já são ilustrações (milhares de cores, arte da primeira fase).

## Tabela completa

| arquivo/nó | hoje | substituído por |
|---|---|---|
| Tiro na tela ao subir de degrau | só aviso dourado `Notice` | pulinho + brilho no Tiro |
| `LeashWalk` fundo (`LeashBg`, `scripts/ui/leash_walk.gd`) | três faixas (céu, morros, árvores) e chão desenhados em código, cores por caminho (`SCENES`) | cenários dos caminhos do Scenario (etapa 09, P7) |
| ícone de `first_leash` (`items.json`) | `item_first_leash.png` = a coleira azul da Coleção recolorida para vermelho (`tools/praca_leash_icon.py`) | coleira vermelha ilustrada (P6) |
| ícone da dica `FriendLikes_<id>` e aviso "Conheceu..." | ícone do petisco e `portrait` do amigo | arte final (P6/P8, passada de arte) |
| objeto `park_trail` (portão da trilha) | `areas/park/trail_gate.png` provisório (portão de madeira com placa, feito por código) | portão ilustrado (P8, passada de arte) |
| ícones `item_crate/stool/birdhouse/garden_fence/fishing_line` (`items.json`) | pixel art de 32 px desenhada em código (`tools/praca_wood_icons.py`) | itens de madeira e carretel ilustrados (P6, passada de arte) |
| ícone/figura do peixe grande | usa os ícones de peixe que já existem (`fish_carp/pacu/tambaqui`); tigela e pratos do peixe grande usam a tigela do tipo | tigela e pratos próprios (P6/P8, passada de arte) |
| selo `WoodSeal` do pedido de madeira (`OrdersUi._cart_card`) | pílula com o ícone da tábua | selo ilustrado de madeira (P6/P8, passada de arte) |
| cartão da página "Da lagoa funda" (`RecipeBookPanel._pages_cards`) | cartão `card` com a tigela da sopinha | página ilustrada com o peixe grande (P6/P8, passada de arte) |
| ícone do prato com leite (gota `item_milk` por cima do ícone do tipo em `FriendUi._likes_line`) e favoritos por prato dos amigos | ícone do tipo de prato + gota de 12 px | prato ilustrado com leite (P6/P8, passada de arte) |
| cartão da página "Do curral" (`RecipeBookPanel._pages_cards`) | cartão `card` com a tigela da sopinha | página ilustrada com a vaca (P6/P8, passada de arte) |
| ícone `item_lantern.png` (lanterna, `items.json`) | pixel art de 32 px desenhada em código (Pillow) | lanterna ilustrada (P6/P8, passada de arte) |
| cão-parceiro do Passear junto (`LeashBuddyDog`, `LeashWalk._draw_buddy`) | sprite pixel do mapa `characters/dog_<id>/rotations/east\|west.png` em escala inteira | cão ilustrado andando com a coleira (P6/P8, passada de arte) |
| linha `LeashBuddy` da `WalksUi` (rostos dos amigos) | `portrait` do amigo em quadrado de madeira com aro dourado | rostos ilustrados (P6/P8, passada de arte) |
| camada do MEIO dos cenários `flower_street`, `forest_trail`, `sunset_walk`, `park_lookout` (`LeashWalk._draw_bg`) | só a camada longe + chão recortado do próprio `_far` (a camada do meio só existe na praça: `bg_park_loop_mid.png`; a cota do Scenario acabou) | gerar `bg_<rota>_mid.png` (P7, camada do meio, transparente) e salvar em `ui/leash/`; o jogo já a desenha se o arquivo existir |
| `to_park` sem o portão do Sítio no começo | usa o cenário da praça igual a `park_loop` | `bg_to_park_mid.png` só com o portão (P7) |
| Praça (`rooms/park.json`, `areas/park/*`) | mapa e peças de antes do plano (cena `park.png`, `petshop`, `sewing_table`, `bench_*`, `picnic_*`, `trail_gate`); trilha e passeios tocáveis por `park_trail` e pela zona `walk_gate`; o mirante não tem objeto (é só um caminho do passeio) | cena única ilustrada + peças + recortes (P8) |
| miniaturas do seletor `ui/worlds/park*.png` | as de antes (o mapa não mudou) | refazer com `tools/world_thumbs.gd` junto com a P8 |
| prato nomeado em `dishes.json → named` | sem campo `icon`: ícone do tipo (papinha/sopinha/mingau/petisco/biscoito); `banana_mash` usa o ícone do `milk_porridge` | ícones próprios (P6) |
| sementes e itens que repetem ícone (`carrot_seed`, `pumpkin_seed`, `week_bed_cloth`, `oat_biscuit`, `map_piece_2..4`, `week_lunchbox`, `egg_mash`, `puppy_shampoo`) | ícone do item irmão (são anteriores ao plano) | ícones próprios (passada de arte geral) |
| "Pula e segura" (11/12): poça, tronco, pedrinha, petisco e quadros do Tiro pulando/cavando (`obs_puddle|log|pebble`, `treat`, `tiro_jump_N`) | desenhados em código no `LeashWalk` (aceita PNG com esses nomes em `ui/leash/` quando existirem) | arte do Scenario no estilo de `ui/leash`, depois `--import` e mipmaps |

## Runner do Passear junto (11/12/2026) — arte provisória desenhada em código

Tudo abaixo é desenhado em `_draw` (formas arredondadas, contorno marrom) e é substituído sozinho quando o PNG existir em `game/assets/sprites/ui/leash/` (`k` = escala da tela; âncora = base-centro no chão, salvo indicação):
- `obs_<id>` — um por obstáculo: `puddle`, `pebble`, `root`, `log` (baixos, altura 40·k); `bench`, `fence`, `wheelbarrow`, `big_pot`, `log_big` (altos, altura 72·k); `low_branch`, `clothesline`, `butterflies`, `bee`, `sign` (do alto, altura 72·k, pendurados: o PNG é desenhado com a base 72·k acima do chão).
- `power_magnet`, `power_bandana`, `power_turbo` — bolhas de 32·k, centradas.
- `bone_gold` — osso dourado, 28·k, centrado.
- `treat` (já existe) — 24·k, centrado.
- `tiro_jump_0/1` (subindo/descendo) e `tiro_duck_0/1` (abaixando/abaixado) — altura 96·k, base-centro = pé, virado para a direita.
