# Lagoa das estrelas (31/12/2026)

Pedido do Vitor: "pensa alguma coisa melhor de progresso da pescaria, desafio de pescaria igual esse, de estrela, ir pegando peixes, pega raro, vai pegando peixes novos". Faz parte de deixar o jogo até o Dentinhos mais legal.

**Estado:** protótipo tocável e tela no jogo prontos, **ligados na branch** (`lake_stars.json → active: true`), esperando o Vitor ver. Nada publicado. Para desligar tudo de uma vez: `active: false` (as estrelas seguem anotadas e a lagoa abre como antes).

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
- **Tela:** `LakeMap` (`scripts/ui/lake_map.gd`), filho da `LakeGame`, fase `"map"`: um desenho só com `LakePen`; tudo que se toca está em `spots` e age por `press(alvo)`. Tocar na lagoa abre o mapa (na primeira pescaria da vida, a vovó ensina antes); Pescar chama `LakeGame.cast_for(peixe)`; o X da lagoa e o cartão voltam ao mapa (`to_map`), que conta o que mudou por uma fila de passos (`_cue`). O `GameState` já pagou antes.
- **Cartão do fim:** `lake_star_result.gd` (papel liso, sem moldura com placa e sem escurecer a lagoa), com a régua, a bandeirinha do tamanho e os três desafios. "Oba!" quando há novidade; senão, Lagoa ou De novo.
- **Lugares e números:** `lake_stars.json → map` (posição e largura de cada peixe, altura dos troncos), `places`, `fish` (desafios), `shiny`, `size_pity`. Meio e Fundo se arrumam sozinhos em duas colunas quando a vara chega.
- Peixe que uma missão pede ganha um "!" e a mãozinha, e pode ser pescado mesmo com o canto fechado.
- Arte: `tools/pesca_estrelas_art.py` (raros com a cor girada, estrelas e ícone da régua, em `ui/lake`).
- Testes `lake_stars_test` (regras) e `lake_map_test` (toque real; `-- --shots=<pasta>` grava as fotos); filme `lake_map_film.gd`.

## O que mudou na volta crítica (31/12)
- A estrela do tamanho dependia só da sorte. Agora, depois de 3 peixes daquela espécie sem ela, o próximo vem grande (`size_pity`).
- Quem fica 7 segundos parado no mapa vê a mãozinha num peixe com estrela para ganhar.
- O raro passa no vão entre dois cantos, sem tampar ninguém.

## Falta
1. O Vitor ver e dizer o que muda; iPhone de verdade.
2. Feito em `claude/project-thread-pzbg2x`: missão `week_reeds` no capítulo 6, e as estrelas somam com as do quintal no pedido do Dentinhos (`play_stars`).
3. Raros do Meio e do Fundo (a arte só tem os seis do Raso).
4. Robôs da campanha e do simulador não abrem os baús da lagoa; não rodados.

## Protótipo
Fonte em `tools/art/pesca_estrelas/prototipo/`; `python3 montar.py` monta a página com o laboratório da briga (`tools/lab_briga`). Atalhos de teste na própria página: pular a pescaria, dia/noite e recomeçar.

## Escolher a vara e a fundura (31/12/2026, vale sobre o que está acima)

Pedido do Vitor depois de jogar o protótipo: "Cada vez que a gente abrir estrela, a gente vai abrindo mais pra baixo, vai abrindo outro tipo de vara [...] tem que funcionar bem pra eu poder escolher a vara antes [...] até onde eu quero ir [...] eu gosto de decidir."

- **Uma lagoa só.** Ele perguntou se devia ser menos separado. Sem troncos no meio, a fundura vira um gesto: descer o dedo. O que falta abrir fica escuro, com uma plaquinha.
- **Vara = água.** Não existe escolha errada: cada vara é de uma água e a isca vem junto. Tocar na vara leva até lá; descer até a água de outra vara que a pessoa já tem troca sozinho.
- **Quem está perto da isca acende** (128 u para cima e para baixo) e um deles vem com certeza, de preferência um com estrela faltando. Tocar num peixe continua mostrando os três desafios.
- **Boa pesca e um grande** seguem valendo estrela, com esses nomes nos cartões.
- **Estrelas:** 4, 8, 12 (molinete), 20, 28 (pescador), 38, de 54.
- **Medida (robô que escolhe quem tem estrela faltando, pescaria sorteada, uma partida só):** molinete na 11ª pescaria, Pedras na 19ª, vara do pescador na 23ª, Abismo na 38ª.
- **História:** a vara de molinete pode chegar antes do capítulo 15; aí os passos de fazer a vara e de pegar um peixe grande já contam como feitos. A bancada continua valendo para quem não juntou as estrelas.
- **Falta:** raros do Meio e do Fundo, iPhone, campanha e simulador.


## Ideia nova em prévia: quanto melhor você pesca, maior ele fica (31/12/2026)

Só na prévia (`tools/art/pesca_estrelas/prototipo/`, montar com `python3 montar.py`), esperando o Vitor jogar. O jogo ainda usa os desafios antigos.

- Na briga o peixe **cresce na tela** conforme a pessoa joga bem e encolhe um pouco quando ela erra, sem sorte. Contas em `tamanho.js`.
- **Três estrelas (pedido do Vitor, 31/12 à noite):** 1ª Pegou; 2ª **Pescou bem** (qualidade ≥ 0,58, em qualquer tamanho); 3ª **Gigante** (tamanho ≥ 0,76). O peixe só pode vir gigante depois da 2ª estrela dele: assim dá motivo para voltar.
- **Raros:** os 18 peixes têm um raro, de outra cor, que vale **+2 estrelas** (no lugar das moedas). Aparece passando na lagoa com a etiqueta "Raro +2", tem linha própria no cartão, na página e no resultado. Total 90 estrelas. Ainda não medimos quanto isso apressa as varas e os lugares.
- **Almanaque ligado ao peixe:** tocar no peixe abre o cartão, e "Ver mais" abre a página dele (onde mora, como chamar, como vencer, curiosidade, Pescar e Onde está). O livro no alto mostra os 18. No jogo já existe `FishAlmanac.open(host, peixe)`: na hora de passar, ligar nele.
- Saíram os desafios por peixe (bolhas, noite, calma). Ficaram a escolha da vara e da fundura e as estrelas que abrem mais fundo e varas.
- As estrelas da lagoa somam com as do quintal nas 25 do Dentinhos (a prévia começa com 8 de exemplo).
- Medido com robôs (`node medida_tamanho.js`, 4º argumento 0 = antes da 2ª estrela, 1 = depois), dificuldade normal, perde/1/2/3 em %. Antes: iniciante 53/27/20/0, perfil do Vitor 21/17/62/0, médio 1/8/91/0, bom 1/0/99/0. Depois: 53/27/19/0, 21/17/31/31, 1/8/37/54, 1/0/3/96.

## No jogo (01/01/2027, branch `claude/pesca-estrelas-179876228331104`; vale sobre tudo acima)

Aprovado pelo Vitor em 31/12. Regras: 1 estrela por pegar, 2 por pescar bem, 3 pelo gigante (só depois de pescar bem aquela espécie), raro +2. Segurar sem avançar não paga: o peixe para de crescer e depois encolhe até zerar. Missões, troca de 15 estrelas por um dia (quantos quiser, também na tela do crescer) e contadores: resumo no fim do `CLAUDE.md`.

Medida no jogo (`tests/lake_stars_measure.gd`, só minhoca, sem abrir cantos): 4 estrelas em 2 a 4 pescarias (cerca de 1 min); 8 em 5 a 8 pescarias (2 a 4 min), nas três habilidades. Sozinho, o Raso para em 9: o resto pede abrir cantos ou o quintal. Números provisórios.

## Aulas (01/01/2027)

A vovó ensina uma coisa por vez, na hora em que ela aparece, pela faixa das outras telas (`PageTalk`): um toque por fala,
nada escurece, um contorno dourado mostra do que ela fala. Os gestos da briga já tinham aula na própria cena.

| Quando | Aula (`lessons.t_*`) |
|---|---|
| 1ª briga, na folga depois dos toques | `bar`: jogou bem, o peixe cresce |
| 1º cartão | `stars`: pegou, pescou bem, gigante (uma fala em cada) |
| 1ª vez no mapa | `map`: somam com as do quintal, o próximo canto, arrastar desce a isca, quem acende vem, Pescar |
| antes da 2ª pescaria | `grow`: desenho animado "Não enrole!" (`LakeGrowDemo`) |
| 2ª vez no mapa | `fish`: tocar num peixe, as três estrelas, o raro, Ver mais (almanaque) |
| 1º raro | `rare` · 1ª vara nova: `rod` |

No máximo uma aula por visita ao mapa. O "?" da lagoa repete `map`, `fish` e `grow`. Na briga, quem demora lê "Encha o anel!".
Código: `lake_tutorial.gd`. Teste e filme: `lake_lessons_test.gd` (joga do zero só com toques).
