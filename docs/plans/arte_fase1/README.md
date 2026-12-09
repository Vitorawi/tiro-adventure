# Arte da primeira fase: trocar o pixel que sobrou pelo desenho novo

Plano de 07/12/2026. Avaliação que gerou a lista: pranchas em `build/screenshots/avaliacao_sprites/`
(`world.png`, `icons_items.png`, `icons_ui.png`, `chars.png`, `fishing.png`).

## Objetivo

Toda sprite que aparece do capítulo 1 ao 11 (Filhotinho, antes dos Dentinhos) e ainda é pixel
passa para o **padrão novo do Tiro**: desenho aconchegante, contorno marrom quente e grosso,
sombreado suave, brilho pequeno no canto de cima, cores vivas mas quentes, sem pixel. As
referências são os ícones de 64 px que já estão no jogo (`item_carrot`, `item_apple`,
`item_potato`, `item_banana`), os personagens `ui/stage/char_*.png` e a galinha `ui/yard/hen.png`.

Fica de fora: pratos, conteúdo de depois dos Dentinhos (Praça, amigos, Natureza, ferramentas,
estufa, trigo) e o **Tiro do mapa**, que continua pixel por decisão do Vitor.

## Como economizar

1. **Reaproveitar antes de gerar (0 CU).** Os retratos da Laís, da vovó, do Feirante e da Nina
   saem recortados da cabeça dos `ui/stage/char_*.png`, que já estão no estilo novo. A galinha
   branca do mapa sai da `ui/yard/hen.png`.
2. **Folhas com 16 peças.** Uma imagem de 1536×1536 com uma grade 4×4 (célula de 384 px), fundo
   transparente, sem texto. Cada peça termina em 64×64 no jogo, então 384 px por célula sobra.
   Um recorte só por folha tira os 16 PNGs.
3. **Modelo e qualidade.** GPT Image 2.5 Sunburst (o mesmo das levas de dezembro), qualidade
   **medium** = 4 CU por folha 1536². A qualidade **high** custa 13 CU: só se o piloto em
   medium ficar fraco. Imagens de referência aumentam um pouco o custo; usar no máximo 3 por folha
   (o piloto mede quanto).
4. **Piloto antes de tudo.** Primeiro a folha 1, com `numOutputs` 2 em medium (~8 CU). O Vitor
   escolhe; essa folha escolhida vira referência das outras (consistência entre folhas sem pagar
   mais referências).
5. **Refazer só a célula ruim.** Se uma peça sair errada, não se gera a folha de novo: entra numa
   folha de "correções" no fim, junto com as outras que falharam.

Custo esperado: piloto ~8 CU + 5 folhas × ~5 CU + uma folha de correções ~5 CU = **~40 CU**,
com folga para ~60 CU. (As 71 imagens de 25/11 a 07/12 gastaram 1.149 CU.)

## Os mesmos nomes de arquivo

Cada peça sobrescreve o PNG de hoje com o **mesmo caminho**. O código já trata ícone com largura
maior que 32 como ilustração (filtro suave, escala livre), então ícones novos de 64×64 entram sem
mudar código. Nos `.import` dos arquivos trocados, ligar `mipmaps/generate=true`. Os originais
pixel vão para `tools/art/fase1/pixel_antigo/` antes de sobrescrever.

## Folhas

Ordem de leitura da grade: esquerda → direita, de cima para baixo. O script de recorte usa essa
ordem, então a lista abaixo é o contrato.

### Folha 1, piloto: ícones de toda hora (`ui/icons/`, 64×64)

1. `coin` moeda dourada com uma pata em relevo
2. `heart` coração vermelho
3. `xp` estrelinha dourada sorridente
4. `find_paw` pata marrom
5. `wish_bubble` balão de pensamento branco
6. `need_hunger` osso
7. `need_energy` raio amarelo
8. `need_happiness` coração rosa sorridente
9. `need_hygiene` bolhas de sabão azuis
10. `pillar_body` osso creme (Corpo)
11. `pillar_brave` estrela dourada (Coragem)
12. `pillar_coat` escova de pelo verde-água (Pelagem)
13. `pillar_smart` lâmpada acesa (Esperteza)
14. `rare_star` estrela dourada com brilhos
15. `heart` alternativo (sobra para escolha) ou `action_pet` mãozinha com coração
16. `album_story` livrinho aberto

Referências: `item_carrot.png`, `item_apple.png`, `ui/home/step_coin.png` (a moeda tem de
combinar com a da madeira).

### Folha 2: cuidados, horta e truques (`ui/icons/`, 64×64)

1. `action_bathe` banheira com espuma
2. `action_sponge` esponja amarela com bolhas
3. `action_brush` escova de pelo
4. `action_play` bolinha de tênis verde
5. `action_sleep` lua com Zz
6. `action_wake` sol sorridente
7. `action_pet` mão com coração
8. `action_walk` coleira com guia vermelha
9. `action_water` regador azul
10. `tool_sickle` foice
11. `rod_bamboo` vara de bambu
12. `trick_paw` pata levantada
13. `trick_jump` pata com folhinhas (Pula)
14. `trick_roll` rodinha (Rola)
15. `trick_spin` espiral (Gira)
16. `hide_cup` copinho de barro

Referência: a folha 1 escolhida.

### Folha 3: ingredientes e itens da semana (`ui/icons/`, 64×64)

1. `item_egg` dois ovos
2. `item_milk` garrafa de leite
3. `item_fish_tilapia` tilápia
4. `item_fish_lambari` lambari
5. `item_fish_golden` peixe dourado brilhando
6. `item_bait_worm` minhoca num vasinho de terra
7. `item_golden_worm` minhoca dourada
8. `item_fish_mash` papinha de peixe na tigela
9. `item_fish_stew` ensopado de peixe
10. `item_golden_stew` ensopado dourado
11. `item_chew_ring` mordedor azul trançado
12. `item_herb_shampoo` frasco de xampu verde
13. `item_wood` toras de madeira
14. `item_stone` pedras
15. `item_fiber` feixe de fibra
16. `item_plank` tábuas empilhadas

Os três peixes também viram `ui/fishing/fish_tilapia.png`, `fish_lambari.png`,
`fish_golden.png` (48×48 hoje: gravar 96×96, maior que 32, entra suave) para o minijogo e o
cartão de resultado. Referências: `item_carrot.png`, `item_apple.png`, folha 1.

### Folha 4: estações e lugares (`ui/icons/`, 64×64)

1. `station_stove` fogão vermelho
2. `station_fridge` geladeira verde
3. `station_blender` liquidificador
4. `station_coop` galinheiro
5. `station_barn` curral
6. `station_stall` banca com toldo listrado
7. `station_silo` silo
8. `station_chest` baú
9. `station_warehouse` armazém
10. `station_workbench` bancada
11. `station_fishing` vara com boia (pesca)
12. `item_bolt` parafuso
13. `tab_house` casinha
14. `tab_farm` broto na terra (Sítio)
15. `tab_bag` mochila
16. `tab_tasks` prancheta com checks

Referências: `areas/farm/figma_galinheiro.png`, `areas/house/apartment/stove.png` e
`fridge.png` (os ícones das estações têm de parecer as do mapa e da Casa), folha 1.

### Folha 5: Sítio no mapa (`areas/farm/`, vista 3/4 como a ilha)

1. `crop_sprout` brotinhos verdes
2. `crop_carrot` cenouras com folhas
3. `crop_potato` pés de batata com flores
4. `crop_pumpkin` abóbora com folhas
5. `crop_corn` pés de milho
6. `crop_strawberry` moranguinhos
7. `crop_sweet_potato` batata-doce
8. `crop_blueberry` (ou abobrinha, se ela aparecer antes do mirtilo)
9. `chicken_brown` galinha marrom
10. `chicken_black` galinha preta
11. `cow` vaca branca com manchas pretas
12. `cow_brown` vaca marrom
13. `cow_spotted` vaca malhada
14. `fx/fishing_bobber` boia vermelha e branca
15. `fx/fishing_bubble` bolha
16. sobra (repetição da galinha branca, caso a `hen.png` não sirva no mapa)

As plantas são **só a planta**, sem montinho de terra: o canteiro do Figma já tem a terra.
Tamanho no jogo igual ao de hoje (planta ~60–70% da largura do canteiro de 133 px; galinha e
vaca com a mesma altura dos PNGs atuais, respeitando `map_scale` e `animal_scale`). Referências:
recorte da `figma_cena.webp` com um canteiro e o galinheiro, `ui/yard/hen.png`.

### Opcional, depois: Laís e vovó andando no mapa

São 76 quadros pixel (4 direções + caminhada). Como o Tiro do mapa continua pixel, elas destoam
pouco. Se o Vitor quiser, seguem o método do Tiro animado (folhas de 6 quadros, ~13 CU cada,
~8 folhas): fica para outro plano.

## Prompt base (inglês, igual em todas as folhas)

> A sprite sheet of 16 separate game icons arranged in a 4 by 4 grid, each icon centered in its
> own square cell with generous empty space around it, nothing touching the cell edges. Cozy
> hand-drawn cartoon illustration for a mobile farm game about a puppy: thick warm brown outline,
> soft smooth shading, a small white highlight on the upper left, warm saturated colors, gentle
> rounded shapes. Same style, lighting and line weight as the reference icons. NOT pixel art, no
> text, no letters, no numbers, no labels, no grid lines, no background, no ground shadow.
> In reading order: 1) …, 2) …, … 16) ….

Parâmetros: `width` 1536, `height` 1536, `quality` "medium", `background` "transparent",
`numOutputs` 1 (2 só no piloto). Na folha 5 trocar "game icons" por "isometric 3/4 view game
objects for a farm map" e acrescentar "plants have no soil mound".

## Recorte

Script único `tools/fase1_art.py` (Pillow, `py -X utf8 -I`), molde do `tools/estacoes_v3_art.py`:

- tabela `SHEETS = {"folha_1.png": [(célula, destino, tamanho), ...]}`;
- por célula: corta os 384 px, tira o alfa fraco em volta (`clean`), recorta no conteúdo,
  encaixa num quadrado com 4% de margem e reduz com Lanczos para o tamanho final;
- antes de gravar, copia o original para `tools/art/fase1/pixel_antigo/`;
- grava uma prancha de conferência `build/screenshots/arte_fase1/antes_depois.png`
  (pixel antigo × novo, lado a lado, no tamanho do jogo e ampliado);
- liga `mipmaps/generate=true` nos `.import` dos arquivos trocados (depois `godot --headless --import`).

Fontes do Scenario em `tools/art/fase1/fonte/folha_N.png`.

## Etapas

| # | O quê | CU | Pronto quando |
|---|-------|----|---------------|
| 0 | Retratos recortados dos `char_*` e galinha branca da `hen.png` | 0 | conversa, Missões e mapa mostram os novos |
| 1 | Piloto: folha 1 com 2 versões | ~8 | Vitor escolhe uma |
| 2 | Folhas 2, 3 e 4 (podem rodar juntas) | ~15 | 48 ícones conferidos na prancha |
| 3 | Folha 5 (mapa) | ~5 | plantas e bichos no Sítio sem destoar da ilha |
| 4 | Folha de correções (só o que falhou) | ~5 | nenhuma peça torta, cortada ou trocada |
| 5 | Recorte, import e capturas | 0 | `tests/codex_shots.gd`, `item_shots.gd`, `farm_island_shots.gd` e `ui_tour.gd` sem regressão; testes `content_test`, `ui_base_test` |

## Cuidados

- Ícone que vira "maior que 32" passa a ser desenhado suave e sem escala inteira: conferir nas
  capturas os lugares que tratam pixel à parte (`frame_card`, `item_ui`, `help_ui`, `sell_ui`,
  `codex_ui`, `modal_card`, `find_bubble`).
- O modelo às vezes troca a ordem das peças ou junta duas: conferir cada folha antes de recortar.
- Tudo local, sem commit nem publicação até o Vitor pedir.

## Andamento (07/12/2026, local, sem commit)

Etapas 0 a 3 feitas e recortadas; a etapa 4 (correções) não foi preciso. Gasto: **27 CU**
(piloto 7 + quatro folhas de 5). Fontes em `tools/art/fase1/fonte/` (`folha_1..5.png`,
`ref_estilo.png`, `ref_sitio.png`); originais pixel em `tools/art/fase1/pixel_antigo/`;
pranchas antes × depois em `build/screenshots/arte_fase1/`.

- Retratos: `ui/portraits/{lais,bloblo,merchant,nina}.png` (128 px, recortados de `ui/stage/char_*`),
  `npcs.json` aponta para eles. O aceno/pedido pixel da Laís (`portrait_animations`/`intro_wave`)
  saiu dos dados para não piscar o rosto antigo; as pastas continuam no disco.
- Regra única de filtro: `UiKit.is_pixel(textura)` / `UiKit.filter_for(textura)` (ícone de
  `ui/icons` até 48 px = pixel; `ui/portraits`, `ui/home`, `ui/stage`, `ui/yard`, `ui/trick` e o
  Tiro ilustrado = suave; `characters/` = pixel). `UiKit.icon` e os lugares que forçavam
  `NEAREST` em retrato/ícone agora usam essa regra.
- Mapa: plantas novas (incluindo `crop_zucchini`/`crop_watermelon` próprias em `crops.json`),
  galinhas e vacas ilustradas com `map_scale` recalculado em `config.json` (galinhas 0,32, um pouco
  maiores que antes).
- Ficaram de fora: Laís e vovó andando no mapa (animação), boia da pesca (tem quadros de
  afundar em pixel), `trick_talk`, `item_bed_gift` e o que é de depois dos Dentinhos.
- Testes: rápido 3/3; `npc_lines_test`, `ui_base_test`, `animals_test`, `animals_slots_test`,
  `farm_week_test`, `hud_test`, `next_step_test`, `notice_test`, `item_sources_test` PASS;
  `tasks_test` e `fishing_lake_test` falham igual sem as mudanças. Capturas
  `build/screenshots/arte_fase1_mapa/`, `arte_fase1_mission_shots/`, `arte_fase1_bag_shots/`,
  `arte_fase1_growth_v2_shots/`.
- Ajuste das plantas (pedido do Vitor: ficavam fora do canteiro): menores (folhosas 80x54, abóbora e
  melancia 72x54, milho 60x76, broto 56x36) e com a base presa na terra: `RoomView.CROP_BASE` (20 px
  abaixo do meio da imagem do canteiro) define `crop.offset` quando a textura muda, então a planta
  cresce para cima a partir da frente do canteiro. Prévia `build/screenshots/arte_fase1_mapa/previa_9_canteiros.png`.

- Caminha (`ui/icons/item_bed_gift.png`, item "Caminha (presente)" e compra `dog_bed`): derivada da caminha ilustrada da Casa (`areas/house/apartment/dog_bed.png`) por `py -X utf8 -I tools/fase1_art.py bed`, sem gastar CU; captura `e2_caminha` em `tests/buy_area_shots.gd`.
- Folha 6 (07/12, ~5 CU, referência `fonte/ref_ingredientes.png` com cenoura/ovo/leite/peixe): ingredientes que estavam provisórios, todos sem rostinho no padrão da cenoura: abóbora, batata, maçã, abobrinha, aveia, arroz, banana, melancia, farinha (64 px) e os peixes cará, carpa, pacu, tambaqui, traíra, tucunaré e pintado (`ui/icons` 64 e `ui/fishing` 96). O recorte agora zera o alfa abaixo de 40 (brilho fraco em volta das peças). `py -X utf8 -I tools/fase1_art.py folha_6`.
