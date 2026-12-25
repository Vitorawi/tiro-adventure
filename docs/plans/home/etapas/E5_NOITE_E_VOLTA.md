# E5: a noite e a volta ao jogo

Ideia: **abrir o jogo é ver o Tiro, não uma lista.** O presente do dia chega na faixa dourada, como qualquer prêmio; o resto a tela já mostra. Bom dia e
Boa noite deixam de ser cartões. Não depende da E3 nem da E4, só da M1b (fila de prêmios).

Linhas do worktree `integra` (`fc0af3b6`); as de prêmio, do `missoes` (`28122b39`).

## 1. O que está errado hoje

| Prova | O que a pessoa vê |
|---|---|
| `main.gd:244` `_maybe_welcome` → `welcome_back.gd` | Passou 5 minutos fora: abre uma janela com o presente e até cinco linhas de "Ir", antes de ver o Tiro |
| `game_state.gd:5953` `welcome_ready_lines` | Cada linha repete um sinal que a tela já tem (tabela abaixo) |
| `main.gd:320` + `celebration.gd:48` | Bom dia abre outra janela todo dia ("Dia 3", Ontem, +1 patinha, Vamos!) |
| `celebration.gd:98`, foto `home_primeiro_dia/35` | Quem joga o começo à noite leva o cartão "Boa noite!" (dia, hoje, patinha, conta de amanhã, dois botões) **no meio** do "Ver como o Tiro cresce" |

O que cada linha da janela vira:

| Linha | Quem já mostra |
|---|---|
| pode crescer | balão **Crescer** |
| foto para abrir | selo do botão do Álbum |
| plantas, estações, buscas prontas; montinhos | número na aba Mapa |
| voltou do passeio | balão **Ver** (E4); até lá, o cartão da volta que já existe |
| amigo em visita | balão **Oi!** (E4) e o número na aba Mapa |
| cresceu dormindo | aviso novo (2.2) |

## 2. ESSENCIAL, em ordem

### 2.1 O presente do dia na faixa

- `GameState.offer_daily_gift()` (novo): se `daily_gift` ainda não saiu hoje, a história já liberou (`welcome_requirements`) e não há outro presente do dia esperando na fila,
  põe um prêmio em `prizes`: `id "daily:<período>"`, `kind "daily"`, `npc "lais"`, `title "Presente de hoje!"`, `bone` falso, `rewards = daily_gift_rewards()`; e avança `progress.daily_gift`.
- A faixa dourada, o Pegar, o "Pegar tudo", o que não cabe virar "Presentes para guardar" e a tela de Missões já funcionam por essa fila: **nada de desenho novo**.
- `claim_daily_gift()` e `daily_gift_error()` ficam iguais (robôs e testes usam); depois de oferecido, `daily_gift_error()` diz "Já pegou hoje", então nunca paga duas vezes.
- `_maybe_welcome(away)` mantém os mesmos momentos (abrir o jogo; voltar depois de `welcome_back_seconds`) e passa a chamar `offer_daily_gift()` em vez de `_welcome.open()`.
- `WelcomeBack`/`WelcomeSheet` ficam no projeto sem abrir: mais de duzentos roteiros de teste e de captura citam `main._welcome`, e `WelcomeSheet._button` é usado pelo comedouro. Apagar é limpeza
  de outro dia.

### 2.2 Cresceu dormindo

Com `growth.pending_reveal != ""` ao abrir: aviso dourado "Ele cresceu dormindo! Acorde o Tiro." (tocar leva à aba Tiro) e o botão **Acordar** pulsa. Acordou, a cerimônia abre como
hoje (`_check_growth_ceremonies_inner`). Não chamar `reveal_sleeping_growth()` sozinho.

### 2.3 Bom dia e Boa noite sem cartão

Em `_check_week_cards`, os dois tipos são registrados em silêncio (`take_week_card`), como a noite já é nos outros dias. Contam igual para o desafio e para a rotina.

- **Bom dia:** com o presente das 30 moedas (dia 2, `report.gift`), aviso dourado "Bom dia! +30 moedas" com a moeda. Sem presente: se a aba Tiro está à vista e ele acordado,
  ele diz "Bom dia!" no balãozinho (`PetScreen.say`); senão, nada. As moedas já entram hoje por `_grant_automatic`: o aviso só conta.
  `WeekTutorial.finish("morning")` no dia 2 sai do cartão e vem para cá.
- **Boa noite do dia da chegada:** nada na tela. O que ele ensinava já tem lugar: sol e lua (`meal_day`) e guardar na tigela (`bowl`).
- `Celebration.show_week_card`, `_week_morning`, `_week_night`, `show_day_complete` saem se ninguém mais usar (`_day_row` idem). Confira com grep, inclusive os `*_shots`.

### 2.4 A noite

O quarto escuro, o Zz, o botão Acordar e a faixa seguindo a história já estão prontos (E1a). Só conferir: dormindo, nenhum balão; dourada, novidade e aviso
continuam na faixa; tocar nele ou em Acordar acorda; fechar e abrir o jogo com ele dormindo abre já escuro, sem piscar.

## 3. EXTRA

1. Pôs para dormir à noite: aviso curto "Shhh... boa noite, Tiro." com a lua. Acordou de manhã: ele diz "Bom dia!".
2. O número da aba Mapa dá um pulinho (`Motion.bounce`) ao voltar ao jogo com coisa pronta.

## 4. Arquivos

`autoload/game_state.gd` (uma função), `scenes/main/main.gd` (`_maybe_welcome`, `_check_week_cards`), `scenes/ui/celebration/celebration.gd` (só tirar), `pet_care_tray.gd` (o pulso do Acordar). A E4 também
mexe em `main.gd`, em outro trecho: dá para fazer em paralelo e juntar.

Nomes que continuam: `StepClaim`, `NextStep`, `WakeButton`, `SleepButton`, `Toast`, `MoodBubble`, `MoodLabel`, `AlbumNewBadge`, `NpcMapBadge`, `PetNewDot`, `MealDay`, `StoreMeal`; `main._welcome` (escondido).
Somem: `WeekMorning`, `WeekNight`, `TomorrowEquation`, `StoreOffer`, `DayComplete`.

**Não fazer:** não mudar o ciclo do presente, as 30 moedas, o relógio das refeições, o que a tigela serve sozinha nem quanto ele cansa fora; não pôr o presente do dia
no lugar de um prêmio da história (entra na fila, atrás); `SAVE_VERSION` não muda (o campo `prizes` já existe).

## 5. Testes e fotos

- Novo `home_return_test` (áreas `home`, `shell` e `week`, na suíte): abrir de novo no dia seguinte → nenhuma janela, faixa dourada "Presente de hoje!", um Pegar paga uma vez;
  abrir três vezes no mesmo dia → um presente; dois dias sem pegar → um só esperando; reabrir com ele na fila → continua; depósito cheio → "Presentes para guardar";
  dia 2 → aviso das 30 moedas uma vez, saldo certo; noite da chegada → nenhum cartão, história segue; cresceu dormindo → aviso, Acordar abre a cerimônia.
- Reescrever as partes de janela em `welcome_test`, `week_routine_test` (linhas 180 a 204), `food_lesson_test` (391 a 407) e `week_tutorial_test` (202). Rodar também `festa_test`, `ceremony_test`,
  `daily_claim_touch_test`, `economy_transactions_test`, `pending_gifts_test`, `quest_prizes_test`, `strip_prize_test`, `meal_ui_test`, `meal_rules_test`, `day_clock_test`, `absence_test`, `secret_stew_test`,
  `play_week_test`, `growth_visual_test`, `ready_badges_test`, `notice_test`.
- `tests/journey_screens.gd`: contar as telas grandes antes e depois e escrever os dois números aqui.
  **Medido em 25/12/2026: 4 antes, 2 depois** (sobram as duas cerimônias de crescer; saíram o Bom dia e o Boa noite). A régua antiga dizia 14: ainda
  contava 9 capítulos e 1 "Novo!", que já saem na faixa desde as Missões novas; o roteiro foi corrigido.
- Fotos: `home_stages_shots -- --out=home_e5 --only=12_dormindo,13_noite,17_filhote_dormindo`, mais: voltou com presente (faixa dourada), Bom dia do dia 2, cresceu dormindo. Três larguras.
- `welcome_shots.gd` e a parte dos cartões em `food_lesson_shots.gd` perdem o sentido: tire os casos mortos.

## 6. Pronto quando

Abrir o jogo a qualquer hora mostra direto o quarto com o Tiro; no máximo uma coisa dourada na faixa; nenhuma janela de Bom dia, Boa noite ou boas-vindas
existe; ninguém perde nem ganha moeda a mais.

## Para o Vitor confirmar

- **A janela "Bem-vindo de volta!" deixa de abrir.** Padrão: sim, presente na faixa. Para voltar é uma linha em `_maybe_welcome`.
- **Bom dia sem resumo de ontem** (sol, lua, patinha). O resumo continua ao tocar nas tigelas. Padrão: sim.
- **O presente do dia espera na faixa** se a pessoa não pegar, em vez de ser oferecido de novo depois. Padrão: sim, um por vez.

## Registro (essencial feito em 25/12/2026)

Tudo do item 2 está no jogo. Três escolhas na hora de fazer:

- **A saudação segue a hora:** quem abre o dia 2 à tarde ou à noite lê "Boa tarde!" ou "Boa noite! +30 moedas".
- **Tocar nele dormindo acorda** (o item 2.4 pede; antes só saía mais um "z", como dizia a E1a).
- **O jogo que abre com ele dormindo já mostra ele deitado**, sem a cena de deitar, além do quarto escuro.

O EXTRA (item 3) ficou de fora.
