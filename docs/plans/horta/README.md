# Horta nova do Sítio

**Situação: publicada em 25/12/2026, igual ao protótipo que o Vitor aprovou ("Agora sim ficou top"). A correção da pausa ao abrir a caixa (seção "Medido no jogo") veio depois e ainda não foi publicada.**

Pedido: repensar a horta inteira (interface, estrutura, desenho das plantas nascendo, colheita, símbolo de regar), clara e gostosa de usar.

## O que incomoda na horta de hoje

- Nove balões brancos cobrem as plantas, e só há dois desenhos (broto e madura).
- O menu abre em cima da horta, com espaços de 62 px; regar e colher um canteiro também abre menu.
- A colheita some num quadro. Regar não muda a terra.
- Sete placas "$" aparecem desde o começo.

## Como fica

**Cada canteiro mostra um sinal só**

| Estado | Sinal |
|---|---|
| Vazio | "+" verde em cima da terra |
| Com sede | terra clara e rachada, com uma gota |
| Crescendo | terra escura, planta em quatro fases, moldura da frente enchendo de verde |
| Pronta | planta grande e colorida, balançando |
| À venda | contorno tracejado e placa com o preço (só o próximo) |

**Plantar: caixa de sementes**

1. Tocar na terra vazia abre a caixa. A barra de abas desce, a caixa de madeira sobe e a horta sobe o necessário para nenhum canteiro ficar coberto.
2. São seis cartões por página (94×108 na tela de 360), da planta mais rápida à mais demorada, com nome e tempo. A beirada da página seguinte aparece, há setas de 44 px, bolinhas e dá para arrastar.
3. Um toque planta no canteiro da marca dourada, e a marca pula para o vazio mais perto. Tocar em outro vazio muda a marca. A caixa fecha sozinha quando não há mais vazio.
4. Puxar o cartão para cima carrega a planta e semeia por onde o dedo passar.
5. Com pedido ativo, a caixa já abre na página da planta pedida, com cartão dourado e o rosto de quem pediu. Sem pedido, abre na última página usada.
6. Só aparecem as plantas liberadas e a próxima (silhueta, cadeado e capítulo). Com até três plantas a caixa tem uma fileira e não tem páginas.
7. Com a caixa aberta, gotas, "+" e placa de venda somem. As gotas aparecem quando ela fecha.
8. Semente errada: tocar no montinho recém-plantado e escolher outra, enquanto a caixa estiver aberta.

**Regar, esperar e colher**

- Passar o dedo rega ou colhe; o primeiro canteiro tocado decide qual dos dois.
- Regou: a terra escurece de onde a água bateu e a planta cresce na hora. Tocar numa planta crescendo mostra o tempo que falta.
- Colheu: a planta agacha, estica e salta com terra; os legumes voam um a um até o cesto, que vai para quem pediu e depois para a Mochila.
- Regador (canto esquerdo) e cesto (canto direito) só sobem quando servem. Um toque faz em todos.

**Regras do jogo que não mudam:** regar uma vez por plantio corta 30% do que falta, nada morre, semente grátis, 20% de +1 com o Tiro animado, minhoca com a vara, depósito cheio colhe o que cabe.

**Decisão antiga que muda:** hoje plantar é sempre arrastar a semente. Na proposta, tocar na terra continua sem plantar nada; quem planta é o toque no cartão. Arrastar continua valendo.

## Decisões do Vitor

- Uma planta só por canteiro, no centro e assentada na terra (vários pés ficaram estranhos e pouco limpos).
- Sinal de sede: a primeira gota.
- Escolha da planta: os cartõezinhos embaixo ficaram escondidos. Pediu algo com páginas, mais claro e mais fácil de tocar. A caixa de sementes é a resposta: **aprovada** ("Agora sim ficou top").

## Referências

- [Township](https://playrix.helpshift.com/hc/en/3-township/faq/6589-planting-and-harvesting-1624983059): tocar no campo vazio abre um painel de plantas embaixo; arrastar planta vários.
- [Hay Day](https://www.gamezebo.com/walkthroughs/hay-day-walkthrough/): arrastar a semente e a foice pelos campos.
- [Nielsen Norman, carrosséis no celular](https://www.nngroup.com/articles/mobile-carousels/): só bolinhas passam despercebidas; ajuda mostrar que o conteúdo continua e ter setas.
- [Baymard, controle de páginas](https://baymard.com/learn/page-control-ui): bolinhas perdem o sentido depois de 7 ou 8 páginas. Com seis por página, isso dá folga até umas 42 plantas.
- [Animal Crossing](https://www.nookipedia.com/wiki/Watering_Can) e [Stardew Valley](https://www.nexusmods.com/stardewvalley/mods/5169): terra molhada precisa ser bem visível.

## Arquivos

- Página: `build/horta_prototipo/` (fora do git). Scripts: `build/horta_prototipo_fontes/`. `juntar.py` monta o arquivo único; `caixa.py` faz a madeira da caixa; `extras.py` recorta os legumes inventados.
- Testes com toque simulado: `jogo1.py` (Começo inteiro), `jogo2.py` e `jogo5.py` (caixa), `jogo3.py` (3, 11 e pedido), `jogo4.py` (Colher, Cheia, Fases), `tamanhos.py` (seis telas), `fluidez.py`.
- Arte original: `tools/art/horta/fonte/`. `legumes_extra.png` tem 13 plantas **inventadas só para testar a caixa com 24**; não são plantas do jogo.

## Medido no protótipo

- Sem erro de página em todos os momentos, no Chrome com toque simulado.
- Seis tamanhos de tela (360 a 430 de largura e computador): nada cortado nem canteiro coberto.
- Abrir, plantar, passar página e fechar: quadros de 18 ms, com um único quadro lento (72 ms) ao plantar. Com o processador quatro vezes mais lento, o pior foi de 54 ms.
- **Falta:** iPhone de verdade.

## Medido no jogo (25/12/2026)

Versão Web no Chrome em modo celular (390×844), processador quatro vezes mais lento, save com seis plantas ou mais liberadas. Pior quadro ao abrir a caixa e ao plantar dois canteiros:

| | Abrir | Plantar | Quadros acima de 50 ms |
|---|---|---|---|
| Antes (3 medidas) | 467 a 500 ms | 90 a 160 ms | 6 |
| Depois (11 medidas) | 53 a 126 ms | 72 a 108 ms | 3 (em duas medidas, 4 e 6) |

- **Causa:** a caixa carregava todos os desenhos no instante do toque (só a madeira levava uns 150 ms) e, quando fechava, eles saíam da memória: toda abertura pagava de novo. Além disso, a barra de abas descendo refazia a Mochila escondida em cada quadro.
- **Correção:** com o Sítio na tela, `FarmHands._load_art` carrega um desenho a cada 0,05 s (nunca com o dedo na tela) e devolve a memória quando o Sítio some. Mochila e Missões escondidas não se refazem mais, e a moldura delas usa o lugar de repouso da barra.
- **Desenho novo na caixa ou no plantio** entra em `SeedBox.art_paths()`, `PlotView.SOW_ART` ou `FarmFx.SOW_ART`; o `seed_box_test` acusa o que faltar na caixa.
- O que sobra é o jogo se atualizando quando algo é plantado (missões, avisos, salvar), igual em qualquer ação.
- Uma das 11 medidas teve um pico de 377 ms ao plantar que não se repetiu; o computador estava dividido com outros trabalhos.
- **Falta:** iPhone de verdade.

## Para levar ao jogo (feito)

1. Arte e fases das onze plantas, canteiro em camadas e fundo do Sítio sem canteiros pintados.
2. Sinais do canteiro no lugar dos balões.
3. Caixa de sementes no lugar do menu de madeira da horta (`FarmDock`).
4. Colheita com voo até o cesto e rega que escurece a terra.
5. Guia da vovó, testes e capturas nas três resoluções.
