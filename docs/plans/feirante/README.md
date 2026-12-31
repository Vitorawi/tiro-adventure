# Banca do Feirante: pedidos, encomenda surpresa e nível

Feita em 31/12/2026 a partir do protótipo que o Vitor aprovou ("Eu gostei... deixar ele bem claro"). Só na branch até ele dar o OK.

**Ideia.** A comida é feita na cozinha. A banca só mostra o que ele quer, recebe o prato pronto e mostra o quanto a pessoa evoluiu.
Qualquer prato pode ser dado: ele prova, dá corações, e os corações sobem o nível.

## O que tem na tela (de cima para baixo)

1. **Feirante** com o balão de fala.
2. **Faixa do nível**: medalha com o número, barra de corações e o próximo prêmio. Tocar abre a página dos cinco níveis.
3. **Encomenda surpresa**: um cliente (vovó, Nina ou Laís) e duas ou três tampas. Todo prato dado ajuda: ingrediente certo levanta a tampa;
   parecido deixa uma pista; errado vai para "Não tem". Acertou quando um prato só leva todos. Poucos pratos = mais estrelas.
4. **Dois pedidos simples** ("Sopinha", "Algo com milho"). Trocam assim que são atendidos.
5. **Prateleira** com os pratos prontos. Tocar escolhe, "Dar" entrega. Sem prato pronto, o botão é "Cozinhar".

A encomenda surpresa só chega depois da primeira entrega, para a pessoa aprender uma coisa por vez. O pedido de madeira (capítulo 15)
continua, num cartão próprio.

## Números (`game/data/merchant.json`)

| O quê | Quanto |
| --- | --- |
| Corações de um prato | gosto de cada ingrediente (0, 1 ou 3), dupla +3, novidade +2, estrelas do Cozinhar junto +0/1/3; repetido vale metade |
| Pedido simples | +4 corações e +6 moedas |
| Encomenda | 1, 2 ou 3 estrelas: +10/15/20 corações e +15/25/40 moedas (metade se a pessoa ainda não tem o Inventar) |
| Níveis | 0, 30, 100, 220 e 400 corações; prêmio de 30, 50, 80 e 120 moedas e ingredientes |

**Ele só pede o que dá para fazer** (`GameState._merchant_pantry/_merchant_reach`): ingrediente de semente só depois de comprada, peixe grande só
depois de pescar um, leite só depois da primeira ordenha. Antes do Inventar, só combinações que são receita.

## Onde fica

| Parte | Arquivo |
| --- | --- |
| Contas puras | `scripts/state/merchant_rules.gd` |
| Estado e ações | `GameState`: `merchant_level/asks/closed/shelf/known/best`, `give_dish(_error)`; guardado em `week.merchant` (campo a mais, `SAVE_VERSION` 47) |
| Tela | `scripts/ui/merchant_board.gd` (dentro da `MarketStall`), `scripts/ui/dish_card.gd` |
| Varal da cozinha | `KitchenOrders._cart()`: os mesmos pedidos; na encomenda, as tampas abertas já vão para a panela |
| Testes | `tests/merchant_test.gd`; quem joga nos outros testes e robôs é `tests/helpers/merchant_player.gd` |
| Fotos e filme | `tests/merchant_shots.gd` (`-- --only=...`, `-- --video`) |

Nós para testes: `MerchantBoard`, `ClosedOrder`, `Lid_<i>`, `Ask_<i>`, `DishShelf`, `DeliverOrder`, `LevelOpen`.

Contadores: `cart_delivery` (pedido simples atendido), `cart_special` e `merchant_closed` (encomenda acertada), `cart_special_3stars`,
`merchant_level` (1 a 5; serve para missão e para o crescer).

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
chegaram a Dentinhos sem erro. Nenhum prêmio precisou mudar. Na conta de 1 estrela, uma das 18 parou por falta de cenoura do próprio
robô (não de moeda); a versão antiga também teve duas execuções com erro.

## Falta

O Vitor jogar, calibrar os números dos níveis e ver no iPhone.
