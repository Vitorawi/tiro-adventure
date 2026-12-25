# M5 — A conversa no mapa usa o mesmo balão, e a limpeza

Leia antes: `README.md`, `M2_TELA.md` (medidas, balão, fala em pedaços) e `M3_MOVIMENTO.md`. Só entra depois da M3.
O Vitor: "vamos mantendo sempre o mesmo padrão, sempre pensando deixar o mais clean possível, mais user-friendly".

Hoje tocar na vovó no mapa abre uma folha de madeira com retrato, fala, cartões de missão e lista de serviços. É outro desenho para a mesma coisa. Passa a ser **a mesma cena da tela de Missões, por cima do mapa**: a pessoa grande, o balão e um botão.

## 1. `MissionTalk` (`game/scripts/ui/mission_talk.gd`)

`MissionTalk.open(npc)` / `current()` / `close()`. Filha da casca, acima do mundo e abaixo do HUD e das abas (tocar numa aba fecha). A linha 2 do HUD e a pílula do mundo se recolhem enquanto ela está aberta (`set_row2_blocker("mission_talk")`): a pessoa que falava na faixa é a do meio.

- **Fundo:** o próprio mapa com um véu quente (`Color("2a1206", 0.45)`, 250 ms). Tocar fora da pessoa e do balão fecha.
- **Pessoa e balão:** as mesmas peças, medidas e tempos da `MissionPage` (`MissionLayout`, `MissionBalloon`). Se a `MissionPage` tem a pessoa e o balão presos nela, separe o que as duas usam em `MissionStage` (pessoa que sobe, desce, pula e balança; balão; fala em pedaços) e use nos dois lugares. Nada de copiar código.
- **O que ela diz, uma coisa por vez:**
  1. primeira vez: as falas de `npcs.json → introduction`, em pedaços (`QuestBoard.talk`), com a seta. No último, marca `npc_intro:<npc>`; se há `after_intro`, fecha e vai (`Places.go`); se há `close_after_intro`, fecha;
  2. pista de receita (`GameState.talk_hint`) ou fala do Álbum (`album_talk`): um pedaço, com a seta;
  3. prêmio que ela tem para entregar: balão dourado e Pegar, igual à tela;
  4. os pedidos dela (`QuestBoard.of(npc)`), com setas quando há mais de um: fala na primeira vez, depois frase, desenhos, plaquinha e **Ir** ou **Dar**;
  5. nada aberto: a saudação dela (`greeting`), sem botão.
- **Serviços** ("Vender", "Encomendas", "Passeios", "Treino", Bosque...): na linha dos rostos, até quatro cartões do tamanho dos cuidados da home (o ícone do lugar no tanque) com o nome embaixo, 13 px. Os mesmos filtros de hoje (`place_error`, `upgrade`). Tocar fecha e abre o lugar. Com um serviço só, um cartão só, centrado.
- `GameState.talk_to(npc)` conta na abertura, como hoje. A conversa que cumpre o passo "fale com ela" deixa a faixa dourada quando fecha.
- O "!" sobre a pessoa no mapa some quando a fala do pedido já foi ouvida, aqui ou na tela (`talk:<chave>` ou `quest:<id>` em `progress.seen`); vira ✓ quando ela tem prêmio para entregar ou dá para entregar a ela.
- Laís na Casa e as pessoas da lista de Lugares usam o mesmo caminho (`Places.open_npc`).

`content.introduction_cards` não tem uso hoje: se nenhum JSON usar, sai.

## 2. "História completa"

O livro da história (`StoryBook`) ganha a entrada dele no **Álbum**, um botão só ("Capítulos": "História" já é o nome de uma seção de fotos na mesma tela), e a trilha da tela de Missões, depois do último capítulo, abre o mesmo livro ao tocar. Não mude o livro por dentro.

## 3. O que sai

Só o que ficou **sem uso** (confira com grep em `game/`, inclusive `tests/` e JSON; na dúvida, fica):

- `scenes/ui/quest_reward/`, `Celebration.show_chapter`, `show_unlocks`, `show_gift`, `show_for_tiro`, `show_given`;
- `quest_guide.gd`, os mini-cartões do `step_card_ui.gd` (as peças que outras telas usam ficam), `NextStep.card`;
- em `mission_ui.gd`, `week_story_ui.gd` e `progression_ui.gd`: cartões de missão, linhas da semana, `npc_view`, `npc_introduction`, `wood_quest_card`, `npc_quest_card`, `character_quest_detail`, `quest_card`, `quest_action`, `claim_quest_fx`;
- no `GameState`: `quest_reward_shortage`, `ready_routine_count` e o campo `claim_sheet`, se ninguém lê;
- arte sem uso (`mission_tabs_*`, placas antigas): confira com `tools/` antes;
- testes e `*_shots` que só olhavam essas peças. Regra que eles protegiam e que ainda vale passa para o teste novo.

## 4. Testes

`mission_talk_test` (área `story`, toque real): primeira conversa inteira da vovó, da Nina (termina no painel de passeios) e do Guia (fecha); pessoa com três pedidos; prêmio para pegar ali; entregar ali; serviço abre o lugar; tocar fora fecha; tocar numa aba fecha; nada aberto. Fotos dos sete estados nas três larguras ao lado da tela de Missões.
Ajuste `intro_test`, `npc_lines_test`, `sheet_test`, `park_test`, `praca_ch12_test`, `praca_ch14_test`, `praca_nina_test` e os `*_shots` que abrem conversa.

## 5. Pronto quando

A pessoa fala do mesmo jeito em qualquer lugar do jogo (faixa, tela e mapa), não sobra nenhuma folha antiga de missão, `scripts_check` passa e o jogo do começo ao fim do capítulo 17 (`play_week_test`, `praca_ch12…17_test`) passa pelas telas novas.
