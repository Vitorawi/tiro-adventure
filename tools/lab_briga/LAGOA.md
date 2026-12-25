# A lagoa viva (o que vem antes da briga)

Vale sobre qualquer versão anterior deste arquivo. A ideia de "escolher o peixe tocando" foi recusada pelo Vitor.
As palavras dele: *"eu gostava deles nadando e eu podendo interagir; o meu ponto era mais na questão de ficar fluida descer a
vara e mais claro como chamar eles"*. Prévia mandada para ele: `docs/plans/pesca_v2/img/alvo_lagoa.png`.

**Em uma frase:** a isca pende da vara e é da pessoa desde o começo; ela arrasta, a isca desce macia e passeia no meio dos
peixes; perto de um deles aparece na água a dança daquele peixe, um caminho de bolinhas douradas com a patinha dourada na
frente; leva a isca atrás da patinha até o fim, ele morde: toque!

## 1. O que não pode acontecer

- Nenhum momento em que o dedo não responde (nada de mirar, arremessar, esperar a isca cair).
- Nada solto no meio da tela sem explicação: sem setas, sem anel de mira, sem cartãozinho, sem "?" nem "!" no meio.
- Nada andando aos trancos: isca, linha, câmera e peixes usam mola ou curva, sempre interpolados entre passos do motor.
- O dedo nunca tampa: a pessoa arrasta em qualquer lugar da tela (relativo) e a isca anda 1,45×.
- Cores da briga valem aqui: **dourada = siga · azul = toque · vermelha = solte**. Toda palavra é um verbo do dedo.
- Um texto só na tela por vez, embaixo. No máximo uma mãozinha por vez.

## 2. O motor (`lago.js`, pronto; não mudar regra sem falar comigo)

`self.Lago = { Lake, FISH, BAITS, BASE, DIFF, STEP, Rope, Camera }`, passo fixo `STEP` (1/60). Mundo em u: x 0 a 360, y para
baixo com 0 na superfície, até 1200 (desenho da água). Tela: `sy = geo.S + y − cam`.

- `new Lake({ diff, seed, bait, fish })`: `fish` = treino (dois daquela espécie, a isca certa vai sozinha).
- Entradas: `press()`, `move(dx, dy)` em u de tela, `release()`, `drop()` (solta sem efeito), `tap()` (azul; `press()` no azul já é
  um toque), `poke(x, y)` em u do mundo (tocou num peixe: ele vira de frente), `setBait(id)`, `reel()`.
- Leitura: `phase` 'air' (fora da água) | 'water' | 'call' (dançando) | 'bite' (azul); `state` 'lake' | 'hooked'; `danger` 0 | 1
  (vai virar) | 2 (está encarando); `bait {x,y,px,py}`; `vel`; `holding`; `reeling`; `arrived`; `phaseLeft/phaseDur` (azul);
  `fish[] {id, front, x, y, px, py, vx, vy, face, mood, rock}` com `mood` swim | look | dance | dodge | stare | scared | leave;
  `rocks[]`; `prizes[] {x, y, got}`; `call {i, id, pts[], len[], total, s, paw{x,y,px,py}, stops[{at,wait}], wait, waitDur, lead,
  onNow, nearNow, danger, phaseLeft, phaseDur, scares, armed}`.
- `events` (consumir a cada passo): `plop {x, v}`, `out {x}`, `reel`, `bait {id}`, `prize {x, y}`, `look {i}`, `dodge {i}`,
  `stare {i}`, `call {i, id}`, `wait`, `go`, `warn`, `red`, `safe`, `letgo`, `scare {i, gone}`, `lost {why: far|scare|spit, i}`,
  `bite {i, id}`, `spit {i}`, `hooked {id, perfect, clean}`.
- `Rope(18)`: `step(ponta, fim)` por passo, coordenadas do mundo; `p[]` com `x, y` e `ox, oy` (passo anterior).
- `Camera`: `step(bait, vel, H, geo.S, at)` por passo; `y` e `py`. `at` normal 0,43; no azul 0,36.
- `report()` para o registro. Robôs: `node tools/lab_briga/robo_lago.js --teste --parte=fisica`.

## 3. A cena, de trás para a frente (`lagoa.js`, `self.Lagoa = function (T)`)

1. **Água inteira** `agua` (360 × 1200 u) em `geo.S − cam`; só a parte visível (drawImage com recorte). Abaixo dela, se faltar,
   cor `#0b2c57`.
2. **Escuro do fundo**: véu `rgba(3,14,44,a)`, `a = clamp((d − 0,5) × 0,6, 0, 0,42)`, `d = (cam + H/2 − S) / 1000`. Com `a > 0,05`, um
   halo morno (`glow`) de raio 130 em volta da isca, força `a × 1,4`.
3. **Vultos** (`front` falso): silhueta do peixe em `#0c4678`, alfa 0,34, tamanho 0,66, macia (prepare um canvas pequeno por
   espécie, uma vez). Trocou a isca: `f.k` vai de 0 a 1 em 0,35 s e o vulto vira o peixe colorido no mesmo lugar (e o contrário).
4. **Margem, deque, balde e Tiro**, tudo em `translate(0, −cam)`, só enquanto `cam < geo.S + 70`. A linha d'água ondula de leve
   (duas senoides claras de 1,5 u, como na briga se já houver).
5. **Bolhas de prêmio**: `bubble` 40 u com `moeda` 20 u dentro, balançando 4 u. Pegou: a bolha estoura, a moeda voa para cima e
   some com "+1" no estilo do placar da briga.
6. **Pedras** dos cascudos: `pedra` 104 u, centro em `rock`.
7. **Véu da dança**: durante a chamada, escurece a água em `rgba(4,26,64,.22)` (0,25 s) por trás do caminho; os outros peixes da
   frente vão para alfa 0,5 e as bolhas de prêmio para 0,35.
8. **O caminho** (item 5).
9. **Peixes da frente** (item 4); quem dança por último.
10. **Vara, linha e isca** (item 6), com a patinha dourada logo atrás da isca.
11. Banho vermelho (`T.redBath`), palavra, cartões ou patinha azul, mãozinha, partículas.

## 4. O peixe tem que parecer que nada

Desenhar o corpo em 10 fatias verticais emendadas (cada fatia com `transform(1, inclinação, 0, 1, …)`, para a borda de uma
encostar na da outra, sem degrau). Deslocamento vertical de um ponto a `u` da cabeça (0) até a cauda (1):
`amp × u^1,7 × sen(fase − 3,2 u)`. `fase += dt × (3 + velocidade × 0,075)`; `amp = 2,2 + min(5, velocidade × 0,03)` u. Fatia sobreposta
0,4 u. Com movimento reduzido, corpo inteiro parado e sem onda.

- Inclina no rumo: `rot = clamp(vy / (|vx| + 60), −0,45, 0,45)`, suavizado (mola 8/s). `look` e `dance`: a cabeça mira a isca.
- Virar de lado: escala em x de 1 a −1 em 0,16 s, passando por 0,12 (nunca some).
- `look`: pulinho de 5 u e duas bolhinhas; o corpo chega um tiquinho para a frente (1,04). `dodge`: seis bolhas e corpo esticado
  1,12 × 0,9. `leave`: some para o lado com rastro de bolhas.
- `stare` e `danger = 2`: vira **de frente** (`frente_<id>`): o corpo de lado encolhe em x até 0,15 em 0,09 s e a cara estoura 0,5 → 1,14
  → 1, com gelatina (já existe no `drawCallFish` antigo). No fundo (pintado) os olhos brilham (`olhos_abertos` por cima, halo).
- `danger = 1`: ele freia e vai girando (escala em x de 1 a 0,2 acompanhando `phaseLeft`).
- `scared`: tremida e raivinha (`raiva`) perto da cabeça.
- Nada de texto nem ícone em cima dos peixes que só estão nadando.

## 5. O caminho dourado (a parte mais importante)

- Bolinhas a cada 13 u ao longo de `call.pts`, raio 4,6 u, miolo `#ffd640`, contorno de tinta de 1,6 u, brilho claro pequeno no alto.
  A última é maior (raio 8).
- **Nasce** da isca para a frente em 0,4 s (`lead`), uma bolinha atrás da outra, cada uma com estalo de escala.
- **Mostra o rumo sem seta**: uma onda de brilho corre pelo caminho no sentido da dança (180 u/s, uma a cada 0,9 s): a bolinha
  cresce até 1,35 e clareia quando a onda passa.
- **Estoura quando a isca passa**: bolinha com `len ≤ call.s` e a isca a menos de 34 u: estalo (anel fino dourado + 3 faíscas) e
  some. As que a patinha passou e a isca não: encolhem para 0,55 com alfa 0,4 e estouram depois, se a isca chegar.
- **Paradas** (`stops` com `wait ≥ 0,3`; as mais curtas do poraquê não aparecem): um anel dourado de raio 11 u no caminho mostra onde ele vai parar. Parada acontecendo (`wait > 0`): a
  patinha pulsa e um anel em volta dela enche (de cima, sentido horário) até a hora de andar; ao andar, pulinho.
- **A patinha** (`hold`, 56 u, `glow('gold')`): nasce com estalo na isca; anda pelo `paw` interpolado. `onNow`: brilho forte e
  faíscas leves saindo; longe: cresce até 66 u, pulsa e espera. Vermelha (`duel_paw_red`) com `danger > 0`: pisca no aviso, treme
  no vermelho, como na briga.
- **Cada peixe tem um desenho que se reconhece de longe** (sempre inteiro dentro da faixa): lambari três pulinhos ∩∩∩ · tilápia um S
  devagar · carpa ondas com duas paradas · pacu dois pulos altos · tambaqui para e puxa, em Z · cascudo a volta na pedra · traíra curvas
  largas, correndo · pintado a ronda em 8 · poraquê um raio.
- Só existe um caminho por vez. Perdeu o peixe: as bolinhas que sobraram caem um pouco e somem em 0,3 s.

## 6. Vara, linha e isca

- A linha é a `Rope`, desenhada como curva contínua (Catmull-Rom ou quadráticas pelos pontos médios), 1,9 u creme com contorno de
  tinta 3,6 u (alfa 0,55). Ponta em coordenada do mundo: `tipBase()[1] − geo.S`.
- A ponta da vara verga com mola: para baixo com a velocidade da isca (`clamp(vel.y × 0,035, −10, 30)`), tremidinha no `plop`.
- No ar a isca balança como pêndulo (±5 u, 1,8 rad/s) e o corpo dela inclina com `vel.x` (`clamp(vel.x × 0,0011, −0,6, 0,6)`, mola).
- `plop`: `splash` na superfície (tamanho pela velocidade, 56 a 104 u), anel que abre, 9 gotas; o Tiro dá um pulinho e fica
  olhando a água. `out`: gotas caindo.
- Na água, com velocidade > 160 u/s, bolhas saem da isca (até 26 por segundo).
- Tiro: `tiro_watch` parado; `tiro_reach_0` enquanto a pessoa puxa com a isca no ar; `tiro_alert` no plop; `tiro_curious` na água.

## 7. Embaixo da tela

- **Cartões das iscas** (os do `drawCards` antigo: Minhoca/Raso, Massa/Meio, Isquinha/Fundo) só com a isca no ar e sem dedo
  arrastando: descem 150 u em 0,2 s quando o arrasto passa de 10 u e voltam quando a isca volta. Tocar num cartão: `setBait` (e
  `drop()` no lugar de `release()`). Arrastar começando em cima de um cartão também desce a isca.
- **Trocar isca**: com a isca na água, sem chamada, há mais de 0,6 s: um cartão pequeno (66 × 66 u) no canto de baixo à esquerda,
  com a isca atual e "Trocar" (14 px). Tocar: `reel()`. Some na chamada e no azul.
- **Azul**: a patinha voa de onde estava até `x 180, y H − 104 − safeBottom`, crescendo para 124 u e virando azul no caminho (0,18 s).
  Daí em diante igual à briga: `buttonBase`, `timeRing` com `phaseLeft / phaseDur`, mãozinha batendo. Vale tocar em qualquer lugar.
- **Palavra** em `H − 62 − safeBottom` (no ar, logo acima dos cartões; no azul, 96 u acima da patinha), com o estalo da briga:

| Quando | Palavra | Cor |
|---|---|---|
| isca no ar, sem dedo | Desça a isca! | verde |
| na faixa, sem chamada, nas primeiras vezes ou 3,5 s sem chamar ninguém | Chegue perto de um peixe! | verde |
| chamada, 1,2 s iniciais (primeiras 3 chamadas) ou longe da patinha há 0,6 s | Siga a patinha! | verde |
| `wait > 0` nas primeiras 3 paradas | Espere! | verde |
| `danger > 0` | Solte! (segurando) · Não toque! (sem dedo) | vermelha |
| `scare` | Assustou! | vermelha |
| azul | Toque! | azul |
| `lost` far · spit | Foi embora! · Demorou! | vermelha |
| fisgou | Perfeito! · Fisgou! | dourada |

Fora desses casos, nenhuma palavra.

## 8. A mãozinha (só ensina; some assim que a pessoa faz)

- Isca no ar, primeira vez ou 2,5 s parado: desliza para baixo do lado da isca, 130 u em 1,1 s, com rastro de 7 pontinhos brancos.
- Na água sem chamada, primeira vez ou 3,5 s: desliza da isca até o peixe da frente mais perto, que ganha um brilho dourado suave.
- Chamada, primeira vez, ou patinha esperando há 0,6 s: desliza sobre o caminho, da isca até 120 u à frente.
- Vermelho na primeira vez: o jogo congela (`freeze 'solte'`) com a mão levantando, até a pessoa soltar. Azul na primeira vez:
  congela 0,15 s depois da mordida com a mão batendo, até tocar. (Já existem no arquivo antigo.)

## 9. Fisgou: sobe e vira briga, sem corte

`hooked`: 0,1 s de pausa com estalo, a câmera sobe de `cam` até 0 em 0,5 s (entrada e saída macias; 0,2 s se já estava em cima), o
peixe vem na linha esticada, no jeito de esforço (`_forca`), com bolhas ficando para trás; lá em cima o Tiro já aparece puxando.
Chegou: `T.enterFight(...)` como está, e a água da lagoa se dissolve na água da briga em 0,25 s (só abaixo da superfície), enquanto o
cercado abre. Seguiu bem (`clean`): as faíscas douradas levam meia força para o placar, como já está. Movimento reduzido: troca
direta com 0,2 s de dissolver.

## 10. Começo, treino e registro

- `index.html`: volta a regra aprovada (Siga · Toque rápido · Solte). "Ir para a lagoa" abre livre com a última isca usada
  (padrão: Minhoca). "Treine com um peixe": **Chamar** abre `toLake(id)` com aquela espécie; **Brigar** igual a hoje.
- Cartões do treino no modo Chamar mostram `Lago.FISH[id].dance`.
- "Pescar de novo" volta para a lagoa com a mesma isca. Voltar (canto) durante a lagoa vai para o começo.
- `saveCall(lake.report())` na fisgada, e ao sair se passou de 4 s. Mesmos votos de antes.
- Ganchos de teste em `Lab`: `lake(bait, seed)`, `callFish(id, diff, seed)`, `lago` (o motor), `cam`, `word`, `freeze`, `mode`
  ('lake' enquanto na lagoa, 'fight' na briga), `stepLake(n, antes)`.

## 11. Capricho

Desenho em no máximo 4 ms por quadro no computador, sem `shadowBlur` nem filtro durante o jogo, sem criar objeto grande por
quadro. Textos ≥ 14 px, alvos ≥ 44 px. Telas 360×780, 390×844, 428×825 e 412×915. Movimento reduzido respeitado. Sem erro no console.

## Joystick, isca-fantasma e ajudas (24/12, pedido do Vitor: "parece que eu tenho que botar o dedinho no caminho")
**Quem anda no caminho é a isca, nunca o dedo.** Vale sobre o que está escrito acima onde a mão ou o dedo arrastam a isca.
- **Joystick** (`JOY`: curso 40 u, prato 56, botão 32), sempre à vista: em cima dos cartões com a isca fora d'água, embaixo no meio (onde nasce o botão azul) com ela na água. Nasce onde o dedo encostar e o prato vem junto se passar do curso. A isca da vez vem desenhada no botão. No motor: `press()`, `stick(x, y)` de −1 a 1, `release()`; `BASE.stick` tem velocidade, resposta e os freios quando a patinha avisa ou espera. Quem empurra mais ou menos para a patinha é ajudado (`assist`).
- Na dança, uma **luz dourada na borda** do prato diz para que lado empurrar. No vermelho o joystick inteiro fica vermelho com um X. No azul ele some e o botão azul aparece no mesmo lugar.
- **Isca-fantasma** (`demo`): a isca transparente percorre o caminho e o joystick é empurrado para o mesmo lado; a mãozinha só aparece em cima do joystick. Usada na descida, para chegar no peixe e na dança.
- O caminho ganhou uma **faixa** clara embaixo das bolinhas (30 u; 58 com a Boinha). Palavras: "Desça a isca!", "Leve até um peixe!", "Leve a isca!", "Espere!", "Solte!", "Toque!".
- **Ajudas** (`ajudas.js`, uma por vez, cartão ao lado das iscas): Boinha = pode errar mais o caminho; Chumbada = o peixe dança mais devagar; Anzol = mais tempo no azul; Vaga-lume = o vermelho avisa antes; Girador = argola maior na briga; Linha de aço = aguenta mais erros. A ajuda vai pendurada na linha e aparece no placar. Perdeu (ou ganhou apertado): a folha oferece a ajuda que resolve aquele erro (`fixes`).
