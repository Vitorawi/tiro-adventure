# E2: a primeira ida ao Sítio e a volta

Ideia: **a faixa diz aonde ir e leva; a mãozinha só mostra gesto novo.** Horta, fogão, papinha, aula da comida e virar
Filhotinho com a mesma voz da casa. Esta etapa também deixa pronta a **base do guia** que a E3 e a E4 usam: é a primeira a entrar.

Parte de: home (E1a, E1b) + missões novas (M1, M1b, M2) + horta nova, já juntas. As linhas citadas são do worktree `integra`
(`fc0af3b6`), salvo quando diz `missoes`; depois da junção mudam um pouco, os nomes não.

## 1. O que está errado hoje

| Prova | O que a pessoa vê |
|---|---|
| `week_tutorials.json`: `go_farm` (3 toques: `MapTab`, `MapButton`, `WorldCard_farm`), `meet_bloblo` (os mesmos 3 + a vovó), `place_stove` (5) | A faixa já tem o **Ir**, que faz tudo em um toque. Mas a fala da lição ganha da linha (`next_step.gd`, ordem aviso > fala > linha): o Ir some e a pessoa é mandada pelo caminho comprido |
| `week_tutorial.gd:490` `_place_skip` (só esconde no dia 1 e na aba Tiro) | "Pular" volta em toda lição do capítulo 2 em diante no Mapa, e 60 linhas só procuram lugar para ele |
| `week_tutorial.gd:418` `_needs_ok`, `lesson_guide.gd:192` e `:313` | "Entendi" na Mochila, na aula da comida (3ª fala) e em mais oito lições |
| `week_tutorial.gd:301` (`garden` só conhece a cenoura) | O passo pede cenoura **e batata**. A batata leva 5 min (`crops.json`) e só é lembrada depois da cenoura: a espera começa tarde |
| Foto `home_primeiro_dia/26` (`cook`) e `23` (`place_stove`) | Balãozinho por cima dos pratos dizendo o que o botão verde já diz ("Cozinhar junto", "Colocar") |
| `main.gd:832` + `game_state.gd:5914` (conta montinhos do faro) | Um "1" vermelho na aba Mapa desde a caminha, no meio da aula, por algo que só é apresentado no capítulo 2 |

## 2. Base do guia (ESSENCIAL, fazer primeiro)

Tudo em `week_tutorial.gd`, `tutorial_guide.gd` e `lesson_guide.gd`; vale para as 65 lições de uma vez.

1. **Sem "Pular".** Saem `_skip`, `_place_skip`, `_text_rects_under_layer` e `_skip_current`. Nada bloqueia o toque, então não há do que
   fugir; a segurança é o item 4.
2. **Sem "Entendi".** `_needs_ok()` vira `_reading()` (mesma condição) e a fala **segue sozinha**, como `LessonGuide._left` já faz:
   `clampf(1.4 + 0.06 × letras, 2.5, 5.0)` segundos, contados só com a frase à vista (`voice_fits()` ou balãozinho visível), sem cartão e sem
   dedo na tela. No fim chama `_accept_balloon()`: a sequência e os contadores de `_finish_extra` continuam iguais. Tocar no que ela aponta
   continua valendo. `LessonGuide`, fala 3: `_left = 4.0` e `_after_reading()` chama `_finish_food()`.
   `NextStep.show_voice(..., "next")` e `voice_next` ficam (testes da faixa usam), só o guia deixa de pedir.
3. **A mão no Ir: alvo `@ir`.** Passo `{"target": "@ir", "mute": true}`: a faixa fica com o pedido e o Ir, e a mãozinha aponta o botão.
   O alvo só existe se a faixa está à vista, sem fala nem aviso, com `state() == "request"`, botão "go" e o pedido é o da lição
   (`_line.request.quest == lesson.quest`; guarde a missão da lição em `_locate`). Rect = `strip.button_rect()`. Sem contorno mel em volta.
   Assim ela nunca aponta o Ir de outro pedido, de um presente ou de uma novidade.
4. **A fala não prende a faixa.** Passo **com gesto** falado há mais de 9 s (`VOICE_MAX`) sem mudar: `_hush` e a linha volta com o Ir; a
   mãozinha fica. Trocou de passo, fala de novo. Vale também para o que a M1b pede (fala não fica na frente de prêmio).
5. **Frase curta:** até 44 letras no `say` (duas linhas da faixa). O `text` (Manual) fica como está.
6. **Lição que encolheu não prende:** hoje, em sequência, `seq` maior que o número de falas devolve vazio para sempre (`_locate`). Passa a terminar a lição
   (`_finish_extra` + `finish`). A E3 e a E4 cortam falas e dependem disto para quem parou no meio.

## 3. Passo a passo do capítulo 1 (ESSENCIAL)

| Passo | Lição | Passos novos (só `week_tutorials.json`, salvo o garden) | Toques guiados |
|---|---|---|---|
| Ir ao Sítio | `go_farm` | `@ir` mudo; `idle` 2 | 3 → 1 |
| Conhecer a vovó | `meet_bloblo` | `@ir` mudo · `@npc_bloblo` "Essa é a vovó! Toque nela." | igual, sem repetir o caminho |
| Plantar | `garden` | `@plot` "Toque num canteiro vazio." · `Tile_carrot` "Toque na cenoura." · `Tile_potato` "Agora a batata!" · `@harvest` "Cresceu! Passe o dedo para colher." | |
| Mochila | `bag` | "Guardei tudo na sua Mochila!", mão na aba, some sozinha | Entendi sai |
| Fogão | `place_stove` | `@ir` mudo · `BuildUpgrade` mudo; `idle` 8 → 2 | 5 → 2 |
| Cozinhar | `cook` | `@ir` mudo · `TogetherButton` mudo | |
| Dar a papinha | aula da comida | como está (mão leva o prato, 3,5 s da patinha) | |
| Sol e lua | `meal_day` | "Sol e lua: toque nas tigelas.", mão nas tigelas, some sozinha | Entendi sai |
| Ver como cresce | `home_growth` | como está | |
| Virar Filhotinho | `home_grow` | `HudAvatar` "Ele está pronto! Toque na carinha dele." · `GrowBubble` mudo · `GrowButton` mudo | a mão vai ao balão "Crescer" quando ele está à vista |

- `home_bed`: o Mapa continua sendo apresentado com a fala (é a primeira vez); só `BuildUpgrade` fica mudo.
- `garden` em `_locate`: com `plant:carrot` > 0 e `plant:potato` = 0 e canteiro vazio, o passo é a batata (caixa aberta: `Tile_potato`; fechada:
  `@plot`); com as duas plantadas, `@harvest` só quando algo está pronto. A `SeedBox` já destaca a planta pedida; não mexa nela.
  Atenção aos números fixos dessa lição: `@harvest` deixa de ser o passo 2 em `_locate`, e `_present`/`_resume` guardam o canteiro só no passo 1.
- Conferir no jogo que o Ir de `place_stove` abre a janela do presente de uma vez (objetivo `owned:stove` → `buy:stove`) e que o de
  `lais_first_crops`, com a cenoura colhida, abre a caixa já na batata.
- `missions`, se ainda existir depois da junção: fala com tempo e mão na aba, sem botão.
- **Selo do Mapa:** `_map_badge.visible = collections > 0 and GameState.ato2_done()`. Um número vermelho só depois que a história apresentou a colheita.

## 4. EXTRA (só se sobrar tempo)

1. **A espera visível:** objetivo `harvest:<planta>` com ela crescendo → a frase vira "A batata está crescendo · 4 min" e o botão some
   (`NextStep._request_content`; refazer a cada 10 s). Hoje sobra um Ir que não leva a nada para fazer.
2. Apagar `Celebration.show_week_tutorial` e o ramo `format == "new"` do `_pick`, se nenhuma lição não nativa usar.

## 5. Arquivos

`scripts/ui/week_tutorial.gd`, `lesson_guide.gd`, `tutorial_guide.gd` (só se precisar), `data/week_tutorials.json` (lições de dia 1),
`scenes/main/main.gd` (uma linha do selo), testes. **Só a E2 mexe na mecânica do `week_tutorial.gd`**; E3 e E4 mexem em lições (JSON).

Nomes que continuam: `WeekTutorial`, `WeekTutorialHint`, `TutorialHighlight`, `TutorialHand`, `LessonGuide`, `LessonHint`, `NextStep`, `StepGo`, `StepClaim`,
`VoiceNext`, `SeedBox`, `Tile_<cultura>`, `MapTab`, `BagTab`, `BuildUpgrade`, `TogetherButton`, `GiveToTiro`, `Care_<comida>`, `HudAvatar`, `GrowBubble`, `GrowButton`,
`NpcMapBadge`. Somem: `TutorialSkip`, `TutorialAccept` e `LessonNext` (se um teste só clica neles, passa a tocar no alvo ou a esperar).

**Não fazer:** não mudar tempo de planta, preço, prêmio, fala da história, `SAVE_VERSION`; não mexer na `SeedBox`, na `PlotView` nem no Cozinhar
junto; não pôr véu; não pôr texto novo onde a mãozinha basta; não refazer a conversa da vovó (é a M5).

## 6. Testes e fotos

- Novo `home_farm_guide_test` (áreas `home` e `story`, na suíte), com toque de verdade: nenhum "Pular"/"Entendi" existe; a fala de leitura termina
  sozinha e conta uma vez; `@ir` só vale para o pedido da própria lição (com um presente ou prêmio na faixa, não aponta); um toque no Ir chega
  ao Sítio e outro abre a janela do fogão; cenoura → batata → colher; depois de 9 s parado o Ir volta à faixa; selo do Mapa só após a primeira
  refeição; todo `say` de lição de dia 1 com até 44 letras.
- `tests/home_first_day_walk.gd` acerta o que mudou (prêmio agora se pega no Mapa; sem Entendi) e termina em **OK**. Contar os toques antes e
  depois e escrever os dois números aqui.
  **Medido em 25/12/2026: 43 toques antes (108 s, 42 fotos) → 36 depois (95 s, 36 fotos), OK em 360×780; 37 em 390×844.**
- Existentes: `week_tutorial_test` (linha 220 toca no Pular), `food_lesson_test`, `ato1_test`, `ato2_test`, `ato3_help_test`, `seed_box_test`, `farm_view_test`,
  `next_step_test`, `home_strip_test`, `strip_prize_test`, `chef_skills_test`, `praca_ch12_test`, `praca_ch13_test`, `praca_nina_test` (procuram o Entendi), `guide_hand_test`,
  `growth_ui_test`, `texts_test`, `text_budget_test`, `content_test`.
- Fotos: `home_first_day_walk -- --out=home_e2` em 360×780 e, com janela, 390×844; prancha Hoje × Nova dos passos 9 a 38. Olhar as fotos, não só o OK.

## 7. Pronto quando

Do "Ir ao Sítio" até virar Filhotinho a pessoa nunca abre a lista de mundos para seguir a história, nada tem Entendi nem Pular, nenhuma frase cobre
botão, prato ou canteiro, e o roteiro do primeiro dia termina em OK.

## Para o Vitor confirmar

- **Batata da primeira vez:** plantar as duas juntas já encurta a espera, mas ainda são 5 minutos. Padrão: fica assim (mesmas regras). Se ele quiser, a
  primeira batata pode levar 1 minuto como a cenoura (muda número do jogo).
- **"Pular" sumiu de todo o jogo**, não só do primeiro dia. Para voltar é um commit.
