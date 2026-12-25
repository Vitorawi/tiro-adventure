# Crescimento e Dia e noite: telas novas e explicação sem pressa

Pedido do Vitor (25/12/2026): "vamos melhorar a tela de crescimento assim como o tutorial que explica ela, ficou muito corrido,
precisa passar e explicar bem, e vamos deixar ela bem óbvia; e melhorar também a tela do dia e noite: na história passou correndo e
nem explicou".

## O que estava errado

- A aula do crescimento era uma frase que sumia em 2,5 s, por cima de uma lista que rolava.
- O dia e noite era uma frase de 3,5 s sobre o potinho; a tela tinha régua de horas, dois cartões, conta "sol + lua = patinha",
  cartela de carimbos, tigela e regra, tudo ao mesmo tempo.
- As falas passavam sozinhas: quem lê devagar perdia tudo.

## Regra das duas telas

1. **A pessoa manda no ritmo.** Quem explica é a Laís, na mesma faixa da home, uma fala curta por toque em qualquer lugar. Nada
   passa sozinho, nada escurece, nada de "Entendi" nem "Pular" (`PageTalk`).
2. **A tela se monta junto com a fala.** Só aparece o que está sendo dito.
3. **Página inteira, sem rolar.** Uma cena em cima, uma folha embaixo, UM botão.

## Crescimento (`GrowthPage`)

- A cena é a sala da régua. À esquerda o Tiro de hoje, vivo; ao lado ele maior, só a sombra, que se **pinta dos pés às orelhas** a
  cada coisa feita; a régua enche junto ("5/12"). A placa diz "Faltam 7 para crescer".
- A folha tem o pedido da vez (desenho, frase de como fazer, quanto falta, um botão) e a grade com todos: verde com check = feito,
  branco = falta. Tocar num quadradinho troca o pedido do cartão. Tudo feito: só o "Crescer!".
- O que foi feito com a tela fechada se carimba na frente da pessoa quando ela abre (`GrowthPage.fresh`).
- Conversas (`week_story.json → growth_lesson`): `first` (5 falas, passo `lais_growth`), `list` (4, logo depois de virar
  Filhotinho: a pessoa toca num pedido e vê como fazer), `tour` (3, capítulo 13) e `check` (2, capítulo 17).

## Dia e noite (`DayPage`)

- A mesma varanda pintada de dia e de noite, dividida no meio. Em cada lado o sol ou a lua, as horas, a tigela e o estado em duas
  palavras ("Comeu!", "Com fome!", "Só às 16h", "Come às 16h", "Passou"). O Tiro fica do lado de agora.
- No meio, **a patinha do dia em duas metades**: a dourada é do dia, a azul é da noite. Comeu nos dois, ela se completa.
- Embaixo uma frase, uma ação (Dar comida; ou deixar pronto tocando num prato; ou Tirar o guardado) e a fila das patinhas para
  crescer (toque abre o Crescimento nelas). O "?" repete a conversa.
- Conversa (`week_story.json → day_lesson`, versão de dia e de noite, conforme a hora em que a pessoa joga): 6 falas na história.
  Na história a outra metade da patinha é presente. Quem já jogava e nunca viu ouve a conversa na primeira abertura, sem presente.

## Na história

1. Ele come a papinha feita em casa. Nada aparece enquanto ele come.
2. "Toque nas tigelas dele. Quero te mostrar uma coisa!" com a mãozinha. A faixa do alto só passa para o próximo pedido depois da
   conversa (`QuestBoard.line` → `lesson`).
3. A tela Dia e noite conta; fecha; vem "Toque na carinha do Tiro".
4. A tela de crescimento conta e só na última fala aparece o "Crescer!".
5. Cerimônia, e a mesma tela volta logo em seguida com o próximo Tiro e a lista nova. A faixa do alto espera recolhida
   (`LessonGuide.list_coming`): o presente do capítulo só aparece quando a conversa acaba e a tela volta sozinha para o Tiro.

## Arquivos

`scripts/ui/growth_page.gd`, `day_page.gd`, `page_talk.gd`, `growth_ui.gd` (só dados e textos dos pedidos), `meal_ui.gd` (idem para a
comida), `lesson_guide.gd` (quem chama cada conversa), `frame_panel.gd` (modo página), `shaders/growth_paint` e `day_night`, arte em
`tools/art/crescer_dia_noite/`. Saíram `PawCard`, a folha "Hoje", as gavetas e a janelinha do painel antigo.

Capturas: `tests/growth_page_shots.gd` e `tests/day_page_shots.gd` (`-- --out= --only= [--gif]`, com medidas que falham). Testes:
`growth_ui_test`, `meal_ui_test`, `food_lesson_test`; do zero até o Filhotinho: `home_first_day_walk.gd`.
