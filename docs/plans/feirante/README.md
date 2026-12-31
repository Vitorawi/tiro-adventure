# Banca do Feirante: pedidos, encomenda surpresa e nível

Feita em 31/12/2026 a partir do protótipo que o Vitor aprovou ("Eu gostei... deixar ele bem claro"). Só na branch até ele dar o OK.

**Ideia.** A comida é feita na cozinha. A banca só mostra o que ele quer, recebe o prato pronto e mostra o quanto a pessoa evoluiu.
Qualquer prato pode ser dado: ele prova, dá estrelas, e as estrelas sobem o nível. **Só existe uma conta: a estrela** (31/12, pedido do Vitor:
"mais claro o progresso... quantas estrelas você já conseguiu, subindo de nível"; antes eram corações e estrelas).

## O que tem na tela (de cima para baixo)

1. **Feirante** com o balão de fala.
2. **Faixa do nível**: o número, todas as estrelas já ganhas, "faltam 5 para o nível 4", um lugar por estrela do nível (10 ou 20) e o próximo prêmio.
   Ao dar um prato, uma plaquinha diz o porquê de cada estrela, e elas voam uma a uma e acendem os lugares. Tocar abre os dez níveis.
3. **Encomenda surpresa**: um cliente (vovó, Nina ou Laís) e duas ou três tampas. Todo prato dado ajuda: ingrediente certo levanta a tampa;
   parecido deixa uma pista; errado vai para "Não tem". Acertou quando um prato só leva todos. Quanto menos pratos, mais estrelas (o número na estrela grande do cartão).
4. **Dois pedidos simples** ("Sopinha", "Algo com milho"). Trocam assim que são atendidos.
5. **Prateleira** com os pratos prontos. Tocar escolhe, "Dar" entrega. Sem prato pronto, o botão é "Cozinhar".

A encomenda surpresa só chega depois da primeira entrega, para a pessoa aprender uma coisa por vez. O pedido de madeira (capítulo 15)
continua, num cartão próprio.

## Números (`game/data/merchant.json`)

| O quê | Quanto |
| --- | --- |
| Estrelas de um prato | provou +1; prato novo +1; tem algo que ele adora +1; dupla que combina +1; feito junto com 3 estrelas +1. Repetido vale só o "provou" |
| Pedido simples | +2 estrelas e +6 moedas |
| Encomenda | cada tampa aberta +1; acertar +6, +4 ou +2 e 40, 25 ou 15 moedas (metade se a pessoa ainda não tem o Inventar) |
| Níveis | 10: aos 10, 20, 40, 60, 80, 100, 120, 140 e 160; prêmio de 15 a 40 moedas e ingredientes |

**Ele só pede o que dá para fazer** (`GameState._merchant_pantry/_merchant_reach`): ingrediente de semente só depois de comprada, peixe grande só
depois de pescar um, leite só depois da primeira ordenha. Antes do Inventar, só combinações que são receita.

## Onde fica

| Parte | Arquivo |
| --- | --- |
| Contas puras | `scripts/state/merchant_rules.gd` |
| Estado e ações | `GameState`: `merchant_level/stars/asks/closed/shelf/known`, `give_dish(_error)`; guardado em `week.merchant` (campo a mais, `SAVE_VERSION` 47) |
| Tela | `scripts/ui/merchant_board.gd` (dentro da `MarketStall`), `scripts/ui/dish_card.gd` |
| Varal da cozinha | `KitchenOrders._cart()`: os mesmos pedidos; na encomenda, as tampas abertas já vão para a panela |
| Testes | `tests/merchant_test.gd`; quem joga nos outros testes e robôs é `tests/helpers/merchant_player.gd` |
| Fotos e filme | `tests/merchant_shots.gd` (`-- --only=...`, `-- --video`) |

Nós para testes: `MerchantBoard`, `ClosedOrder`, `Lid_<i>`, `Ask_<i>`, `DishShelf`, `DeliverOrder`, `LevelOpen`.

Contadores: `cart_delivery` (pedido simples atendido), `cart_special` e `merchant_closed` (encomenda acertada), `cart_special_3stars`,
`merchant_level` (1 a 10; serve para missão e para o crescer).

Os pedidos de prato por dia do `cart_catalog` ficaram nos dados, sem uso; só os de madeira valem.

## Decisões tomadas enquanto ele viajava (fáceis de mudar)

- Uma encomenda por vez, e ela não vence: não há pressa nem castigo.
- "Encomenda surpresa" no texto, porque "fechada" podia parecer loja fechada.
- As missões do capítulo 9 usam a encomenda nova; a meta de quantidade não mudou.

## Moedas na primeira semana (robô por sessões, 31/12/2026)

Média de seis sementes por perfil, até Dentinhos. "Antes" é a `main` ea3c6c54. O robô sempre acerta a encomenda de primeira;
por isso a última coluna refaz a conta com ela pagando sempre o mínimo (1 estrela).

| Perfil | Antes: total (carroça) | Banca nova: total (carroça) | Nova, só 1 estrela |
| --- | --- | --- | --- |
| regular | 1079 (551) | 1260 (713) | 1012 (508) |
| muito | 1242 (723) | 1467 (935) | 1259 (722) |
| perde_dia | 1076 (541) | 1335 (785) | 1165 (608) |

A banca segue com 50% a 64% da renda, faltou moeda tantas vezes quanto antes (uma ou duas, sempre pouco) e as 18 execuções da banca nova
chegaram a Dentinhos sem erro. Nenhum prêmio precisou mudar naquela hora. Com a conta em estrelas e dez níveis (mesmo robô, na versão que juntou as três frentes),
a carroça rende 741, 774 e 715, perto dos 708, 843 e 768 de antes da troca. Na conta de 1 estrela, uma das 18 parou por falta de cenoura do próprio
robô (não de moeda); a versão antiga também teve duas execuções com erro.

## Falta

O Vitor jogar, calibrar os números dos níveis e ver no iPhone.
