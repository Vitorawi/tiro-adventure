# Cozinha nova (fogão v2) — arte do Scenario

Pedido do Vitor (02/12/2026): repensar a tela do fogão para ser fácil de usar (a atual,
`CookPanel`, ficou pequena demais: filtros, categorias e cartões minúsculos, detalhe espremido ao lado).
Nada ligado ao jogo ainda: só a proposta e os PNGs.

## Proposta aprovada
`fonte/proposta_b2_2.png` (asset Scenario `asset_2Yg75YkjQZkDAvQ7a9dUimWG`). Painel quase da altura da
tela, de cima para baixo:
1. placa "Fogão" + X de madeira; alternador Pratos | Inventar;
2. "Fila de cozimento": prateleira com 4 espaços (pronto com selo verde, cozinhando com anel, livre, Ampliar);
3. tipos de prato em bolinhas grandes com nome, fileira que ROLA para o lado, com a seta de madeira na ponta;
4. barra de filtro de 3 opções (Todos · Dá pra fazer · Do Tiro);
5. grade de 2 colunas de cartões iguais (prato, nome, estrelas + tempo, ✓ ou ! no canto) que ROLA,
   com uma faixa própria à direita para a barra de rolagem;
6. tábua fixa do prato escolhido: prato + nome + tempo, até 3 ingredientes em cartõezinhos com
   tem/precisa, e os botões "Colocar na fila" (verde) e "Cozinhar junto" (amarelo).
A pílula do mundo fica acima do painel; a barra de rolagem some quando a lista cabe.

Outras rodadas (não usadas): `proposta_a.png`, `proposta_b.png` (com o livro de receitas como
referência, que o Vitor não quer) e `proposta_b2_1.png`.

## Peças
Geradas com a proposta aprovada como referência (gpt-image-2.5-sunburst, `quality: high`):
`fonte/pecas_moldura.png` (fundo branco) e `fonte/pecas_ui.png` (fundo transparente). Sem texto e
sem comida: nomes, números, pratos e ícones são do jogo. Recorte: `py -X utf8 -I tools/cook_v2_art.py`
→ `game/assets/sprites/ui/cook_v2/cv_*.png`; depois `--import` com `mipmaps/generate=true`
(filtro `LINEAR_WITH_MIPMAPS`).

| Arquivo | O que é |
|---|---|
| `cv_frame` | moldura vazia com folhas e placa, metade esquerda espelhada (a placa da fonte veio 6 px para a direita); NinePatch: estica só o miolo liso |
| `cv_close` | X de madeira |
| `cv_shelf` | prateleira da fila (bandeja creme + tábua com parafusos) |
| `cv_slot`, `cv_slot_free`, `cv_slot_locked` | espaço da fila: vazio (pronto/cozinhando desenham por cima), livre com "+", fechado com cadeado |
| `cv_ready_pill` | selo verde do "Pronto!" (texto do jogo) |
| `cv_tab`, `cv_tab_on` | bolinha do tipo de prato, normal e escolhida |
| `cv_arrow` | seta de madeira da fileira de tipos |
| `cv_filter`, `cv_filter_on` | trilho da barra de filtro (sem divisor) e o segmento escolhido |
| `cv_card`, `cv_card_on` | cartão de prato, normal e escolhido |
| `cv_check`, `cv_alert` | selo ✓ verde e ! laranja |
| `cv_scroll_track`, `cv_scroll_thumb`, `cv_scroll_up`, `cv_scroll_down` | barra de rolagem |
| `cv_plank` | tábua do prato escolhido (embaixo) |
| `cv_ingredient`, `cv_pill_ok`, `cv_pill_missing` | cartão de ingrediente e pílula tem/precisa verde/vermelha |
| `cv_button_green`, `cv_button_yellow` | botões grandes (texto e ícone do jogo) |

## Peças da aba Inventar
`fonte/pecas_inventar.png` (asset `asset_U8BXMqdezaskfnDpZhKF75ig`, fundo transparente), mesmo recorte:
| Arquivo | O que é |
|---|---|
| `cv_tag_legume/grain/fruit/protein/dairy/free` | etiqueta da categoria do espaço (verde, trigo, coral, marrom, azul, creme) |
| `cv_mystery_bowl` | tigela com "?" (prato ainda não escolhido) |
| `cv_ribbon_new` | fita vermelha do "Prato novo!" (texto do jogo) |
| `cv_pill_neutral`, `cv_pill_gold` | pílula da quantidade (×N) e do "Na panela" |
| `cv_button_locked` | botão grande apagado (falta ingrediente) |
| `cv_tray` | bandeja creme afundada da panela (NinePatch) |
| `cv_card_out` | célula cinza do ingrediente que acabou |

## Montagem (prévia)
`py -X utf8 -I tools/art/cozinha_v2/montagem.py 360 780 [pratos|inventar|inventar_vazio|inventar_janela]` (também 390 844 e 412 915) → `montagem_[modo_]<W>x<H>.png`.
As duas abas têm o mesmo topo (alternador, fila, tipos) e a mesma tábua embaixo; muda só o meio.
Encaixa cada peça pela borda desenhada (alfa > 200), não pela caixa da imagem; todas as linhas usam as
bordas do miolo creme medido da moldura; confere a simetria e falha com "TORTO" se algo sair do lugar.
As mesmas medidas valem para o `CookPanel` no jogo.

## Peças do Livro de receitas (02/12/2026)
Reaproveita a moldura, a bandeja, os cartões, abas, trilho e botões acima; só estas cinco entram no `CORE` do `CookV2`:
| Arquivo | O que é |
|---|---|
| `cv_bar_trough`, `cv_bar_fill` | sulco e preenchimento da barra do cozinheiro (`ChefBar`) |
| `cv_chef_badge` | medalhão do chapéu de cozinheiro (36 px na faixa `ChefCard`) |
| `cv_page`, `cv_page_empty` | página de receita secreta achada / ainda vazia |
O Livro (`RecipeBookPanel`, `scripts/ui/recipe_book_panel.gd`) usa a mesma geometria do `CookPanel` (`CookV2.shell_geo/build_frame/build_close/make_catcher`) e a lista com faixa de rolagem `CookLane`.
