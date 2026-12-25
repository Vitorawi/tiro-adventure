# M1b — A faixa: pegar o prêmio onde você estiver, e nada que trave a tela

Leia antes: `README.md` ("Completou!", "Abriu coisa nova", "Nada em cima de nada"), a seção 7 do `M1_REGRAS.md` e, da home, `docs/plans/home/etapas/E1B_CAIXA_PRIMEIRO_DIA.md` (seção 5, "Já pronto").
**Só começa com a base da E1b da home juntada nesta worktree** (commit `a029e073`: a fala das lições na faixa, em qualquer aba). O resto da E1b entra depois; ela mexe em `main.gd` e nas lições, então aqui mude o mínimo nesses dois.

O Vitor: "quando a gente completar a missão, como é que a gente facilita para pegar? Pra não precisar ficar entrando, mas também ter esse gosto da pessoa clicar e pegar" e "ficou muito bom essa parte de abrir novas coisas (...) bem sucinto
ali em cima. (...) vamos manter sempre esse padrão. Que hoje trava a tela, tem tudo".

Duas partes: **parte 1, o desenho** (seção 2: só `speaker_strip.gd`, a vitrine e o teste dele; não lê o `GameState`) e **parte 2, a ligação** (seções 1, 3, 4 e 5: `next_step.gd`, `main.gd`, lições e testes).

## 1. O que a faixa mostra (uma coisa por vez, nesta ordem)

| | Quando | Quem / desenho | Texto | Botão |
|---|---|---|---|---|
| 1 | aviso (`Notice`) | como hoje | | |
| 2 | fala de lição (`show_voice`) | como a home fez | | Entendi ou nada |
| 3 | caixinha (`chapter_box()`) | quem fechou o capítulo, dourada | Fim do capítulo! | **Abrir** (verde) |
| 4 | prêmios (`prizes_waiting()`) | quem entrega, dourada, com os prêmios | "Completou!" ou o `title`; vários: "3 prontas!" | **Pegar** / **Pegar tudo** (verde) |
| 5 | só no Mapa: presente na mão que não é do pedido da vez (`deliverable_gifts()`); na aba Tiro quem pede é o balão dele, da home | o item | É para o Tiro! | **Dar** (verde) |
| 6 | novidade (`QuestBoard.news()`) | o desenho dela | A Praça abriu! | **Ir** |
| 7 | pedido (`QuestBoard.current()`) | quem pede | a frase do passo da vez | **Ir**, **Dar** (verde) ou **Ver** (sem destino: abre a ajuda) |
| | nada | a faixa some | | |

Conteúdo montado num lugar só: `QuestBoard.line() -> Dictionary` (`{state: "box"|"prize"|"gift"|"news"|"request"|"", key, npc, ...}`), sem texturas. `NextStep` traduz para o `SpeakerStrip` com o `QuestArt`; a `MissionPage` usa a mesma ordem.
O `QuestGuide` some quando ninguém mais usar.

**Onde:** abas Tiro e Mapa (no Mapa a home já faz a pílula e os rostos descerem: `set_strip_room`). Em Missões só o aviso e a fala usam a faixa (o resto é a tela, e a trilha se esconde enquanto isso). Na Mochila, com folha, painel, bandeja ou menu da horta aberto, ela se recolhe como hoje e volta depois.
Minijogo em tela cheia: nada; ao voltar, a faixa já está dourada.

**Toque:** dourada e novidade aceitam o toque na faixa inteira. No pedido, o corpo da faixa abre Missões já nele (`choose_character`/`show_request`); se a aba ainda não abriu, faz o mesmo que o botão. Depois de um toque, 500 ms sem aceitar outro no mesmo lugar (regra que já existe no `NextStep`).

- Pegar → `GameState.take_prizes([])` (todos os que esperam). Dar → `claim_quest` (entrega) ou `GrowthUi.give(item)` na aba Tiro. Abrir → `open_chapter_box()`. Ir da novidade → `dismiss_news(key)` + `Places.go(go)`; ir a outro lugar ou começar o pedido também dispensa (fazer outra coisa passa para a próxima).
- Ir do pedido → `QuestBoard.follow(key)` e o mesmo destino da tela. Quando o seguido completa e é pago, volta para a história.
- Vários prêmios de pessoas diferentes: elas se revezam a cada 2,7 s (uma desce em 150 ms, a outra sobe em 440). Ordem de mostrar: quem está na faixa primeiro.

**No código** (`next_step.gd`, já com a base da home): `_guide`/`QuestGuide.current()` dão lugar a `_line := QuestBoard.line()`; `_step_content()` vira `_line_content()`, com um ramo por estado; `_sync()` continua decidindo aviso > fala > linha; `refresh()` só redesenha quando a
assinatura da linha muda (chave, texto, conta, prêmios, botão). Saem da faixa: mini-cartão (`Popover` com `StepCardUi.build` e `build_challenge`), `flash_done`, "Espaço", `QuestGuide` e o cartão automático do desafio. Não apague `step_card_ui.gd` nem `quest_guide.gd` (a M5 limpa).

Duas chaves em vez de uma, postas por `main.gd.show_screen`:

| Aba | `shown_on_screen` (a linha: caixinha, prêmio, presente, novidade, pedido) | `notices_here` (os avisos usam a faixa) | fala de lição |
|---|---|---|---|
| Tiro, Mapa | sim | sim | sim |
| Missões | não (a tela mostra) | sim | sim |
| Mochila | não | não (aviso embaixo, como hoje) | sim |

No Mapa a `_sync_strip_room` da home já desce a pílula do mundo e os rostos enquanto a faixa está à vista.

Um lugar só para cada toque, com nomes que a M3 vai trocar por dentro: `_take_prizes()`, `_open_box()`, `_give(item)`, `_go(entry)`. Todos pagam ou andam primeiro e só depois animam. Ir e Dar do pedido fazem exatamente o mesmo que a tela de Missões: ponha essa lógica em funções estáticas de
`game/scripts/ui/quest_actions.gd` (`QuestActions.go(entry, step := -1)`, `give(entry)`, `help(entry)`), e use-as nos dois lugares se a tela já não tiver as dela.

Conteúdo que o `SpeakerStrip` passa a aceitar, além do de hoje: `gold: bool`, `many: bool`, `prizes: Array` (de `QuestArt.prizes`), `pips` como **uma textura** (uma por unidade) ou **uma lista** (`[{icon, done}]`, uma por passo), `picture` (Texture2D da novidade ou do presente, no lugar do busto, 72×72). Botões novos: `give` (verde), `open` (verde), `help`
(laranja, "Ver").

## 2. O desenho (o que falta no `SpeakerStrip`)

- **Desenhos do pedido:** `need` 2 a 5: um por unidade (já existe; passe a aceitar até 5). Mais de 5: o desenho e "3/8". Missão com passos e passo da vez de um só: um desenho por passo, feito colorido e os outros apagados. Frase que ocupa duas linhas: sem desenhos.
- **Plaquinha do prêmio** (`StripPrize`): sempre que o pedido dá alguma coisa. `ui/missions/ui_plate_small.png` (nove partes, 3x, margem 2 + canto 11), altura 22, encostada em (direita 14, base −12), ícones 17, texto 13,5, vão 3.
- **Dourada:** balão `home_nova_strip_gold`; atrás dele os raios (`ui/missions/rays.png`, 206 px, centro no busto, uma volta em 15 s); um brilho de 64 px atravessa a faixa a cada 2,4 s (recorte arredondado); sem a cor atrás da pessoa; ela pula de alegria em laço de 1 s (`y 0 → −6 → 0 → −4`, giro
  −2° → 0,6° → 2° → −0,6°); texto 19; prêmios em ícones de 23 px (21 com vários, 18 com mais de 3 tipos) e número 16,5 (14); botão 89×46 em (direita 7, topo 6), "Pegar tudo" 104 de largura e texto 16,5, pulsando 1 → 1,07 em 1,05 s.
- **Na hora em que completa** com a faixa à vista: ela vira dourada, 9 faíscas no busto e 7 perto do botão, a pessoa dá o pulo grande (720 ms: `y −15` giro −4° a 28%, amassa a 54%, `y −7` giro 3° a 78%), a faixa toda dá um pulso de 380 ms (1,055 a 35%, 0,99 a 70%) e vibra `[16, 50, 30]`.
- **Novidade:** o desenho no lugar do busto (72×72), uma frase de até 22 letras e Ir. Balão comum, com faíscas na chegada.
- Pessoa: `npcs.json → strip.bust` passa a ser `ui/missions/person_<npc>.png` (a mesma do meio da tela). O Guia, enquanto não tem desenho, segue no disco.
- **O Tiro** (pedido de Hoje e presentes dele): a cabeça de agora (`HomeUi.head_texture()`), 92 px de altura, em (4, base +14), com a cor `#fff3cd`/`#ffd57c` e a etiqueta "Hoje".
- **Para a M3 e a mãozinha**, em coordenadas da tela: `person_rect()`, `button_rect()`, `prize_rect(i)` (dourada), `pip_rect(i)`; e `cheer()` (a festa de "completou", acima), `take_button_away()` (o botão some em 170 ms: 1 → 0,84 → 0,3), `say(text, right)` (troca só a frase no meio da dança: "Obrigada!", "Valeu!"), `turn_to(content)` (só a pessoa e a etiqueta
  trocam: sai 150 ms, entra 440; na fila de carimbos 90 e 300).
- Nomes dos botões: `StepGo`, `StepClaim`, `StepGive`, `StepOpen`, `StepHelp`, e o `VoiceNext` da home. O `StepSpace` sai (nada mais trava por espaço).

## 3. O que sai da casca (`main.gd`)

Nenhum destes abre mais: `Celebration.show_chapter`, `show_unlocks`, `show_gift`, `show_for_tiro`, `show_given` e a cena `QuestReward`. A faixa já diz tudo. Ficam: a cerimônia de crescer, a chegada, as boas-vindas, a volta do passeio, tesouro, obra, seda e marcos do Álbum.

- `_announce()` vira só: marcar o que tiver de marcar e atualizar a faixa. `_quest_rewards`, `_gifts_known`, `_gifts_carded`, `_gift_card`, `drop_quest_reward` saem; quem chamava `drop_quest_reward` (`growth_ui.gd`) deixa de chamar.
- Coleira dada (`_on_keepsake_given`): fecha a folha do item, aviso dourado "Coleira: o Tiro adorou!" e a faixa já traz o próximo pedido, com Ir para a caminhada.
- Durante a cerimônia de crescer a faixa espera; depois dela aparecem o prêmio e as novidades, uma por vez.
- Selo da aba Missões = `ready_quest_count()`. Só aparece fora da aba e some ao pegar.
- `notice_in_strip()` passa a valer também no Mapa e em Missões.
- As funções de cartão ficam em `celebration.gd` até a M5 (testes antigos delas saem lá).

## 4. As lições

- A lição `missions` (aponta `StepClaim`) sai: a fala ocuparia a própria faixa dourada. No lugar, só a mãozinha (`GuideHand`) no botão depois de 2,3 s sem toque, nas três primeiras vezes que houver prêmio (`ui:prize_hand` com contador).
- Lição falando e prêmio esperando: a fala termina primeiro. Uma lição nunca fica mais de 6 s na frente de um prêmio sem gesto a fazer.
- `story_card_pending()` (as lições esperam por ela) passa a valer também nos primeiros 8 s de uma faixa dourada à vista: a pessoa pega o prêmio com calma e só então vem a explicação. Passou disso sem toque, a lição começa.
- Confira todas as lições presas a `after_quest` e a "prêmio pego": agora o passo completa antes de pegar. O que esperava o fim da folha de prêmio passa a esperar a faixa ficar livre.

## 5. Testes

- `strip_prize_test` (novo, áreas `story` e `ui`, com toque real): cada linha da tabela 1 aparece na ordem certa; pegar uma e pegar três pagam uma vez; toque duplo; prêmio no Mapa; prêmio que chega com folha aberta; novidade dispensada por Ir e por fazer outra coisa; Dar entrega; caixinha; voltar para a história depois do
  seguido; três pessoas se revezam sem nunca haver duas; nada encosta em nada nas três larguras (faixa, plaquinha, etiqueta, pílula do mundo).
- Ajuste os que olham o que mudou: `home_strip_test`, `next_step_test`, `notice_test`, `give_gift_test`, `quest_reward_test` (vira a regra nova ou sai), `festa_test`, `welcome_test`, `chapter_fit_shots`, `hud_test`, `ready_badges_test`, `week_tutorial_test`, `ato1_test`, `ato2_test`, `ato3_help_test`, `praca_*_test`, `home_first_day_walk`.
- Conte as telas grandes com `tests/journey_screens.gd` e `tests/praca_screens.gd` antes e depois (hoje 16 e 19).
- Fotos das duas abas nos estados da tabela, três tamanhos, ao lado de `build/missoes_jogo/alvo/16_faixa_pedido.png` e `17_faixa_pronta.png`.

## 6. Pronto quando

Do começo do jogo até o Dentinhos ninguém precisa entrar em tela nenhuma para receber um prêmio, nenhum cartão de missão ou de novidade trava a tela, e os testes acima e o nível rápido passam.
