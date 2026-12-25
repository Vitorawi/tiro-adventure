# Galinheiro novo: o quintal vivo

Pedido do Vitor (25/12/2026): "repensa toda tela do galinheiro (que será aproveitado depois pela vaca, não precisa agora) [...]
deixar ela bem mais legal, a parte de comprar animal, a parte de acompanhar, os alimentos [...] extremamente mais fluida e
animada e que casa com esse novo padrão nosso".

Tocar no galinheiro **entra** nele. A bandeja de madeira virou um quintal de verdade, no lugar do mapa: o contador de moedas, a
faixa do pedido e as abas continuam. Regras, preços, tempos, história e save não mudaram (`SAVE_VERSION` igual).

## O que a pessoa faz

| Quero | Toque | O que acontece |
|---|---|---|
| Pegar ovo sem entrar | no galinheiro, no mapa, com o balão de ovo pronto | todos os ovos pulam para o cesto da horta e vão à Mochila |
| Entrar | no galinheiro sem ovo pronto (ou no Ir) | a câmera chega perto e o quintal se abre; elas cumprimentam |
| Dar milho a todas | no balde (canto esquerdo) | o milho voa, elas correm, bicam grão por grão e voltam para o ninho |
| Dar a uma só | na galinha com fome (ou arrastar um punhado do balde) | só ela come |
| Acompanhar | olhar | chocando = olho fechado, tempo embaixo do ninho e o ovinho enchendo; pronto = "Có có!" e o ovo à vista |
| Pegar ovo | no ninho, passando o dedo pelos ninhos, ou no cesto (canto direito) | o ovo pula para o cesto; o cesto passa em quem pediu e vai à Mochila |
| Comprar | no ninho com a placa de preço | a câmera chega perto, a galinha entra andando e UM botão compra; setas trocam a raça |
| Raça trancada | seta | sombra da galinha e uma barrinha "Pegue 3 de 8" |
| Sem milho | no balde vazio | "Acabou o milho" e Plantar, que abre a caixa de sementes já no milho |
| Ampliar | na placa Ampliar (só quando já dá para comprar) | a compra de sempre; os dois ninhos novos caem do céu |
| Carinho | em qualquer galinha | sorriso, pulinho e corações |
| Sair | na plaquinha de seta com a casinha da vovó, numa aba ou no Ir da faixa | volta para o mapa |

No mapa, com ovo pronto, o toque já pega tudo (pedido do Vitor, 25/12/2026; `RoomView._pick_shelter`). Se a Despensa estiver cheia,
o aviso sai e o toque entra no quintal, para a compra e o milho não ficarem presos.

A mãozinha só aparece nas primeiras vezes e depois de 2,6 s parado. Um sinal por galinha. Um botão por balão.

## Código

- `game/data/pens.json`: um bloco por abrigo com tela própria (lugares, receita, ração, produto, textos). Quem está aqui abre a
  `PenScreen`; quem não está (hoje o curral) segue na `StationTray`.
- `game/scripts/ui/pen/pen_screen.gd` (`PenScreen`): a tela, os toques, os botões de canto (os mesmos da horta,
  `FarmHands.CornerButton`) e a compra. `PenScreen.open_for(sala, abrigo, sprite)`, `current()`, `close_current(na_hora)`,
  `handles(abrigo)`. Porta de entrada: `RoomView.open_station_tray`.
- `pen_yard.gd` (`PenYard`): o quintal de 360 de largura; lê o `GameState` e mostra. `look[i]` = hungry, feast, laying, ready.
  Quem mora em qual ninho fica fixo na sessão mesmo que o elenco do jogo mude de ordem (`slot_of`).
- `pen_spot.gd` (`PenSpot`): ninho, ovos, tempo, pensamento e placa. `pen_balloon.gd` (`PenBalloon`): o balão de baixo.
- `pen_hen.gd` (`PenHen`): a galinha em sete peças, animada por código (andar, ciscar, bicar, pular, chocar, festa) por uma lista
  de passos (`then({"do": "walk", "to": ...})`). `pen_fx.gd` (`PenFx`): cesto, ovos, penas, corações, moedas (o motor é o `FarmFx`).
- `GameState.collect(abrigo, lugar)`: com `lugar` recolhe só o lote daquele animal; sem ele, tudo como antes.
- Com o quintal aberto a sala do mapa fica escondida e não desenha.

Nós para testes: `PenScreen`, `PenYard`, `Spot_<i>`, `Hen_<i>`, `PenFeed`, `PenBasket`, `PenBack`, `PenBalloon`, `PenBuy`,
`Locked_PenBuy` (meta `reason`), `PenPrev`, `PenNext`, `PenClose`.

## Arte

Folhas geradas no Figma em `tools/art/galinheiro/fonte/` (galinha branca em peças, quintal, objetos); `tools/galinheiro_art.py`
recorta, pinta a ruiva e a preta a partir da branca e grava em `game/assets/sprites/ui/pen/`. 3 px do arquivo = 1 unidade.
`-- --previa` monta as três galinhas em `build/galinheiro/previa.png`.

## Para o curral, depois

1. Bloco `cow_barn` no `pens.json` (ração trigo, produto leite, lugares, textos, chão).
2. O boneco da vaca: classe com o mesmo contrato do `PenHen` (`dress`, `then`, `halt`, `busy`, `crown`, `middle`, `hit`, `low`,
   `sleepy`, `peek`, `smile`, `cluck`) e a escolha da classe em `PenYard._new_hen` e `PenScreen._call_candidate`.
3. No lugar do ninho, a cama de feno e o balde de leite (`PenSpot` recebe os desenhos pelo JSON).
4. As lições `cow_buy` e `cow_feed` apontam `Buy_cow_white` e `AnimalAction`, que são da bandeja antiga.

## Testes e filme

`game/tests/pen_test.gd` (toque de verdade; `-- --only=buy` roda uma parte). Filme e telas do jogo:
`game/tests/pen_film.gd` (`-- --cena=dia|comprar`, `-- --fotos=<pasta>`).
