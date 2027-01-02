# M2 — A tela: uma pessoa, um pedido, um botão

Leia antes: `docs/plans/missoes/README.md` e a seção 7 do `M1_REGRAS.md` (o `QuestBoard`). Esta etapa troca a aba Missões inteira. O alvo é o
protótipo aprovado pelo Vitor: fotos em `build/missoes_jogo/alvo/*.png` (360×780 em 2x) e código em `build/missoes_prototipo/` (`app.js` e
`index.html`; os números deste documento saíram de lá). **Na dúvida, copie o protótipo; não invente enfeite, texto nem botão a mais.**

Pedido do Vitor: "deixar exatamente nesse estilo simples, direto", "bem visual, com um balão", "uma pessoa, um pedido, um botão", "cuidado para
não ficar feio uma em cima da outra", "mantendo sempre o mesmo padrão, o mais clean possível, mais user-friendly".

Duas partes, uma por agente:
- **M2a, as peças:** `QuestArt`, `MissionBalloon`, `MissionFaces`, `MissionRoad` e a vitrine de fotos. Recebem dicionários prontos: não leem o `GameState`.
- **M2b, a tela:** `MissionPage` liga as peças ao `QuestBoard` e ao `GameState`, no lugar da `TasksScreen` de hoje.

O que fica para a M3 (não faça agora): a pessoa voando entre a faixa e o meio, carimbo, prêmio voando de dentro do balão, ossinho andando, caixinha
grande. Deixe um lugar só para cada coisa (`_collect`, `_open_box`, `_leave_to`), que a M3 troca.

## 1. Regras de código

- Animação só com `HomeAnim` (chave própria por coisa, curvas do CSS) e `Motion.press`. Com `Motion.reduced`, tudo direto no estado final.
- Mexer só em `position`, `scale`, `rotation`, `modulate`. **Nunca criar nós por quadro nem reconstruir a tela a cada `state_changed`**: os nós nascem uma vez
  e o conteúdo troca quando muda (assinatura). Tela escondida não trabalha (`set_process(false)`).
- Desenho suave: `HomeUi.pic`/`CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS`; pixel (`UiKit.is_pixel`) em escala inteira e `NEAREST`.
- Texto: `HomeUi.text` + `HomeText.fit`. Sem `add_theme_font_size_override` (o `text_budget_test` reclama), sem "✓" em texto, mínimo 12 px.
- Alvo de toque ≥ 44 px. Um botão só por balão.
- Cores: `Palette.WOOD_INK` (tinta) e `Palette.WOOD_CREAM`; dourado claro do contador `Color("ffcf6b")`; linha `Color("dcbf92")`; anel `Color("ffb92e")`.

## 2. Medidas

A tela lógica tem 360 de largura na maioria dos celulares e altura ≥ 780. Tudo fica numa coluna de 360 centrada: `x0 = roundf((size.x − 360) / 2)`. Contas de baixo
para cima, com `up = PetBackdrop.tab_extra(size.x)` (a barra de abas cresce em tela larga) e `H = size.y − up`:

- topo do balão `ptop = H − 380`; rostos em `y = H − 178`; barra de abas em `H − 104`;
- altura da pessoa `hp = minf(338, ptop − 126)` (274 em 360×780).

| Peça | Onde (coluna de 360) |
|---|---|
| trilha (faixa) | (8, 86) 344×58 |
| pessoa | base em `ptop + 30`, altura `hp`, meio em `180 + dx`; recorte: não aparece abaixo de `ptop + 30`; pode passar 46 px acima do topo |
| balão | (10, `ptop`) 340×182 |
| etiqueta do nome | (26, −14) dentro do balão, altura 25, folga lateral 14, texto 16 |
| plaquinha do prêmio | encostada à direita (18 px da borda do balão), y −26, altura 38, ícones 28, vão 5, texto 17, folga 9/13 |
| rabinho | (154, −13) 32×18, por cima da borda do balão |
| rostos | 64×65 cada; de 1 a 3: vão 26 / 4: 18 / 5: 12 e 90% / 6 ou mais: 9 e 78%; a fileira centrada em 180 |

Essas contas moram numa função pura só, usada pela vitrine e pela tela: `MissionLayout.of(size: Vector2) -> Dictionary` (`game/scripts/ui/mission_layout.gd`) com `x0`, `up`, `ptop`, `hp`, `road` (Rect2), `person_box` (Rect2 do recorte, já com os 46 px de cima),
`balloon` (Vector2), `faces_y`, `tiro_feet` (`H − 306`).

Desenho de trás para a frente: quarto, quarto suave, raios, Tiro, pessoa, balão (rabinho, plaquinha e etiqueta por cima dele), rostos, trilha. O HUD (z 8) fica por cima.

## 3. `QuestArt` (`game/scripts/ui/quest_art.gd`)

Só desenhos e nomes. Lê `game/data/quest_art.json` (já pronto) por `Database.quest_art` (carregue e valide em `database.gd`, junto dos outros JSON).

```gdscript
class_name QuestArt
extends RefCounted
const DIR := "res://assets/sprites/ui/"
static func goal(goal: Dictionary) -> Texture2D      # `goals["tipo:chave"]`, senão o começo mais comprido, senão item(chave), senão ProgressionUi.goal_icon trocado por `icons`
static func item(id: String) -> Texture2D            # Database.item_icon trocado por `icons` (pelo nome do arquivo); prato inventado e comida ilustrada como já vêm
static func icon(file: String) -> Texture2D          # ícone de ui/icons pelo nome, trocado por `icons`; "@tiro" = HomeUi.head_texture()
static func person(npc: String) -> Texture2D         # ui/missions/person_<npc>.png; sem ela, o retrato de hoje (`ProgressionUi.npc_portrait`)
static func face(npc: String) -> Texture2D           # ui/missions/face_<npc>.png; "tiro" = HomeUi.head_texture(); sem ela, o retrato
static func look(npc: String) -> Dictionary          # {tag, tint: [claro, escuro], level: Color, dx: float}
static func prizes(rewards: Dictionary, bones := 0, limit := 4) -> Array[Dictionary]   # [{kind, icon, amount, name}]
static func prize_words(entries: Array) -> String    # "1 passo, 15 moedas e 1 parafuso"
```

- `look`: `tag` e `tint` vêm de `npcs.json → <npc>.strip`; ponha nesse mesmo `strip` os campos novos `dx` (lais −6, bloblo −6, nina 8, merchant 0, artisan 0, guide 0) e `level`
  (lais `#ff9d78`, bloblo `#a5cc5f`, nina `#ffb14e`, merchant `#8cbde4`, artisan `#c99bd0`, guide `#93b873`). O Tiro não está no `npcs.json`: tag "Hoje", tint `#fff3cd`/`#ffd57c`, level
  `#ffc23d`, dx 0, tudo como constante aqui.
- `prizes`: ordem ossinho (`road_bone`), moeda (`coin`), itens na ordem do JSON, coleção (`item_accessory_set`), vara. `amount` = número (1 não é mostrado, moeda sempre é). Passou de
  `limit` tipos: junta os itens num só `{kind: "bag", icon: tab_bag, amount: soma}`.
- Guarde as texturas achadas num dicionário estático por nome de arquivo (não por objeto do estado). A cabeça do Tiro **não** entra no cache (muda ao crescer).
- Teste `quest_art_test`: toda missão e toda linha de Hoje/semanal/desafio tem desenho que existe; nas principais e de linha até o capítulo 17 nenhum desenho é o genérico `xp`.

## 4. `MissionBalloon` (`game/scripts/ui/mission_balloon.gd`)

`extends Control`, 340×182. Só mostra; quem decide é a tela.

```gdscript
signal action(kind: String)      # "go" | "give" | "claim" | "open" | "play" | "help"
signal turned(direction: int)    # setas: −1 / +1
signal more                      # seta da conversa
signal slot_tapped(index: int)
signal prize_tapped
func set_content(content: Dictionary, mode := "") -> void   # mode: "" (troca simples) | "enter" (balão chega) | "deal:1" / "deal:-1" (sai por um lado, entra pelo outro)
func leave() -> void
func phrase(text: String) -> void        # troca só a frase (toque num selo, "aside")
func rect_of(node_name: String) -> Rect2 # para a mãozinha e a M3
```

Conteúdo: `{key, name, index, total, text, chat: bool, slots: [{icon, have, need, done}], now: int, icon, have, need, prizes: [{kind, icon, amount, name}], gold: bool, btn, btn_text, clock: int}`.

Nós com estes nomes (testes e lições usam): `BalloonArt`, `BalloonTail`, `BalloonName`, `BalloonPrize`, `BalloonText`, `BalloonPips`, `BalloonSlots` com `Slot_<i>`, `BalloonGo` (um botão só; meta
`kind`), `BalloonPrev`, `BalloonNext`, `BalloonMore`.

Peças prontas em `ui/missions/`: `ui_balloon` (3x, margem de 12 px em volta), `ui_balloon_gold` (margem 14), `ui_tail`, `ui_tail_gold`, `ui_plate` (nove partes, margem 8 + canto 19), `ui_slot` (margem
2), `ui_slot_now` (margem 10). O balão tem tamanho fixo: desenhe a imagem inteira em escala 1/3, sem nove partes. Botões `ui/home/mission_go.png` (laranja) e `mission_claim.png`
(verde), setas `ui/cook_v2/cv_arrow.png` (44×44, a da esquerda espelhada), ✓ `ui/home/step_done.png`.

**Pedido comum** (`gold` falso):
- frase: topo em 20 com desenhos, 40 sem desenho e com botão, 64 sem nada. Uma linha: `HomeText.fit(..., 316, [25, 23, 21, 19], 1)`. Se nem em 19 couber: duas linhas (`two`): caixa em (20, 18) 300×40, centrada,
  `fit(..., 300, [18, 17, 16, 15], 2)`;
- desenhos em `y 57`, altura 40, centrados. `need` 1: um só de 50×50 em y 52. De 2 a 5: um por unidade, 38×38, vão 7; os que faltam com `home_gray.gdshader` (como na faixa). Mais de 5: o desenho de 50 e
  "3/8" em 28 px. Em `two` descem para y 63;
- passos (2 a 4): em vez dos desenhos, os selos: centro a centro 66 px (62 em `two`), 52 px (46), topo em `57 − 9` (`63 − 4` em `two`), frase com topo em 16. Por trás a linha de 6 px. O da vez usa `ui_slot_now`; feito ganha ✓ de
  22 px em (direita −5, topo −4); os outros com o ícone a 62%. Ícone 36 px (34). Conta `have/need` só se `need > 1` e não feito: pílula marrom 17 px de altura, mínimo 34, texto 12, base −8;
- botão (91, 114) 158×56, texto 23 branco com contorno, subido 3 px (a arte tem degrau). `go` laranja; `give`, `claim`, `open` verdes. Sem `btn` não aparece;
- setas 46×46 em y 119, x 20 e 274, só com `total > 1` e com botão. Etiqueta "Vovó" + "1/5" em dourado quando `total > 1`;
- plaquinha: os prêmios do pedido inteiro. Nada para dar: não aparece. Nunca encosta na etiqueta do nome (folga ≥ 8; se faltar, o nome perde o "1/5" antes de encolher);
- `clock > 0`: um reloginho (`ctl/clock.svg` ou o relógio que o jogo já usa) de 14 px dentro da etiqueta, depois do nome.

**Conversa** (`chat`): só a frase, 20 px com linha de 25, caixa (26, 0) 288×176 centrada, até 4 linhas (`[20, 19, 18, 17]`); seta `BalloonMore` 46×46 em (284, 127) balançando 4 px para a direita a cada 1,1 s. O balão inteiro
aceita o toque. Sem plaquinha, sem botão.

**Dourado** (`gold`): `ui_balloon_gold` e `ui_tail_gold`; frase 25 px com topo em 13; os prêmios grandes na linha y 50 a 100, centrados, ícones 47 com vão 6 e número 28 (com mais de 3 tipos, 38 e 22); sem plaquinha e sem setas; botão verde pulsando
(escala 1 → 1,07 em 1,05 s).

**Tempos** (iguais aos do protótipo): balão chega em 360 ms (`y +46 → −5 → 0`, escala 0,8 → 1,02 → 1, quadro do meio em 70%); sai em 190 ms (`y +50`, escala 0,86, some). Frase entra 220 ms (`y +12`). Desenhos e selos saltam (escala 0 → 1,25 → 1) 280 ms,
o primeiro aos 110 e 60 entre eles; botão e setas 320 ms aos 190; etiqueta 240 aos 60; plaquinha 300 aos 260; seta da conversa 300 aos 320. Troca simples: some tudo em 110 ms, espera 120, entra. `deal`: o balão vai
90 px para o lado girando 6° e some em 140 ms; o novo vem do outro lado (84 px, 4°, passa 6 px do ponto em 68%) em 260 ms. Só a conta mudou: só o desenho novo salta. `phrase`: sai 100 ms (`y −7`), entra 180 (`y +9`).

## 5. `MissionFaces` (`game/scripts/ui/mission_faces.gd`)

`FaceTile extends CareTile` (`face_tile.gd`): mesmo tanque, onda, moldura, halo e pulinho; o rosto fica **dentro** do tanque, por cima do nível, com o fundo na cor clara da pessoa. Rosto ilustrado ocupa o tanque inteiro (50×51); cabeça do Tiro 53 px de altura
em (−1, 3); retrato em pixel em escala inteira, centrado. Mais:
- `Tag`: disco 27×27 em (direita −6, topo −7), creme com aro marrom de 2 px, desenho de 19 px do passo da vez; no Hoje, `missions/sun`. Dá para pegar ou entregar: vira o ✓ (`step_done`) de 27 px;
- `Count`: bolinha marrom de 24 px em (−5, base −5), número 14 dourado, quando há mais de um pedido;
- com prazo (`clock`) e sem ✓: um reloginho de 16 px no canto de baixo à direita.

`MissionFaces`: `set_people(list: Array[Dictionary])` com `{npc, level, icon, ready, count, clock}`; `select(npc)`; `enter(delay)`, `leave()`; sinal `picked(npc)`. Nós `Face_<npc>`. Escolhido: sobe 5 px, 112%, halo aceso (250 ms, curva `(.3,1.6,.5,1)`), sem pulinho. Quem tem ✓ e não é o
escolhido pulsa (halo e pulinho do `set_hot`). Com uma pessoa só a fileira não aparece. Entra: 400 ms por rosto, 45 entre eles (de y +250, passa −9 em 70%). Sai: 230 ms, 22 entre eles. Gente que chega ou vai embora com a tela aberta: quem fica desliza (450 ms, `(.3,1.35,.5,1)`),
quem chega sobe, quem vai desce e some.

## 6. `MissionRoad` (`game/scripts/ui/mission_road.gd`)

A faixa 344×58 com o balão `home_nova_strip` (as mesmas nove partes do `SpeakerStrip`). `set_road(chapter, have, need, box)`.
- Linha de y 26 a 32, do primeiro ao último ossinho, `#dcbf92`; a parte andada `#ffb92e`.
- Ossinho `i` com meio em `x = 32 + gap * i` e y 29, `gap = 216 / (need − 1)`, tamanho `minf(33, gap − 4)`; feito `road_bone`, por fazer `road_bone_off`. Um passo só: x 40.
- Mais de 9 passos: mostra 7, `off = clampi(have − 4, 0, need − 7)`; os ossinhos ficam num recorte de (3, 0) 276×58 com as pontas sumindo (degradê nos 18 px de cada lado).
- Tirinho (`tirinho_0..8 (`DogArt.mini`)`, 50×42,7) em pé na borda de cima: x = `maxf(2, x do último feito − 27)`, y −39. Parado: quadro 0 por 300 ms, quadro 1 por 170. A M3 faz ele andar.
- Caixinha (`ui/missions/gift.png`, 240×217) desenhada em 48×43,4 com o canto em (284,5, 8); alvo de toque (283, −12) 52×65. Com `box` verdadeiro, dá um pulinho a cada 1,5 s. Nó `RoadBox`: tocar balança (320 ms) e a etiqueta diz
  "Faltam 5 passos" ou "Falta 1 passo" por 1,9 s; com `box`, emite `box_tapped`.
- Etiqueta `RoadTag` "Capítulo 16" em (15, base −9), como a do nome na faixa. Depois do último capítulo: "História completa", todos os ossinhos cheios.
- Entrada: ossinhos saltam 260 ms, 32 entre eles; caixinha 340 aos 200; Tirinho aparece 200 aos 120.

## 7. `MissionPage` (`game/scripts/ui/mission_page.gd`, parte b)

`TasksScreen` vira só a casca: um `Control` com a `MissionPage` dentro. Ficam vazios `sync_hud()` e `set_content_top(top)` (o `main.gd` chama os dois e **não pode mudar** nesta etapa). O `.tscn` perde Margin/Layout/Scroll/Holder.

**Fundo:** `home_room.png` como no `PetBackdrop.scene_rect()` e, por cima, `ui/missions/room_soft.png` no mesmo retângulo. Ao abrir vindo da aba Tiro o suave entra em 350 ms; das outras abas, já aberto.

**Quem está no meio:** a escolha da tela é `_sel` (chave do pedido). Ao abrir: prêmio esperando, senão novidade, senão `QuestBoard.current()`. Ordem do que aparece no meio: caixinha (`chapter_box()`), prêmios (`prizes_waiting()`), novidade (`QuestBoard.news()`), pedido.
A pessoa sobe em 440 ms (`y 105% → −6% → 1% → 0`, giro −3° → 2° → −0,9°, em 60% e 82%), desce em 170 ms; mesma pessoa com outro pedido dá um pulinho (300 ms). Balanço parado de 4,4 s igual ao do `SpeakerStrip`.

| Estado | Meio | Balão |
|---|---|---|
| pedido novo com fala | pessoa | conversa em pedaços (`request.talk`), uma vez; marca `GameState.mark_seen(["talk:" + key])` no último pedaço (Hoje e os semanais não têm fala) |
| pedido | pessoa | frase do passo da vez, desenhos ou selos, plaquinha, Ir / Dar |
| prêmio(s) | quem entrega; com várias pessoas, revezam a cada 2,7 s (uma desce, a outra sobe) | dourado: "Completou!" ou o `title`, a soma, **Pegar**; mais de um: "3 prontas!" e **Pegar tudo**. Raios (`ui/missions/rays.png`, 560 px, alfa 0,9, uma volta em 26 s) atrás |
| caixinha | quem fechou o capítulo | dourado: "Fim do capítulo!", o que ela dá, **Abrir** → `open_chapter_box()` (a M3 faz a caixa grande) |
| novidade | o desenho dela, 212 px de altura, sem recorte | frase, **Ir** → `dismiss_news(key)` e `Places.go(go)`; trocar de rosto também dispensa |
| nada aberto | o Tiro de verdade | "Tudo feito por hoje!", **Brincar** → aba Tiro |

- **Tiro no meio** (Hoje): o mesmo Tiro da home (`PetAnimator` com `allow_illustrated_puppy`), 512×432, patas em `H − 306`, atrás do balão. Só existe e só anima enquanto está à vista. Trocar de pessoa: ele desce 26 px e some em 200 ms.
- **Ir** (`action("go")`): `QuestBoard.follow(key)`, `var to := QuestBoard.target(request, step)`; vazio → a ajuda direta que a tela antiga já fazia (`_direct_help`, traga a função para o `QuestBoard`), vazia também → `TaskHelp.open("quest", id)` e o botão diz "Ver". Vai por `Places.go(to)`.
- **Dar** (`give`): missão com `deliver` → `GameState.claim_quest(id)`; presente do Tiro (`week_delivered`) → vai para a aba Tiro e entrega por `GrowthUi.give(item)`, para a pessoa ver ele ganhar.
- **Pegar:** `_collect(ids)` → `GameState.take_prizes(ids)`; por enquanto o voo é o `CollectFx` de hoje (`Events.items_gained`) saindo do meio do balão. Só os prêmios à vista: nunca a caixinha.
- **Selos:** tocar num passo por fazer troca a frase e o destino do Ir; num feito, só o ✓ salta. **Plaquinha:** tocar diz os nomes na frase por 1,9 s ("1 passo e 15 moedas"). **Etiqueta com reloginho:** "Vale por mais 5 h".
- **Tocar na pessoa:** repete a fala em pedaços; sem fala, ela dá um pulinho. No Tiro: coraçõezinhos.
- **Arrastar** o balão para o lado (> 44 px) troca o pedido da mesma pessoa; arrastar a pessoa troca de pessoa. Acompanha o dedo (60% / 55%) e volta em 200 ms se soltar antes.
- **Mudou o estado com a tela aberta:** só a conta → o desenho novo salta; completou → balão dourado; pedido sumiu → o próximo da mesma pessoa, senão a história.
- **Trilha e lição:** enquanto a faixa do HUD (`NextStep`) estiver visível nesta aba (uma lição falando), a trilha some, para nada ficar em cima de nada. Ache o nó por `find_child("NextStep", true, false)` e ouça `visibility_changed`.
- Funções para quem vem de fora: `show_request(key)`, `show_person(npc)`; `TasksScreen.choose_character(npc)` continua e chama `show_person`.

Toque duplo não pode disparar duas ações: ignore botões por 350 ms depois de qualquer troca de conteúdo que ponha outro botão no mesmo lugar.

**De onde vem cada coisa** (não refaça conta nenhuma na tela):
- a coisa da vez ao abrir: `QuestBoard.line(false)` → `{state: "box" | "prize" | "news" | "request" | ""}`; pedidos: `QuestBoard.requests/of/request/story/current/target/talk`;
- prêmios: `GameState.prizes_waiting()` (cada um com `npc`, `title`, `bone`, `rewards`), soma em `prizes_total(ids)` (`coins`, `items`, `collections`, `skill_xp`, `bones`); desenhos: `QuestArt.prizes(rewards, bones)`;
- trilha: `GameState.story_road()`; `need` 0 = história completa → `set_road(0, 0, 0, false)`;
- mudou o jogo: `Events.state_changed` (compare uma assinatura curta antes de refazer qualquer coisa), `Events.prizes_taken(result)`.

**Comportamento do protótipo** (funções entre parênteses em `build/missoes_prototipo/app.js`, linhas 146 a 300; copie):
- Fileira (`folks`, `front`, `mark`, `pick`): entram as pessoas de `QuestBoard.people()` e quem tem prêmio esperando, na ordem de `QuestBoard.PEOPLE`. O rosto mostra o pedido "da frente" daquela pessoa: o escolhido; senão o que tem prêmio; senão o que dá para entregar; senão o último
  visto dela; senão o primeiro. `level` = passos feitos + fração do passo da vez, sobre o total; `icon` = desenho do passo da vez; `ready` = tem prêmio ou dá para entregar; `count` = pedidos dela, contando os prontos.
- Tocar num rosto: outra pessoa → mostra o pedido da frente dela. A mesma pessoa → na conversa, próximo pedaço; com vários pedidos, o próximo; com um só, repete a fala (ou o pulinho).
- Vários prêmios de uma vez: o balão é um só ("3 prontas!", soma, Pegar tudo) e a pessoa se reveza. Nesse modo nenhum rosto pulsa. Tocar no rosto de quem também está pronto troca a pessoa na hora; tocar em quem já está no meio mostra o próximo pedido por fazer dela, se houver.
- Frase por um instante (`aside`): troca a frase e volta em 1,9 s. Usada na plaquinha, na etiqueta com relógio e em quem não tem fala.
- Nada aberto (`rest`): o Tiro sobe, "Tudo feito por hoje!", Brincar, quatro corações.
- Cartão de pedido pronto (`wonCard`) e comum (`card`): os textos dos botões são só **Ir, Dar, Pegar, Pegar tudo, Abrir, Brincar, Ver**.
- Novidade no meio: desenho com 212 px de altura (largura máxima 300, sem distorcer), centrado em 180, base em `ptop + 14`; etiqueta "Novo!".
- Ao ficar visível: `get_viewport().snap_2d_transforms_to_pixel = false` (como na aba Tiro; sem isso as peças andam aos saltos). A casca liga de volta nas outras abas.
- A tela nasce na **primeira vez que a aba abre** (não na partida do jogo) e fica guardada. O Tiro (`PetAnimator`) só é criado quando ele for para o meio pela primeira vez; escondido, `process_mode` desligado.

## 8. O que sai da tela e para onde vai

`GroupTabs`, `ChapterStrip`, `StoryHero`, `StoryGoal_*`, `LineCard_*`, `Routine_*`, `WeekToday`, `WeekChallenge`, `WeekLineStep`, `WeekSurprise`, "Pegar" por cartão e `ClaimAll*` deixam de existir nesta aba. **Não apague** `mission_ui.gd`, `story_book.gd`, `step_card_ui.gd`, `week_story_ui.gd` nem
`progression_ui.gd` (outras telas usam; a M5 limpa). "História completa" (`MissionUi.story_book()`) ganha um botão no Álbum só na M5.

## 9. Testes

- `mission_parts_test` (M2a, área `ui`): cada estado do balão nas três larguras (360, 390, 430) e com as 20 frases mais compridas do `quests.json`: nada corta, nada encosta (frase × desenhos × botão × setas × plaquinha × etiqueta), alvos ≥ 44; rostos de 1 a 7 sem encostar (contando `Tag` e
  `Count`); trilha com 1, 5, 9, 13 passos; `set_content` repetido com o mesmo conteúdo não cria nós.
- `mission_page_test` (M2b, área `story`, toque real com `push_input`): abrir com um pedido; trocar de pessoa por rosto e por arrasto; setas; fala uma vez só; selo troca frase e destino; Ir segue o pedido e vai; Dar entrega e paga; Pegar e Pegar tudo pagam uma vez; caixinha; novidade; nada aberto;
  completar com a tela aberta; toque duplo; tela escondida não processa.
- Fotos: `tests/mission_page_shots.gd -- --out=<pasta>` nos 15 estados das fotos-alvo, em 360×780, 390×844 e 412×915, com as medidas do `mission_parts_test` como FALHA. Monte a prancha **alvo × jogo** lado a lado.
- Testes antigos que olham a tela velha: `tasks_test`, `tasks_groups_test`, `missions_actions_test`, `lists_test`, `week_routine_test`, `week_tutorial_test`, `daily_claim_touch_test`, `ready_badges_test`, `npc_lines_test`, `quest_reward_test`, `wish_guide_test`, `album_test`, `text_budget_test`, `praca_ch14_test`, `hud_test`.
  Passe a regra que cada um protege para a tela nova; apague só o caso que fala de peça que não existe mais e diga qual foi no relatório. Os `*_shots` antigos da tela velha (`mission_shots`, `missoes_v2_shots`) saem.

## 10. Pronto quando

As fotos do jogo batem com as fotos-alvo lado a lado (posição ≤ 2 px, tamanhos iguais), os testes acima passam, o nível rápido passa, abrir a aba leva ≤ 60 ms no PC e a tela parada não redesenha nem cria nós.
