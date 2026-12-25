# Banca nova: vender e comprar

**Situação (25/12/2026): no jogo, na branch `claude/project-thread-hawyw3`, esperando o OK do Vitor. Nada foi publicado.**

Pedido do Vitor: deixar a banca de compra e venda no mesmo padrão das missões e do menu, "uma tela mega linda e animada para compra e venda".
Só a tela mudou: preços, limites, prêmios, falas de missão e save são os mesmos (`SAVE_VERSION` 47).

## Como é

Uma tela cheia, sem janela por cima e sem fundo escuro: o toldo em cima, quem vende grande atrás do balcão com um balão curto, a cesta no
meio, uma placa com UM botão e os produtos em cartões com páginas. A barra das abas dá lugar a três discos (Vender, Comprar e Sair).

| Lugar | Quem | Discos |
| --- | --- | --- |
| Banca do Sítio | vovó Bloblo, toldo verde | Vender · Comprar · Sair |
| Banca da Vila | Feirante, toldo vermelho | Vender · Comprar (quando há o que comprar) · Sair |
| Carroça | Feirante, toldo vermelho | Pedidos · Comprar · Sair |

**Vender.** Tocar num produto joga um na cesta; segurar joga vários. Dá para juntar produtos diferentes e vender tudo de uma vez. O cartão mostra
quanto ainda sobra, a placa mostra a conta e "Tudo" leva o resto do último. Vender: os produtos voam para a pessoa, ela paga e as moedas voam
para o contador.

**A notinha** (pedido do Vitor em 25/12: "uma notinha que aparece do lado com os itens, quantidade e valores, que facilita tirar"). Com o primeiro
produto na cesta, a cesta e a pessoa vão para a esquerda e um papel preso por alfinete cai do lado direito: uma linha por produto, com o desenho,
quantos e quanto vale. O − tira um (segurar tira vários) e o × tira o produto inteiro; o que sai volta voando para o cartão. O papel cresce e
encolhe com as linhas; se não cabem todas, "1 de 2" com a seta vira a página. Enquanto ela está ali, o balão da fala some (o lugar é o mesmo). Ao
vender, a patinha carimba a notinha e ela voa para a mão de quem comprou. Em Comprar é um pacote por vez, então ficam o − e o + do balcão.

**Comprar.** Um pacote por vez. O mesmo botão muda conforme o que falta: verde "Comprar", laranja "Vender" (faltam moedas), "Ver" (depósito
cheio) ou "Ir" (falta material). Comprar: as moedas saem do contador para a mão de quem vende e o produto pula na sacola de papel. Dá para levar
outro igual sem esperar. Kit (galinheiro, caminha) termina com a placa dourada e o Ir.

**Carroça.** Três bilhetes presos por alfinete (verde = já dá para entregar, dourado = especial). A cesta mostra os pratos do pedido; o que falta
fazer aparece só como sombra. "Entregar" carimba a patinha no bilhete; se falta prato, o botão é "Cozinhar". A gorjeta do truque continua igual.

O que uma missão pede vem primeiro na lista, com o rostinho de quem pediu.

## Onde fica

| Parte | Arquivo |
| --- | --- |
| A tela | `scripts/ui/market_stall.gd` (`MarketStall.make(where, aba, pacote)/current()/close_current()`; `where` = `farm`, `village` ou `cart`) |
| Cartão | `scripts/ui/page_card.gd` (`PageCard.dress({...})`) |
| Notinha da venda | `scripts/ui/sale_note.gd` (`SaleNote.fill(linhas, foco, altura)`; sinais `less/out/holding`; quem mexe na cesta é a banca, em `_remove`) |
| Bilhete da carroça | `scripts/ui/order_note.gd` (`OrderNote extends PageCard`) |
| Páginas de cartões | `scripts/ui/card_pager.gd` (`CardPager.fill(lista)`, `turn`, `show_id`; sinais `tapped/held/turned`). Reutilizável em outra tela |
| Portas de entrada | `SellUi.build(mundo)` e `OrdersUi.build_cart()`; a `Sheet.open` reconhece a tela e abre em cheio |
| Falas | `data/stage.json` |
| Arte | `tools/art/banca/fonte/` → `tools/banca_art.py` → `assets/sprites/ui/market/`; itens novos ligados em `data/quest_art.json` |

**Abrir com um item já na cesta** (o Vender do detalhe de um item): `Places.go({"world": "farm", "place": "market:sell", "item": "carrot"})`. Entra 1 na
cesta, na página dele; item que não se vende abre a venda comum. Pacote da aba Comprar continua sendo `shop:<pacote>`.

Nomes que os testes e o guia usam: `ShopScreen`/`CartScreen`, `SellBoard`/`CartBoard`, `SellGrid`/`BuyGrid`/`OrderGrid`, `Sell_<item>`, `Buy_<pacote>`,
`Order_<pedido>`, `Minus`/`Plus` (só em Comprar), `QuantityMax`/`QuantityValue`, `SaleNote`, `Line_<item>` (`LineCount`, `LineValue`), `NoteMinus_<item>`,
`NoteOut_<item>`, `NoteMore`, `PlateHint`/`PlateName`/`PlateNote`, `SellTotalValue`/`BuyTotalValue`/`OrderReward` e
`NotebookTab_sell|buy|orders`/`CloseButton`. **O botão da placa troca de nome** conforme o que faz: `SellSelected`, `BuyItem`, `Locked_BuyItem` (meta `reason`),
`DeliverOrder`, `Locked_DeliverOrder`, `KitAssemblyGo`, `GoHarvest`. Nada vem escolhido ao abrir (só o pacote do "Ir" ou o pedido da vez).

Regras de desenho: tudo é medido numa tela de 360 de largura e ampliado junto (`_canvas`); quem muda o jogo é o `GameState`, ANTES da dança; com
Menos animação nada voa. Enquanto a banca está aberta, avisos comuns esperam (só erro aparece) e as telas de trás ficam pausadas.

## Testes e capturas

- `market_stall_test` (toque real: vender, segurar, Tudo, virar página, comprar, faltar moeda, carroça, casca de volta ao normal), `shop_test`, `market_test`,
  `cart_test`, `fishing_rod2_test`, `farm_week_test`, `farm_market_label_test`, `week_tutorial_test`, `guide_layers_test`.
- Fotos com medidas: `tests/market_stall_shots.gd -- --out=banca [--only=sell,buy,cart,village,empty]`, nas três resoluções. Filme: a mesma com `--video --fixed-fps 30`.

## Fora daqui

- **Encomendas da Vila e Minha banca** (capítulo 18 em diante) continuam no visual anterior; cabem neste mesmo molde se o Vitor quiser.
- Loja de animais, pet shop e compra de construções são da conversa dos menus de compra.
- Falta conferir no iPhone de verdade.
