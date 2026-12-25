# Home nova do Tiro

**Situação (25/12/2026): aprovada ("pode começar a colocar a home no jogo"). E1a e E1b prontas e publicadas juntas, porque o
Vitor não quis o guia antigo (tela escura, "Entendi", "Pular") no começo. E2 a E6 prontas (a E5 ainda local).**
Prova de que o Godot faz igual e liso: `build/home_prova_godot/` (vídeo lado a lado, medidas; 1ª abertura da roda sem nenhum quadro
acima de 33 ms, no computador; iPhone ainda não medido).
Worktree `home` (branch `worktree-home`), a partir da main `b6712ee3`. **Publicação liberada por etapa (24/12, "melhor já fazer o oficial e ir publicando"):** cada etapa
pronta, com o essencial passando, é juntada à main e publicada sem novo pedido; o Vitor testa no iPhone pelo jogo oficial.

Pedido do Vitor: "acho que tá bagunçado: a roda, os avisos, as partes de cima. Vamos fazendo etapa por etapa do jogo e ir
ajustando para ficar mega fluido, bonito, os tutoriais claros."

- Protótipo tocável: `build/home_prototipo/index.html` (fora do git; abrir por um servidor local). O código dele e os scripts da
  caixa e dos clipes estão guardados em `prototipo/`; o resto fica em `build/home_prototipo_fontes/`.
- Pranchas Hoje × Nova: `build/screenshots/home_hoje_x_nova.png` e, dos três ajustes, `home_ajustes_hoje_x_nova.png`.
- **Fica no Godot (conversa de 24/12).** O Vitor quer publicar em loja depois; o Godot já gera app de iPhone e Android e o peso que
  incomoda hoje é da versão no navegador. Refazer para a web saiu da mesa.
- Fotos de cada momento do jogo e a conta de quantas peças pedem atenção: `game/tests/home_stages_shots.gd`
  (`-- --out=<pasta> [--only=a,b]`, sem `--headless`). Rodar antes e depois de cada etapa.

## O que está bagunçado hoje (medido nas capturas)

| Momento | Peças pedindo atenção ao mesmo tempo |
|---|---|
| Primeira tela depois da caixinha | 7 |
| Dar a primeira papinha | 8 |
| Dia com pedidos | 9 |
| Presente na mão | 6 |

- Da casa vazia até a primeira papinha são 7 toques (Entendi, Entendi, Pegar, Entendi, Cuidar, Comida, arrastar), medidos no jogo
  de verdade. Na nova são 2: Comida e arrastar.
- A mesma vontade aparece em até sete lugares: selo no retrato, sol/lua, bandeja de necessidades, balão da comidinha, tigela
  brilhando, balão do desejo, selo no coração e texto nos pés.
- A roda abre por cima do rosto do Tiro.
- "Pode Crescer!" cobre a barra e deixa um "2" sobrando.
- O varal vazio põe três quadrados "+" na parede; caderninho e Álbum ficam cortados na borda.
- O guia escurece tudo, cobre o Tiro com balão + Pular + Entendi e explica antes de a pessoa fazer.
- Com a comida aberta, o balão do desejo sobe por cima das moedas e da engrenagem (defeito).

## A ideia: três lugares, cada um com um trabalho

1. **Em cima, o jogo fala.** Uma linha fina (retrato com anel de crescimento, moedas, engrenagem) e UMA faixa: rosto, uma frase
   curta, n/m e um botão (Ir ou Pegar). Avisos e a voz do guia usam a mesma faixa: ela vira, mostra e volta.
2. **No meio, o Tiro fala.** UM balão, um pedido por vez, em ordem: crescer → presente → necessidade mais baixa → desejo →
   achados do passeio. Tocar no balão resolve. Resolveu, vem o próximo; sem pedido, a tela fica limpa.
3. **Embaixo, você cuida.** Botões sempre à vista (Comida, Banho, Brincar, Dormir e, depois, Escovar). O próprio botão é o
   medidor: enche e esvazia. Só o mais urgente pulsa. Tocar faz; arrastar direto do botão também (esponja, bolinha, escova).

Na direita, dois botões de tela, com nome: **Caderninho** e **Álbum** (com a foto escolhida dentro). O protótipo punha os dois no
quarto, como estante e quadro na parede; o Vitor preferiu com cara de botão: "senão o usuário vai se perder".

### Para onde vai cada peça

| Hoje | Na nova |
|---|---|
| `HudAvatar`, `XpRing`, `HudProfile`, `GrowthReadyAlert` e o resumo do avatar | retrato com um pedacinho aceso por passo e "n/m"; toque abre Para crescer direto |
| `AvatarAsk`, `CareAsk`, `WishBubble`, `MealBubble`, `HungerBowl`, `MoodBubble`, `GiveGift`, `CollectWalk` | o balão do Tiro |
| `NeedsPanel` | o nível dentro de cada botão de cuidado |
| `CareButton` e a roda | a fileira de botões |
| `MealDay` (sol/lua) | selo no botão Comida e o título da bandeja de comida (toque abre Hoje) |
| `NextStep` e o mini-cartão | faixa com a frase inteira e o botão; tocar na frase abre o cartão com todos os objetivos |
| `Notice` (na aba Tiro) | a faixa |
| `ManualButton`, `AlbumButton`, `PhotoLine` | dois botões na direita, no desenho das abas |
| Véu escuro, balão e "Entendi" do guia | faixa + mãozinha ilustrada, sem escurecer e sem travar nada |

Não mudam: as quatro abas de baixo, a arte, moedas, engrenagem, regras de cuidado, relógio da comida, save.

### Os três ajustes de 24/12 (valem sobre o que estiver diferente acima)

**Quem fala (a faixa).** O personagem ilustrado sai de dentro do balão (`ui/stage/char_<npc>.png`: Laís, vovó, Nina, Feirante e
artesã já existem; o Guia não tem e precisa de um desenho). Cada um tem uma cor atrás e uma plaquinha com o nome. Troca de pessoa:
um abaixa atrás do balão e o outro sobe. Mesma pessoa, frase nova: pulinho. Aviso de coisa (cenoura, coração...) usa o ícone
grande no lugar do busto. Contagem pequena vira desenho: quatro cenouras, uma colorida. Engrenagem, moedas e retrato com o anel
vão para a direita, porque o canto esquerdo é de quem fala.

**A roda de comidas.** A bandeja redonda da cozinha (`cook_together/v3/tray.png`) vira uma mesa giratória na frente do Tiro.
- Gira com o dedo (com embalo) e para sempre em um prato. O da frente é o escolhido: nome, uma marca só (♥ favorita, "Nova!" ou o
  sol/lua se conta para o dia) e Dar. Tocar no da frente ou arrastar até a boca também dá; tocar num do lado traz ele para a frente.
- Abre já no melhor prato para agora (o que o crescimento pede, depois a favorita, depois refeição que conta).
- **Muitos tipos:** até 5 comidas é só a roda; passou disso, a barra das abas troca para os tipos (Papinha, Sopinha, Mingau, Petisco,
  Biscoito, Ração/outros) e um toque gira até lá; tocar de novo no mesmo tipo passa ao próximo dele. Sete pratos à vista; o resto entra
  por trás da roda. Testado com 18.
- O mesmo prato com estrelas diferentes deve ser UM lugar na roda (hoje cada estrela é um item): usa primeiro o de menos estrelas, a
  não ser que o crescimento peça mais.
- Com muitas comidas o quarto sobe ~75 px e a faixa de cima some até fechar. No primeiro dia a roda tem um prato só e nenhum botão: é arrastar.

**A chegada na caixinha.** Hoje são três cenários (desenho do carregamento, casinha com a caixa gigante, quarto), dois nomes de jogo
("As Aventuras de Tiro Tiro" e "Aventura do Tiro") e o carregamento já mostra ele fora da caixa. Na nova é tudo no quarto dele:
- **Primeira vez:** o carregamento já é o quarto com a caixa fechada, que treme e late. Carregou, a placa do nome sobe e a Laís fala.
  Um toque abre (a tampa voa, sai luz). O carinho faz ele subir aos poucos, sem trocar de desenho; as patinhas pousam na borda; ele
  pula e cai já no lugar da home. A caixa sai e a fome começa, sem corte. O toque extra "diga oi" saiu.
- **Nas outras vezes:** fica o desenho da Laís com ele na caixa; ao terminar, a imagem se aproxima do rosto dele e vira o quarto.
- As camadas da caixa (aberta, tampa, Tiro recortado na borda, patas na borda, pulo) saem de `build/home_prototipo_fontes/box.py`, a partir
  de `tools/art/entrada/fonte/caixa.png`. Luz e raios são imagem pronta (desenhados na hora engasgavam 0,6 s).

### Medidas (tela 360×780, as do protótipo)

Linha 1 y 8–74 (engrenagem x 157, moedas x 198, retrato 62 px x 290); faixa y 86–144, personagem 128 px de altura saindo por cima;
balão do Tiro 104×94 à esquerda da cabeça (y ≈ 248); topo da cabeça y 324; patas y 598; botões de cuidado 64×65 com base em y 667;
abas a partir de y 676. Roda 344×178 com 126 px de raio, prato da frente 112 px, nome em 50 px de altura. Alvos ≥ 44 px, texto ≥ 12 px.

## Decisões antigas que isto muda (mostradas ao Vitor antes do OK)

1. **Varal de 3 fotos** vira 1 foto escolhida, dentro do botão do Álbum; as outras seguem no Álbum.
2. **Avisos** (pedidos embaixo em 02/11) passam para a faixa de cima na aba Tiro, porque embaixo agora ficam os cuidados.
3. **Comida em duas fileiras sempre** (08/12): vira a roda de comidas.
4. **Caixinha:** o toque final no Tiro para começar (26/11) sai; depois do pulo a história já segue.

Ainda para perguntar a ele: a faixa do próximo passo **também no Mapa** (em 26/10 ficou combinado "só na Home"). Testada em
24/12 e desfeita; muda só `next_step.shown_on_screen` em `main.gd` e `WorldsScreen.BAR_TOP` (+56). Foto em
`build/home_arte/mapa_com_faixa.png`.

## Etapas (uma por vez; cada uma termina com fotos Hoje × Nova e o Vitor testando)

- **E1a — A base da home (feita em 24/12/2026).** Fileira de cuidados no lugar da roda de cuidar, balão único, faixa com quem fala,
  topo novo, roda de comidas, estado dormindo, botões de Caderninho e Álbum na direita, comedouro no quarto e menos avisos.
  Mesmas regras; nada de história. Contratos: `etapas/E1A_BASE.md` e `etapas/E1A_QUARTO_VIVO.md`.
- **E1b — A chegada e o primeiro dia em casa** (contrato: `etapas/E1B_CAIXA_PRIMEIRO_DIA.md`). Carregamento e caixinha no quarto (`game/web/shell.html`, `loading.js`, `intro.gd`) e o
  capítulo 1 até a caminha: a tela nasce só com o Tiro e cada botão chega na hora de usar; o guia
  vira faixa + mãozinha; `welcome` (hoje só o passeio pela tela) e `lais_play` passam a entregar sozinhos (`auto_claim`), como os
  outros passos da casa já fazem; saem as lições `home_tour`, `missions` e `home_claim`.
- **E2 — A primeira ida ao Sítio e a volta (feita em 25/12/2026).** Horta, fogão, papinha, aula da comida e virar Filhotinho com a mesma voz
  (contrato: `etapas/E2_SITIO.md`). "Pular" e "Entendi" saíram do jogo inteiro: a fala de leitura segue sozinha (2,5 a 5 s) e a de um gesto
  devolve a faixa ao pedido depois de 9 s, com a mãozinha no lugar. Alvo novo `@ir` (`NextStep.go_rect`): a mãozinha aponta o Ir da faixa, só
  no pedido da própria lição; ninguém mais procura mundo na lista. Horta: cenoura, batata logo em seguida, colher; a caixa de sementes fecha ao
  colher e o cesto passa em quem pediu antes da Mochila (`FarmHands.offer`, `FarmFx.asker_*`). `place_stove` e `lais_bed` abrem a janela já no
  primeiro Ir. Número do Mapa só depois da primeira refeição. Na aba Missões a lição fica calada (sem texto e sem mão). Primeiro dia: **43 → 36 toques**.
- **E3 — A rotina (capítulos 2 a 11) (feita em 25/12/2026)** (contrato: `etapas/E3_ROTINA.md`). O desejo não abre cartão: tocar no balão já
  resolve ali (`PetScreen._answer_wish`) ou, com a pílula **Ir**, leva ao lugar; feita a coisa, `PetScreen._watch_wish` atende sozinho (uma vez,
  com corações, quando ele termina de curtir; feita fora da aba, ao voltar; dormindo não). Saíram `WishUi.balloon_card` e os nós `WishCard/WishTake/WishGo`.
  Brincar abre o Quintal na semana do filhote e, de Dentinhos em diante, a janelinha com Quintal, Bola e Copinhos (`PlayYard`); arrastar é sempre a
  bolinha simples. O "Ir" para um cuidado (`PetCareTray.point_at`) faz o botão pulsar e a mãozinha `CareHand` apontar. Lições dos dias 2 a 11 e as falas
  do Álbum com até 44 letras; onde o botão já diz tudo, só a mãozinha (`mute`).
  **Regra das camadas (vale para toda lição):** com qualquer painel, folha, bandeja, conversa ou cartão aberto por cima do alvo, a lição cala (sem
  fala, anel nem mãozinha) e volta quando ele fecha; só fala do que está dentro do painel de cima (`WeekTutorial._open_layers/_top_layer/_behind_layer`;
  painel novo entra em `_open_layers`). Teste `guide_layers_test`.
- **E4 — Dentinhos em diante (feita em 25/12/2026)** (contrato: `etapas/E4_DENTINHOS.md`). Ele volta do passeio sozinho e nada para o jogo: aviso
  dourado "O Tiro voltou do passeio!" para quem está em outra aba, pontinho na aba Tiro e o balão com **Ver** (logo depois do presente); Ver pede o
  cartão por `Events.walk_result_requested`. Passear junto continua mostrando o cartão na hora. O postal inteiro (`AwayOpen`) abre os Passeios. As lições
  `leash_on` e `stick_give` saíram: a faixa e o balão já trazem o Dar (63 lições). Lições dos capítulos 12 a 17 com até 44 letras. Amigo em visita no
  balão (`VisitBubble`, "Oi!"): é a mesma visita da Casa do Mapa. Testes `home_walk_return_test`, `guide_layers_test`.
- **E5 — Noite e volta ao jogo (essencial feito em 25/12/2026)** (contrato: `etapas/E5_NOITE_E_VOLTA.md`). Abrir o jogo mostra direto o quarto:
  o presente do dia espera na faixa dourada (`GameState.offer_daily_gift`, prêmio `daily:<data>`), Bom dia e Boa noite são registrados sem cartão
  (as 30 moedas do dia 2 saem num aviso) e quem cresceu dormindo ganha o aviso e o Acordar pulsando. O jogo que abre com ele dormindo já começa
  escuro, com ele deitado; tocar nele também acorda. Teste `home_return_test`; fotos 12, 13, 17 e 26 a 28 de `home_stages_shots` em
  `build/screenshots/home_e5/`. Fora: o "Shhh" da hora de dormir e o pulinho do número do Mapa.
- **E6 — As outras abas (essencial feito em 25/12/2026).** Mapa, Missões e Mochila com a mesma faixa e os mesmos avisos. No Mapa a pílula do
  mundo, os rostos e os selos ficam 8 px abaixo da faixa com a plaquinha (`WorldsScreen.STRIP_ROOM` 72, mais o que uma fala comprida crescer);
  quem fica 15 s parado ganha a mãozinha no Ir (`NextStep.hint_go`, uma vez por pedido, nunca junto com a do guia) e a seta só quando não há Ir à
  vista. Mochila: aviso embaixo. Selos: o sentido de cada um está no topo de `main._refresh_tasks_badge_inner`, e nenhum acende na aba aberta.
  Teste `home_tabs_test`; prancha das quatro abas em `tests/home_tabs_shots.gd` → `build/screenshots/home_e6/`. Fora: nuvem ilustrada da viagem
  (precisa de arte) e aviso da Mochila na faixa.

- **Compasso do começo (25/12/2026).** Pedido do Vitor: "o começo ficou meio corrido, tem que esperar as animações terminar".
  Até o Filhotinho, uma coisa de cada vez (`HomePace`, `scripts/ui/home_pace.gd`). Medido no vídeo do computador, do prato na boca
  até o botão Banho: antes 0 s, agora 8,8 s (ele come tudo, a estrela voa no fim); do banho até a Bolinha: antes 0 s, agora 5,1 s;
  da bolinha até o Mapa: antes 0 s, agora 4,9 s. Peça nova da home que se revela na história usa
  `visible = liberado and (visible or not HomePace.holding())`: só segura o que ainda não chegou. Teste `home_pace_test`.

À parte, se o Vitor quiser: do Dentinhos em diante o Tiro ainda é pixel e destoa do quarto ilustrado.

## Notas para quem implementar

- Código da home: `scenes/ui/pet_screen/pet_screen.gd`, `scripts/ui/pet_care_tray.gd`, `care_tile.gd`, `ask_bubble.gd`, `hud.gd`,
  `next_step.gd`, `speaker_strip.gd`, `notice.gd`, `food_wheel.gd`, `pantry.gd`, `feeder.gd`, `side_button.gd`, `album_button.gd`, `dog_sprite.gd`,
  `home_anim.gd`, `home_text.gd`, `meal_ui.gd`, `wish_ui.gd`; casca em `scenes/main/main.gd`.
- Os nomes de nós que testes e guias usam continuam (`FoodButton`, `Care_sponge`, `Care_ball`, `SleepButton`, `BrushTile`, `FoodMenu`,
  `NextStep`, `StepClaim`, `GiveGift`, `HudAvatar`); `open_wheel/close_wheel` não existem mais.
- Os gestos estão em `PetCareTray.press_item/move_item/release_item`; o arrasto nasce no botão.
- **Nada da home pode vir das pastas baixadas sob demanda** (`data/packs.json`); a foto do botão do Álbum vem por `AlbumArt.request`.
- `Hud.HEIGHT/SHEET_TOP/ROW2_TOP` são usados por folhas, bandejas e minijogos: conferir todos antes de mexer (E1a mantém os valores).
- Arte: fontes em `tools/art/home/fonte/`, recortes em `tools/home_{top,cuidados,roda,quarto,caixa}_art.py`.
- As lições moram em `data/week_tutorials.json`; quem escolhe é `WeekTutorial._pick`, quem desenha é `TutorialGuide`.
- A roda (`FoodWheel`): a conta de posição, tamanho e mola veio de `prototipo/app.js` (`spot`, `spinTick`).
- **`tests/home_first_day_walk.gd` joga do zero ao Filhotinho só com toques, seguindo a faixa e o guia** (com janela, ~100 s; diz OK ou
  onde travou e fotografa cada passo). Rodar sempre que mexer na home, no guia ou na história do começo.
- Conferir o protótipo: `serve.py` na porta 8124 e `flow2.py` (joga com toque), `film.py` (filma e mede engasgos), `board2.py` (prancha).
- Testes que tocam a home: home_strip, home_care, food_wheel, next_step, notice, hud, ato1, ato2, brush_taste, care_choice_window,
  care_ui, cart, food_lesson, give_gift, meal_ui, pet_care, puppy_identity, text_budget, intro, trick_use, ui_style, walk_return_ui,
  week_tutorial, wish_guide. Usar `tools/test.ps1 -Level etapa`; implementação com subagente Sonnet.
