# E1b — Abertura, caixinha e primeiro dia

Vai ao ar junto com a E1a (o Vitor não quer o guia antigo no começo, 24/12/2026). Protótipo aprovado pelo Vitor: `docs/plans/home/prototipo/app.js` (funções `loading`,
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

## 4. O guia

O Vitor (24/12/2026): o guia que escurece a tela e enche de caixa com "Entendi" e "Pular" fica pior, pelo menos no começo; vale o
do protótipo, com a mãozinha. Então:

- **Nunca escurece.** Nenhuma lição da semana nem da `LessonGuide` põe véu, em tela nenhuma. (O Álbum tem aula própria e
  segue como está.)
- **Voz**: a frase da lição vai para a faixa do topo, dita pela Laís (ou por quem for), em qualquer aba. Com folha, painel,
  seletor de mundos ou bandeja aberta a faixa se recolhe: aí a mesma frase aparece num balãozinho pequeno perto do alvo.
- **Mãozinha** ilustrada (`cook_together/hand.png`, 46×82, ponta do dedo em 58%, 4%), que demonstra o gesto em laço:
  toque (1500 ms), arrastar de A até B (2100 ms), esfregar (3000 ms, com ida, três vaivéns), carinho (2300 ms).
  Começa 650 ms depois do passo; some ao primeiro toque e volta 2,4 s depois de soltar, se a pessoa ainda não fez.
- **Alvo**: na fileira de cuidados o botão do passo pulsa; nas outras telas fica o contorno mel de hoje, fino, sem véu.
  Nada bloqueia o toque em outro lugar.
- **Sem "Pular"** nas lições do primeiro dia (`day` 1) nem na aba do Tiro: não há o que pular, é só fazer. Nas outras, o
  "Pular" de hoje continua.
- Fazer certo avança na hora. "Entendi" só quando não há nada para fazer (a Mochila), e aí é o botão da própria faixa.

## 5. Peças de código (quem faz o quê)

Três ajudantes ao mesmo tempo, na mesma pasta, cada um só nos arquivos dele.

**Já pronto (base, não refazer)**

- `NextStep.show_voice(npc, text, button := "")`, `clear_voice()`, `has_voice()`, `voice_fits()` e o sinal `voice_next`
  (`button = "next"` mostra "Entendi"). Ordem na faixa: aviso > voz > passo. A voz aparece em qualquer aba; no Mapa a pílula
  do mundo e os rostos descem 56 px sozinhos. Pega-se por `main.get("_hud").next_step`. `voice_fits()` falso = há folha, painel
  ou bandeja por cima: use o balãozinho. Com a roda de comidas aberta a voz continua.
- `Hud.set_corner_shown(on)` (engrenagem, moedas e rostinho) e `main.set_tabs_hidden(chave, on)` (barra de abas).
- `ui/intro/arrival_{open,lid,pup,peek,jump,rays}.png` (de `tools/home_caixa_art.py`), já importadas.

**A — a chegada** (`arrival_scene.gd`, `main.gd` só no trecho do `_intro`, `pet_screen.gd` só para hospedar a cena e esconder a
fileira, `dev_panel.gd` linha da abertura, `week_story.json → arrival`, testes da abertura e `_act_intro` do robô)

- `game/scripts/ui/arrival_scene.gd` (`ArrivalScene extends Control`), filho do `World` da `PetScreen`, acima do Tiro.
  Usa `HomeAnim` (curvas do protótipo) e `PetBackdrop`/`paws_y()` para o lugar. Some e se solta sozinha no fim.
  Sinais: `finished`. Mesma gravação de hoje: `week.tutorial.arrival_step` (0 fechada, 1 carinho, 2 saiu),
  `WeekTutorial.finish("arrival")`, `GameState.finish_week_arrival()` e, logo depois, `GameState.finish_home_tour()`.
- `main.gd`: `_intro` passa a ser a `ArrivalScene` (o resto do jogo pergunta por `_intro`; mantenha o nome e o
  `_card_open`; mas a faixa precisa continuar à vista com a voz). No fim tudo volta pelas regras normais.
- `intro.gd` sai; `intro_shots.gd` passa a fotografar a chegada nova. Quem ainda citar `ArrivalBox`,
  `ArrivalHead`, `ArrivalTiro`: mantenha esses nomes como alvos invisíveis na cena nova (o roteiro usa). A mãozinha da
  chegada é da própria cena (`GuideHand`, do B); a lição `arrival` some do `WeekTutorial`.
- Apague os `box_0..5.png` quando nada mais usar.

**B — guia e primeiro dia** (`guide_hand.gd`, `tutorial_guide.gd`, `week_tutorial.gd`, `lesson_guide.gd`, `hud.gd`,
`pet_care_tray.gd`, `care_tile.gd`, `quests.json`, `week_tutorials.json`, `week_story.json → food_lesson`, testes das lições e o robô
menos `_act_intro`)

- `game/scripts/ui/guide_hand.gd` (`GuideHand extends TextureRect`): `tap(at)`, `drag(from, to)`, `rub(from, at)`,
  `pat(at, width)`, `rest()`; pontos podem ser `Callable`; `late` = espera antes da primeira vez. Tempos e quadros de `drawHand`.
  O `TutorialGuide._build_hand` passa a criar uma dessas (some a bolinha branca em todas as aulas, inclusive a do Álbum).
  **Primeiro arquivo a ficar pronto: a A usa.**
- `WeekTutorial`/`LessonGuide` conforme a seção 4.
- `quests.json`: `welcome` e `lais_play` com `auto_claim`; as lições `arrival`, `home_tour` e `home_claim` saem; a lição
  `missions` passa para depois do Filhotinho (`after_quest: "growth_1_puppy"`).
- Aula da comida (`LessonGuide` "food"): fala 1 na faixa com a mãozinha levando o prato à boca; fala 2 (a patinha) curta, na
  faixa, 3,5 s e segue sozinha. Lição do crescimento: uma fala só, no balãozinho, 2,5 s, e a mãozinha vai direto ao Crescer!.
- Rostinho (`HudAvatar`) escondido até a primeira refeição (`stat feed`, ou fase além de recém-chegado), quando chega com um pulo;
  engrenagem no mesmo lugar desde o fim da chegada.
- Cada passo do crescimento cumprido na aba do Tiro: uma estrela voa do Tiro ao rostinho (720 ms) e a fatia acende.
- Cada cuidado chega pulando só no passo dele; o Caderninho chega junto com o Mapa.

**C — carregamento** (`game/web/`, `tools/prepare_loading_art.py`, `tools/loading_test.py`)

- `loading/room.webp` (o `home_room.png` em 900 px, qualidade 80) e `loading/box.webp` (caixa fechada, 600x610).
  A conta do lugar é a do `PetBackdrop` (cobrir a tela, corte centralizado) e a da caixa é a da chegada.
  Cabeça do Tiro nas ilustrações (941x1672): `puppy` em (646, 868), `farm` em (640, 943).
- O `loading.js` no ar já baixa o jogo em pedaços e mostra "Preparando" com um brilho na barra: tudo isso fica.

### Frases do primeiro dia

| Lição | Frase | Gesto |
|---|---|---|
| `home_feed` 1 | Ele está com fome! Dê a papinha. | toque na Comida |
| `home_feed` 2 | Leve a papinha até a boquinha dele. | arrastar da roda à boca |
| `home_bath` | Banho! Esfregue a espuma nele. | esfregar, da banheira às costas |
| `home_play` | Jogue a bolinha para ele! | arrastar da bolinha para o alto, à direita |
| `home_bed` 1 | Agora uma caminha! Toque no Mapa. | toque na aba |
| `home_bed` 2 | A caminha vai no +. Toque nele. | toque no + |
| `home_bed` 3 | É presente: toque em Colocar. | toque |
| `go_farm` 1 | A vovó quer te conhecer! Toque no Mapa. | toque |
| `go_farm` 2 | Toque aqui para escolher o lugar. | toque na pílula |
| `go_farm` 3 | Toque no Sítio. | toque no cartão |
| `meet_bloblo` 4 | Essa é a vovó! Toque nela. | toque |
| `garden` 1 | Toque num canteiro vazio. | toque |
| `garden` 2 | Arraste a semente até a terra. | arrastar |
| `garden` 3 | Cresceu! Toque para colher. | toque |
| `bag` | Guardei a colheita na sua Mochila! | aponta a aba, com Entendi |
| `place_stove` 4 e 5 | O fogão vai no +. / É presente: toque em Colocar. | toque |
| `cook` | Vamos cozinhar juntos! Toque aqui. | toque |
| comida 1 e 2 | Leve a papinha até a boquinha dele. / Comida de dia e de noite: uma patinha! | arrastar / nenhum |
| `home_growth` | Toque na carinha do Tiro. | toque no rostinho |
| crescimento | Cada ✓ foi vocês dois que fizeram! | nenhum |
| `home_grow` | Ele está pronto! Toque na carinha dele. / Toque em Crescer! | toque |

## 6. Pronto quando

- Do link aberto até o Filhotinho sem nenhuma tela escurecida pelo guia e sem nenhuma caixa por cima do Tiro.
- `tests/home_first_day_walk.gd` (joga do zero só com toques) termina em "OK" no Filhotinho; `ato1_test`, `ato2_test`,
  `food_lesson_test`, `week_tutorial_test` e `tools/loading_test.py` acompanhando.
- Vídeo curto (Web em Chrome) da chegada para o Vitor.
- No celular dele: sem piscar entre o carregamento e o jogo.
