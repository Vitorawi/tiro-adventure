# E1b — Abertura, caixinha e primeiro dia

Começa quando a E1a estiver no ar. Protótipo aprovado pelo Vitor: `docs/plans/home/prototipo/app.js` (funções `loading`,
`loaded`, `arrival`, `reopen`, `firstDay`, `guide`/`drawHand`, `boxTick`, `stroke`), estilo em `estilo.css.html`, corte das
peças em `box.py`. Os números abaixo são os do protótipo: copie, não invente.

Ideia: **uma cena só, sem corte.** O carregamento já mostra o quarto; a caixa está no lugar onde o Tiro vai morar; quando
ele pula para fora, a home já está ali. O primeiro dia ensina uma coisa por vez, e cada botão só chega na hora de usar.

## 1. Carregamento (HTML, `game/web/`)

- Primeira vez (`newborn`): fundo = o quarto da home escurecido com a caixinha fechada no lugar certo (mesma conta do
  jogo: escala = menor entre largura/360 e altura/780; base da caixa = patas − 10, isto é 192 + sobra da barra de abas,
  contada do pé). Logo em cima, barra embaixo. A caixa treme de leve de vez em quando.
- Terminou de carregar: a barra desce e some (320 ms), o logo dá uma abaixadinha e voa para cima (520 ms) e a cena
  continua no jogo, no mesmo quadro (a primeira tela do jogo tem de ser igual à última do carregamento).
- Voltando a jogar (`puppy` em diante): a ilustração de sempre, que no fim aproxima o rostinho do Tiro até a cabeça dele
  na home (1,85×, 900 ms, curva .5,0,.3,1) e se desfaz.
- `prefers-reduced-motion`: troca direta.

## 2. A chegada (substitui `IntroScene`)

Acontece no próprio quarto (a `PetScreen` por baixo), sem cartão, sem título e sem outra imagem de fundo. HUD, abas e
cuidados escondidos. Quem fala é a faixa do topo (`SpeakerStrip`, Laís).

Peças (`box.py` → `ui/intro/`): caixa aberta, tampa com laço, filhote que sobe por dentro (recortado na borda), filhote com
as patas na borda, pulo, raios de luz. Caixa 323×328, centro da tela, base em patas − 10.

| Momento | O que acontece |
|---|---|
| Fechada | quarto a 75% de escuro em volta dela; ela treme sozinha a cada 2,3 s com um "Au!" · faixa: "Oi, eu sou a Laís! Toque na caixinha." · mãozinha aponta depois de 1,5 s |
| Toque | treme forte; a tampa voa girando para a direita (900 ms); raios de luz giram atrás; faíscas; o escuro cai para 35%; as orelhinhas aparecem |
| Carinho | faixa: "É um filhotinho! Faça carinho nele." · ele sobe junto com o dedo: altura = 78 × (1 − carinho/560), com mola (90 ms) e balanço; inclina para o lado do dedo (até 5°); um coração a cada 74 px |
| Metade | faixa: "Ele gostou! Mais um pouquinho…" |
| Pronto | patas na borda, "Au!", 850 ms; abaixa, pula em arco (640 ms), cai com amassadinho e poeira; corações |
| Fim | faixa: "Esse é o Tiro! Agora ele mora com você." · 2,3 s · a caixa sai andando pela esquerda (620 ms) |

Reabrir no meio volta ao mesmo momento (`week.tutorial.arrival_step`). Contadores e `finish_week_arrival` iguais.

## 3. O primeiro dia

A tela começa vazia: só o Tiro e a faixa. Ordem: comida → rostinho no topo → banho → brincar → dormir → acordar → Mapa.

- O passo "Conhecer a casa nova" some para o jogador: conclui sozinho no fim da chegada, e a papinha chega junto
  (`welcome` com entrega automática; `lais_play` também). Nada de "Pegar" antes de a pessoa saber o que é.
- Cada cuidado chega pulando do chão (`CareTile.pop_show`) só no passo dele, já pedindo (pulsa).
- Ao dar a papinha: come, corações, "Que delícia!", o rostinho aparece no topo com um pulo e a primeira fatia do anel acende
  (uma estrela voa do Tiro até lá). Nos outros passos, a mesma estrela.
- Cama: continua no Mapa → Casa (é a primeira vez que o Mapa aparece).
- Botões da direita: o **Caderninho** chega pulando junto com o Mapa, no fim da parte da casa (antes disso a direita fica limpa); o
  **Álbum** continua chegando com a primeira foto.

## 4. O guia, só na aba do Tiro

Nas outras telas nada muda. Na aba do Tiro o guia deixa de escurecer a tela:

- **Voz**: a frase da lição vai para a faixa do topo, dita pela Laís (ou por quem for). Sem balão por cima do Tiro.
- **Mãozinha** ilustrada (`cook_together/hand.png`, 46×82, ponta do dedo em 58%, 4%), que demonstra o gesto em laço:
  toque (1500 ms), arrastar de A até B (2100 ms), esfregar (3000 ms, com ida, três vaivéns), carinho (2300 ms).
  Começa 650 ms depois do passo; some ao primeiro toque e volta 2,4 s depois de soltar, se a pessoa ainda não fez.
- **Alvo**: o botão do passo pulsa; os outros continuam no lugar, sem bloqueio (só existe o que já foi apresentado).
- Fazer certo avança na hora; nunca precisa de "Entendi".

## 5. Peças de código (quem faz o quê)

Dois ajudantes ao mesmo tempo, cada um só nos arquivos dele.

**A — chegada e carregamento**

- `tools/home_caixa_art.py` (pronto) grava `ui/intro/arrival_{open,lid,pup,peek,jump,rays}.png`; ligue mipmaps, inclua a
  pasta em `tools/web_lossy_imports.py` se faltar e apague os `box_0..5.png` quando nada mais usar.
- `game/scripts/ui/arrival_scene.gd` (`ArrivalScene extends Control`), filho do `World` da `PetScreen`, acima do Tiro.
  Usa `HomeAnim` (curvas do protótipo) e `PetBackdrop`/`paws_y()` para o lugar. Some e se solta sozinha no fim.
  Sinais: `finished`. Mesma gravação de hoje: `week.tutorial.arrival_step` (0 fechada, 1 carinho, 2 saiu),
  `WeekTutorial.finish("arrival")`, `GameState.finish_week_arrival()`.
- `main.gd`: `_intro` passa a ser a `ArrivalScene` (o resto do jogo pergunta por `_intro`; mantenha o nome e o
  `_card_open`). HUD: `Hud.set_corner_shown(false)` (engrenagem, moedas e rostinho) com a faixa à vista;
  `set_tabs_hidden("arrival", true)`; fileira de cuidados escondida. No fim tudo volta pelas regras normais.
- `game/web/`: `loading/room.webp` (o `home_room.png` em 900 px, qualidade 80) e `loading/box.webp` (caixa fechada, 600x610).
  A conta do lugar é a do `PetBackdrop` (cobrir a tela, corte centralizado) e a da caixa é a da chegada.
  Cabeça do Tiro nas ilustrações (941x1672): `puppy` em (646, 868), `farm` em (640, 943).
- `intro.gd`/`intro.tscn` saem; `intro_shots.gd` passa a fotografar a chegada nova. Quem ainda citar `ArrivalBox`,
  `ArrivalHead`, `ArrivalTiro`: mantenha esses nomes como alvos invisíveis na cena nova (o roteiro usa).

**B — guia e primeiro dia**

- `game/scripts/ui/guide_hand.gd` (`GuideHand extends TextureRect`): `tap(at)`, `drag(from, to)`, `rub(from, at)`,
  `pat(at, width)`, `rest()`; pontos podem ser `Callable`. Tempos e quadros de `drawHand`. O `TutorialGuide._build_hand`
  passa a criar uma dessas (some a bolinha branca em todas as aulas).
- `NextStep.show_voice(npc, text, button := "")` e `clear_voice()`: ordem na faixa = aviso > voz > passo. Com
  `button = "next"` aparece "Entendi" (verde) e o toque emite `voice_next`.
- `WeekTutorial`/`LessonGuide`: na aba Tiro, sem folha nem painel aberto, a lição usa voz + mão + botão pulsando, sem véu,
  sem balão e sem "Pular". Fora dela, tudo igual.
- `quests.json`: `welcome` e `lais_play` com `auto_claim`; a lição `home_tour` e `home_claim` saem (o fim da chegada chama
  `finish_home_tour`); a lição `missions` passa para depois do Filhotinho (`after_quest: "growth_1_puppy"`).
- Textos das lições do dia 1 = as frases do protótipo (`firstDay`).
- Rostinho (`HudAvatar`) escondido até a primeira refeição (`stat feed`); engrenagem desde o fim da chegada.
- Uma estrela voa do Tiro ao rostinho quando um passo do crescimento é cumprido (já existe a fatia do anel).

## 6. Pronto quando

- Do link aberto até o Filhotinho sem nenhuma janela por cima do Tiro que não seja a do crescimento.
- `tests/home_first_day_walk.gd` (joga do zero só com toques) termina em "OK" no Filhotinho; `ato1_test`, `ato2_test`,
  `food_lesson_test`, `week_tutorial_test` e `tools/loading_test.py` acompanhando.
- Vídeo curto (Web em Chrome) da chegada para o Vitor.
- No celular dele: sem piscar entre o carregamento e o jogo.
