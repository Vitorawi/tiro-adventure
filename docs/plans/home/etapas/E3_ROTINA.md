# E3: a rotina (capítulos 2 a 11)

Ideia: **tocar no balão resolve.** O desejo deixa de ser um cartão com botão e vira uma coisa que você faz com ele; as lições da banca, da geladeira
e do Inventar falam uma frase curta e saem da frente. Entra depois da E2 (usa `@ir`, fala com tempo e sem Pular).

As comidas de dia e de noite, o presente na mão, o Caderninho e o botão do Álbum já foram feitos na E1a/E1b: aqui só se liga o que sobrou.
Linhas do worktree `integra` (`fc0af3b6`).

## 1. O que está errado hoje

| Prova | O que a pessoa vê |
|---|---|
| `pet_screen.gd:402` `_open_wish_card`, `wish_ui.gd:28` `balloon_card` | O único pedido do balão que não resolve no toque: abre um cartão liso antigo com título, prêmio e botão |
| `week_tutorials.json` → `wish` (5 passos) | "Toque fora do cartão e passe o dedinho nele", depois tocar de novo no balão e em Pegar: ensina o cartão, não o carinho |
| `wish_ui.gd:22` `needs_trip` + `wishes.json:34` e `:38` (`dig` e `trick` com `go: "screen:pet"`) | "Quero cavar um montinho" e "Quero mostrar um truque" abrem um cartão **sem botão nenhum** |
| `pet_care_tray.gd:719` e `:761` (`farm_week_active()`) | O botão Brincar abre o quintal nos capítulos 10 e 11 e **para de abrir** quando ele vira Dentinhos: a bolinha nova, a chuva, o Pega no ar e a Corrida só pelo Mapa |
| `pet_care_tray.gd:657` `release_item` → `_act("ball")` | Do capítulo 10 em diante, arrastar a bolinha para ele abre um menu em vez de jogar |
| `pet_care_tray.gd:789` | Nome das opções em 11 px (o mínimo é 12) |
| `pet_care_tray.gd:203` `point_at` | O "Ir" para Banho/Brincar usa o triângulo antigo (`CarePointer`) em vez do botão pulsando com a mãozinha |
| `fridge` (7 passos), `market` (6), `invent` (5), `recipe_book` (4 falas; a maior com 130 letras) | Muito texto e o caminho pela lista de mundos |
| `album_tutorial.gd:16` `SAY` | Seis falas de até 93 letras; não escurece mais, mas trava os toques fora do alvo |

## 2. ESSENCIAL, em ordem

### 2.1 O desejo sem cartão (`pet_screen.gd`, `wish_ui.gd`)

Toque no balão (`WishBubble`) chama `_answer_wish()` no lugar de `_open_wish_card()`:

| Desejo | O toque faz |
|---|---|
| carinho | ele diz "Quero carinho!" e a mãozinha mostra o gesto nele por 3 s |
| banho, xampu, escovar, brincar | o mesmo do balão de cuidado: `_care.choose_care(...)` / `auto_brush()` |
| comida (`feed`, prato novo) | com o que ele quer na mão: a roda abre nesse prato; sem: vai aonde se faz |
| ver a vovó, passear, treinar | leva (`Places.go(WishUi.go_target(def))`); o balão mostra a pílula "Ir" |
| cavar | leva ao mundo que tem montinho esperando (`{"world": <mundo>, "place": "find"}`); sem montinho, ao Sítio |
| mostrar truque | abre o Caderninho em Truques |

- **Atendeu, já valeu:** desejo de ação com `wish_error() == ""` e ele livre (`PetAnimator.home_caring()` falso, acordado, tela à vista) → `GameState.fulfill_wish()` uma
  vez, corações e o voo que `Events.moment_gained` já faz. É a mesma ação de hoje, sem o toque em Pegar. Fez fora da tela (passeio, treino)? Vale ao
  voltar para a aba Tiro. Comida continua por `SheetBuilder.request_food`.
- `dig` e `trick` ganham destino em `WishUi.go_target`; não mexa em `wishes.json` além do `go`.
- `balloon_card`, `WishCard`, `WishTitle`, `WishPrize`, `WishTake` e `WishGo` saem.
- Lição `wish`: 2 passos, `WishBubble` "Ele quer uma coisa! Toque no balão." → `@tiro` "É carinho! Passe o dedinho nele." (esfregar). `_locate_wish` fica com
  esses dois casos; `WISH_PAUSE_MS`, `_wish_ready_ms` e os desvios do `WishCard` em `_place_hint` saem. **Cuidado:** `_layout_week` esconde a mãozinha no passo 1 do desejo
  (era o cartão); agora o passo 1 é o carinho e a mão tem de aparecer.

### 2.2 Brincar abre o quintal em qualquer fase (`pet_care_tray.gd`)

- `_act("ball")` volta a ser só a bolinha simples. Quem decide é `choose_care("ball")`: com `yard_open("ball")`, na semana do filhote abre o quintal direto
  (como hoje); de Dentinhos em diante abre a janelinha com **Quintal** (`PlayYard`, arte `ui/yard/menu_ball.png`), **Bola** e, do Aventureiro em diante, **Copinhos**.
- Arrastar a bolinha para o alto é sempre a bolinha simples.
- Ao sair do quintal a pessoa volta para onde estava (aba Tiro).

### 2.3 Lições dos capítulos 2 a 11 (`week_tutorials.json`)

| Lição | Passos novos |
|---|---|
| `home_album` | `@ir` mudo · `AlbumButton` "A foto da chegada! Toque no Álbum." |
| `market` | "Escolha a cenoura." · "Agora toque em Vender." · "Vendido! Toque em Comprar." · "Escolha a abóbora." · `BuyItem` mudo · sem moedas: "Faltam moedas. Venda mais um pouco!" |
| `plots` | "Toque em Comprar." · "Escolha o canteiro." · `BuyItem` mudo · sem moedas: a mesma frase |
| `fridge` | `@ir` mudo · `@buy_fridge` "A geladeira vai no +." · `BuildUpgrade` mudo · sem moedas: "Faltam moedas. Venda a colheita!" (o passo `LockHint` sai) |
| `coop` | "Escolha o galinheiro." · `BuyItem` mudo · sem moedas: a mesma · "Veja onde ele ficou!" |
| `dig` | "Ele farejou algo! Toque no montinho." |
| `cart` | "Veja o que o Feirante quer." · `DeliverOrder` mudo · "Aqui ele também vende." |
| `sit`, `show` | "Passe o dedo por cima do desenho." |
| `invent` | "Toque em Inventar." · "Escolha o prato." · "Toque na vaga." · "Escolha um ingrediente." · `@inv_cook` mudo |
| `recipe_book` | 4 → 2 falas: "Cada prato dá pontos de cozinheiro!" · `BookTypes` "Dourado: dá para fazer agora." |
| `orchard`, `fetch`, `catch`, `bowl` | ficam |

"Mudo" = o botão já diz o que é; só a mãozinha. As regras especiais do `_locate` (`market`, `plots`, `coop`, `upgrade`) continuam: mude só frases e passos citados.

### 2.4 Acabamento pequeno

- Opções da janelinha: nome em 13 px, tanque de 64 px, a janela cresce (`care_choice_window.gd`).
- `point_at(id)`: abre a aba, o botão pulsa (`set_guided`) e a mãozinha aponta até o primeiro toque ou 5 s; no desejo, aponta o balão. `CarePointer` sai.
- Falas da aula do Álbum, só o texto: "A primeira foto dele! Toque em Abrir." · "Tente a sorte: essa é por minha conta." · "Arraste a foto para ver o brilho!" ·
  "Escolha a que você mais gosta." · "Ponha na capa do Álbum!" · "Agora dá para melhorar. É presente!"

## 3. EXTRA

1. Aula do Álbum na faixa do topo, sem o balão com retrato e sem travar os toques (hoje: balão próprio e `Veil_*` transparente). Só com tempo: ela tem passos salvos e
   resultados forçados, qualquer erro ali prende a pessoa.
2. O Ir de "Brincar de bolinha" e "Chuva de petiscos" abre o quintal ali mesmo, sem viajar ao Sítio.

## 4. Arquivos

`pet_screen.gd` (só o trecho do desejo), `wish_ui.gd`, `pet_care_tray.gd`, `care_choice_window.gd`, `week_tutorial.gd` (só `_locate_wish`), `week_tutorials.json` (dias 2 a 11),
`wishes.json` (`go` de dois), `album_tutorial.gd` (só `SAY`). A E4 também mexe em `pet_screen.gd` (`_wanted`) e no JSON (dias 12 a 17): **uma depois da outra.**

Nomes que continuam: `WishBubble`, `AskBubble` e os outros botões do balão, `Care_ball`, `Care_sponge`, `BrushTile`, `SleepButton`, `FoodButton`, `FoodMenu`, `PlayBall`, `PlayCups`,
`BathPlain`, `BathShampoo`, `BathChoice`, `PlayChoice`, `YardMenu`, `YardMenuGrid`, `AlbumButton`, `AlbumTutorial`, `TutorialBalloon`, `SellGrid`, `Buy_<id>`, `BuyItem`, `Locked_BuyItem`.

**Não fazer:** não mudar qual desejo sai, quantos por dia, o que ele dá, nem a recarga do carinho; não mexer nos minijogos do quintal; não criar janela nova;
não mexer na folha Hoje; não tocar em `SAVE_VERSION`.

## 5. Testes e fotos

- Novo `home_wish_test` (áreas `home` e `wishes`, na suíte): cada um dos treze desejos responde ao toque (nenhum fica sem saída); carinho feito → momento
  contado uma vez, sem cartão; feito fora da aba → conta ao voltar; dormindo não conta; Brincar abre o quintal no capítulo 10 e em Dentinhos; arrastar
  a bolinha joga; todo `say` dos dias 2 a 11 com até 44 letras.
- Ajustar os que abrem o cartão: `wish_lesson_test`, `wish_guide_test`, `care_ui_test`, `home_care_test`. Rodar também `wish_moments_test`, `care_choice_window_test`, `pet_care_test`,
  `yard_unlock_test`, `yard_ball_ui_test`, `week_tutorial_test`, `ato3_chapters_test`, `ato3_help_test`, `invent_lesson_test`, `chef_skills_test`, `shop_test`, `cart_test`, `farm_week_test`,
  `album_tutorial_test`, `trick_use_test`, `navigation_test`, `growth_ui_test`, `play_week_test` (o capítulo 2 ao 11 inteiro), `texts_test`, `text_budget_test`.
- Fotos: `home_stages_shots -- --out=home_e3 --only=06_calmo,07_tudo_pedindo,08_fileira,10_comidas`, mais três casos novos no mesmo roteiro: desejo de carinho com a mão,
  desejo de passeio com "Ir" e a janelinha de Brincar em Dentinhos. Três larguras.

## 6. Pronto quando

Do capítulo 2 ao 11 todo pedido do balão se resolve no toque ou leva ao lugar; não há cartão de desejo; nenhuma lição passa de 44 letras nem pede para
achar um mundo na lista; `play_week_test` passa.

## Para o Vitor confirmar

- **Desejo atendido conta sozinho**, sem o toque em Pegar. Padrão: sim.
- **Quintal pelo botão Brincar** também de Dentinhos em diante, com Bola e Copinhos ao lado. Padrão: sim.
- **As missões de brincar continuam levando ao Sítio**, para a pessoa conhecer o quintal construído. Padrão: não mexer (o EXTRA 2 muda isso).
