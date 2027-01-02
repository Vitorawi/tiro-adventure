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

Refeita em 26/12/2026. O Vitor recusou a placa no alto, o pé cortado, uma trilha (parecia "um depois do outro"), o fundo com
imagem grande brigando com os ícones e, depois, a versão lisa demais. O que vale:

- **Alto igual em todas as fases**, no gramado: "Faltam **7** para crescer" numa linha entre os dois botões redondos; o Tiro de
  hoje e o próximo juntos no meio, pés e nomes na mesma linha. O próximo é um **desenho a lápis que ganha cor dos pés às orelhas**
  conforme os pedidos ficam prontos (`painted()`: média do que já foi de cada um; shader `growth_sketch`). Tudo feito, o quadro vira o
  botão "Crescer!".
- **Todos os pedidos ao mesmo tempo, sem ordem**, separados pelo lugar em que se faz (`GrowthPlaces`): cozinha, Praça, quintal,
  truques, casa, dia e noite, presente. Cada lugar tem fundo macio, chão nítido e as coisas em pé, com nome e "2 de 8" ou de onde
  vem. Feito = plaquinha dourada e visto. Tocar numa coisa abre o balão dela (como fazer e um botão); tocar fora fecha.
- Pedido novo em `growth.json` precisa de lugar e nome em `data/growth_places.json` (`Database.growth_problems` acusa) e de caber na
  tela sem rolar. Arte: `tools/crescer_lugares_art.py` → `ui/growth/`; Tiros em `tools/art/crescer_tiros/`.
- O que foi feito com a tela fechada se carimba na frente da pessoa quando ela abre (`GrowthPage.fresh`).
- Conversas (`week_story.json → growth_lesson`): `first` (5 falas, passo `lais_growth`), `list` (4, logo depois de virar
  Filhotinho: a pessoa toca num pedido e vê como fazer), `tour` (3, capítulo 13) e `check` (2, capítulo 17).

### Pular um dia com estrelas (01/01/2027)
O balão das Patinhas tem dois caminhos: a comida e a faixa das estrelas (15 = 1 dia, provisório). As estrelas voam até as patinhas e a conta sobe ali mesmo. O total de estrelas nunca desce.

### Cerimônia (02/01/2027)
Do Crescer! até a lista nova: a sala da régua, ele corre até o batente, a marca, a luz, o crescimento numa subida só, com giro no fim, a
marca nova e a fita dourada que mostra quanto subiu. A sala vira a foto viva da caixa "Cresceu!". Capricho só em Recém-chegado para
Filhotinho; as outras fases esperam as poses (`Pup.dress` em `growth_ceremony.gd`).
Tudo o que o Tiro faz ali é quadro desenhado (`Pup.CLIPS`): nada de esticar, achatar ou inclinar a imagem (o Vitor recusou).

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
comida), `lesson_guide.gd` (quem chama cada conversa), `frame_panel.gd` (modo página), `growth_places.gd` (os lugares), `shaders/growth_sketch`, `growth_place` e `day_night`, arte em
`tools/art/crescer_dia_noite/`. Saíram `PawCard`, a folha "Hoje", as gavetas e a janelinha do painel antigo.

Capturas: `tests/growth_page_shots.gd` e `tests/day_page_shots.gd` (`-- --out= --only= [--gif]`, com medidas que falham). Testes:
`growth_ui_test`, `meal_ui_test`, `food_lesson_test`; do zero até o Filhotinho: `home_first_day_walk.gd`. Filme: `tests/growth_page_film.gd` (`--cena=abrir|pronto`).
