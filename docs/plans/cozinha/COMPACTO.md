# Cozinha compacta (23/12/2026)

Pedido do Vitor: no celular dele só aparece UMA fileira de pratos. Cobrir o cabeçalho (Tiro/moedas) com o painel, enxugar a
placa "Fogão", manter as abas de baixo e a dinâmica atual, com um padrão bom e dinâmico para os menus de comida.
O celular dele tem área útil de **360×737** lógicos (iPhone com relógio em cima), não 780: toda medida vale para 737.

Vale para: fogão (Pratos, Inventar, janelinha de ingredientes) e Livro de receitas. NÃO vale para as estações de fazer
coisas (`crafting`, com banner), nem para outras telas que usam `CookV2.shell_geo/build_frame` (ficam pixel a pixel iguais).

## Casca enxuta (comum ao fogão e ao Livro)
- HUD inteiro some (`main.set_hud_hidden("cook_panel"/"recipe_book")`) e volta ao fechar por qualquer caminho.
  Os avisos de info NÃO podem sumir por isso (`Notice.in_minigame` = `hud_hidden`): separar "minijogo" de "HUD coberto".
  Com o `CookTogether` aberto por cima o HUD volta (o layout dele conta com o HUD) e some de novo quando ele fecha.
- Moldura `cv_frame_slim.png` (já gerada por `tools/cook_slim_frame_art.py`; mesma geometria da `cv_frame`, só sem a placa;
  a viga de cima são as linhas 36..66 da fonte). Folhas a partir de y ≈ 2 da tela; o creme começa logo depois da viga.
- Cabeçalho numa linha só, montado SOBRE a viga (y ≈ 4 a 44): à esquerda botão redondo de madeira do Livro de receitas (ícone, sem
  texto), no meio o alternador Pratos | Inventar (36 px de altura, ~210 de largura), à direita o X. Alvos ≥ 44.
  Não existe mais o título "Fogão". Inventar fechado = texto apagado com cadeadinho.
  No Livro: no lugar do alternador, uma pílula de madeira/creme do mesmo tamanho com "Livro de receitas"; sem botão à esquerda.

## Fogão, de cima para baixo (alvo em 737 de altura)
| bloco | y aprox. | altura |
|---|---|---|
| cabeçalho | 4 | 40 |
| fila: 4 espaços de 46 px numa prateleira mais fina, sem o rótulo "Fila de cozimento" | 50 | ~62 |
| bolinhas de tipo de 56 px + nome de 13 px (mín. 12), seta 30 px, 5 inteiras, a 9 px da madeira dos dois lados (na tela lógica de 360 a bolinha tem ~51 px) | 116 | 56 |
| filtro Todos / Dá pra fazer / Do Tiro | 176 | 28 |
| lista | 210 | ~290 |
| tábua do prato (ingredientes 46 px + botões 40 px) | ~505 | ~108 |
Espaço fechado = só o cadeado (sem "Ampliar"); livre = só o "+"; fazendo = anel + tempo; pronto = pílula.

**Lista em 3 colunas**, cartão ~94×90, vão 6: em 737 têm de aparecer **3 fileiras inteiras (9 pratos)**; em 780, 3 inteiras e parte da 4ª.
Cartão: comida grande (~42 px), nome em até 2 linhas de 12 px (nunca menor nem cortado), embaixo estrelas à esquerda e tempo à
direita (se não couber, o relógio sai, o tempo fica), selo ✓ / ! / cadeado de 18 px no canto de cima à direita.
- "Para crescer" deixa de ser faixa de texto em cima da comida: selo redondo verde de 18 px com patinha no canto de cima à esquerda
  (nó `GrowBadge` mantido). O mesmo selinho aparece no filtro "Do Tiro" (vira a legenda) e na tábua do prato escolhido.
- Pratos com o MESMO nome (Ensopado de peixe de carpa/pacu/tambaqui) mostram um ícone pequeno (~20 px) do ingrediente que os
  diferencia, encostado na comida (nó `Variant`).
- Ordem: liberados antes dos trancados; dentro de cada parte, "Para crescer" primeiro, depois o que dá para fazer, depois o resto
  (ordem original no empate). A ordem é calculada ao abrir e ao trocar tipo/filtro e fica CONGELADA enquanto isso (cozinhar não
  embaralha os cartões debaixo do dedo); prato novo entra no lugar dele.

## Inventar
Mesma casca, fila e bolinhas (56 px nas três telas). Sem centralizar nada e sem buracos (vão entre blocos ≤ 14 px): título
(15 px) e regra (12 px, mín. 11; some se não couber) na mesma linha, aviso embaixo quando há; panela com espaços grandes (2:
92 px, 3: ~88, 4: ~68, folga de 10 px na bandeja); e a bandeja "que você já inventou" ocupa o resto até a tábua (fileiras e
tamanho das bolinhas saem da altura). A conta é a do Livro (`recipe_book_entries`, inclui receitas fixas equivalentes); um
tipo sem combinações próprias mostra "Pratos que você já inventou" com todos. Mesma tábua; a janelinha ganha a altura extra.

### Prato já inventado escolhido (local, sem commit)
Cada bolinha conhecida é tocável (`Known_<k>`, meta `key`/`selected`; o "?" só avisa "Você ainda não inventou esse"). Escolhida =
peça `tab_on`. A panela mostra como o prato é feito (`CookInvent.pot_layout`: tipo de cada espaço, quantidade da receita, o que
falta apagado com "Falta"; o que não couber fica só na tábua). A tábua é a da aba Pratos (`CookPanel.build_dish_board`) com nome,
tempo, estrelas e ingredientes; `InvQueueButton`/`InvCookButton` cozinham AQUELE prato (`queue_entry`/`together_entry`: receita
fixa → `cook_many`, prato do motor → `cook_known_dish`), e ele continua escolhido. Se o nome não cabe em 2 linhas ao lado de 3
ingredientes, o quadro da comida sai. Sai do modo: tocar de novo, trocar de tipo ou mexer num espaço (os ingredientes de verdade
ficam). Mais pratos conhecidos do que lugares = a bandeja rola (`KnownScroll`/`KnownBar`), sem voltar ao começo.

## Livro de receitas
Mesma casca e bolinhas de 56 px; a grade de 2 colunas ganha a altura (cartões iguais aos de hoje).

## Pronto quando
Capturas em 360×737, 360×780, 390×844 e 412×915 sem FALHOU; 9 pratos inteiros à vista em 737; testes da área PASS.
