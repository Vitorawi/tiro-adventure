# M3 — O caminho e o prêmio: tudo se move com a mesma suavidade

Leia antes: `README.md` ("Completou!", "Nada em cima de nada", "A animação do Ir é a medida") e o `M2_TELA.md`. Só entra depois da M2 e da M1b. O Vitor adorou a animação do Ir do protótipo:
"e que animação fluida do Ir que gostei no artefato". **Estes números são os do protótipo aprovado (`build/missoes_prototipo/app.js`); não troque por parecidos.**

Funções do protótipo que esta etapa copia: `hop`, `flip`, `view`, `sink`, `step`, `stamp`, `tray`, `launch`, `coins`, `takeStrip`, `takePage`, `give`, `after`, `relay`, `openGift`. Coordenadas sempre na coluna de 360 da M2.

## 1. Uma camada só para o que voa

`MissionFx` (`game/scripts/ui/mission_fx.gd`, **já pronta e testada** em `mission_fx_test`), filha da casca (`Main`), z 9: acima das telas e da faixa, abaixo das folhas e avisos. Desenhos reaproveitados. `Motion.reduced`: nada voa, tudo termina na hora. Tudo em coordenadas da tela:
`hop` (a pessoa entre o meio e a faixa), `fly` (do lugar até o destino, por cima), `launch` (o próprio desenho sai do lugar dele; quem chama esconde o original), `coins` (roda de moedinhas; `land(parte)` a cada uma), `stamp`/`clear_stamps`, `sparks`, `hearts`, `busy`, `clear`.

**Quem paga é sempre o `GameState`, antes da animação;** ela só mostra. Três coisas seguram a tela enquanto a dança acontece:

- **Moedas (já prontas em `hud.gd`):** `Hud.hold_coins(n)`, chamada antes de pagar, e `Hud.release_coins(parte)`: a pílula mostra `GameState.coins` menos o que ainda está no ar; cada moedinha que chega solta a parte dela, com um pulso de 130 ms. `Hud.release_all()` acerta tudo de uma vez (fim, cancelamento). Sem a pílula à vista (capítulo 1), nada de moeda voando: o prêmio
  salta, soma e some no lugar.
- **Faixa e tela:** `NextStep` e `MissionPage` têm `dancing: bool`. Enquanto é verdade, `refresh()` guarda que mudou e só redesenha no fim. Aviso (`Notice`) e fala de lição esperam a dança acabar (no máximo 6 s).
- **Fim garantido:** toda dança tem um número da vez. Mudou de aba, abriu folha, escondeu a peça ou começou outra: `MissionDance.cut(dono)` (`MissionFx.clear()`, `Hud.release_all()`, `dancing = false`, que redesenha). Nunca sobra pessoa invisível, botão sumido ou moeda presa.

`MissionDance` (`game/scripts/ui/mission_dance.gd`, **já escrita**): só a coreografia, com `await` e o número da vez, nos dois palcos (faixa e tela). Quem sabe onde fica cada coisa é a peça (seção 8), sempre em coordenadas da tela.

## 2. O caminho do Ir (e a volta)

**Ida** (tocou em Ir na tela):
1. balão desce e some (190 ms: `y +50`, escala 0,86); rostos descem (230 ms, 22 entre eles);
2. a mesma pessoa voa do meio para a faixa em **430 ms**, curva `(.4,.05,.3,1)`: do retângulo do meio (`x = 180 − largura/2 + dx`, `y = ptop + 30 − hp`, altura `hp`) para o da faixa (`x 11, y 22`, altura 128). No meio do tempo ela está em
   `((x0+x1)/2 + 22, (y0+y1)/2 − 6)` na ida para o meio e `((x0+x1)/2 − 14, (y0+y1)/2 − 34)` na ida para a faixa, com a escala no meio-termo. **No quadro em que pousa já é a pessoa da faixa**: nenhum instante sem ninguém e nunca duas;
3. o lugar se abre por trás de 122% a 100% em 480 ms, curva `(.2,.8,.3,1)`, de transparente a cheio;
4. a frase chega na faixa aos 150 ms; a etiqueta com o nome, no pouso (240 ms aos 290).

**Volta** (abriu Missões com alguém na faixa): o mesmo ao contrário. O balão sobe vazio (aos 150 ms) e as palavras entram uma vez só (aos 290). A faixa vira a trilha no mesmo lugar: as peças da faixa somem em 150 ms e os ossinhos saltam.
Quando quem está na faixa não é quem vai para o meio, a pessoa sobe de baixo (440 ms) em vez de voar. O Tiro não voa: ele desce ou sobe no lugar dele.

A imagem da faixa e a do meio têm de ser a **mesma** (`ui/missions/person_<npc>.png`): troque `npcs.json → strip.bust` para ela. O recorte da faixa continua o da home.

## 3. O toque em Pegar

`collect` paga (`take_prizes`), guarda a lista e dança. Quem está na frente começa; os pedidos da mesma pessoa vêm juntos.

**Carimbo** (`ui/missions/stamp.png`): cai no lugar do botão. 165 ms, curva `(.55,0,.9,.45)`: escala 2,6 e invisível → 1 + 1,6·0,62 a 60% → 0,9. Ao bater: vibra 28 ms; a faixa ou o balão afunda 5 px e volta em 230 ms; a onda (`ui_wave`) cresce de 0,6 a 1,8
e some em 430 ms; oito faíscas; o carimbo assenta 0,9 → 1,07 → 1 em 180 ms. Tamanho 64 na faixa e 74 no balão; em fila 46 (no máximo) e 68, escala inicial 1,6 e 1,7, onda até 1,35. Giros −12, 8, −6, 13 graus.

**Na faixa** (`takeStrip`), um prêmio: o botão some (170 ms), carimba no centro dele, a pessoa agradece (`bye`, ou "Obrigada!") e pula de alegria (540 ms), dois corações, e os prêmios saltam grandes embaixo da faixa (centro em y 216, 380 ms, passando 9 px do ponto a 62%). 700 ms depois voam:
moeda some no lugar e solta as moedinhas; item voa para a Mochila; o ossinho vai para a trilha. Vários: "Valeu!", uma pessoa por vez (sai 90 ms, entra 300), um carimbo ao lado do outro (`x = 342 − g·(n − i − 0,5)`, `g = min(54, 168/n)`), a soma vai crescendo embaixo, 240 a 400 ms
entre eles, e só no fim voa tudo, 230 ms entre cada tipo.

**No balão** (`takePage`): os prêmios grandes já estão na linha deles; o botão vira a fila de carimbos (`x = 180 + (i − (n−1)/2)·min(80, 324/n)`, `y = ptop + 142`). Cada prêmio pula no lugar quando a pessoa dele aparece, e no fim o próprio desenho sai voando (nunca um pequeno em cima do grande).

**Voos:** item para a Mochila em 660 ms, curva `(.45,.05,.55,.95)`, por cima (26 px) e encolhendo até 26 px; a aba dá um pulinho (340 ms). Moedas: `clampi(roundi(n/3), 5, 14)` moedinhas de 24 px, abrem em roda (34 px, metade no balão) e entram no contador uma a uma, `640 + 70·i` ms;
a cada uma o número sobe a parte dela e a pílula pulsa 130 ms.

**Ossinho e trilha** (`step`, em `MissionRoad.step(from: Vector2, texture_from: Rect2, slow: float) -> void` com sinal `arrived`): o ossinho voa até o próximo da trilha em 600 ms (396 em fila), o desenho enche, sete faíscas, vibra 12; o Tirinho **anda** até ele em 720 ms linear (quadros 3 a 8, 82 ms cada) e dá um pulinho de 9 px. Em capítulo comprido a trilha anda junto. Na faixa, ela vira a trilha para isso e depois vira de volta.

**Depois:** 360 ms, os carimbos somem (170) e entra o que vem: prêmio que chegou, novidade, próximo pedido da mesma pessoa ou da história.

## 4. Dar

O que ele leva sai de onde está (dos desenhos do balão, ou da aba Mochila quando é na faixa), até quatro de cada vez, 130 ms entre eles, 560 ms cada, para o peito da pessoa (meio: `(180, ptop − 0,36·hp)`; faixa: `(62, 84)`). Só então entrega, paga e dança como no Pegar.
Presente do Tiro (coleira, mordedor, graveto): acontece na aba Tiro, voando para ele.

**O que você faz enche o pedido** (`gather`): colheu, pescou, tirou leite, e o pedido da faixa quer aquilo? Em vez de ir para a Mochila, um dos itens voa para dentro do próximo desenho apagado da faixa (40 px, 560 ms, por cima 20 px; peixe 70 px, 900 ms, por cima 150), o desenho enche e salta (1,7 em 300 ms) e só então a conta anda; o resto
vai para a Mochila como hoje. É no `CollectFx`: `NextStep.wants(item) -> Vector2` (o ponto do desenho, ou `INF`) e `NextStep.expect(ms)` (segura a conta até ele chegar). Vale também para o que completa o pedido: o último desenho enche e, na sequência, a faixa vira dourada.

## 5. Várias pessoas prontas

Revezam a cada 2,7 s: uma desce (170 ms no meio, 150 na faixa), a outra sobe (440). Nunca duas juntas. Tocar em um rosto troca na hora e o revezamento recomeça a contar.

## 6. A caixinha do capítulo

Depois do último ossinho: o Tirinho fica orgulhoso (quadro 2), a caixinha da trilha pula duas vezes (380 ms, 400 entre elas). Balão, pessoa, rostos e abas descem (abas 130 px em 300 ms). O fundo escurece em 400 ms (luz de vela em volta da caixa). A caixa voa da trilha para o meio em 720 ms, curva
`(.4,.1,.3,1)`, de 20% a 100%, e assenta (1,06 × 0,94). 280×285, base em `H − 190`. A faixa diz "Abra a caixinha!". A cada 1,5 s ela balança (420 ms). Tocar em **qualquer lugar** abre.

Abriu: vibra 30; a tampa sai voando em 900 ms, curva `(.2,.7,.6,1)` (por `(34, −170)` 22° a 38%, `(150, −150)` 64° a 66%, `(300, 40)` 130° sumindo); raios de 20% a 105% em 12% de 14 s; a caixa amassa e volta em 380 ms; 14 faíscas. De dentro sobem o que ela dá e, no meio, **o desenho da novidade** (`opens.icon`, 150 px), com a frase na faixa
("A Praça abriu!"): 640 ms cada, 170 entre eles. Fica 2,7 s ou até um toque. As abas voltam (340 ms), moeda e item voam para o lugar, o desenho da novidade vai para a faixa e ela fica com **Ir**. O capítulo da trilha troca.

Peças: `ui/missions/box_open.png` e `box_lid.png` (a caixa da chegada do Tiro, sem os furinhos de respirar; mesma tela de 600x610) e `ui/intro/arrival_rays.png`. Carregue ao precisar e solte depois. Com `Motion.reduced`: caixa aberta, prêmios parados, um toque fecha.

## 7. A mãozinha

Só em três horas, e uma só na tela: prêmio esperando há 2,3 s sem toque; caixinha fechada há 1,1 s; primeira vez na tela de Missões (aponta o Ir uma vez, `ui:missions_hand`). Use a `GuideHand` da home. Qualquer toque a esconde.

## 8. O que já está pronto e quem liga cada ponta

Prontos no código (não refaça; ajuste só se um quadro do filme mostrar defeito): `MissionFx` (o que voa), `MissionDance`
(`game/scripts/ui/mission_dance.gd`: Pegar, Dar, caixinha, Ir, volta, o lugar que se abre; os dois palcos `StripStage` e `PageStage` e os prêmios
grandes `Tray`), `MissionBox` (a caixa grande) e `MissionRoad.step/settle/fold/proud/hop_gift/gift_rect/hide_gift/set_balloon` (o Tirinho andando).

**Faixa e casca** — `build/missoes_jogo/rascunho/aplica_m3_faixa.py --gravar` põe tudo de uma vez (`SpeakerStrip.fold/reopen/expect_landing/landed/joy/push/speaker/person_home/picture_home`,
`NextStep.dancing/show_road/fold_road/take_off`, `QuestActions.deliver`, `Main._reveal/slide_tabs`, `WorldsScreen.world_holder`). Depois: `--import`, abrir o jogo sem erro, testes da faixa, filmes.
Falta escrever: os prêmios que a pessoa colhe voarem para dentro do pedido (seção 4, `gather`).

**Tela** — o que a dança chama em `MissionPage`:

| Chamada | O que faz |
| --- | --- |
| `dancing: bool` | verdadeiro: `_flush` só marca que mudou, e nenhum toque da tela vale. Falso: `_refresh()` (e os rostos e o balão que saíram voltam) |
| `balloon`, `road` | o `MissionBalloon` e a `MissionRoad` da tela |
| `who() -> String` | quem está no meio: a pessoa, `"tiro"` ou `"news"` |
| `person_rect() -> Rect2` | o lugar parado de quem está no meio, na tela (sem o balanço) |
| `turn_to(npc)` | no meio da fila de carimbos: quem está desce em 170 ms e o outro sobe em 300; troca o nome da etiqueta e o rosto escolhido, e `who()` já responde o novo |
| `joy()` | pulo de alegria (620 ms); o Tiro faz o carinho dele |
| `fold(flies)` | sair pelo Ir: balão e rostos descem, `road.fold()`, `room_soft` clareia em 190 ms; `flies` = a pessoa já saiu voando (some na hora), senão ela desce |
| `clear_middle()` | a caixinha vai ocupar o meio: balão, pessoa e rostos descem |
| `news_rect(art) -> Rect2`, `put_news(art)` | onde a novidade fica no meio, e pôr o desenho lá sem animar (ele chegou voando) |
| `settle()` | corta tudo que está no meio do caminho, no estado final |

No balão (`MissionBalloon`): `take_buttons_away()` (botão e setas somem em 170 ms: 1 → 0,84 → 0,3), `push()` (afunda 5 px e volta, 230 ms), `thank(text)` (só a frase, saltando em 260 ms),
`prize_sources() -> [{kind, amount, art, rect, off, label_off}]` (a linha grande ou a plaquinha, o que estiver à vista; `off` esconde o desenho e o número daquele tipo com o sumiço de 170 ms, sem apagar os outros; `label_off` só o número),
`hop_prizes(kinds)` (os desenhos daqueles tipos pulam no lugar, 360 ms, 60 entre eles: `y −9` e 1,12 a 35%, `y +2` e 0,97 a 70%; tipo que não está à vista cai em `"bag"`), `give_points(n) -> Array[Vector2]` (o meio dos `n` primeiros desenhos do pedido) e `hide_pictures()`.

Ligar: `_leave_to(leave)` → `MissionDance.of(self).go(self, leave)` (com `QuestBoard.follow` antes); `_collect(ids)` → `collect(PageStage.new(self), moedas, GameState.take_prizes.bind(ids))`; `_give()` → `QuestActions.deliver(entry, PageStage.new(self))`; `_open_box()` → `open_box(PageStage.new(self))`;
`_open()` → se quem vai para o meio é quem estava na faixa, `arrive(npc, person_rect(), pousou)` no lugar de subir de baixo, balão aos 150 ms e palavras aos 290; `_close()` → `cut(self)`. Os prêmios que chegam com a tela aberta esperam a dança acabar.

## 9. Pronto quando

- Filmes (`tests/mission_motion_shots.gd`, um quadro a cada 33 ms, com o relógio do teste) do Ir, da volta, de Pegar uma e três (na faixa e no balão), de Dar e da caixinha. Monte a tira de cada um ao lado da do protótipo (`build/missoes_prototipo_fontes/filme.py`).
- `mission_motion_test`: em **nenhum** quadro há duas pessoas nem zero pessoas entre o meio e a faixa; nada encosta em nada (retângulos medidos quadro a quadro); as moedas no fim batem com o `GameState`; tocar em tudo durante a dança não paga duas vezes nem trava; trocar de aba no meio termina a dança no estado certo.
- Pior quadro ≤ 25 ms no PC; roteiro de toque na Web com o processador 4x mais lento, média ≤ 20 ms por quadro.
