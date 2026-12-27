# Missões novas do Tiro

**Situação (25/12/2026): no jogo, esperando o Vitor ver. Nada foi publicado (só com um OK novo dele).**
Worktree `missoes` (branch `claude/missoes`), em cima da home nova publicada (`78b6eabc`).

O OK dele: "Vamos passar isso com bastante cuidado. Não precisa se preocupar com os capítulos lá muito pra frente de citar alguma coisa, mas
principalmente foca nos primeiros capítulos e no segundo dentinho, principalmente de forma mais genérico. (...) mantendo sempre o mesmo padrão,
sempre pensando deixar o mais clean possível, mais user-friendly, pra ficar bem bacana pra galera jogar." Então: capítulos 1 a 17 (Filhotinho e
Dentinhos) com texto, desenho e novidade próprios; do 18 em diante, o genérico.

**Situação das etapas (25/12/2026; tudo em commit local, nada publicado, nada enviado):**

| Etapa | Situação |
| --- | --- |
| **M1** motor dos prêmios, `QuestBoard` | pronta; economia conferida (mesmo ritmo, cerca de 6% a mais de moedas na Praça, 0 erros) |
| **M1b** a faixa no jogo | pronta |
| **M2** a tela de Missões | pronta |
| **M3** movimento | ligada na faixa e na tela: Ir, carimbo, prêmio voando, Pegar tudo, caixinha, novidade, Dar e o que se colhe entrando no pedido |
| **M4** textos dos pedidos | pronta, com o obrigado de cada pedido (`bye` em `quests.json`, padrão por pessoa em `npcs.json → strip.bye`) |
| **M5** conversa no mapa e limpeza | conversa pronta (`MissionTalk`); da limpeza saíram as folhas antigas de conversa e a `QuestReward` |

A home nova (E1a e E1b, versão publicada `78b6eabc`) já está junta. O que falta:
1. O OK do Vitor para publicar. Antes, `tools/web_lossy_imports.py` e uma volta no Chrome em modo celular (não feita).
2. iPhone de verdade: fluidez das danças e o peso das figuras.
3. Desenho ilustrado do **Guia** (até lá, o retrato antigo em pixel, bem visível na conversa do Bosque).
4. Limpeza que ficou: `quest_guide.gd` (só os testes leem), `Celebration.show_chapter/show_unlocks/show_gift/show_for_tiro/show_given` (só testes e capturas),
   `StepCardUi.build`, `ProgressionUi.quest_card/quest_action`, cartões da semana em `week_story_ui.gd`, arte `mission_tabs_*`.

Saves da versão no ar conferidos: seis pontos da história (capítulos 3 a 20) carregam sem perder moeda, item nem passo e a faixa mostra o pedido certo.
Testes que falham e não são daqui: `economy_sim_test` (9, iguais às da base), `text_budget_test` (fontes de telas de outros planos e a bandeja antiga do
fogão), `npc_lines_test` (2, a linha da Nina, iguais às da base) e `wish_guide_test` (procura um selo que a home tirou). O `tools/test.ps1` ainda marca FAIL em
testes que passaram quando o Godot fecha com recursos na memória (`resources still in use`); já era assim com a home, vale a linha `... TEST: PASS` de cada um.

Arte: `tools/missoes_art.py` e `tools/missoes_ui_art.py` → `game/assets/sprites/ui/missions/`, tabela em `game/data/quest_art.json`.

Pedido do Vitor: "Gostei muito do que o agente que repensa toda estrutura do início da home tá ficando muito bom. Quero que você se
inspire no que ela tá fazendo, artefatos, estilo etc., e repensa toda a parte de missões, digo estilo de página, como direciona, como
mostra recompensas etc. Deixar exatamente nesse estilo simples, direto, adorei, tipo o estilo da missão lá em cima." Depois:
"deixar bem visual como é a outra, com um balão etc., deixa bem simples".

Sobre a primeira versão ele disse: "achei que ficou muito bom, mas e se tiver bastante coisa na missão, texto, etc., como é que vai ficar?
Não mostra recompensa quando tem submissões dentro da missão. Como funciona também aquelas, sei lá, tem 5 missões da vovó?". A segunda
versão responde às três coisas (seção "Missão cheia") e ganhou o momento **Cheia**, com pedidos de verdade do capítulo 16.

Sobre a segunda: "Tô gostando bastante (...) quando a gente completar a missão, como é que a gente facilita para pegar? Pra não precisar ficar
entrando, mas também ter esse gosto da pessoa clicar e pegar e completar. (...) Completado, pegar todas. Pensa isso pra ficar bem legal". A
terceira versão troca a entrega sozinha por um toque na própria faixa (seção "Completou!") e abre no momento **Pegar**.

Enquanto ela era feita, mais duas mensagens dele: "Mas cuidado para não ficar feio uma em cima da outra" (virou a regra "Nada em cima de
nada") e "E que animação fluida do Ir, que gostei no artefato" (virou a regra "A animação do Ir é a medida"). Depois de ver o fim do capítulo:
"Ficou muito bom essa parte de abrir novas coisas (...) a Praça, porque fica bem sucinto ali em cima. (...) vamos manter sempre esse padrão de
abriu isso, pra lá, pra cá, bem sucinto. Que hoje trava a tela, tem tudo." (regra "Abriu coisa nova", **aprovada**).

- Protótipo: `build/missoes_prototipo/` (`index.html`, `app.js`, `img/`; fora do git, abrir por um servidor local).
- Scripts: `build/missoes_prototipo_fontes/` (`serve.py` na porta 8125; `caminhos.py` joga tudo com toque e confere moedas, trilha e
  pedidos; `pegar.py`, `jogar.py`, `dia.py` e `cheia.py` fotografam cada caminho; `bagunca.py` toca ao
  acaso; `medir.py` mede os quadros; `textos.py` confere se algum texto encosta em outra coisa, com as frases mais compridas do jogo;
  `tamanhos.py` testa iPhones; `lugar.py` mede se alguma coisa fica em cima de outra, com 1 a 6 missões prontas; `sumico.py` confere quadro
  a quadro que ninguém some do lugar; `filme.py` filma um movimento e monta a tira; `revezar.py` e `junta.py` fazem pranchas; `pecas.py`, `pecas_cheia.py`, `carimbo.py` e `pessoas_arte.py` recortam a arte; `hoje.gd` fotografa as Missões atuais;
  `pedidos.gd`, `pedidos.py` e `cheia.gd` contam e listam os pedidos abertos em cada passo da história).
- Combina com a home nova (`docs/plans/home/README.md`, worktree `home`, já aprovada): mesma faixa, mesmas peças, mesma arte. É a parte de
  Missões da etapa E6 de lá.

## O que está confuso hoje (medido nos dados do jogo)

| O quê | Número |
|---|---|
| Lugares para procurar pedidos | 3 abas (História, Pessoas, Diárias), mais a conversa com cada pessoa e a pílula do alto |
| Pedidos extras abertos ao mesmo tempo, para quem só segue a história | até 10, de 5 pessoas (média 4,7), mais as diárias e as semanais |
| Passos da história em que a mesma pessoa tem 2 pedidos ou mais | 85 de 114 |
| Missões que terminam e ainda pedem um toque em "Pegar" | 116 de 177 (sem contar as 18 que andam junto com uma irmã) |
| Missões que terminam sem prêmio nenhum | 42 de 177; em 29 delas a pessoa toca em "Pegar" e não ganha nada |
| Frases do que fazer que não cabem em uma linha do balão novo | 15 de 237 (a maior tem 53 letras) |
| Fala de quem pede | 76 letras em média, até 163 |
| Coisas para fazer dentro de uma missão | 171 têm uma, 22 têm duas, 6 têm três e 1 tem quatro |
| Prêmios numa missão só | no máximo três (só 3 missões) |
| Mais pedidos abertos da mesma pessoa | 5, da vovó, no capítulo 16 (1 da história e 4 extras) |
| Passos num capítulo | de 1 a 13 (o capítulo 1 é o maior) |

Num mesmo momento a vovó pode aparecer três vezes: na História, em Pessoas e na pílula do alto.

## A ideia: uma pessoa, um pedido, um botão

1. **Em cima, a trilha.** Na tela de Missões a faixa da home vira o capítulo: um ossinho por passo, o Tiro pequeno andando em cima dela e
   a caixinha de laço vermelho no fim. Tocar na caixinha diz quantos passos faltam.
2. **No meio, quem pede.** Uma pessoa grande e um balão: a frase curta, os desenhos que vão se enchendo, o prêmio na plaquinha dourada e
   um botão (Ir, ou Dar quando já está na mão). Tocar na pessoa faz ela falar.
3. **Embaixo, a turma.** Um rosto por pessoa, no mesmo cartão dos cuidados da home: enche com o progresso e ganha ✓ quando dá para
   entregar. Tocar num rosto, ou arrastar para o lado, troca quem está no meio. O último rosto é o Tiro: **Hoje no Sítio**, as diárias em
   três selos com um prêmio só.

**Como direciona.** Quem está na faixa pula para o meio ao abrir Missões e volta para a faixa ao tocar em Ir. O pedido viaja junto: no
lugar certo a mãozinha mostra o gesto e os desenhos da faixa se enchem com o que você faz (a cenoura colhida voa para dentro dela).

### Completou!

O prêmio é fácil de pegar e tem o gosto do toque. **Um toque, onde você estiver, sem entrar em tela nenhuma.**

1. **Completou.** O último desenho se enche, a pessoa pula de alegria e a faixa fica dourada: "Completou!", o prêmio e o botão verde
   **Pegar**. A faixa inteira aceita o toque, não só o botão.
2. **O toque carimba.** O botão vira o carimbo da patinha do Tiro (o vermelho do almanaque da pesca), no lugar do dedo. A pessoa agradece, o
   prêmio salta grande embaixo da faixa e cada coisa voa para o seu lugar: moeda no contador, item na Mochila, ossinho na trilha.
3. **Várias de uma vez: "3 prontas!" e Pegar tudo.** Um toque só. Enquanto espera, as pessoas se revezam na faixa, uma de cada vez. No
   toque, cada uma aparece e ganha o seu carimbo, tum, tum, tum, um ao lado do outro, e a soma do prêmio vai crescendo. Só no fim voa tudo.
4. **Se não pegar na hora, nada se perde e nada trava.** A faixa continua dourada em qualquer tela, também quando o jogo é aberto de novo.
   O próximo passo da história já começa a contar assim que o anterior completa.
5. **Entrou em Missões com prêmio esperando?** Ele vem primeiro, no balão dourado: a frase, a linha dos prêmios e a linha do botão, que vira
   a fila de carimbos. Se for mais de um, a soma e o Pegar tudo, com as pessoas se revezando no meio.
6. **Entregar já é o toque.** Dar as sopinhas ao Feirante, na faixa ou na tela, entrega e paga na mesma hora, sem um segundo botão. Entrega
   que gasta coisas nunca entra no Pegar tudo.

Fim do capítulo é abrir a caixinha.

### Abriu coisa nova (aprovado pelo Vitor em 24/12/2026: "manter sempre esse padrão")

- **Sempre na faixa, sempre sucinto:** o desenho do que abriu, uma frase curta e o botão Ir. "A Praça abriu!" → Ir. Na tela de Missões é o mesmo,
  com o lugar no meio da tela e o balão.
- **Nunca trava a tela** e nunca é um cartão com a lista de tudo, como hoje (`Celebration.show_unlocks` e a lista `ChapterUnlocks` do
  `show_chapter`).
- **Uma por vez.** Se abrirem duas, a segunda espera a primeira: tocar em Ir leva até lá; fazer outra coisa passa para a próxima. A ordem é: prêmio
  para pegar, novidade, pedido.
- **No meio do capítulo também:** um passo da história com `opens` em `quests.json` ("O Feirante chegou!") é anunciado quando chega a vez dele.
- **Quem não tocar não perde nada:** o lugar novo fica com a bolinha de novidade até a primeira visita.
- Frases por tipo (até 22 letras): mundo e lugar, "A lagoa abriu!"; pessoa, "A Nina chegou!"; passeio, "Caminho novo: Mirante"; prato, truque ou função,
  "Truque novo: Rola!". Os tipos de hoje são os de `Places.unlock_view` (função, mundo, lugar, pessoa, passeio e jeito do Tiro).

### Nada em cima de nada

- **Uma pessoa por vez**, na faixa e no meio. Quando há várias, elas se revezam a cada 2,7 s: uma desce, a outra sobe.
- **Nada empilhado:** nem faixas, nem balões, nem avisos. Três missões prontas são uma faixa só, com a soma.
- **Cada coisa na sua linha.** No balão dourado: frase (y 13–42), prêmios (50–100), botão ou carimbos (108–176). Os carimbos ficam em fila
  com espaço entre eles, de 1 a 6 ou mais; os prêmios grandes, também.
- **O prêmio que voa é ele mesmo:** sai do lugar dele, sem um desenho pequeno em cima do grande. Coração sobe dos lados do rosto.
- **Rostos de baixo:** com cinco, 90% do tamanho e 12 px entre eles; a bolinha de um nunca encosta na moldura do vizinho.

### A animação do Ir é a medida

O Vitor adorou esta animação. Ela vai para o jogo com estes números, e as outras seguem a mesma suavidade:

- Tocou em Ir: a pessoa voa do meio para a faixa em 430 ms, com um arco leve (passa 34 px acima da reta), curva `(.4,.05,.3,1)`, encolhendo de
  um tamanho ao outro. **É sempre a mesma pessoa:** no quadro em que ela pousa, já é a da faixa. Nenhum instante sem ninguém.
- Ao mesmo tempo o balão desce e some (190 ms), os rostos descem um depois do outro (230 ms, 22 ms entre eles) e o lugar se abre por trás, de 122%
  a 100% (480 ms, curva `(.2,.8,.3,1)`). A frase chega na faixa aos 150 ms e a etiqueta com o nome, no pouso.
- A volta é o mesmo caminho ao contrário: o balão sobe vazio e as palavras chegam uma vez só.

### Missão cheia

- **Prateleira dos pedidos (27/12/2026, vale sobre as setas e o "1/5" descritos aqui).** Com dois pedidos ou mais, um cartão por pedido
  fica numa tábua entre a pessoa e o balão (`MissionShelf`, `scripts/ui/mission_shelf.gd`): tocar escolhe, ossinho = história, barrinha =
  quanto já fez, check = pronto. A pessoa encolhe um pouco (`MissionLayout.of(tamanho, true)`). Cartão nunca menor que 44: passando de sete,
  a fila anda com o dedo. Arrastar o balão continua passando para o próximo. Vale também na conversa do mapa.
- **Vários pedidos da mesma pessoa** passam um por vez. A etiqueta diz "Vovó 1/5", e as setas dos lados do botão (ou arrastar o balão)
  trazem o próximo pelo lado. O rosto dela embaixo leva o número. Terminou um, vem o seguinte. Ordem: o da história, depois os
  prontos para entregar, depois os outros. Nada fica escondido.
- **Missão com passos** mostra um selo redondo por passo, ligados por uma linha. O da vez tem o anel dourado, o feito ganha ✓ e a conta
  (41/48) só aparece quando precisa de mais de um. A frase grande é sempre a do passo escolhido: tocar em outro selo troca a frase, e o Ir
  leva para ele.
- **O prêmio está sempre à vista**, também na missão com passos: a plaquinha dourada fica no alto do balão, com tudo o que a missão dá (até
  três coisas), e a mesma plaquinha menor acompanha a faixa quando você vai fazer. Tocar nela diz os nomes. O prêmio vem no fim da missão.
- **Fala comprida vira conversa:** aparece uma vez, em pedaços de até quatro linhas, um toque por pedaço. Depois fica só a frase curta;
  tocar na pessoa repete.
- **Frase comprida** cabe em duas linhas no balão. Na faixa, com o botão Ir ao lado, ela ocupa o lugar dos desenhos. A maior do jogo, de 53
  letras, cabe nos dois lugares, mas a M4 encurta todas.
- **Capítulo comprido** (mais de 9 passos): a trilha mostra sete ossinhos e anda junto com o Tiro.

### Para onde vai cada peça

| Hoje | Na nova |
|---|---|
| `GroupTabs` (História · Pessoas · Diárias) | a fileira de rostos numa tela só |
| `ChapterStrip`, `ChapterTrack` | a trilha de ossinhos |
| `StoryHero`, `StoryGoal_<i>`, `StoryRewards` | a pessoa no meio, com o balão |
| `LineCard_<linha>`, `LineDetail_<linha>` | o rosto de cada pessoa |
| `Routine_daily_<id>`, `WeekToday`, `WeekChallenge`, `WeekLineStep` | Hoje no Sítio, em selos |
| `Routine_weekly_<id>` | pedido de uma pessoa, com um reloginho no rosto |
| `ClaimQuest_`, `ClaimRoutine_`, `ClaimAllCharacters`, `ClaimAllRoutines`, `StepClaim` | um botão só, Pegar (ou Pegar tudo), na faixa e no balão |
| `QuestReward`, aviso "Missão concluída", `Celebration.show_chapter` | a faixa dourada com o carimbo, o balão e a caixinha |
| `Celebration.show_unlocks` ("Novo!") e a lista de novidades do fim de capítulo | "A Praça abriu!" e Ir, na faixa |
| `StepCard` (mini-cartão da pílula) | tocar na faixa abre Missões já na pessoa certa |
| `StoryFull`, `StoryBook` ("História completa") | no Álbum |

### As regras novas

1. **Uma pessoa, um pedido por vez** no balão; o da história vem primeiro, depois os prontos, depois os outros.
2. **Um rosto por pessoa,** no máximo seis: Laís, vovó, Nina, Feirante, Guia e o Hoje.
3. **Completa sozinho, o prêmio espera um toque.** A história anda na hora em que o passo completa; só o prêmio fica guardado até o toque. O
   que não couber vira presente para guardar, pelo caminho que já existe (`_grant_automatic`): nunca trava. Os prêmios esperando ficam no save.
4. **Nada termina em nada.** Passo da história sempre dá um ossinho; pedido de pessoa sempre dá moeda ou item. E o prêmio aparece antes,
   durante e no fim.
5. **Frase curta.** O que fazer em até 26 letras; passou de 32, já vira duas linhas. A fala da pessoa vem em pedaços e só na primeira vez.
6. **Desenho em vez de número.** Até 5 = um desenho por unidade; mais que isso (14 de 237) = ícone com n/m. Missão com 2 a 4 coisas
   (29 de 200) usa os selos.
7. **As três diárias** viram um pedido com um prêmio, igual à soma das três de hoje (6 + 6 + 8 = 20 moedas).
8. **Sem pedidos, a tela descansa:** só o Tiro e "Tudo feito por hoje!".

### Medidas (tela 360×780, as do protótipo)

Faixa y 86–144, igual à da home; trilha com ossinhos de até 33 px e caixinha 52×65; balão 340×182 a partir de y 400, com a pessoa sentada
nele; frase 25 px (19 se passa de 24 letras, 17,5 em duas linhas); plaquinha do prêmio com 38 px de altura e ícones de 28; selos de 52 px;
setas 46×46; botão 158×56; rostos 64×65 (90% com cinco) com 12 a 26 px entre eles, base em y 667; carimbo de 64 px na faixa e 74 no
balão, e em fila 46 e 68; abas a partir de y 676. Alvos ≥ 44 px, texto ≥ 12 px.

### O que já foi conferido no protótipo

Terceira versão, com toque simulado, sem erro da página:

- treze conferências de moedas, trilha e pedidos: pegar uma e pegar tudo na faixa (tocando no botão ou na faixa), pegar na tela de Missões, o
  prêmio esperando em outra tela, dar na faixa e na tela, banho, leite com dois passos, fim do capítulo e caixinha;
- de 1 a 8 missões prontas de uma vez, na faixa e na tela, sem nada encostando em nada;
- 228 medidas de texto, com as 14 frases mais compridas do jogo;
- oito rodadas de toques ao acaso (130 toques) e três tamanhos de iPhone;
- quadro a quadro: no Ir e na volta não há nenhum instante sem ninguém; na troca de pessoa um sai e o outro entra em até 0,2 s; ao abrir, uma
  fileira por vez (antes os rostos e os cuidados desciam juntos, um em cima do outro);
- o prêmio é pago pelos dados do pedido, nunca pelo desenho que está na tela (um ajuste de última hora chegou a deixar o "Dar" sem moedas; o
  teste dos caminhos pegou). No jogo isso já é assim: quem paga é o `GameState`, a animação só mostra;
- com o processador 4 vezes mais lento, média de 19 a 24 ms por quadro no Ir e no Pegar (29 ao colher, com o computador ocupado) e pior
  quadro de 180 ms.

**Falta: iPhone de verdade.**

## Decisões antigas que isto muda

1. **As três abas** História, Pessoas e Diárias viram uma tela só, com a fileira de rostos.
2. **"Pegar" sai das listas e vai para a faixa**, como a home nova já prevê ("Ir ou Pegar"). As 62 missões que hoje entregam sozinhas
   também passam a esperar o toque.
3. **Pedidos da mesma pessoa passam um por vez**, com setas: hoje cada um é um cartão numa lista.
4. **As semanais** passam a ser pedidos de pessoas.
5. **"História completa"** vai para o Álbum.

## Decisões para o jogo (24/12/2026)

1. **A caixinha revela a novidade do próximo capítulo.** Os capítulos 1 a 10 não têm prêmio de capítulo: a caixinha estaria vazia. Dela sai o que
   abriu ("A banca abriu!", "A lagoa abriu!"), com moeda e item quando houver, e a mesma novidade fica na faixa com o Ir.
2. **Passos de carinho são quietos.** Comida, banho, caminha, Bom dia da vovó, fogão, primeira papinha e as cinco cerimônias de crescer pagam na hora, sem
   faixa dourada: ali o momento é do Tiro. O primeiro "Pegar" da vida é o fogão, na primeira colheita.
3. **Hoje virou o dia com só uma parte feita:** a parte feita vira prêmio ("Prêmio de ontem!"). Nada se perde.
4. **Só é anunciado o que tem frase própria.** O resto aparece sozinho, com a bolinha de novidade.
5. **Presente para o Tiro** (mordedor, coleira, graveto) usa a mesma faixa: "É para o Tiro!" e Dar. Dar já paga o passo.
6. **Os pedidos semanais têm dono:** colheita e peixes, a vovó; pratos, a Laís; encomendas, o Feirante. O desafio e o ingrediente do dia são da vovó.
7. **Saves não são zerados.** A lista de prêmios é um campo a mais no save.

## Etapas (uma por vez, cada uma com fotos Hoje × Nova)

- **M1: as regras, sem tela nova** ([contrato](etapas/M1_REGRAS.md)). Passo completa sozinho e o prêmio fica esperando (com Pegar tudo), diárias com
  prêmio único, caixinha do capítulo, novidades e o quadro de pedidos (`QuestBoard`). O robô da economia roda antes e depois: as moedas por dia não podem mudar.
- **M1b: a faixa** ([contrato](etapas/M1B_FAIXA.md)). Dourada com Pegar e Pegar tudo, Dar, caixinha e novidade, também na aba Mapa; saem os cartões que travam a tela. Só depois
  da etapa E1b da home, que mexe nos mesmos arquivos.
- **M2: a tela** ([contrato](etapas/M2_TELA.md)). Trilha, pessoa, balão e rostos no lugar das três abas, com a faixa que a home já terá posto no jogo.
- **M3: o caminho e o prêmio** ([contrato](etapas/M3_MOVIMENTO.md)). Ida e volta da pessoa entre a faixa e o meio (com os números de "A animação do Ir"), gesto da mãozinha, faixa
  dourada, carimbo, prêmio voando, Pegar tudo, caixinha do capítulo e as novidades na faixa ("A Praça abriu!"), uma por vez.
- **M4: os textos.** As 237 frases em até 26 letras, falas partidas em pedaços e desenhos certos em cada objetivo; `texts_test` passa a
  cobrar o limite.
- **M5: a conversa e a limpeza** ([contrato](etapas/M5_CONVERSA.md)). Sai o que ficou sem uso (cartões, folhas e livro da história) e a conversa com a pessoa no mapa usa o mesmo balão.

Ordem com a home: a E1a de lá (faixa e cartões no Godot) já está na base desta worktree; a M1b espera a E1b.

## Arte que falta

- **O Guia não tem desenho ilustrado** (só o antigo em pixel). Precisa de um no estilo dos outros.
- `ui/stage/char_*.png` têm só uns 400 px de altura e o corte reto nos braços e no cabelo (corte em colunas de `tools/estacoes_v3_art.py`).
  No protótipo recortei pelo contorno; para o jogo vale gerar de novo, maiores e inteiros.
- Tirinho andando na faixa: seis quadros da animação que já existe, mais três sentado.

## Notas para quem implementar

- Telas de hoje: `scenes/ui/tasks_screen/tasks_screen.gd` (994 linhas), `scripts/ui/mission_ui.gd`, `story_book.gd`, `step_card_ui.gd`,
  `week_story_ui.gd`, `next_step.gd`, `quest_guide.gd`, `scenes/ui/quest_reward/`, `scenes/ui/celebration/`.
- Hoje `GameState._auto_claim_quests` e o campo `auto_claim` (43 da história e 19 de pessoas) entregam sozinhos. Na M1 eles passam a completar
  o passo e guardar o prêmio numa lista do save (o `economy.pending` já guarda prêmio que espera; pode ser a base).
- O par `shared_with` (18 missões) já faz história e pessoa andarem juntas: na tela nova ele é um pedido só, com o rosto de quem pede.
- Quem escolhe para onde o Ir leva continua sendo `Places.quest_target` / `goal_target`.
- As contas de posição, os tempos e as curvas estão em `app.js` (`fit`, `hop`, `flip`, `step`, `deal`, `cheer`,
  `relay`, `stamp`, `tray`, `launch`, `takeStrip`, `takePage`, `openGift`).
- Implementação com subagente Sonnet; `tools/test.ps1 -Level etapa` com as áreas `story`, `tasks` e `ui`.
