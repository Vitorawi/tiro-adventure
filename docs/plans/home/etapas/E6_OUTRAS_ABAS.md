# E6: as outras abas

Ideia: **a mesma faixa, o mesmo jeito de avisar.** Quase tudo daqui já chega com as missões novas; esta etapa confere, tira o que se encosta e troca a última
ajuda antiga do Mapa. É a menor das cinco e pode ser feita por último ou em paralelo.

Linhas do worktree `integra` (`fc0af3b6`) e, quando dito, `missoes` (`28122b39`).

## 1. O que já vem pronto (não refazer)

| Aba | Vem de onde |
|---|---|
| Mapa: a linha inteira (prêmio, presente, novidade, pedido) e os avisos na faixa | M1b (`main.gd.show_screen`: `shown_on_screen = id in [pet, map]`) |
| Missões: tela nova, trilha, falas, prêmios, avisos na faixa | M1b, M2, M3 |
| Conversa no Mapa com a pessoa grande e o balão; o "!" some quando o pedido foi ouvido; "História completa" no Álbum | M5 |
| Horta: caixa, regador, cesto; aviso acima da caixa | horta nova |

**Da aba Missões não sobra nada para a E6.** Se algo dela estiver errado, é ajuste das missões.

## 2. O que está errado hoje

| Prova | O que a pessoa vê |
|---|---|
| `missoes/build/screenshots/m1b_eu/390/pedido_map.png` | A plaquinha do prêmio (ossinho) encosta no "!" do rosto da vovó. `STRIP_ROOM` = 56 foi medido antes de a plaquinha existir (`worlds_screen.gd:271`) |
| `worlds_screen.gd:387` `advance_idle` | Parada 15 s no Mapa, aparece uma seta solta no chão. Com o Ir na faixa, a ajuda certa é a mão no Ir |
| `main.gd` (`notices_here = id != "bag"`, em `missoes`) e `cook_v2.gd:529` (a placa "Mochila" começa em y 97) | Na Mochila o aviso sai embaixo: a faixa (y 86 a 144) cobriria a placa e o botão do Livro |
| `world_transition.gd:32` | A nuvem da viagem são dois retângulos lisos arredondados, o único pedaço sem ilustração entre o quarto e o Sítio |

## 3. ESSENCIAL, em ordem

1. **Nada encosta na faixa do Mapa.** `STRIP_ROOM` passa a ser a folga de verdade: fim da faixa **com** a plaquinha + 8 px até a pílula do mundo, os rostos e seus selos. Comece com
   66 e confira pelos retângulos no teste, não no olho. Vale para a faixa de uma e de duas linhas e para a dourada.
2. **Parada no Mapa: a mão no Ir.** `advance_idle` chama `NextStep.hint_go()` (novo: a mesma `GuideHand` do Pegar, no botão `StepGo` da linha, até o próximo toque; uma vez por pedido).
   Só quando a faixa mostra um pedido ou novidade com Ir. Sem Ir à vista (botão Ver, nenhuma linha), a seta de hoje continua. O limite de 15 s e do capítulo 12 fica.
3. **Mochila fica como está**, com três conferências: aviso acima da barra de abas e sem cobrir "Ampliar"; nenhuma lição fala nela (depois da E2 e da E4 nenhuma aponta para dentro da
   Mochila); o pontinho da aba acende só com "Presentes para guardar".
4. **Um selo, um sentido.** Conferir e escrever no topo de `_refresh_tasks_badge_inner`: Tiro = ele quer algo (pontinho); Mapa = quantas coisas prontas para pegar; Missões = quantos
   prêmios esperando; Mochila = presente sem lugar. Nenhum selo na aba aberta. Hoje o do Mapa continua aceso com a pessoa já no Mapa: apagar só lá.
5. **Prancha das quatro abas** com os mesmos cinco estados (pedido, prêmio, presente, novidade, aviso), lado a lado, para o Vitor ver que é uma coisa só.

## 4. EXTRA

1. **Nuvens ilustradas na viagem.** Precisa de arte (uma nuvem grande no estilo das ilustrações, duas cópias espelhadas). Sem arte aprovada, não improvisar com formas em código.
2. Avisos da Mochila também na faixa: exigiria descer a placa 50 px e perder uma fileira de itens. Só se o Vitor pedir.

## 5. Arquivos

`scenes/ui/worlds_screen/worlds_screen.gd` (`STRIP_ROOM`, `set_strip_room`, `advance_idle`), `scripts/ui/next_step.gd` (`hint_go`), `scenes/main/main.gd` (selo do Mapa na aba aberta). A E2 também mexe na linha
do selo do Mapa (só depois da primeira refeição): **as duas condições juntas.**

Nomes que continuam: `WorldBar`, `MapButton`, `PlacesButton`, `NpcRow`, `MapView`, `WorldCard_<mundo>`, `Pointer`, `NextStep`, `StepGo`, `StripPrize`, `PrizeHand`, `BagFilters`, `BagRecipeBook`, `NpcMapBadge`,
`PetNewDot`, `BagGiftDot`, `Toast`.

**Não fazer:** não mexer na lista de mundos, na câmera, nos lugares nem na Mochila por dentro; não duplicar nada das missões; não criar faixa na Mochila; não mudar os 0,8 s
entre a seta e o painel do Ir.

## 6. Testes e fotos

- Novo `home_tabs_test` (áreas `home` e `world`, na suíte): nas três larguras, com faixa curta, de duas linhas, com plaquinha e dourada, nenhum retângulo de faixa, plaquinha,
  pílula, rosto, selo e botão de lugares se cruza; parada 15 s → mão no Ir, uma vez; sem Ir → seta; aviso na Mochila sai embaixo e no Mapa em cima; selos acendem e
  apagam conforme a tabela.
- Existentes: `navigation_test` (usa `advance_idle`), `strip_prize_test`, `speaker_strip_test`, `next_step_test`, `home_strip_test`, `notice_test`, `hud_test`, `ready_badges_test`, `worlds_test`, `world_view_test`,
  `world_selector_test`, `world_pin_test`, `lists_test`, `bag_touch_test`, `storage_test`, `pending_gifts_test`, `mission_page_test`, `seed_box_test`.
- Fotos: a prancha do item 5 em 360×780, 390×844 e 412×915, em `build/screenshots/home_e6/`.

## 7. Pronto quando

Trocar de aba não muda quem fala nem onde; nada encosta em nada nas três larguras; e a prancha das quatro abas parece uma tela só.

## Para o Vitor confirmar

- **A faixa do próximo passo também no Mapa.** Em 26/10 tinha ficado combinado "só na Home"; as missões novas já ligam no Mapa, porque é lá que se faz quase tudo e assim ninguém
  volta à aba Tiro para pegar prêmio. Padrão: ligada. Desliga em uma linha (`shown_on_screen` em `main.gd.show_screen`).
- **Mochila com aviso embaixo**, a única diferente. Padrão: fica.
- **Nuvem ilustrada** na viagem: quer que eu gere a arte?
