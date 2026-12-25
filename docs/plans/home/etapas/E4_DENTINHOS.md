# E4: Dentinhos em diante (capítulos 12 a 17)

Ideia: **ele sai, volta e conta.** A coleira se dá pela faixa ou pelo balão; com ele fora, o quarto mostra onde ele está; quando volta, quem chama é o
balão dele, não um cartão que para o jogo. Entra depois da E2 (base do guia) e da E3 (mesmo `pet_screen.gd`).

Linhas do worktree `integra` (`fc0af3b6`). O Tiro continua em pixel de Dentinhos em diante: é assunto à parte, não desta etapa.

## 1. O que está errado hoje

| Prova | O que a pessoa vê |
|---|---|
| `main.gd:93` e `:97` (`walk_collected` e resultado não visto → `_queue_modal`) | O passeio sozinho acaba e uma janela abre em cima do que ela estiver fazendo, em qualquer aba |
| `pet_screen.gd:349` (balão `walk` só com sobra na sacola) | O balão "achados do passeio" do desenho aprovado quase nunca aparece: a sacola se guarda sozinha |
| `pet_screen.gd:807` `_build_away_view` | Postal parado, sem toque. Para chamar ele de volta: Mapa → Praça → portão → Passeios |
| `leash_on`, `stick_give` (`PetTab` → `GiveGift`) | A faixa da M1b já diz "Pôr a coleira no Tiro" com **Dar** em qualquer aba; a fala da lição cobre esse botão e manda ir até ele |
| `forest_tour` (3 falas, até 99 letras), `growth_tour` (até 149), `growth_check` (2), `park_tour` (2), `walk_choice` (2, até 91) | Leitura em cima de leitura; cinco lições com Entendi |
| `chest_buy`, `bench_buy`, `warehouse_buy`, `cow_barn_buy` | "Agora toque em Construir." ao lado do botão verde Construir; sem moedas, frase de 61 letras |
| `welcome_back.gd` (`friend_visit`), `room.gd:2122` | Amigo em visita só aparece na janela das boas-vindas e na Casa do Mapa. Na tela dele, nada (e a E5 tira a janela) |

## 2. ESSENCIAL, em ordem

### 2.1 A volta do passeio pelo balão

- **Deixar (ele vai sozinho):** ao voltar não abre cartão. Sai o aviso dourado "O Tiro voltou do passeio!" (tocar leva à aba Tiro), a aba Tiro ganha o pontinho
  e o balão dele mostra o passeio com a pílula **Ver**. Ver abre o cartão de hoje (`_walk_result.show_result(GameState.walk_result_view())`), com raro e lendário
  em festa como sempre.
- **Passear junto:** o cartão no fim do minijogo continua abrindo na hora (`main.gd:101`): a pessoa acabou de jogar.
- Como: `main.gd` troca os dois `_queue_modal` de `walk_collected`/`walk_result_unseen` por `_walk_returned()` (aviso + selo). `Events.walk_result_requested` (novo) → fila modal.
  `PetScreen._wanted()`: `walk_result_unseen()` → `{"kind": "walk", "pill": "Ver"}` **logo depois do presente**; a sobra da sacola segue no fim, com "Guardar"/"Ver".
- `PetNewDot` acende também com `walk_result_unseen()`. Nada muda no motor: os achados já foram guardados; um passeio novo apaga o resumo antigo
  (`start_walk`), como hoje.

### 2.2 Ele está passeando

- O postal (`AwayView`) vira botão: tocar abre **Passeios** ali mesmo (`Places.open("park", "walk")`), onde já existe "Chamar de volta" com dois toques. Um botão
  transparente `AwayOpen` do tamanho da moldura; sem texto novo.
- Conferir que postal, botões da direita e faixa não se encostam nas três larguras (`AwayLift`).

### 2.3 Coleira e graveto

As lições `leash_on` e `stick_give` **saem**. Quem ensina é a faixa ("Pôr a coleira no Tiro" + Dar) e o balão dele (coleira + Dar). Conferir que o Dar da faixa, tocado
no Mapa, leva à aba Tiro e dá (`QuestActions.give_to_tiro`), e que depois disso a faixa já traz "Ir com o Tiro até a Praça".

### 2.4 Lições dos capítulos 12 a 17 (`week_tutorials.json`)

| Lição | Passos novos |
|---|---|
| `park_tour` | "Por aqui ele sai para passear." · "A trilha do Bosque abre depois." |
| `walk_choice` | "Junto: você guia o Tiro na coleira!" · "Sozinho: ele vai e traz achados." · "Escolha um dos dois!" |
| `chest_buy`, `bench_buy`, `warehouse_buy`, `cow_barn_buy` | `@ir` mudo · o `@buy_...` com "O baú vai no +." / "Toque na placa da bancada." / "...do armazém." / "...do curral." · `BuildUpgrade` mudo · sem moedas: "Faltam moedas. Venda a colheita!" |
| `growth_tour` | "Agora ele vai virar Aventureiro!" · "O próximo passo fica aqui." · "E aqui, tudo o que falta." |
| `pipoca_treat`, `mel_treat`, `bolota_treat` | "Um petisco para a Pipoca! Toque nela." · "A Mel quer biscoito! Toque nela." · "O Bolota quer picolé! Toque nele."; `GiveTreat` mudo |
| `forest_tour` | 3 → 2: "Aqui ele busca madeira." · "A busca segue com o jogo fechado." |
| `wood_gather`, `cow_feed` | "Toque em Buscar." · "Dê o trigo à vaca." |
| `plank_make`, `reel_make` | "Escolha a tábua." / "Escolha a vara." · `QueueButton` mudo |
| `air` | "Toque em Pula! com a bola no alto." |
| `wood_order` | "O caixote ficou pronto! Entregue." |
| `milk_dish` | "Toque em Inventar." · "Escolha Mingau." · "O leite! Só um por prato." |
| `cow_buy` | `AnimalAction` mudo · "A pintadinha dá leite!" · sem moedas: a mesma frase |
| `big_fish` | "Peixe grande gosta de massa de milho!" |
| `roll` | `@ir` mudo (leva ao Treino da Nina) · `Train_roll` "Toque em Treinar." · `TrickPad` "No anel, desenhe uma roda." Os passos `@npc_nina` e `ServiceGo_training` saem: a M5 troca essa folha |
| `growth_check` | "Falta pouco para ele crescer!" · "Toque no que falta: ele te leva." |
| `park_open`, `pipoca_hi`, `duo`, `mel_hi`, `bolota_hi`, `wheat_plant` | ficam (só conferir as 44 letras) |

Os contadores das lições de leitura (`finish`: `park_tour`, `growth_tour`, `forest_tour`, `growth_check`) continuam: a última fala que termina sozinha chama `_finish_extra`.
Quem parou no meio do `forest_tour` (3 → 2 falas) sai pela regra 6 da base da E2; conferir no teste.

### 2.5 Amigo em visita

Balão novo no fim da fila (depois do desejo, antes da sobra da sacola): o rosto do amigo (`FriendsUi`, o mesmo da turma) e a pílula **Oi!**, nó `VisitBubble` em
`AskBubble.NAMES`. Tocar chama `GameState.collect_friend_visit(id)` (os itens já voam) e ele diz "A Pipoca veio brincar!". Sem espaço: o aviso de hoje e o amigo espera.
Na Casa do Mapa o amigo continua aparecendo; é a mesma visita, quem receber primeiro resolve.

## 3. EXTRA

1. **O amigo sentado ao lado dele** no quarto (`ui/leash/friend_<id>_sit.png`, 84 px, base nas patas, à direita, sem cobrir botões): só enfeite, o toque é o do balão.
2. No aviso da volta, o ícone do achado raro quando veio um.

## 4. Arquivos

`main.gd` (volta do passeio e pontinho da aba), `pet_screen.gd` (`_wanted`, `_store_finds`, `AwayView`), `ask_bubble.gd` (um tipo), `autoload/events.gd` (um sinal), `week_tutorials.json` (dias 12 a 17).
`walk_result.gd` e `walk_result_sheet.gd` ficam como estão.

Nomes que continuam: `CollectWalk`, `GiveGift`, `WishBubble`, `AwayView`, `AwayFrame`, `AwayPostcard`, `AwayTiro`, `AwayPlaque`, `AwayName`, `AwayTimePill`, `AwayTime`, `ResultMessage`,
`CloseResult`, `AgainResult`, `StoreBaggage`, `LeashGo_<rota>`, `StartWalk_<rota>`, `CancelWalk`, `PetNewDot`.

**Não fazer:** não mudar moedas, coragem, sorteio, energia nem quando a sacola se guarda; não mexer no minijogo da coleira; não redesenhar o cartão da volta nem o
menu Passeios; não gerar arte; não mexer no Tiro em pixel.

## 5. Testes e fotos

- Novo `home_walk_return_test` (áreas `home` e `walks`, na suíte): volta com a pessoa no Sítio → nenhum cartão, aviso e pontinho; balão Ver → cartão uma vez só, prêmio
  igual; fechar e reabrir o jogo antes de ver → o balão continua; raro abre em festa; Passear junto abre na hora; postal tocado abre Passeios; Dar da faixa no
  Mapa põe a coleira; visita recebida pelo balão some da Casa e paga uma vez.
- Ajustar `walk_return_ui_test`, `walks_test`, `park_test`, `pet_care_test`, `home_care_test`, `friends_test`. Rodar também `walk_return_test`, `leash_ui_test`, `leash_run_test`, `chest_test`,
  `friends_club_test`, `give_gift_test`, `week_tutorial_test`, `ato3_help_test`, `praca_ch12_test` a `praca_ch17_test`, `praca_nina_test`, `praca_fase2_test`, `praca_prototype_test`, `growth_ui_test`,
  `ready_badges_test`, `texts_test`, `text_budget_test`.
- Fotos: `home_stages_shots -- --out=home_e4 --only=11_dentinhos_presente,14_explorer,15_passeando`, mais casos novos: voltou (balão Ver), visita (balão Oi!) e aviso da volta no
  Sítio. Três larguras.

## 6. Pronto quando

Ele pode voltar do passeio enquanto a pessoa planta e nada para o jogo; a coleira é dada em um toque de qualquer aba; nenhuma lição do capítulo 12 ao 17 tem
frase de mais de 44 letras; os seis testes da Praça passam.

## Para o Vitor confirmar

- **Volta do passeio sozinho sem cartão automático**, só aviso + balão Ver. Padrão: sim. Para voltar ao cartão é só religar as duas linhas de `main.gd`.
- **O "Ver" vem antes de comida e banho** na ordem do balão (a ordem aprovada punha os achados por último). Padrão: antes, porque foi para isso que ela o mandou.
- **Amigo em visita também na tela do Tiro.** Padrão: sim, pelo balão.
