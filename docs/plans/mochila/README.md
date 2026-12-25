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
  o que dá para fazer: uma bolinha para cada coisa (dar, para quem pediu, no que vira, vender, onde tem mais), uma frase e um botão.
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

## Conferir

```powershell
# telas e medidas (sem --headless; repetir em 390x844 e 412x915)
& $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/bag_shots.gd -- --out=mochila
# só uma parte: --only=cheia,item,ampliar,lotado,presentes,mapa,comeco
```
Teste: `bag_page_test` (área `lists`).

## Estado (25/12/2026) — INCOMPLETO, nunca rodou

Tudo escrito, **nada executado ainda**: falta a primeira abertura no Godot (pode haver erro de script). Continuar por aqui:

1. `--import`; pôr `mipmaps/generate=true` nos `.import` de `ui/bag` e importar de novo; commitar os `.import` e `.uid`.
2. Rodar `tests/bag_shots.gd` nas três resoluções, olhar as fotos, conferir onde fica o `BagRecipeBook` (hoje em 0,0: falta o lugar dele).
3. Rodar `bag_page_test` e `bag_touch_test` (novos/refeitos) e registrar `bag_page_test` em `tools/test_areas.json`.
4. Ajustar os testes que falam da Mochila antiga (`InventoryList`, `NotebookTab_*`, `ItemBoard`): lists, pending_gifts, home_tabs, hud, keys,
   give_gift, growth_ui, walk_return_ui, manual, seed_box, text_budget, praca_nina. E os que contam com o aviso embaixo na aba Mochila, que agora
   sai na faixa do alto como em Missões: notice, home_strip, strip_prize, home_tabs.
5. Tirar `InventoryList` e o que sobrar sem uso de `ItemUi` (manter `_text_w`, `_screen`, `panel_width`, `tex`, `_overlay`, `_actions`).
6. `ui/bag` na lista `ART` de `tools/web_lossy_imports.py`; ROADMAP, CLAUDE.md e AGENTS.md.
7. Vídeo, mostrar ao Vitor e pedir o OK dele antes de qualquer publicação.
