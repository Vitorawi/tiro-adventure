# A caixa do Feirante (01/01/2027)

Pedido do Vitor: repensar o Feirante para dar vontade de **criar pratos novos e entregar**, com desafio e evolução à vista. Ele
aprovou o protótipo em 01/01 às 15:18 ("Gostei podemos implementar"). Vale sobre TODAS as descrições antigas de pedidos de prato
da carroça (E10, "Economia da primeira semana", gorjeta com truque, "Encomenda surpresa").

## Como é para quem joga
- A carroça abre na **caixa**: três lugares, três tipos de prato e os ingredientes que podem ser usados, com quantos de cada.
- "Seus pratos prontos" ficam logo embaixo: um toque e o prato vai para o lugar dele. O que não cabe mostra o ingrediente que barra.
- Lugar vazio ou **Inventar** abrem a aba Inventar da cozinha, que é a de sempre: mesmo motor, mesmo menu, nada novo dentro dela
  (pedido do Vitor, 01/01/2027, 16:44). Não existe cozinha do Feirante.
- O que a caixa pede aparece **no alto, no varal dos pedidos**, num bilhete largo (`KitchenRail.BoxTicket`): os três pratos (feito,
  o da vez, os que faltam), só os ingredientes que valem e quantos ainda dá para usar. A conta desce com o que entra na panela, e a
  frase avisa ("Abóbora não vale!", "Acabou a cenoura!", "Esse vale!"). Dica comprada fica acesa. Prontos os três, **Levar** volta à caixa.
- Toda caixa vale **6 estrelas**. Cada **dica** conta um ingrediente e tira uma (nunca vale menos de 1). Repetido ou faltando tira 2.
- Fechou com 6: **presente surpresa**. As estrelas sobem o nível (marcador pequeno no alto à esquerda; tocar abre o detalhe); cada nível dá um prêmio e a caixa fica mais bonita.
- Barra de baixo: Encomenda · Comprar · (Madeira, quando há pedido) · Sair. Não há Vender: isso é com a vovó.

## Regras
- `BoxRules` (`scripts/state/box_rules.gd`, puro) + `data/merchant_box.json` (níveis, prêmios, presentes, quem encomenda).
- Só entram ingredientes e tipos que a pessoa já abriu e **sempre há um jeito de fechar com 6**.
- Jeitos de fechar, do nível 1 ao 10: 39, 22, 15, 11, 8, 6, 4, 3, 2, 1. Níveis 5, 7 e 9: um de cada ingrediente.
- **Primeira caixa sem espera:** enquanto nenhuma caixa foi mandada, cada prato fica pronto na hora (`first_seconds` 0), porque o
  fogão ainda tem um lugar só na fila. Depois valem os tempos de sempre.
- Nível 4 dá o **mordedor** do Dentinhos (única origem dele).
- As estrelas da caixa são só dela: não somam nas 25 do Dentinhos (`play_stars` = quintal + lagoa).
- `GameState`: `box_open/box_view/box_shelf/box_put/box_take/box_tip/box_send/box_open_gift/box_level/box_stars`; cozinha:
  `box_check/box_keeps/box_left/box_fit`. Contadores `box_put`, `box_tip`, `box_closed`, `box_full`, `box_gift`, `box_level`
  (este calculado; em teste e DEV use `_dev_box`). Save em `week.box`, campo a mais, `SAVE_VERSION` 47.
- `cart_catalog` ficou só com os pedidos de **madeira** (Praça e mata). O motor ainda aceita `dishes`, sem uso.

## Tela
- `BoxBoard` (`scripts/ui/box_board.gd`) dentro da `MarketStall` (`kind` "cart"). Arte em `ui/market/box/`, gerada por
  `tools/feirante_caixa_art.py` a partir de `tools/art/feirante_caixa/` (Scenario).
- Tutorial: `box_guide.gd` e `week_tutorials.json`, falando com a tela pelo grupo `box_board` (`guide_state`, `tutorial_rect`,
  `guide_say`).

## Missões
Cap. 3 conhecer o Feirante, inventar um prato e mandar a primeira caixa; cap. 7 nível 2; cap. 9 nível 3; cap. 11 nível 4 e dar o
mordedor ao Tiro. Extras: três caixas e uma caixa cheia.

## Ele já recusou
Montar prato na banca, balança com rivais, frase com pistas, cartela de bingo, desafio de contagem, mapa de botões, adivinhar o
preferido, cozinha própria do Feirante, Vender no Feirante.

## Testes
`box_test` (regras e economia), `box_lesson_test` (primeira caixa pelo guia), `cart_test`, `cart_arrival_test`. Fotos e filme:
`tests/box_shots.gd` (`-- --only=abre,cheia,fecha,presente,fim,comprar`).
Falta: o iPhone de verdade e o Vitor jogar.

## Comprar na mesma cena (02/01/2027)

**Comprar do Feirante na mesma cena da Encomenda (02/01/2027, só na branch `claude/project-thread-mp2xlb`, em cima da 0.1.7, esperando o Vitor ver).** Pedido dele: trocar de aba e mudar "só a interface da compra em si", com o mesmo personagem e o mesmo fundo. Na carroça existe UMA cena, a da `BoxBoard` (Feirante, fundo, nível, moedas, "?" e balão), em todas as abas; `BoxBoard.set_shop(true)` só esconde o que é da caixa (`_job`) e a `MarketStall` põe o balcão no lugar dela (`_shared`). Fala, comemoração e moedas da compra passam pela `BoxBoard` (`shop_say`, `cheer`, `land_coins`); o "?" em Comprar volta à Encomenda e explica. As bancas da vovó e da Vila não mudaram. `SAVE_VERSION` 47.
