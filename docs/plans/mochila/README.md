# Mochila em prateleiras

Pedido do Vitor (25/12/2026): repensar a Mochila inteira. Nada de moldura com placa de título; com animação, gostosa de usar,
fácil de ver as coisas e o espaço que falta; e o menu do item deixa de ser frio: divertido, animado, visual. Segue o padrão novo das
Missões e da home (balão de fala, um botão, nada em cima de nada, "a animação do Ir é a medida").

## O jogador vê

- **O lugar é o objeto.** Geladeira, silo, armazém, baú e uma mochila de couro ("Especiais", o que não ocupa lugar) abertos por dentro,
  três prateleiras de três coisas grandes, o nome escrito na madeira. Rolar para os lados troca de lugar; as coisas balançam com a
  velocidade. Mais de nove tipos no mesmo lugar = outra página, com bolinhas.
- **A faixa do alto é o espaço.** "Cabem mais 12", "Só cabem mais 2" (15% ou menos, em vermelho), "Lotado!". Na barra, cada cor é uma
  coisa e cada bolinha clara é um lugar livre. "Ampliar" fica ao lado e chama quando está quase cheio.
- **Os cartões de baixo** levam a cada lugar e são o medidor dele: a cor sobe conforme enche; lotado, treme com "!".
- **Tocar numa coisa** a faz saltar para a frente, com a prateleira dela no chão; as outras saem, o Tiro vem correndo ver. O balão diz
  o que dá para fazer, sempre nesta ordem: onde consegue ("Colhe na horta"), vender, dar (ao Tiro ou a quem pediu) e onde se usa, uma
  bolinha por lugar ("Vira prato no fogão", "Usa na bancada"). Uma frase e um botão por vez; quem pediu já vem escolhido.
  Arrastar ou as setas passam para a vizinha. Tocar na coisa faz ela pular e o Tiro responder.
- **Estrela** = chegou agora. **Rosto com brilho** = alguém pediu.
- **Presentes e achados** que esperam viram a faixa dourada "Chegaram 4 coisas!"; "Guardar" manda cada uma voando para o cartão dela.
  Sem lugar para nada, a faixa do lugar lotado diz "Lotado! 3 esperando".
- **No mapa**, tocar no silo (na geladeira, no baú...) abre a mesma tela por cima, só com aquele lugar e o X embaixo. "Ver esta coisa"
  (Caderninho, receitas) abre a mesma tela com ela na frente, mesmo que a pessoa não tenha nenhuma.

## Código

| Arquivo | O que faz |
|---|---|
| `game/scripts/ui/bag_model.gd` | Só consulta: lugares, ordem, desenhos, cores, quem pediu, o que dá para fazer, o que espera lugar |
| `game/scripts/ui/bag_page.gd` | A tela: rolagem com mola, toque, a coisa na frente, dar, ampliar, guardar; também a versão por cima do mapa |
| `game/scripts/ui/bag_shelf.gd` / `bag_cell.gd` | Uma página de prateleiras e cada coisa nela |
| `game/scripts/ui/bag_space.gd` | A faixa do espaço (`BagSpace.Bar` é a barra) e a faixa dourada |
| `game/scripts/ui/bag_cards.gd` | Os cartões de baixo |
| `game/scripts/ui/bag_balloon.gd` | O balão da coisa e o da ampliação |
| `game/scripts/ui/bag_tiro.gd` | O Tiro que vem ver |
| `game/scenes/ui/bag_screen/` | Casca da aba: cria a `BagPage` na primeira visita; `show_item(id)` e `show_depot(id)` |
| `game/data/bag_art.json` | Medidas dos desenhos e cor de cada coisa (gerado por `tools/mochila_art.py`) |

`SheetBuilder.inventory_view(depósito)` e `SheetBuilder.item_detail(id)` devolvem um conteúdo com a meta `bag_page`, que a `Sheet`
reconhece e abre na `BagPage`. Nenhuma regra, preço, capacidade ou formato de save mudou.

Arte: gerada no Figma (`tools/art/mochila/fonte/`), recortada por `tools/mochila_art.py` para `game/assets/sprites/ui/bag/`. Item novo
sem desenho próprio usa o do jogo (prato inventado = o prato montado por peças).

**Item em destaque (27/12/2026, pedido do Vitor com foto do iPhone):** cabe em `BagPage.HERO_BOX` (128 × 114), do tamanho do
Tiro; antes tomava a prateleira e aparecia borrado. Os desenhos têm até 320 px (`ITEM_PX`; folhas `alta_*.webp`, ampliadas no
Scenario), o `bag_page_test` recusa menos de 180 px, e o Caderno do Tiro usa os mesmos. Semente é um pacotinho.

## Conferir

```powershell
# telas e medidas (sem --headless; repetir em 390x844 e 412x915)
& $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/bag_shots.gd -- --out=mochila
# só uma parte: --only=cheia,item,ampliar,lotado,presentes,mapa,comeco
```
Teste: `bag_page_test` (área `lists`).

Vídeo: grave uma visita inteira com `--fixed-fps 30` (antes do `-s`) e `--movie` (depois do `--`) e monte com
`py -X utf8 tools/quadros_video.py build/screenshots/mochila/filme saida.mp4`.

## Estado (25/12/2026)

**Publicada a pedido do Vitor.** Ele aprovou o estilo no protótipo e pediu a ordem
do balão: onde consegue, vender, dar ao Tiro e, por último, onde se usa (uma bolinha por lugar, nunca uma por receita).

- Fotos conferidas em 360×780, 390×844 e 412×915, vídeo da visita inteira, toque de verdade em `bag_touch_test`.
- Carregamento: na tela do Tiro, parada, vêm os desenhos pequenos (um a cada 0,25 s); ao abrir, só a página à vista; depois, um desenho por
  vez, as vizinhas, os quadros do Tiro e as bolinhas. No PC cheio: primeira abertura ~130 ms (Missões ~100), depois ~28 ms; trocar de coisa ~2 ms.
- Saíram `InventoryList` e o detalhe antigo do `ItemUi` (dele ficam só as peças que outras telas usam).
- `text_budget_test` já falhava antes (fontes de outras telas e a bandeja antiga do fogão).
- Imagens: guardadas em perto de 3x do tamanho na tela (prateleiras 2x, sem diferença à vista) e comprimidas no deploy. Desenho novo
  daqui para a frente: sempre no Scenario (pedido do Vitor).
