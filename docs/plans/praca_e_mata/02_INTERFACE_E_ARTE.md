# 02 — Interface e arte

Parte A: cada tela nova ou mudada (o que aparece, nós, gestos, estados).
Parte B: arte nova pelo **Scenario MCP** (folhas, prompts, células, recorte).
Padrões que valem para tudo: `CLAUDE.md` (madeira ilustrada / v2), um verde por tela, bloqueio =
botão bloqueado que explica no toque, texto ≥ 12 px (nomes ≥ 14), alvos ≥ 44 px, nada de "✓" em
texto, ícone pixel em escala inteira e ilustração suave (`UiKit.filter_for`).

---

# Parte A — Telas

## A1. Régua de coragem (`CourageUi`, E01)

`scripts/ui/courage_ui.gd`, classe `CourageUi` (estática, como `StepCardUi`).

- `CourageUi.bar(largura: float, antes := -1) -> Control` (nó `CourageBar`): trilho de madeira
  (`cv_bar_trough`) com preenchimento mel (`cv_bar_fill`) e **cinco medalhões** nas posições dos
  degraus (`CourageMedal_<n>`, 28 px; conquistado = colorido, próximo = contorno dourado pulsando
  devagar, futuro = apagado). Embaixo, uma linha: nome do degrau atual + "faltam N para Valente"
  (`CourageText`). Com `antes ≥ 0`, o preenchimento anima de `antes` até o valor atual
  (`Motion.count_up`, parado em Menos animação) e o medalhão que virar pisca uma vez.
- `CourageUi.medal(n, px) -> TextureRect`: medalhão do degrau (provisório: disco `cv_tab` com
  patinha e número; arte na E09).
- `CourageUi.level_text(n) -> String`: "Curioso", "Valente"...
- Aviso de degrau: `Events.courage_level_up(n)` → `Notice` dourado "O Tiro está Valente!" com o
  medalhão; na tela do Tiro, o `PetAnimator` toca a pose `proud` uma vez (provisório: pulinho +
  brilho; quadro próprio na E09). Sem tela cheia.

Onde a régua aparece: topo do painel Passeios (`CourageStrip`), volta do passeio (`CourageGain`),
Para crescer (linha do requisito `courage` usa o anel com o medalhão do próximo degrau) e na ajuda
"Como fazer" do objetivo `courage`.

## A2. Painel Passeios (`WalksUi`, E03)

Hoje: folha de madeira com um cartão por caminho e "Passear" (por tempo). Fica assim:

```
┌──────────── Passeios ────────────┐ (placa)
│ [CourageStrip: régua + "Curioso"] │
│ ┌──────────────────────────────┐ │
│ │ foto  Volta na praça    🐾🐾○ │ │  LeashBest_park_loop (melhores patinhas)
│ │       ⏱ 2 min · ⚡ 8          │ │
│ │ Pode achar: (pratinhos)       │ │
│ │ [ Passear junto ] [Deixar 2m] │ │  LeashGo_park_loop (verde) · StartWalk_park_loop (amarelo)
│ └──────────────────────────────┘ │
│ ┌ Rua das flores (apagado) ─────┐ │
│ │ [🔒 Curioso ·  ?]             │ │  Locked_LeashGo_flower_street (motivo: "Coragem: Curioso")
└──────────────────────────────────┘
```

- **Um verde por tela**: o `LeashGo_` do primeiro caminho liberado é verde; os outros `LeashGo_`
  são amarelos; `StartWalk_` sempre amarelo e menor ("Deixar · 2 min").
- Com o "Coragem cheia" do período ainda disponível, um selo pequeno no botão Junto
  (`CourageReady`, ícone de patinha dourada). Usado: o selo some.
- Viagem em andamento (Deixar passear): o cartão de status de hoje continua; os botões Junto ficam
  bloqueados com "Ele está passeando".
- Degrau 4: linha `LeashBuddy` acima da lista com os rostos dos amigos com ≥ 1 coração (tocar
  escolhe o parceiro; escolhido = aro dourado; efeito em uma linha: "Mel: achados em dobro").
- `to_park` não aparece na lista (só pelo "Ir" do passo).

## A3. Passear junto (`LeashWalk`, E03; arte E09)

`scripts/ui/leash_walk.gd`, classe `LeashWalk`, molde `YardPlay`/`TrickLesson`:
`LeashWalk.open(host, route_id, options := {})`, filho da casca, **z 4**,
`set_row2_blocker("leash_walk")`, `set_hud_hidden("leash_walk", true)`, aba/Esc/voltar = `cancel()`
(chama `cancel_leash_walk`, devolve energia, nada se perde). `LeashWalk.current()`.

Tela (tela virtual 360×780, escala como o `CookTogether`):

```
 [Sair]   ●──●──○──○──🏁   (LeashProgress: trilha com marcas de cheiro/susto/amigo)
 [ RhythmMeter  vermelho | verde | vermelho ]  ▲ RhythmMarker
                                   
   céu / fundo do caminho (rola devagar)            ← camada longe
   árvores, postes, muro (rola médio)               ← camada meio
   Laís ─────guia───── Tiro      ✦cheiro   !        ← chão (rola na velocidade do Tiro)
   chão / calçada
 "Segure para encurtar a guia"  (LeashHint)
```

- **Câmera**: o Tiro fica entre 45% e 72% da largura conforme o ritmo (solto = mais à frente);
  Laís fixa a ~18%; a guia (`LeashLine`, `Line2D` com curva: esticada quando puxa, barriguda quando
  curta) liga a mão dela à coleira.
- **Toque**: dedo encostado em qualquer lugar = guia curta. Exceção: com o Tiro travado de medo,
  o dedo **sobre o Tiro** acalma (anel `CalmRing` enche em `calm_seconds`, corações sobem); dedo fora
  dele não faz nada nessa hora (dica: "Segure em cima dele").
- **Ritmo** (`RhythmMeter`): barra horizontal de madeira com três faixas; o marcador desliza.
  Vermelho alto por muito tempo → arrancada (Tiro dá um puxão, Laís tropeça de leve). Vermelho
  baixo → Tiro senta emburrado (orelha baixa) até soltar.
- **Cheiro** (`LeashScent_<i>`): brilho com 3 partículas no chão. Tiro passa com guia solta →
  para, abaixa o focinho (pose `sniff`), sai um ícone do achado num arco até o canto (como o
  `CollectFx`).
- **Susto** (`ScareWarn` "!" num balão de madeira sobre a origem do susto, 1 s antes; `ScareSprite`
  entra pela direita). Segurou: Tiro encolhe, Laís diz "Calma, Tiro" em balão (`LeashSay`), pílula
  "+1". Fugiu: Tiro corre para trás das pernas da Laís, treme; o jogo para de rolar até acalmar.
- **Amigo** (`FriendGreet`): o amigo entra andando no sentido contrário; ritmo verde ou toque nele
  = os dois se cheiram (pose `greet` dos dois), coraçãozinho, nome em pílula.
- **Fim**: bandeirinha; o Tiro senta; a tela escurece e abre a volta do passeio (A4).
- **Menos animação**: velocidade 0,75×, sem partículas, guia reta.
- **1º passeio (`to_park`)** é o tutorial, conduzido pelo próprio `LeashWalk` com
  `leash.json → tutorial` (não falha): pausa e explica cada coisa em um balão de madeira da Laís
  (`LeashTutorial`), com a mão animada do quintal: (1) "Segure o dedo: ele vem para perto"; (2)
  "Solte: ele vai explorar"; (3) cheiro: "Deixe ele cheirar!"; (4) susto: "Segure agora!" (se não
  segurar, ensina a acalmar); (5) fim: "Chegamos na Praça!". Passo salvo em `ParkState.leash_tutorial`.
- **Fim que muda de mundo**: `end_world` (Praça no `to_park`, Natureza na Trilha do Bosque): a volta
  do passeio ganha o botão verde `EnterWorld` ("Entrar na mata" / "Conhecer a Praça") que faz
  `Events.world_requested.emit(mundo, "")` com a transição de nuvens.

## A4. Volta do passeio (`WalkResultSheet`, E03)

O mesmo cartão `FrameCard` da volta do Deixar passear, com blocos novos acima dos achados:

- `LeashPaws`: três patinhas grandes (ganhas douradas, as outras contorno), entrando uma a uma.
- `CourageGain`: "+5 de coragem" + `CourageUi.bar(..., antes)` animando; se virou degrau, o
  medalhão novo pula e o texto vira "Agora ele é Valente!".
- `FirstRoute`: selo "Caminho novo!" (na 1ª vez).
- `FriendMet_<id>`: rostinho + "Conheceu a Pipoca!".
- Achados (`ResultFinds`) e botão único: `CloseResult` "Oba!" (ou `EnterWorld` verde e "Depois" amarelo).
- Fora do 1º do período: uma linha discreta "Coragem já contou nesta manhã" (`CourageUsed`).

## A5. Amigo (`FriendUi.tray`, E04)

Bandeja de hoje + **um botão**: `PlayDuo_<id>` "Brincar" (amarelo; verde se é o passo da história).
Bloqueado se já brincou na janela ("Brinca de novo daqui a 1 h 20"). Abrir a bandeja conta como
encontro (`greet_friend`). Linha `FriendLikes_<id>`: ícone do petisco preferido (para prato de leite:
o ícone do tipo + gota de leite, provisório).

## A6. Bolinha a dois (`YardPlay`, E04)

A Bolinha existente com `options.duo = "<amigo>"`: o amigo aparece sentado ao lado do Tiro no
começo; nos arremessos longos, os dois correm (o amigo usa o sprite de passeio dele, provisório o
pixel `characters/dog_<id>`); quem chega primeiro pega. Placar: "Tiro N · Pipoca M". Fim: cartão
do quintal de hoje + coraçãozinho se foi o primeiro da janela.

## A7. Entrada da trilha e Guia na Praça (E05)

- Objeto `park_trail` no `rooms/park.json` (provisório: placa de madeira do Sítio `figma_cadeado.png`
  + um portãozinho desenhado em código; arte na E10) no canto atrás do mirante, com
  `action: "place:trail"`. Antes do degrau 2: toque abre o botão bloqueado "Coragem: Corajosinho".
  Depois do passo `trail_guide`: abre o painel com o cartão da Trilha do Bosque (`LeashGo_forest_trail`).
  Depois do 1º passeio da trilha: vira atalho de viagem (`travel:nature`).
- O Guia fica em pé ao lado (ponto `npc_guide`), com o balão "!" de missão.

## A8. Natureza (E05)

- Volta para a Praça: lugar `park` (antes "Voltar para a vila").
- Áreas com `auto_grant`: o balão "+ preço" some; a área fechada mostra o cadeado e, no toque, o
  botão bloqueado com `auto_hint` ("Coragem 90 depois do Aventureiro").
- A coleta de pedrinhas aparece no Bosque (`Material_stone` na bandeja do Bosque).

## A9. Bancada e itens de madeira (E06)

Mesma `CookPanel` em modo crafting. Categorias (bolinhas por tipo de saída): Materiais (tábua,
tijolo, graveto), Para vender (caixote, banquinho, casinha, cerquinha), Para o Tiro (graveto de
mastigar), Ferramentas (vara de molinete, lanterna). A vara mostra o ícone da vara e o texto
"Pega carpa, pacu e tambaqui" na linha do efeito. Receita que já foi feita e é única (vara): some
da lista depois (`Database.recipe_unique`).

## A10. Carroça com pedidos de madeira (E06)

`OrdersUi.build_cart`: o pedido de madeira tem selo `WoodSeal` (tábua) e o cartão leva o ícone do
item; `CartLine_<i>` mostra o item ×N (sem ícone de tipo de prato, sem estrelas); a tábua
`OrderDetail` mostra `Need_<i>` tem/precisa; sem `StarBonus`. A ordem dos cartões: madeira por
último. Na lista de pedidos de prato, os de peixe grande/leite mostram o ingrediente-chave
(`WithIcon`) com o ícone do peixe/leite.

## A11. Banca da vovó (E06)

Aba Comprar ganha `Buy_fishing_line_pack` (carretel, 60). Igual ao resto da loja.

## A12. Inventar e Livro com leite e peixe grande (E06/E07)

- A janelinha de ingredientes mostra "Leite" e "Peixe grande" quando abertos (`opens`).
- Com um leite já no prato, os outros espaços mostram o leite apagado com a nota "Só um leite por
  prato" (`DishRules`); o cartão grande mostra o estado `blocked` com essa frase se o jogador forçar.
- Livro: páginas "Da lagoa funda" e "Do curral" (abas de tipo continuam), pratos com nome com
  a tigela do tipo + selo do ingrediente-chave.

## A13. Para crescer (E08)

`GrowthUi.group_of(req)` ganha o grupo **Passeios** (`GrowthGroup_walks`) com coragem, Passear
junto, caminhos e amigos; ícones: medalhão do degrau, patinha de passeio, placa de caminho, rosto
de amigo. Linha da coragem: `step_ring` com a fração até 70 e o medalhão no centro; detalhe na
janelinha: a régua `CourageUi.bar`. "Ir" de cada um → painel Passeios na Praça (ou amigo).

## A14. Mapa e seletor (E00/E05)

- Cartão da Praça: trancado até o passo 2 com "Passeie com a Laís até lá".
- Cartão da Vila: trancado com "Depois que o Tiro virar Aventureiro" (ponte: cap. 18).
- Cartão da Natureza: trancado com "Pela trilha atrás do mirante da Praça".
- `WorldSelector._shown`: confira que o seletor continua mostrando só os mundos abertos + o próximo
  trancado da história (hoje esconde os fechados até o Dentinhos).

## A15. Avisos e falas

- Degrau: `Notice` dourado (A1). Amigo novo: aviso info "Conheceu o Fred!" com o rosto.
- Missões novas usam `QuestReward` (já existe). Capítulos: cartão de capítulo de hoje.
- Nada de tela cheia nova fora do minijogo e da cerimônia do Aventureiro.

---

# Parte B — Arte pelo Scenario MCP

## B1. Como gerar (igual ao `docs/plans/arte_fase1/README.md`)

- Ferramentas: `mcp__scenario__models_list` / `recommend` → `model_schema_get` → `model_run` →
  `jobs_wait` → `asset_display` (mostrar) → `asset_download`. Antes: `memory_recall`.
  Se o projeto do Scenario pedir `task_id`, **pergunte ao Vitor** (nunca invente).
- Modelo: **GPT Image 2.5 Sunburst** (o mesmo das levas de dezembro), `quality` "medium",
  `width`/`height` 1536 (folhas) ou o indicado, `background` "transparent", `numOutputs` 1
  (**2 no piloto de cada folha**). Até 3 imagens de referência por folha.
- **Piloto antes de tudo**: a primeira folha de cada etapa (E09: folha P1; E10: folha P6) sai com 2
  opções; o Vitor escolhe (mostrar com `SendUserFile`); a escolhida vira referência das outras.
- Célula ruim: **não** refaça a folha; junte numa folha "correções" no fim.
- Fontes em `tools/art/praca_e_mata/fonte/<folha>.png`; recorte por `tools/praca_mata_art.py`
  (Pillow, `py -X utf8 -I`), molde de `tools/estacoes_v3_art.py` / `tools/tiro_anim_art.py`:
  tabela `SHEETS = {"P1.png": [(célula, destino, tamanho), ...]}`, `clean` do alfa fraco, recorte
  no conteúdo, **mesma escala para todos os quadros de um ciclo** (pés na mesma linha), Lanczos,
  prancha de conferência `build/screenshots/praca_arte/<folha>.png`.
- Depois: `godot --headless --path game --import` e `mipmaps/generate=true` nos `.import`
  novos; conferir que o import terminou com código 0.
- Custo esperado: ~10 folhas × ~5 CU + 5 cenários × ~5 CU + Praça (high, ~13 CU) + pilotos e
  correções ≈ **110 CU** (teto 150; acima disso, parar e avisar o Vitor).

## B2. Prompt base

Ícones e objetos (folhas P5–P8):

> A sprite sheet of 16 separate game icons arranged in a 4 by 4 grid, each icon centered in its own
> square cell with generous empty space around it, nothing touching the cell edges. Cozy hand-drawn
> cartoon illustration for a mobile farm game about a puppy: thick warm brown outline, soft smooth
> shading, a small white highlight on the upper left, warm saturated colors, gentle rounded shapes.
> Same style, lighting and line weight as the reference images. NOT pixel art, no text, no letters,
> no numbers, no labels, no grid lines, no background, no ground shadow. In reading order: 1) …, 16) ….

Animação de lado (folhas P1–P4): trocar o começo por

> A sprite sheet of 16 separate animation frames of the same character arranged in a 4 by 4 grid,
> side view facing right, same size and same ground line in every cell, …

## B3. Folhas

Ordem das células: esquerda → direita, de cima para baixo (é o contrato do script de recorte).

### P1 — Tiro Dentinhos de coleira, de lado (E09, **piloto**)

Referências: `ui/yard/anim/run_0.png`, `ui/yard/anim/catch_0.png`, retrato do Dentinhos
(`DogLook.pose_texture` da fase `teething`, corpo `young`). Descrição: "a small Yorkshire terrier
puppy (young body), tan and steel-blue coat, wearing a thin red collar with a leash ring".

1–6 `leash/tiro_walk_0..5` andando (ciclo)  · 7–8 `tiro_pull_0..1` puxando, corpo inclinado
9–10 `tiro_scared_0..1` encolhido tremendo, orelhas para trás · 11–12 `tiro_sniff_0..1` focinho no chão
13–14 `tiro_greet_0..1` rabo abanando, cheirando para a frente · 15 `tiro_proud` peito estufado
16 `tiro_sulk` sentado emburrado. Destino `assets/sprites/ui/leash/`, altura 160 px no maior quadro.

### P2 — Laís e a guia (E09)

Referência: `ui/stage/char_lais.png`, `ui/portraits/lais.png`. "the young woman Laís from the
reference, side view walking to the right, holding a leash handle in her front hand".

1–6 `lais_walk_0..5` · 7–8 `lais_kneel_0..1` ajoelhada acalmando (mão estendida) · 9 `lais_trip`
tropeçando de leve · 10 `lais_point` apontando · 11 `leash_handle` alça da guia · 12 `scent_glow`
brilho de cheiro no chão · 13 `calm_heart` coraçãozinho · 14 `paw_gold` patinha dourada (passeio)
· 15 `paw_empty` patinha contorno · 16 `flag_end` bandeirinha de chegada. Destino `ui/leash/`.

### P3 — Sustos (E09)

1–2 `scare_pigeons_0..1` (bicando, levantando voo) · 3–4 `scare_sprinkler_0..1` (parado, jorrando)
· 5–6 `scare_branch_0..1` (galho inteiro, estalando com lascas) · 7–8 `scare_bike_0..1` (bicicleta
com ciclista de lado, rodas em movimento) · 9–10 `scare_cat_0..1` (gato no muro sentado, arrepiado)
· 11 `warn_bubble` balão de madeira vazio para o "!" · 12 `dust_puff` · 13–16 sobra para correções.

### P4 — Amigos de lado (E09)

Referências: `ui/icons/friend_*.png`, `characters/dog_*`. Cada amigo: 2 quadros andando + 1
cheirando + 1 sentado. 1–4 Pipoca (vira-lata caramelo), 5–8 Fred (beagle velhinho, orelhão),
9–12 Mel (poodle creme, pompons), 13–16 Bolota (pug gordinho). Destino `ui/leash/friend_<id>_*.png`
(também usados na Bolinha a dois).

### P5 — Coragem e peças do minijogo (E09)

1–6 `courage_medal_0..5` medalhões dos degraus (madeira com patinha; 0 simples, 5 com folhas
douradas e estrelinha) · 7 `rhythm_bar` barra de madeira vazia (larga, 3 faixas lisas para pintar
em código) · 8 `rhythm_marker` marcador (osso) · 9 `progress_path` trilhinha de pegadas · 10
`progress_flag` · 11 `courage_ready` patinha dourada com brilho · 12 `buddy_ring` aro dourado ·
13 `sign_trail` placa de madeira em branco · 14 `route_ticket` plaquinha de caminho · 15–16 sobra.
Destino `ui/leash/` e `ui/courage/`.

### P6 — Itens e pratos novos (E10, **piloto**)

Referências: `ui/icons/item_carrot.png`, `item_fish_stew.png`, `item_plank.png`.
1 `item_first_leash` coleira vermelha com guia enrolada · 2 `item_fishing_line` carretel de linha ·
3 `item_crate` caixote de feira · 4 `item_stool` banquinho · 5 `item_birdhouse` casinha de passarinho ·
6 `item_garden_fence` cerquinha de jardim · 7 `item_lantern` lanterna de madeira · 8
`item_reel_rod` vara de molinete · 9 `dish_mingau_aveia_leite` · 10 `dish_papinha_cremosa` · 11
`dish_arroz_doce` · 12 `dish_biscoito_leite` · 13 `dish_picole_banana_leite` · 14
`dish_sopinha_peixe_grande` · 15 `dish_bolinho_peixe` · 16 `dish_papinha_do_lago`. Destino
`ui/icons/` (64 px) e `ui/recipe_book/` / `food_<id>.png` conforme o uso.

### P7 — Cenários dos caminhos (E09; 5 imagens, uma por caminho)

Não é folha: uma imagem **1536 × 1024** por caminho, "wide side-scrolling background for a 2D
mobile game, cozy hand-drawn style, horizon in the upper third, empty foreground path at the bottom
fifth, no characters, no text, seamless left and right edges". Gerar em **duas camadas** por caminho
(longe: céu e fundo; meio: objetos do caminho com fundo transparente) e uma faixa de chão
(1536 × 256, transparente). Caminhos: Volta na praça (gramado, bancos, chafariz), Rua das flores
(casinhas com jardim, canteiros), Trilha do Bosque (árvores altas, raízes, riacho no fundo), Pôr do
sol (praça no fim da tarde, céu laranja, postes acendendo), Mirante da Praça (subida com degraus de
pedra, cerca, vista do vale e da mata). O recorte acerta a emenda (blend de 64 px nas bordas) e
grava `ui/leash/bg_<rota>_far.png`, `_mid.png`, `_ground.png`. `to_park` usa a Volta na praça com
o portão do Sítio no começo (`bg_to_park_mid.png`, camada só com o portão).

### P8 — Praça ilustrada (E10)

Cena única no estilo da ilha do Sítio (`areas/farm/figma_cena.webp` como referência, mesma luz e
perspectiva 3/4), **1536 × 1536, quality high**: gramado da Praça com caminhos de pedra, chafariz
no meio, pet shop (casinha com toldo) e mesa de costura à esquerda, cantinho do treino (tapete e
cones) embaixo, banco de madeira, área do piquenique, portão dos passeios à direita, e no fundo um
**morrinho com o mirante** (deck de madeira com cerca) e, atrás dele, a **entrada da trilha** (arco
de galhos com uma placa em branco). Depois, peças separadas (folha de objetos): pet shop, mesa de
costura, banco base/conforto/acolhida (substituir `bench_*.png`), piquenique, portão dos passeios,
arco da trilha, mirante, placa. Gerador `tools/build_park.py` no molde de `tools/build_farm_figma.py`
(chão andável por BFS, obstáculos com a silhueta, recortes para o Tiro passar atrás, pontos
`dog_start`, `npc_nina`, `npc_guide`, `npc_dog_pipoca`, `walk_marker`, `friend_1`). Teste de
caminhada no molde do `farm_walk_test` (`park_walk_test`).

### P9 — Vacas (E10, só se faltar)

Conferir primeiro: a folha 5 da arte da primeira fase já trocou `areas/farm/cow.png`,
`cow_brown.png`, `cow_spotted.png`? Se sim, nada a fazer. Se não: 3 vacas × (de pé, comendo,
deitada) + 3 retratos para a loja do curral + balde de leite + garrafa (`item_milk` se ainda pixel).

## B4. Provisórios (até E09/E10)

Cada etapa que cria uma tela com arte provisória escreve uma linha em `PROVISORIOS.md`:
`<arquivo ou nó> | o que é hoje | folha e célula que substitui`. A E09/E10 só termina com a lista
zerada ou com o Vitor aprovando o que ficou.
