# Antes da briga: a lagoa (escolher, jogar, chamar, fisgar)

Pedido do Vitor (24/12): "está estranha a forma como joga a vara e aparecem [coisas] no meio. Não está claro o que tem que fazer com os peixes em alguns casos."
No jogo de hoje, entre jogar e fisgar, havia até seis sinais soltos no meio (cartão do gesto, "?", mãozinha, área marcada, "Espere...", "!" com seta e anel) e onze gestos para decorar.
**Agora é "batatinha frita 1, 2, 3": segure e ele vem; ele virou de frente e te encarou, solte; mordeu, toque.** Mesmas cores da briga. Nada flutua no meio: só o peixe, a isca e as migalhas.

Alvo visual (siga de perto): `docs/plans/pesca_v2/img/alvo_chamar.png`, cinco telas a 360 × 694 u. Motor pronto e testado: `chamar.js` (`self.Chamar`), não editar; robôs em `robo_chamar.js`.
Ordem dos scripts: `art.js`, `motor.js`, `chamar.js`, `tela.js` (se dividir a tela em mais um arquivo, inclua em `index.html` e na lista de `preparar.py`).
Arte nova em `self.ARTE`: `frente_<peixe>` (de frente, encarando; âncora `center`), `olhos_fechados`, `olhos_abertos`, `migalha`, `bait_worm|dough|lure` (âncora `ring` = argola do anzol, onde a linha amarra), `card`, `card_gold`, `tiro_reach_0|1`, `tiro_wag`, `tiro_curious`.

## Caminho da partida
Começo → **Lagoa (escolher)** → jogar → chamar → fisgar → briga (a que já existe, sem mudar nada nela) → resultado → "Pescar de novo" volta para a Lagoa.
Treino: no Começo dá para ir direto a um peixe, começando em "Chamar" ou em "Brigar".

## Lugares (u; valem para H de 560 a 860)
`pata = H − 104 − reserva de baixo` · `palavra = pata − 84` (no azul, − 96) · cena entre `S` e `palavra − 26` · isca parada em `x = 104`, `y = S + (palavra − 26 − S) × 0,47`.
Boca do peixe em `x = 116 + far × 170`; altura = a da isca + 14 × far + balanço de nado; tamanho `lerp(1, 0,72, far)`, sempre olhando para a isca (espelhado, nada para a esquerda).

## 1. Escolher
- A mesma cena da briga (margem, deque, Tiro `tiro_watch`, vara com a linha curta e a isca pendurada no ar).
- **Três peixes** da isca atual, cada um na sua faixa (`S + 0,17`, `0,47` e `0,77` da altura entre S e H − 150), tamanho 0,86, nadando devagar de um lado ao outro sem nunca se cobrirem, com um brilho dourado macio pulsando atrás (dourado = pode tocar).
  Minhoca → raso: lambari, tilápia (repete um dos dois) · Massa → meio: carpa, pacu, tambaqui, cascudo (três diferentes) · Isquinha → fundo: traíra, pintado, poraquê.
- Palavra "Escolha um peixe!" em `H − 136`. Mãozinha tocando num dos peixes na primeira vez da vida e sempre que a pessoa ficar 4 s parada.
- **Embaixo só a isca:** três cartões de 108 × 104 u (`card`; a escolhida em `card_gold`, 5 u mais alta) com o desenho, o nome (15 px) e o fundo (Raso, Meio, Fundo; 13 px). A vara acompanha a isca sozinha: bambu amarelado, molinete avermelhado, pescador azul (só a cor da vara desenhada).
  Tocar noutra isca: a água desce (o fundo novo entra por baixo em 0,45 s, bolhas subindo), os peixes de antes saem pelos lados e os novos entram; a isca na linha troca.
- Tocar num peixe (o mais perto do dedo, até 80 u): ele dá um pulinho, um anel branco se fecha nele, os outros vão embora nadando pelas bordas, e o Tiro joga.

## 2. Jogar (1,15 s, automático)
A palavra vira o nome do peixe em dourado ("Pacu!"). Os cartões descem para fora.
0 a 0,28 s: o Tiro toma impulso (`tiro_pull_2`, corpo achatado), a ponta da vara vai para trás por cima dele. 0,28 a 0,42 s: chicoteia para a frente (`tiro_reach_0`). 0,42 a 0,80 s: a isca voa em arco girando, com a linha atrás.
0,80 s: ploc (`splash`, anel, gotas) e `tiro_wag`. Até 1,15 s: ela afunda até o lugar com bolhinhas e balança; o peixe escolhido nada até a posição de longe e olha para ela.
Com menos animação: 0,4 s, sem arco.

## 3. Chamar (`const c = new Chamar.Call(peixe, { diff, seed })`)
Passos de 1/60 como na briga. O dedo encosta em **qualquer lugar da tela**: `press()`, `release()`; no azul (`c.blue`) cada toque é `press()` e os outros dedos `tap()`.
Ler: `phase` (`wait|go|warn|look|scared|rock|bite`), `phaseLeft/phaseDur`, `danger` (0, 1 vai olhar, 2 olhando), `blue`, `far` (1 longe, 0 na isca, até 1,2 depois de susto), `speed`, `embalo` (0..1), `holding`, `lift` (0..1, altura do pulo do pacu), `beatNow` (tilápia), `taps`, `stats.scares`, `state` (`call|hooked|fled`), `def.way`, `report()`.
Eventos: `go warn look calm{again} letgo scare{why} fled bored bite hooked{perfect,clean} spit stuck knock{n} unstuck{n} beat{n} jump land blink hehe`.

- **A patinha é a mesma da briga**, 96 u, parada em `pata`: dourada `hold`, vermelha `duel_paw_red`, azul `duel_paw_tired` como botão (reaproveite o botão, a base, o anel do tempo, a mãozinha batendo e o número dos toques). Apertada, afunda 8%. Dedo fora na dourada: mãozinha encostando nela.
- **Migalhas:** sete `migalha` de 13 u em fila da isca até onde ele começou, com ondinha leve; a boca passa e come cada uma ("nhac": some com 4 faíscas). É o que mostra quanto falta.
- **Segurando:** a isca dança (o Tiro mexe a vara, `tiro_pull_0,1`), o peixe vem nadando, bolhas atrás dele quando `embalo > 0,7`. Solto: ele para e fica nadando no lugar. `bored`: vira de costas e se afasta devagar.
- **Vai olhar (`warn`):** ele freia e gira o corpo (largura de 1 a 0,15 no tempo do aviso). A patinha já fica vermelha, piscando, com a mão + X da briga.
- **Olhando (`look`):** `frente_<peixe>` estoura no lugar dele (0,5 → 1,14 → 1 em 0,16 s; tamanho 1,1 × o da arte), inclina devagar de um lado para o outro desconfiado; banho vermelho subindo de baixo; Tiro `tiro_alert`. Acabou (`calm`): vira de lado de novo em 0,16 s.
- **Susto (`scare`):** a cara dá um tranco, tremida curta, ele dispara para longe com bolhas e ganha uma marca `raiva` em cima da cabeça (uma por susto; no terceiro ele foge).
- **Fugiu:** sai pela borda, Tiro triste, 1,3 s, e a lagoa volta com peixes novos (no treino: o mesmo peixe de novo).
- **Palavra** (uma, sempre em `palavra`; mesma letra e cores da briga), nesta ordem: perigo "Solte!" com o dedo na tela, "Não toque!" fora · susto "Assustou!" (0,9 s) · fugiu "Fugiu!" · mordeu "Toque!" · pedra "Toque rápido!" · mentira "Mentira!" (roxo, 0,7 s) · `spit` "Demorou!" (0,9 s) · dourada com o dedo fora "Segure!" · segurando: nada (só na primeira vez da vida, "Ele está vindo!" por 1,2 s).

### O jeito de cada um (`def.way`): só muda o corpo e o ritmo, nunca a regra
| Peixe | Como aparece |
|---|---|
| lambari `dash` | corridinhas: estica quando dispara, quase para entre elas; olhada curta |
| tilápia `count` | a cada `beat` pula um número grande em cima da cabeça dela, "1", "2", "3" (dourado, 34 px, contorno marrom); depois vira |
| carpa `double` | `calm{again: true}`: vira só até a metade e olha de novo |
| pacu `hop` | anda em pulos (sobe `lift` × 40 u); no aviso o pulo é mais alto (64 u) e lento, e ele **cai encarando** |
| tambaqui `heavy` | arranca devagar e embala; com `embalo` alto, risquinhos de velocidade e água empurrada; quando solta ele ainda escorrega |
| cascudo `rock` | `stuck`: `pedra` de 96 u aparece embaixo da boca dele e ele gruda; patinha azul "Toque rápido!"; cada `knock` treme a pedra, solta lascas e ele avança; `unstuck`: solta, a pedra fica para trás |
| traíra `fake` | `hehe`: começou a virar e voltou, rindo, com faíscas roxas |
| pintado `dark` | a água escurece (azul-noite a 80%, só na cena, borda macia); do peixe só se vê `olhos_fechados` brilhando e uma sombra a 12%; no olhar, `olhos_abertos` com a cara a 35%. A isca tem uma luzinha dourada e as migalhas aparecem fraquinhas |
| poraquê `shock` | no aviso, `spark` crescendo em volta e o anel de luz fechando; no olhar, a cara com brilho amarelo e um clarão curto e macio (no máximo 2 por segundo, 35%); `blink`: apaga e carrega outra vez |

## 4. Fisgar
`bite`: a isca some na boca, a vara enverga, `splash`, Tiro `tiro_alert`. A patinha vira o botão azul de 124 u com o anel do tempo se fechando e a mãozinha tocando.
`hooked`: pausa de 0,1 s, faíscas, "Perfeito!" (`perfect`) ou "Fisgou!" por 0,5 s enquanto a patinha sobe para o meio do quadro, o cercado de boias abre e a briga começa esperando o dedo ("Segure!"). O peixe vai da isca para o lugar dele na briga, sem corte.
Chamou sem nenhum susto (`clean`): faíscas douradas voam do peixe para a patinha do placar e a briga começa com `duel.power = 0,5`.

## Primeira vez congela (`localStorage`: `lab.v3.solte`, `lab.v3.toque`)
Solte: no primeiro aviso com o dedo na tela, o motor para 0,1 s antes de ele olhar, com a mãozinha levantando do botão em laço, até a pessoa soltar. Toque: na primeira mordida, para 0,15 s depois, até o toque.

## Começo (HTML)
Título; as três cores ("Segure" dourada, "Toque" azul, "Solte" vermelha); botão grande verde **"Ir para a lagoa"**; "Ou treine com um peixe:" com um seletor de dois (**Chamar** | **Brigar**, lembra o último, padrão Chamar) e a grade dos nove (o texto curto é `CALLS[id].style` em Chamar e `FISH[id].style` em Brigar; estrelas como hoje); Calmo, Normal, Bravo; a linha pequena das partidas.
Tudo cabe em 428 × 825 e 390 × 844 sem rolar. O botão de voltar aparece em todas as telas da partida e leva ao Começo.

## Resultado
O de hoje, com "Chamou sem susto!" ou "2 sustos" numa linha pequena quando houve chamada, e a pergunta "Como foi?" em **duas linhas**: "Chamar" e "Brigar", cada uma com Fácil, Na medida, Difícil (só a parte que ele jogou). "Pescar de novo" (verde) volta à lagoa com a mesma isca; no treino, "De novo" repete o mesmo começo.

## Guardar
Cada chamada terminada (mordeu, fugiu ou desistiu depois de 2 s) vira `chamadas/<id>`: `c.report()` + `{ vote, at, w, h, fps, flow: 'lagoa' | 'treino' }`, com as mesmas regras de `brigas` (que ganha `flow` e `callId`). `v` da briga continua o do motor.

## Regras de sempre
Um alvo por vez, palavra = verbo do dedo, nada de seta nem texto solto no meio. 60 quadros por segundo, partículas até ~80, nada de `shadowBlur`/`filter`. `prefers-reduced-motion`: sem tremor, sem clarão, troca na hora. Alvos ≥ 44 px, texto ≥ 13 px. Textos em português simples, sem travessão e sem emoji.

## Para testar
`self.Lab` ganha: `lake(isca)`, `choose(i)`, `callFish(id, diff, seed)`, `get call()`, `get mode()`, `stepCall(n, before)`; `finger(tipo, x, y)` vale em todas as telas (u de tela).
