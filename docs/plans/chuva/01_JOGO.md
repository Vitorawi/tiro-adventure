# Chuva de petiscos v3: "A torre do Tiro" (23/12/2026)

Pedido do Vitor: refazer como o passeio e a Bolinha: interface intuitiva, animação fluida, níveis, referências do gênero e **outro
controle** ("hoje é ruim porque o meu dedo fica em cima dele"). Alvo visual: `tools/art/chuva_v3/fonte/alvo.png`.
Substitui o modo `catch` do `YardPlay` inteiro. Corrida e Pega no ar! não mudam.

## 0. De onde veio
| Referência | O que ela ensina | Aqui |
|---|---|---|
| Kaboom! (Atari) | as coisas caem da mão de alguém que corre no alto: dá para LER de onde vem | o **esquilo** no galho |
| osu!catch | desenhos de queda sempre possíveis de pegar; no fim uma chuva de bônus sem castigo | padrões feitos à mão + **Festa** |
| Sky Burger / Scoops | empilhar o que cai numa torre que balança; torre alta = difícil e valiosa | a **torre na cabeça** |
| Jogos de nave no celular | arrasto RELATIVO: o personagem anda o tanto que o dedo anda, nunca vai para baixo do dedo | o **controle** |

Fraco hoje: Tiro embaixo do dedo; queda ao acaso; pegar é sempre igual; três corações e acaba; sem níveis.

## 1. Ideia em uma linha
**Pegue o que cai, empilhe na cabeça e leve ao pote antes que derrubem.** Torre mais alta vale muito mais e é mais arriscada.

## 2. Mundo
Unidade u = px a 360 de largura. `x` de −180 a 180 (0 no centro), `y` de tela a 780 de altura. Tela mais alta: o céu cresce, tudo desce junto.
| Linha | y |
|---|---|
| Placar (abaixo da área segura) | 14–56 |
| Pedido | 62–98 |
| Pés do esquilo no galho | 158 |
| Sai da mão / começa a cair | 176 |
| Boca do cesto vazio | 498 |
| Pés do Tiro, rodas do carrinho | 592 |
| **Área livre do polegar** | 612–780 |
O `x` do Tiro é o x da CABEÇA (e do cesto); o corpo vem atrás. Anda de −140 a 140.

## 3. Controle (o ponto principal)
- **Arrasto relativo, em qualquer lugar da tela.** Encostar o dedo não move nada. Dedo andou d, o Tiro anda d × 1,6. Soltar: ele para ali.
- O dedo mora na grama vazia embaixo; nada importante é desenhado ali. Nunca é preciso tocar nele.
- **Encostou na beirada, o excesso do dedo é jogado fora:** ao voltar, ele responde na hora (sem trecho morto).
- Resposta no mesmo quadro: persegue o alvo com velocidade máx. 720 u/s, sem atraso perceptível (≤ 60 ms), sem passar do ponto.
- Segundo dedo é ignorado; se o primeiro sai e outro continua, recomeça relativo a ele. Trocar de dedo nunca dá salto.
- Marca do dedo: círculo claro translúcido com duas setinhas embaixo do dedo, que some ao soltar. Teclado: setas (computador).

## 4. O esquilo joga
- Corre pelo galho com a próxima coisa na mão, à vista: **o que você vê é o que vai cair, dali.** Para, agacha 0,12 s e solta.
- As jogadas vêm de **padrões** (`data/yard_rain.json → patterns`): passeio, vaivém, escadinha, rajada parada, par (dois ao mesmo tempo,
  escolha), cortina, leque, corre-corre. Entre duas coisas boas seguidas a distância cabe na velocidade do Tiro: tudo dá para pegar
  (menos os "pares", que são escolha).
- Queda: acelera nos primeiros 0,2 s e depois velocidade constante (nível 1: 185 u/s; nível 10: 320). Gira de leve. Sombra clara no chão onde cai.
- Bom que cai no chão: quica, some em 0,6 s. Não custa nada além da chance.

## 5. A torre
- Pegar = a coisa toca a boca do cesto ou o alto da torre: |x − x do topo| ≤ meia largura (nível 1: 34 u; nível 10: 25).
- Empilha: cada uma sobe a torre 15 u. **Máximo 10.** Torre alta encosta mais cedo no que cai: menos tempo de reação.
- **Balança de verdade:** o alto atrasa quando ele corre e volta com mola (até 16 u no 10º). A batida vale onde o topo está desenhado.
- Selo ao lado do topo mostra quanto vai valer: 1–3 ×1 · 4–6 ×1,5 · 7–9 ×2 · 10 ×3 ("Torre cheia!", brilha e não entra mais nada: hora do pote).
- **Derrubaram:** a torre voa para cima em leque e cai de novo devagar: dá para **salvar** (repegar) o que conseguir. Dói, mas é divertido.

## 6. O pote
- Carrinho vermelho com o pote numa das beiradas. Encostou (cabeça a ≤ 34 u dele): tudo pula para dentro, uma por uma (0,05 s cada), com som/
  vibração subindo; ele não para de andar. Vale soma dos pontos × multiplicador da torre.
- Nada bom cai em cima do pote: entregar é sempre escolha, nunca acidente.
- Do nível 3 em diante, depois de uma entrega de 4 ou mais o carrinho sai e volta pela outra beirada (1,2 s).
- Torre com 4 ou mais: setinha dourada discreta aponta o lado do pote. O pote enche à vista e as coisas ficam lá dentro.

## 7. Pontos
Biscoito 10 · maçã 10 · cenoura 10 · queijo 15 · morango 15 · **osso dourado 40** (raro, mais rápido).
**Pedido do Tiro** (o que o Vitor gostou na Bolinha): plaquinha com 3 coisas (ex.: 3 cenouras). Conta o que chega ao POTE. Nunca troca por tempo;
a contagem não se perde; o tipo pedido é ≥ 35% do que cai. Cumpriu: +60 / +90 / +120 e **chuva dourada** de 4 s (só coisa boa, muita, sem perigo).

## 8. O que atrapalha
Regra da casa: avisa antes, tem cara de perigo (contorno coral), custa algo que se vê, **nunca tira ponto nem acaba a partida.**
| Perigo | Como avisa | O que faz | Como se evita |
|---|---|---|---|
| **Pinha** (2+) | o esquilo aparece com ela na mão, contorno coral | derruba a torre | sair de baixo |
| **Bota** (4+) | a **gralha** atravessa o alto carregando a bota; coluna clara coral 0,6 s antes de soltar | derruba; cai 35% mais rápido | sair da coluna |
| **Abelha** (6+) | desce em zigue-zague largo, zumbindo | derruba | passar no vão da curva |
| **Gralha ladra** (7+) | "!" na beirada 0,9 s, na altura do topo | rouba a coisa de cima (até 2) de torre com 4+ | entregar antes, ou fugir para o lado contrário |
| **Ventania** (8+) | folhas voando 0,8 s antes | 3 s empurrando tudo que cai para o lado | ler para onde vai |
Vazio (sem torre) e atingido: só fica tonto 0,5 s, sem perder o controle (metade da velocidade).
Ajudas: **guarda-chuva** (5+; protege de uma batida, fica aberto sobre a torre) e **ímã** (3+; 5 s puxando o que passa a ≤ 70 u). No máximo 1 de cada por partida,
2 com pedido cumprido.

## 9. Partida (35 s desde 31/12/2026; antes 45 s)
2 ondas de 18 s + **Festa** de 9 s: dois esquilos, só coisa boa, tudo caindo, e a torre não cai. No fim, o que está na cabeça vai sozinho ao pote,
valendo com o multiplicador. Mesma semente = mesma partida (motor puro, passo 1/60).

## 10. Níveis (3 patinhas sobem; nunca desce)
| Nível | Texto |
|---|---|
| 1 | "Empilhe e leve ao pote!" |
| 2 | "Cuidado com a pinha!" |
| 3 | "O pote troca de lado!" |
| 4 | "Lá vem a bota!" |
| 5 | "Abra o guarda-chuva!" |
| 6 | "Abelha em zigue-zague!" |
| 7 | "Gralha ladra!" |
| 8 | "Olha a ventania!" |
| 9 | "Dois esquilos!" |
| 10 | "Tempestade de petiscos!" |
Também crescem: velocidade, ritmo (0,80 s → 0,40 s entre coisas), boca do cesto, parte de perigos (0% → 24%).
Metas do robô, 3 patinhas médio/bom: nível 1 65/95, nível 5 40/80, nível 10 18/50. Quem entrega de 2 em 2 ("medroso") ≤ 60% do médio; quem só entrega
torre cheia ("guloso") não passa o bom, que decide pela hora.

## 11. Vontade de voltar (igual à Bolinha)
- **Barra de nível:** 3 patinhas sobem na hora; 2 = +50; 1 = +15 (com 8 coisas no pote).
- **Desafio do dia:** 10 moedas + 1 selo. `pot` 30 coisas no pote · `tower` 2 torres de 7+ · `full` 1 torre cheia · `gold` 4 ossos dourados ·
  `save` 5 coisas salvas (2+) · `wish` 3 pedidos.
- **Coleção de 8 cestinhos** (só enfeite, no lugar do cesto na cabeça, no menu e no fim):
| id | Nome | Como ganha |
|---|---|---|
| `wicker` | Cestinho | desde o começo |
| `straw` | Chapéu de palha | nível 3 |
| `pan` | Panelinha | 3 desafios do dia |
| `bucket` | Baldinho | nível 5 |
| `flower` | Vaso de flor | nível 7 |
| `drum` | Tambor | 8 desafios do dia |
| `crown` | Coroa | nível 10 |
| `galaxy` | Galáxia | mestre: `master_score` no nível 10 |

## 12. Primeira vez (~20 s, sem relógio, não prende)
1. Mãozinha na grama embaixo indo de um lado ao outro, e o Tiro indo junto lá em cima: "Arraste aqui embaixo!". Passa ao andar 120 u.
2. "Pegue!": três coisas caem perto dele, uma por vez. Passa com 3 na torre ou 5 quedas.
3. "Leve ao pote!": seta dourada no pote. Passa ao entregar.
4. "Agora é com você!" e começa o nível 1.
Cada perigo, na primeira vez, tem uma frase curta de 1,2 s sem parar o jogo.

## 13. Tela
Tela cheia, sem HUD nem abas, mesmas plaquinhas creme da Bolinha (relógio, pontos, medalhas que enchem, X com confirmação), pedido na segunda linha.
Texto na tela durante o jogo: só número e no máximo uma frase curta de vez em quando.
- **Pegou:** a coisa achata e assenta (0,1 s), a torre dá um tranquinho que sobe de baixo para cima, o Tiro abre a boca, estrelinha, vibração leve.
- **Entregou:** as coisas pulam em arco para o pote, o pote estica e volta a cada uma, número somando ao lado e voando ao placar no fim.
- **Derrubaram:** pausa de 50 ms, tremidinha, a torre em leque, o Tiro com orelhas para cima.
- **Tiro:** galope escolhido pela distância andada (patas não patinam), vira em 0,08 s passando pelo quadro de frente, freia inclinando, respira parado,
  olha para cima. Cabeça sempre nivelada: o cesto não treme sozinho.
- Folhas e nuvens andando devagar; galho balança quando o esquilo corre. Menos animação: sem pausa, tremor, rastro nem balanço do fundo.
- Imagens ≥ 2× o tamanho na tela, filtro suave com mipmaps. Posição interpolada entre passos.

Fim da partida: a mesma janela da Bolinha (patinhas, pontos, barra, desafio, prêmios, "Jogar de novo").

## 14. Ligações que não mudam
Limite de prêmios por período, Felicidade, momento de Esperteza, moedas do recorde, `yard:catch`, `play_catch` (Para crescer, `week_*`, lição `catch`),
abre no capítulo 10. `week.play`: `rain_level`, `rain_xp`, `rain_seals`, `rain_skin`, `rain_seen`, `rain_challenge`, `rain_master`, `rain_v` 1
(a primeira partida nova zera `best_catch`/`daily_catch`: outra escala). `SAVE_VERSION` fica 47 (campos opcionais).

## 15. Motor e arquivos
`scripts/state/yard_rain.gd` (`YardRain`: `plan(nível, semente, opções)`, `new_run`, `replay`, `Run`), `data/yard_rain.json`, `data/yard_rain_art.json`,
`scripts/ui/yard_rain_game.gd` (`YardRainGame extends YardPlay`), `yard_rain_stage.gd`, arte `tools/chuva_art.py` → `ui/yard/rain/`.
`GameState.start_yard_round("catch")`, `yard_rain_finish(id, relatório, live)`, `yard_rain_level`, `yard_rain_plan`, `rain_skins/rain_skin/use_rain_skin`.
Testes `yard_rain_test`, `yard_rain_ui_test`; robô `helpers/yard_rain_bot.gd`; medida `yard_rain_measure.gd`; capturas `yard_rain_shots.gd` →
`build/screenshots/chuva_v3/`.

## 16. Medida do motor (23/12/2026; `tests/yard_rain_measure.gd`, 30 partidas por nível e perfil, com o risco da torre alta)

"Levo agora ou arrisco?" (o que mudou; números em `yard_rain.json`):
- **A torre inteira é alvo.** Perigo que bate no alto derruba tudo; o que passa do alto e pega de lado mais embaixo derruba dali para cima
  (evento `topple` com `from`). Só o perigo: coisa boa continua pegando só no alto.
- **Acima de 5 coisas** (`tall`): meia boca −0,8 u por coisa, balanço maior (até 18 u). Do nível 2 em diante a chance de perigo sobe
  (1,5x com 6, 1,8x com 7 ou mais) e a mira fica mais justa.
- **Onde o perigo cai:** logo depois de uma coisa boa ele mira onde ela caiu, e o petisco seguinte vem na mesma coluna (é esperar passar e entrar).
  O aviso de todo perigo do alto é de 0,9 s.
- **Gralha ladra** prefere torre de 6+ (com 4 ou 5 espera mais 4 s).
- **Torre cheia vale x2,5** (era x3); 4–6 = x1,5 e 7–9 = x2 não mudaram.
- Perigo por nível (chance por queda): 0, .12, .42, .38, .42, .48, .44, .47, .44, .42.
- Sempre dá para escapar: o teste grava por onde cada perigo passa com a torre cheia e acha um caminho sem batida (níveis 2–10).

| Nível | cortes (2 / 3) | 3 pat. medroso | médio (meta) | bom (meta) | guloso | mediana medroso / médio / bom / guloso | guloso ÷ bom | medroso ÷ médio | derrubadas médio / bom / guloso | entregas do bom | torre do bom |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | 940 / 1340 | 0% | 67% (65) | 100% (95) | 100% | 980 / 1440 / 1721 / 2282 | 133% | 68% | 0 / 0 / 0 | 9,6 | 6,5 |
| 2 | 930 / 1330 | 0% | 60% (59) | 90% (91) | 100% | 960 / 1346 / 1559 / 2118 | 136% | 71% | 0,6 / 0,4 / 0,7 | 12,2 | 5,0 |
| 3 | 750 / 1070 | 0% | 40% (52) | 87% (87) | 73% | 860 / 1053 / 1345 / 1258 | 94% | 82% | 2,9 / 0,7 / 2,2 | 10,9 | 4,7 |
| 4 | 760 / 1090 | 0% | 47% (46) | 90% (84) | 80% | 880 / 1082 / 1406 / 1400 | 100% | 81% | 3,1 / 1,0 / 2,2 | 11,8 | 4,8 |
| 5 | 880 / 1250 | 0% | 30% (40) | 83% (80) | 50% | 880 / 1164 / 1374 / 1251 | 91% | 76% | 3,3 / 1,4 / 2,9 | 11,1 | 4,9 |
| 6 | 880 / 1260 | 0% | 40% (36) | 73% (74) | 50% | 825 / 1248 / 1361 / 1276 | 94% | 66% | 2,4 / 1,0 / 2,1 | 10,8 | 5,0 |
| 7 | 950 / 1360 | 0% | 20% (31) | 83% (68) | 53% | 895 / 1176 / 1514 / 1379 | 91% | 76% | 2,4 / 0,8 / 2,4 | 11,8 | 5,0 |
| 8 | 970 / 1380 | 0% | 13% (27) | 63% (62) | 43% | 855 / 1115 / 1519 / 1248 | 82% | 77% | 3,0 / 0,6 / 3,0 | 11,9 | 4,9 |
| 9 | 1130 / 1620 | 0% | 17% (22) | 57% (56) | 37% | 1005 / 1335 / 1660 / 1431 | 86% | 75% | 2,9 / 1,3 / 4,7 | 13,6 | 5,0 |
| 10 | 1190 / 1700 | 0% | 10% (18) | 57% (50) | 37% | 1040 / 1234 / 1770 / 1557 | 88% | 84% | 4,0 / 1,6 / 4,9 | 13,8 | 5,1 |

`master_score`: 2250 (cerca do p85 do bom no nível 10).

**Metas que não bateram:** medroso ÷ médio ficou em 66–84% (meta ≤ 60%: o pedido vale o mesmo para quem entrega de 2 em 2);
derrubadas do bom em 0,6–0,8 nos níveis 3, 7 e 8 (meta 1–2); 3 patinhas fora de ±10 no médio do nível 3 e no bom do nível 7.
Os perfis são robôs: conferir no celular se o perigo se sente e se "levar agora" é uma escolha.

**Outros ajustes sobre o texto:** pedido no máximo 3 por partida, com 6 s de pausa (sem isso a chuva dourada durava quase o jogo todo);
gralha-bota uma por vez; cada padrão começa no terço do campo menos usado; salto longo atrasa a jogada em vez de encurtar o salto;
o pote trocando de lado espera fora da tela enquanto houver coisa boa (no ar ou na mão) na faixa onde vai parar;
velocidades de queda 273 a 469 u/s, meia boca 38 a 30 u.

## 17. MAIS ESPAÇO (o Vitor perguntou "não vai ficar pouco espaço?", 23/12/2026; vale sobre as seções 2, 5, 6 e 13)
Conta antiga: queda de 322 u com o cesto vazio e só 172 u com a torre cheia (0,54 s no nível 10); carrinho de 118 u numa tela de 360.
- **Placar numa linha só** (y 14–62): relógio · pedido (3 bolinhas) · pontos com as medalhinhas embaixo · X. Acaba a segunda linha, que batia no esquilo.
- **Tiro mais embaixo:** pés em 632 (era 592), boca do cesto vazio em 538. Área do polegar 650–780 (o dedo vale em qualquer lugar).
- **Torre mais baixa:** 10,5 u por coisa (era 15): cheia = 105 u. As coisas se encaixam mais, como num sorvete.
- **Queda:** 362 u vazio, 257 u com a torre cheia. No nível 10 nunca menos de 0,75 s entre sair da mão e chegar ao topo da torre cheia.
- **Pote encostado na beirada:** carrinho a 70% (83 u), com o centro em x ±150, um pedaço para fora da tela. Entrega com a cabeça em |x| ≥ 108 daquele lado.
  Coisas boas caem de −150 até 92 (lado do pote): 240 u livres. O Tiro anda de −150 a 150.
- Balanço da torre no topo: até 12 u.

## 18. CÂMERA MAIS LONGE: AMPLITUDE NOS LADOS (o Vitor, 23/12/2026: "não quero que fique apertado, tem que ter bastante amplidade nos lados"; vale sobre 2, 5, 6 e 17)
A tela passa a mostrar **440 u de largura** (era 360): 1 u = 0,818 px a 360. Placar e textos continuam em px de tela; o MUNDO (Tiro, coisas,
esquilo, carrinho) usa u com esta câmera. Todas as medidas abaixo no JSON.
| Linha | px na tela (360×780) | u do mundo |
|---|---|---|
| Pés do esquilo | 146 | 178 |
| Sai da mão | 160 | 196 |
| Boca do cesto vazio | 563 | 688 |
| Pés do Tiro | 640 | 782 |
- Tiro anda de **−195 a 195** (cabeça). Coisas 34 u. Torre **16 u por coisa** (cheia 160 u), balanço no topo até 18 u, máximo 10. A primeira coisa assenta com metade para fora da
  boca do cesto (`lines.seat` = 10 u acima da boca; a tela deve desenhar por ele).
- Carrinho com o centro em ±205 (metade para fora da tela, atrás do Tiro). Entrega em |x| ≥ 165 daquele lado.
- Coisas boas caem em **−190 a 190, menos a faixa do pote** (|x| > 145 do lado dele): **335 u livres** contra 240 da seção 17 (+40%).
  Os padrões usam a largura TODA: em cada partida ≥ 25% das coisas caem em cada terço do campo.
- Queda: 492 u vazio, 332 u com torre cheia. Tempo até o cesto vazio: 1,9 s no nível 1 a 1,15 s no 10. Torre cheia no nível 10 ≥ 0,8 s.
- Velocidade máxima do Tiro 900 u/s; de um lado ao outro ≤ 0,55 s. Dedo: px do dedo × 1,6 = px do Tiro (percurso inteiro com ~200 px de dedo).
- Meia boca do cesto 38 u (nível 1) a 30 u (nível 10).
- A gralha não voa na altura do esquilo: a da bota passa abaixo do galho (y 250 u) e solta dali, com aviso de 0,9 s antes de soltar
  (a queda é menor; o aviso compensa). A ladra voa na altura do alto da torre.
