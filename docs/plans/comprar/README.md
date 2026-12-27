# Comprar no próprio lugar

Pedido do Vitor (25/12/2026): "melhorar esses menus de comprar coisa etc, tipo podemos deixar bem mais animado e sem ficar parecendo tipo um
popup abrindo, sabe? Deixar bem fluido". Só tela e movimento: preço, material, requisito, save e economia não mudaram.

## A ideia

Nada de janela no meio com a tela escura. A câmera chega perto, a coisa à venda aparece flutuando no lugar dela e o balão das Missões
(`MissionBalloon`) sobe embaixo com uma frase, o que se ganha, o que custa e UM botão. Comprou: as moedas saem do contador, a tábua e a
pedra saem do balão, tudo entra na coisa e ela cai de verdade, com poeira. O Tiro corre para ver e a câmera volta.

| Situação | O que aparece |
|---|---|
| Dá para comprar | botão verde largo "Comprar 🪙 40" (nó `BuildUpgrade`, o que o guia procura) |
| Falta algo | "Faltam 34 moedas" / "Faltam 2 tábuas", os selos com n/m e o botão Ir (`BuyWay`) até a origem; tocar em outro selo que falta troca a frase e o destino |
| Trancado | o motivo, o cadeado e o Ir para o primeiro passo |
| Já tem | "Já é seu!" |

Chegou moeda com o balão aberto: ele muda sozinho para Comprar.

## Os quatro jeitos (escolhidos sozinhos)

- **No mundo** (`mode "world"`): a construção está na sala à vista. Com duas ou mais à venda, as setas (ou arrastar o balão) passam de uma
  para a outra e a câmera desliza. Ampliação (geladeira maior, silo maior): a própria construção se anima e cresce.
- **Dentro de um painel** (`mode "ui"`, `BuyBalloon.open(id, controle)`): o balão aponta para o espaço trancado tocado e o painel continua
  aberto (fila da cozinha e das estações). O cadeado fica por cima até a última moeda bater nele.
- **Sem o lugar à vista** (`mode "stage"`): um degradê claro sobe do pé da tela e o desenho grande fica em cima do balão (Mochila → Ampliar).
- **Loja** (`BuyShop.open_shop("petshop")`): o Tiro prova a roupa da vez (`PetAnimator.try_on`, não muda o save); ração e bolsinha aparecem
  ao lado dele. Comprou, ele sai vestido e a loja continua aberta, com Vestir/Tirar.

## O cadeado e o balãozinho do mapa

Pedido do Vitor (25/12/2026): "muda também esse símbolo meio morto do cadeado, deixar algo mais animado e bonito".

- Um desenho só no jogo inteiro (`tools/cadeado_art.py`), com a fechadura em forma de patinha. `Padlock` cuida do movimento.
- **Tocou e segue trancado:** balança pendurado e a argola tenta abrir. **Comprou:** a argola estala para cima, ele pula e cai.
- **Sozinho:** um balancinho com brilho a cada 3,4 s, só no cadeado que importa (o do balão, o próximo espaço da fila, o do mapa).
- **No mapa (`BuyMark`):** falta moeda ou material = cadeado; já dá para comprar = ele abre na hora e o balão vira verde com "+".
- Com "Menos animação" nada balança; o estado certo aparece direto.

## Onde mexer

| Quero | Vá para |
|---|---|
| Frase ou plaquinha de uma compra | `data/buy.json` (`upgrades`, `wear`, `pack`: `say` até 44 letras, `gain` opcional) |
| O que o balão mostra (estado, falta, Ir) | `scripts/ui/buy_info.gd` (`BuyInfo.of/way/gains/shop_offers/buy`), só consulta |
| O balão, as setas, o voo das moedas | `scripts/ui/buy_balloon.gd` (`BuyBalloon.open/current/close_current`) |
| A coisa flutuando e a queda | `scripts/world/buy_ghost.gd` + `assets/shaders/buy_ghost.gdshader` |
| A câmera e o que está à venda na sala | `RoomView.frame_spot/unframe_plots/buy_sprite/buy_spots/hush_balloons` |
| Pet shop | `scripts/ui/buy_shop.gd` |

Ninguém precisa saber do balão: `Events.sheet_requested.emit(título, ProgressionUi.purchase(id))` continua valendo; a `Sheet` vê a meta
`purchase` e abre o balão. O canteiro à venda segue na faixa da horta (`FarmHands`, `RoomView.sell_plot`). Os menus do quintal, truques e
brincadeiras ainda usam a janela `PurchaseCard`.

No `MissionBalloon` entraram três chaves opcionais (as Missões não as usam): `btn_cost` (botão largo com moeda e preço), `label` nos
prêmios (texto no lugar do número) e `plate_left`; e `aim(x)`, que leva o rabinho para o vão entre o nome e a plaquinha.

## Ampliar: a trilha dos níveis (27/12/2026)

Pedido do Vitor: um padrão para tudo que se amplia, com o progresso bem visual, e fácil de achar.

- `LevelBalloon` (`scripts/ui/level_balloon.gd`): um desenho por nível. Colorido já tem, dourado é o próximo, a lápis são os que faltam. Tocar
  num nível diz o que ele dá. Ao ampliar, a linha enche e o desenho ganha cor.
- `BuyInfo.levels(id)` monta a cadeia pelos requisitos. Só vai em `data/buy.json → chains` a que não dá para deduzir. A primeira construção
  não é nível.
- Achar no mapa: seta verde `UpMark` em cima do que já dá para pagar (`RoomView.upgrade_spots`, `_payable_level`). Falta material: o balão diz
  quanto e o Ir leva aonde ele nasce.
- Mochila: `ExpandStorage` verde (dá para pagar) ou laranja (falta algo), sempre abrindo este balão.

## Regras do movimento

As mesmas das Missões (`docs/plans/missoes/README.md`): balão 190 ms, voo 470 ms com arco de 34 px, câmera 480 ms. Nada escurece; os outros
balões do mundo somem enquanto a compra fala; avisos do jogo saem na faixa do alto ou esperam, nunca em cima do botão. Com "Menos animação"
a compra é direta.

## Divisão com as outras conversas

Banca (venda, compra, encomendas e carroça) e galinheiro (compra de animais) têm conversas próprias.

## Testes e vídeo

- `tests/buy_balloon_test.gd` (suíte, área `shops`): dados, falta → compra, desistir, Menos animação, fila, Mochila, setas e pet shop.
- `tests/buy_video.gd -- --cena=casa|sitio|depois|fila|mochila|roupas|niveis|estados` com `--fotos=<pasta>` ou `--quadros=<pasta>` (filme quadro a quadro).
