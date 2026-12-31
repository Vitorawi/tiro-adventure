# Lagoa das estrelas (31/12/2026)

Pedido do Vitor: "pensa alguma coisa melhor de progresso da pescaria, desafio de pescaria igual esse, de estrela, ir pegando peixes, pega raro, vai pegando peixes novos". Faz parte de deixar o jogo até o Dentinhos mais legal.

**Estado:** protótipo tocável pronto, esperando ele jogar. No jogo, só as regras, **desligadas** (`lake_stars.json → active: false`) e só na branch. Nada publicado.

## A ideia em uma frase
O mapa da pesca é a própria lagoa vista por dentro: cada peixe é uma sombra com três estrelas, e as estrelas abrem cantos cada vez mais fundos.

1. **Tocar no peixe** mostra os três desafios dele e o Pescar. O peixe tocado vem com certeza.
2. **Pescar** é a pesca que já existe, sem mudança.
3. **Pegou:** a régua cresce até o tamanho, as estrelas caem nos desafios e, de volta ao mapa, a sombra ganha cor e as estrelas voam para a barra do alto.
4. **Juntou as estrelas:** os troncos se abrem, o baú paga e os peixes novos aparecem.
5. **Raro:** de vez em quando um peixe de outra cor passa brilhando pelo mapa. Tem uma chance; pego, a pérola fica embaixo do peixe.

## Os desafios do Raso (até o Dentinhos)
A primeira estrela é sempre pegar; a terceira é sempre o tamanho; a do meio combina com o jeito do peixe.

| Canto | Abre com | Peixes e desafio do meio | Baú |
|---|---|---|---|
| Beirinha | começo | Lambari: sem perder nó · Barrigudinho (o comilão): 2 bolhas · Tilápia: toque rápido no azul | |
| Juncos | 4 | Cará (o tímido): sem dar susto · Mandi (o chorão): pescar à noite | 20 moedas e 3 minhocas |
| Toca | 10 | Piau: toque rápido e nenhum nó | 30 moedas e a Boinha |
| Tudo | 18 | Mestre do Raso | 60 moedas (no protótipo, também uma boia de estrelas) |

O tamanho pedido é o do peixe "Grande" de cada espécie. Uma pescaria boa acende as três de uma vez. Perder não tira nada. O Dourado da vovó aparece na Toca, sem estrelas: continua sendo o segredo dela. Meio e Fundo já têm os desafios no arquivo e continuam guardados pela vara.

## Medida com os robôs (dificuldade normal, 200 pescarias por peixe; `medida.js`)
Com o robô ajustado às partidas do Vitor, cada desafio do meio sai em 37% a 86% das pescarias; o do Piau, em 43%. Com o robô iniciante, o toque rápido sai em 2% a 5%: por isso ele ficou na Tilápia, e não no primeiro peixe (o Anzol alivia). Ninguém precisa das 18 para crescer.

## Escolhas que fiz sozinho (fáceis de mudar)
- 4 e 10 estrelas para abrir, para caberem em poucas pescarias: números em `lake_stars.json → places`.
- Primeiro raro garantido na 3ª pescaria depois dos Juncos; depois, 20% por pescaria e certeza na 8ª. No protótipo, 25%.
- Raro vale 15 moedas e a pérola, sem estrela: quem não vê um não fica para trás.
- O peixe trancado não aparece na água. Quem já o pegou antes continua podendo pescar.
- As cores dos raros são a arte do jogo com a cor girada, sem gasto de imagem.

## No jogo (branch `claude/project-thread-kla6in`)
- `game/data/lake_stars.json` (desafios, cantos, baús, raro) e `scripts/state/lake_stars.gd` (`LakeStars`, só contas).
- `GameState`: `lake_star_map(fundo)` = leitura da tela; `lake_fish_stars`, `lake_star_total`, `lake_place_error/open/ready`, `open_lake_place(id)` (baú uma vez), `lake_fish_open`, `lake_visit()`; `start_lake_cast(ajuda, peixe)`; `lake_finish` devolve também `new_stars`, `stars`, `shiny`, `visit`, `crown`.
- Save: `fishing.stars/places/shiny`, campos a mais, `SAVE_VERSION` 47. Save antigo já chega com as estrelas que os recordes provam.
- Contadores para missões e crescer: `lake_stars` (calculado, nunca somado à mão), `lake_place:<id>`, `fish_shiny`.
- Desligado, as estrelas são anotadas, mas nada fica trancado e nenhum raro passa. Ligar só junto com a tela.
- Teste `lake_stars_test`.

## Falta
1. O Vitor jogar o protótipo e dizer o que muda.
2. A tela no jogo (`YardPath` é o modelo), aberta ao tocar na lagoa, no lugar de cair direto na pescaria.
3. Ligar às missões do capítulo 6 e ao crescer, junto com a conversa de missões. Sugestão: as estrelas da lagoa somam no mesmo pedido de estrelas do quintal, para a pessoa juntar onde gosta mais.
4. O desafio do dia da lagoa continua; decidir se vira parte do mapa.

## Protótipo
Fonte em `tools/art/pesca_estrelas/prototipo/`; `python3 montar.py` monta a página com o laboratório da briga (`tools/lab_briga`). Atalhos de teste na própria página: pular a pescaria, dia/noite e recomeçar.
