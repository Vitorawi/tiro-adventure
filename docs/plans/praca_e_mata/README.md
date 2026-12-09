# Plano "Praça e mata" — do Dentinhos ao Aventureiro

Plano de 08/12/2026. Desenho aprovado com o Vitor na conversa de 08/12 (doc de referência:
https://claude.ai/artifact/E39FaGWJTKvjEEND3Tf8Rh). Mapa do projeto: `CLAUDE.md`.

Arquivos deste plano:

| Arquivo | O que tem |
|---|---|
| `README.md` (este) | visão, decisões, regras, contrato de nomes, etapas, como orquestrar, andamento |
| `01_DESENHO.md` | regras e números: história passo a passo com falas, coragem, Passear junto, caminhos, amigos, Natureza, construções, pedidos de madeira, vara de molinete, peixe grande, leite, pratos, carroça, Para crescer, economia |
| `02_INTERFACE_E_ARTE.md` | cada tela nova ou mudada (nós, gestos, estados) e as folhas do Scenario (prompts, células, recorte) |
| `PROVISORIOS.md` | o que entra provisório até as etapas de arte (criado na etapa 00, cada etapa acrescenta) |
| `etapas/ETAPA_NN_*.md` | uma por sessão, com arquivos, passo a passo, não fazer, armadilhas, testes, capturas, pronto quando e **prompt pronto** |

## 1. Visão

Depois do Dentinhos, a história sai do Sítio pela **Praça**, não pela Vila. O Tiro aprende a
passear na coleira, faz amigos e ganha **coragem**. No meio da fase, corajoso o bastante, ele entra
pela trilha atrás do mirante e o **Bosque** abre. A madeira e as pedrinhas da mata fazem o Sítio
crescer: bancada, armazém, uma **vara de molinete** feita em casa (peixes maiores, pratos mais caros)
e o **curral**, com leite para pratos novos do Tiro e petiscos dos amigos. A fase fecha com o Tiro
virando **Aventureiro**. A Vila sai do caminho e volta depois, com plano próprio.

Quatro regras guiam tudo:

1. **Uma novidade por capítulo.** Cada capítulo abre um lugar, um amigo ou uma construção.
2. **A coragem é visível.** Uma régua de cinco degraus mostra o quanto ele perdeu o medo; cada degrau abre algo.
3. **O passeio é jogado, não só esperado.** O Passear junto (minigame de ~50 s na coleira) é a
   atividade central. O passeio por tempo (Deixar passear) continua para os dias de pressa.
4. **O que vem da mata volta para casa.** Madeira e pedra servem logo para construir no Sítio.

## 2. Decisões

O Vitor aprovou a direção. Os itens marcados **(padrão)** eram decisões em aberto no doc; o plano
segue o padrão proposto, e o Vitor pode trocar antes da etapa indicada sem refazer o resto.

| # | Decisão | Valor no plano | Muda até |
|---|---|---|---|
| D1 | Praça no Dentinhos, sem a encomenda | Praça abre pelo passo 2 do cap. 12 (primeiro Passear junto, que é a própria viagem) | — |
| D2 | Vila | Fechada nesta fase. **Ponte provisória:** abre no cap. 18 (logo depois do Aventureiro), porque os capítulos antigos que vêm depois ainda dependem dela. O plano futuro da Vila decide se ela fecha até o Mocinho | E03 |
| D3 | Os dois passeios (padrão) | Passear junto **e** Deixar passear; só o primeiro dá coragem cheia (uma vez por período) | E01 |
| D4 | Áreas da Natureza (padrão) | Abrem sozinhas: Bosque pela trilha (cap. 14), Prado com coragem 90 depois do Aventureiro, Caverna com coragem 110 + lanterna | E05 |
| D5 | Pedrinhas (padrão) | Coleta `pebbles` passa para o riacho do Bosque | E05 |
| D6 | Curral | Preço de hoje (420 + 6 tábuas). Quem paga são os **pedidos de madeira** e os pratos de peixe grande/leite na carroça | — |
| D7 | Pedidos de madeira (padrão) | Feixe 50, caixote 90, banquinho 80, casinha 120, cerquinha 160 | E06 |
| D8 | Leite (padrão) | 14º ingrediente (Laticínio, Cremoso), **no máximo 1 por prato**, só dentro de prato | E07 |
| D9 | Prato da fase (padrão) | 1 prato com leite + 1 ensopado de peixe no Para crescer | E08 |
| D10 | Favoritos (padrão) | Mel → biscoitinho de leite; Bolota → picolé de banana com leite | E07 |
| D11 | Brincar em dupla (padrão) | Bolinha a dois, reaproveitando a Bolinha do quintal | E04 |
| D12 | Ritmo (padrão) | Degraus 6/16/30/48/70; jogador regular chega ao 70 entre o 6º e o 8º dia; a E11 calibra | E11 |
| D13 | Patinhas no Aventureiro (padrão) | 5 dias bem alimentados **na fase** | E08 |
| D14 | Obras da Praça (padrão) | Banco e Piquenique esperam a Vila (seguem nos capítulos antigos renumerados) | E03 |
| D15 | Vara de molinete (padrão) | Bancada: 2 tábuas + 4 gravetos + 1 carretel de linha (60 moedas na banca da vovó); Peixe grande vira ingrediente novo | E06 |
| D16 | Passear junto × Deixar passear (Vitor, 08/12) | Passear junto rende o passeio cheio (moedas, experiência de aventura, felicidade/higiene); Deixar passear, nos caminhos que têm Passear junto, dá só `leash.json → free_xp_factor` (0,5) da experiência, para valer mais ir junto. A E11 pode baixar mais se a fase ficar rápida | feito 08/12 |

Correções do doc feitas ao detalhar (o motor não permitia o que estava lá):

- **Biscoito tem exatamente 2 ingredientes.** Biscoitinho de leite = aveia + leite; Bolinho de peixe = peixe grande + aveia (sem ovo).
- **Lanterna sem cobre.** Cobre só existe na Caverna, que precisa da lanterna. Lanterna = 1 tábua + 2 tijolos + 1 pedrinha brilhante (`shiny_pebble`, achado do Mirante da Praça).
- **Acalmar não pode valer mais que segurar.** Segurar a guia no susto = +1; acalmar depois de fugir = +1; os dois somam no mesmo teto de +2 por passeio. Só os dois sustos da história (Pipoca no cap. 13, bicicleta no cap. 17) valem +2 fixos.
- **"Degrau ao fim do capítulo"** vira um objetivo `courage` no último passo de cada capítulo (12, 13, 14, 16, 17), visível com barra e Ir → Passeios. Nada de missão trancada por requisito invisível.
- **Pôr do sol** perde o horário 17h–21h (nos dois passeios); só a foto especial mantém o horário.
- **Cumprimentar não dá coração.** O encontro conta e dá coragem na 1ª vez; corações seguem só pelo petisco, como hoje (não mexe na economia dos amigos).
- **Favorito não fica escondido.** Hoje cada amigo aceita um petisco só (`likes`), mostrado no painel; a fase mantém isso e só troca o petisco da Mel e do Bolota por pratos com leite.
- **A Mel chega antes do leite** (cap. 15): o encontro vale no cap. 15; o primeiro petisco dela vem no cap. 16.
- **O Bolota chega no degrau 3** (cap. 16, depois do mingau com leite); o degrau 4 abre o Mirante e o passeio em dupla.

## 3. Regras para todas as etapas

- **Uma etapa por sessão**, na ordem. Não comece a seguinte sem o "Pronto quando" da anterior.
- Leia antes: `CLAUDE.md`, este README, a sua etapa inteira e as seções do `01_DESENHO.md` e do
  `02_INTERFACE_E_ARTE.md` que ela cita.
- **Ação passa pelo `GameState`**: devolve `""` ou o motivo; tem `*_error()` igual. Estado novo em
  `scripts/state/` com `to_dict/from_dict/reset`. Sinais globais só em `Events`.
- **Conteúdo em JSON**, nada de número de balanceamento no código.
- **Saves sempre zerados:** quando o formato mudar, `SAVE_VERSION` +1 (hoje 42), sem migração nem teste de save antigo.
- **Interface:** padrão v2 (moldura do fogão `CookV2`, `FramePanel`, `FrameCard`, `ShopV2`), um só botão verde por tela, bloqueio = botão bloqueado que explica no toque, texto ≥ 12 px, alvos ≥ 44 px, sem "✓" em texto. Minijogos de tela cheia seguem o `YardPlay`: z 4, `set_row2_blocker`, `set_hud_hidden`, aba/Esc/voltar = `cancel()` sem gastar nada.
- **Visual e simples:** ícone + número, uma linha de texto, falas curtas no tom de cada personagem.
- **Arte provisória** (formas em código ou sprites existentes) até as etapas 09 e 10; registre cada uma em `PROVISORIOS.md` (criado na E00). Arte nova **só pelo Scenario MCP** (ver `02_INTERFACE_E_ARTE.md`, parte B).
- **Testes por nível** (`tools/test.ps1`): toda etapa roda `-Level etapa -Exact -Tests <novo>,<afetados> -KeepGoing`, primeiro **antes** de editar (linha de base) e depois. Portão (`-Level portao`) só nas etapas 05 e 11. Campanha só na 11. Teste novo entra em `suite` e na área certa de `tools/test_areas.json` (área nova `park` criada na E00).
- Falhas antigas: anote o nome e a mensagem no registro da etapa; não as conserte fora do escopo.
- **Capturas** sem `--headless`, nas três resoluções (360×780, 390×844, 412×915), em `build/screenshots/praca_NN/`. Abra os PNGs e confira antes de dizer pronto.
- **Sem commit, push ou publicação.** Ao terminar: registro curto na seção 7 deste README, uma linha em `docs/ROADMAP.md` ("Estado atual") e uma linha curta no bloco do plano em `CLAUDE.md` = `AGENTS.md` (os dois iguais).

## 4. Contrato de nomes

Nomes que uma etapa cria e outra usa. Não renomeie sem atualizar este quadro.

### Dados

| Nome | Onde | Criado em |
|---|---|---|
| `data/courage.json` (`Database.courage`) | degraus, fontes, aberturas por pontos | E00 |
| `data/leash.json` (`Database.leash`) | regras do Passear junto, sustos, cheiros, tutorial | E01 |
| `walks.json → walks.<id>.leash` | bloco do caminho no Passear junto | E01 |
| `walks.json → walks.to_park`, `forest_trail`, `park_lookout` | caminhos novos (dados na E01; ligados na E03/E05/E08) | E01 |
| `progression.json → upgrades.<id>.auto_grant` | construção que abre sozinha por requisitos | E05 |
| `progression.json → cart_catalog.<id>.items` + `"kind": "wood"` | pedido de itens na carroça | E06 |
| `dishes.json → ingredients.peixe_grande`, `.leite`, `categories.laticinio`, `ingredients.<id>.max_per_dish` | motor de pratos | E06/E07 |
| `friends.json → settings.duo`, `friends.<id>.greet` (frase do encontro) | Bolinha a dois e cumprimento | E04 |
| `friends.json → friends.<id>.likes` = `dish:<tipo>:<ingredientes>` | favorito que é prato | E07 |

### Estado e funções (`GameState`)

| Nome | Faz | Criado em |
|---|---|---|
| `ParkState` (`scripts/state/park_state.gd`, chave `park` do save) | `courage_period`, `level_seen`, `routes`, `leash_best`, `leash_open` (rodada em andamento), `leash_tutorial`, `calm_story` | E00 |
| `courage() / courage_level() / courage_info() / courage_name(n)` | pontos, degrau 0–5, resumo para a UI | E00 |
| `_gain_courage(source, amount) -> int` | única entrada de pontos; conta `courage`, emite sinais, degrau → momento `brave` | E00 |
| requisito `{"courage": N}` e `{"courage_level": n}` em `requirement_error` | trava por coragem | E00 |
| objetivo `{"type": "courage", "key": "<degrau>", "target": pontos}` | último passo de cada capítulo | E00 |
| `leash_walk_error(route) / start_leash_walk(route, buddy := "") -> Dictionary / leash_walk_finish(id, report) -> Dictionary / cancel_leash_walk(id)` | motor do Passear junto (`buddy` na E08) | E01 |
| `_note_route(id)` | conta caminho; 1ª vez → `routes` e coragem (rotas `leash_only` não contam) | E00 |
| `_sync_auto_grants() -> bool` | concede `auto_grant` (tick e ao carregar) | E05 |
| `play_duo_error(friend) / start_duo(friend) / duo_finish(...)` | Bolinha a dois | E04 |
| `_friend_like_item(id)` | petisco preferido como item ou chave de prato `dish:<tipo>:<ingredientes>` | E07 |
| `greet_friend(id)` | cumprimento no passeio | E04 |

### Sinais (`Events`)

`courage_changed(points: int, gained: int, source: String)`, `courage_level_up(level: int)` (E00),
`leash_walk_finished(result: Dictionary)` (E01), `friend_met(id: String)` (E04).

### Contadores (`_count`)

`courage` (pontos), `courage_level:<n>`, `leash_walk`, `leash_walk:<rota>`, `leash_paws`,
`leash_scare_held`, `calm`, `route:<rota>` (qualquer jeito de passear), `routes` (caminhos
diferentes), `friend_met:<id>`, `friend_greet:<id>`, `friend_favorite:<id>`, `play_duo`,
`play_duo:<id>`, `cook_with:<ingrediente>`, `feed_with:<ingrediente>`, `cook_named:<id>`,
`feed_named:<id>`, `cart_item`,
`cart_item:<item>`, `cart_wood`.

### Missões (ids)

| Cap. | ids (ordem) |
|---|---|
| 12 | `park_leash`, `park_first_walk`, `park_meet_nina`, `park_more_walks` |
| 13 | `park_pipoca`, `park_duo`, `park_talk`, `park_flowers` |
| 14 | `trail_fred`, `trail_guide`, `trail_walk`, `trail_wood`, `trail_pebbles` |
| 15 | `main_4_bench`, `build_planks`, `main_4_materials`, `build_chew`, `cart_crate`, `build_reel_rod`, `park_mel` |
| 16 | `farm_cow_barn`, `farm_first_cow`, `farm_milk`, `farm_milk_porridge`, `lais_fish_stew`, `park_bolota` |
| 17 | `lookout_scare`, `lookout_roll`, `lookout_walk`, `growth_6_explorer` |

`main_4_bench`, `main_4_materials`, `lais_fish_stew` e `growth_6_explorer` são ids que **já existem** e mudam de capítulo (outros sistemas apontam para eles).

### Itens novos

`first_leash` (keepsake), `fishing_line`, `crate`, `stool`, `birdhouse`, `garden_fence`, `lantern`.
Já existem e passam a ser usados: `stick`, `plank`, `brick`, `wood`, `stone`, `shiny_pebble`, `milk`, `fish_carp/pacu/tambaqui`, `fish_stew`.

### Interface (classes e nós principais)

| Nome | Onde | Etapa |
|---|---|---|
| `CourageUi` (`scripts/ui/courage_ui.gd`): `bar(largura, pontos_antes := -1)`, `medal(n, px)`, `level_text(n)` | régua reutilizável | E00 |
| `LeashWalk` (`scripts/ui/leash_walk.gd`), nós `LeashStage`, `LeashTiro`, `LeashLais`, `LeashLine`, `RhythmMeter`, `RhythmMarker`, `LeashProgress`, `LeashScent_<i>`, `ScareWarn`, `CalmRing`, `FriendGreet`, `LeashHint`, `LeashExit`, `LeashTutorial` | minijogo | E02 |
| `WalksUi`: `LeashGo_<rota>` (verde), `StartWalk_<rota>` (amarelo), `LeashBest_<rota>`, `CourageStrip`, `CourageReady`, `Locked_LeashGo_<rota>`, `LeashBuddy` (E08) | painel Passeios | E02 |
| `WalkResultSheet`: `LeashPaws`, `CourageGain`, `CourageBar`, `FirstRoute`, `CourageUsed`, `EnterWorld` | volta do passeio | E02 |
| `FriendUi.tray`: `PlayDuo_<id>`, `FriendLikes_<id>` | amigo | E04 |
| `CartLine_<i>` com item, `WoodSeal` | carroça | E06 |
| `GrowthGroup_walks` | Para crescer | E08 |

## 5. Etapas

Ordem: primeiro os sistemas (coragem e Passear junto, testáveis sozinhos), depois a história
capítulo por capítulo (cada etapa deixa o seu capítulo jogável), depois a arte e o ritmo.

| Etapa | Arquivo | O que faz | Pronto quando |
|---|---|---|---|
| 00 | `etapas/ETAPA_00_coragem.md` | `data/courage.json`, `ParkState`, pontos e degraus, requisito e objetivo `courage`, aviso dourado, régua `CourageUi`, fontes que já existem | Teste sobe os degraus com ações reais |
| 01 | `etapas/ETAPA_01_passear_motor.md` | `data/leash.json`, `LeashRules`, plano por semente, `start/finish` com validação, coragem por período, achados, eventos de história, contadores | Teste puro do motor passa |
| 02 | `etapas/ETAPA_02_passear_tela.md` | Tela `LeashWalk` (provisória), painel Passeios com Junto/Deixar, volta com régua e patinhas, tutorial do primeiro passeio | Joga por toque nas três resoluções |
| 03 | `etapas/ETAPA_03_reordenar_cap12.md` | 30 passos novos (caps. 12–17), antigos viram 18–25, Vila/moinho/queijaria fora do caminho, Praça pelo 1º passeio, cap. 12 jogável | Save novo vai do Dentinhos ao fim do cap. 12 sem beco |
| 04 | `etapas/ETAPA_04_cap13_pipoca.md` | Cap. 13: Pipoca no passeio (susto e acalmar), cumprimentar, Bolinha a dois, Fala, Rua das flores | Cap. 13 joga do início ao fim |
| 05 | `etapas/ETAPA_05_cap14_trilha.md` | Cap. 14: Fred, Guia na trilha, Trilha do Bosque que termina na mata, `auto_grant`, pedrinhas no Bosque, volta pela Praça. **Portão** | Entra na mata pelo passeio e coleta madeira e pedra |
| 06 | `etapas/ETAPA_06_cap15_bancada.md` | Cap. 15: bancada, tábuas, armazém, graveto, itens de madeira, pedidos de itens na carroça, carretel, vara de molinete, Peixe grande, Mel | O Sítio cresce com o material da mata |
| 07 | `etapas/ETAPA_07_cap16_leite.md` | Cap. 16: curral, vaca, trigo, leite no motor (1 por prato), cinco pratos com leite, pedidos com leite, ensopado, Bolota e favoritos | Leite vira prato do Tiro e petisco de amigo |
| 08 | `etapas/ETAPA_08_cap17_aventureiro.md` | Cap. 17: bicicleta, Rola, Mirante, passeio em dupla, Para crescer novo, Prado e Caverna pela coragem, lanterna, capítulos 18+ andando | Chega ao Aventureiro e o resto não trava |
| 09 | `etapas/ETAPA_09_arte_passeio.md` | Scenario: Tiro de coleira, Laís, sustos, amigos, cenários dos caminhos, peças da coragem (piloto P1 com o Vitor) | Minijogo sem provisórios |
| 10 | `etapas/ETAPA_10_arte_praca_sitio.md` | Scenario: Praça ilustrada (cena única + `build_park.py`), itens e pratos (piloto P6), vacas se faltar | `PROVISORIOS.md` vazio ou aprovado |
| 11 | `etapas/ETAPA_11_ritmo.md` | Robô por sessões, ajuste só de JSON, portão, campanha, roteiro do celular, `RESULTADOS.md`, `FUTURO.md` | Regular chega ao Aventureiro em 6–8 dias; portão e campanha PASS |

Durante as etapas 03 a 08, testes antigos que dependem de capítulos ainda não jogáveis podem falhar:
anote "esperada até E0N" no registro; a campanha (`progression_test`) só volta a passar na E11.

## 6. Como orquestrar (Claude acompanhando)

Implementação vai para **subagente Sonnet**; o Claude principal planeja, revisa e acompanha.

1. Para cada etapa: abra um subagente (`Agent`, `subagent_type: general-purpose`, `model: sonnet`)
   com o **prompt pronto** do fim do arquivo da etapa. Ele já manda ler `CLAUDE.md`, este README e a etapa.
2. Enquanto ele trabalha, não edite os mesmos arquivos.
3. Quando ele voltar: leia o registro que ele deixou (seção 7), o `git diff --stat`, rode a lista de
   testes da etapa e **abra as capturas**. Confira os itens de "Pronto quando" um a um.
4. Se algo faltou, mande de volta ao **mesmo** subagente (`SendMessage`) com a lista objetiva.
5. Etapas de arte (09, 10): o subagente para depois do **piloto** (P1 na E09; P6 e a cena da Praça
   na E10) e devolve as imagens; mostre ao Vitor (`SendUserFile`) e só mande continuar com a escolha
   dele. Se o Scenario pedir `task_id`, pergunte ao Vitor.
6. Portões (05 e 11): rode o nível `portao` você mesmo e registre o resultado.
7. Só depois do "pronto" abra a etapa seguinte. Nada de commit sem o Vitor pedir.

## 7. Andamento

(cada etapa acrescenta uma linha: data, o que ficou pronto, testes, falhas antigas, pendências)

- 08/12/2026: plano escrito. Nenhuma etapa iniciada.
- 08/12/2026: **etapa 00 (Régua de coragem) concluída, local, sem commit.** `data/courage.json` (6 degraus 0/6/16/30/48/70, além-do-Prado 90/110, fontes), `ParkState` (chave `park`, `SAVE_VERSION` 43, saves zerados), `GameState.courage/courage_level/courage_name/courage_points_for/courage_info/_gain_courage/_note_route`, contadores `courage`, `courage_level:<n>`, `route:<id>`, `routes`, `Events.courage_changed/courage_level_up`, requisitos `courage`/`courage_level`, objetivo `courage` (`TaskHelp`, `Places.goal_target`, `ProgressionUi.goal_row`), `CourageUi.bar/medal`, aviso dourado do degrau, DEV → Praça, `Database.courage_problems`. Passeio livre dá +1 e 1ª vez de caminho +3; truque aprendido (Dentinhos+) +2. Testes PASS: courage_test (novo), walks, walk_return, park, tricks, trick_lesson, moments, content, dev_tools, saves, texts (sem falhas antigas). Capturas `build/screenshots/praca_00/`. Pendente: pulinho/brilho do Tiro ao subir de degrau e medalhões em arte (provisórios em `PROVISORIOS.md`); a régua ainda não está colocada nas telas Passeios/Para crescer (etapas seguintes).
- 08/12/2026: **etapa 01 (Passear junto: motor) concluída, local, sem commit.** `data/leash.json` (+ `scent_range/scare_range/gaps`, `stale_seconds`, `route` nos `story_events`, susto `friend_jump`), `Database.leash/leash_problems`, `scripts/state/leash_rules.gd` (`plan` determinístico por semente — sustos sorteados antes dos cheiros —, `validate`, `paws`, `period_key`), `GameState` seção "Passear junto" (`leash_walk_error/start_leash_walk/leash_walk_finish/cancel_leash_walk/dev_leash_walk`; rodada em `park.leash_open`, id `<rota>_<seg>_<n>`, relógio de parede conferido ≥ `min_seconds - 2`, tutorial aceita relatório incompleto), `walks.json → leash` em `park_loop/flower_street/sunset_walk` e caminhos novos `to_park` (`leash_only`, o Deixar passear recusa), `forest_trail`, `park_lookout` (`hidden_list`: fora das listas de Passeios), fonte de momento `leash_sniff` (cheiro "sem nada" na 1ª rodada do dia), `ParkState.leash_day`, `Events.leash_walk_finished`, DEV → Praça (perfeito/ruim), `SAVE_VERSION` 44. Testes PASS: leash_test (novo, 14 blocos), courage, walks, walk_return, park, pending_gifts, content, dev_tools, saves, texts (linha de base antes também 100% PASS; sem falhas antigas). Pendências/decisões: requisitos antigos de `park_loop/flower_street/sunset_walk` NÃO mudaram (a seção 7 do desenho muda na etapa 03, junto com a história; o Passear junto usa `walk_lock_error`, que já ignora horário); Mel dobrar achados e `buddy` ficam para a E08; `greet_friend` só é chamado se existir (E04); o Passear junto não dá `_moment_source("walk")` nem `needs`/XP do Deixar passear. Exemplo de plano (`park_loop`, semente 4242, amigo liberado): `{"duration":50,"events":[{"i":0,"kind":"scent","t":0.21},{"i":1,"kind":"scare","id":"pigeons","t":0.33},{"i":2,"kind":"scent","t":0.5},{"i":3,"kind":"friend","id":"pipoca","t":0.6},{"i":4,"kind":"scent","t":0.69},{"i":5,"kind":"scent","t":0.79}],"seed":4242,"story":{}}`.
- 08/12/2026: **etapa 02 (Passear junto: tela) concluída, local, sem commit.** `scripts/ui/leash_walk.gd` (`LeashWalk`: `start/open/cancel/tick`, z 4, HUD escondido, aba/Esc cancelam e devolvem a energia; segurar = ritmo cai, soltar = sobe, faixa verde 0,3–0,72, cheiro, susto com aviso de 1 s, Tiro travado se acalma com o dedo 1,2 s, amigo cumprimentado no verde ou por toque, tutorial de 5 passos salvo em `park.leash_tutorial`), textos em `leash.json → texts`, `GameState.advance_leash_tutorial/leash_courage_ready/leash_period_id/dev_leash_ready`, ação `leash:<id>` em `Places` (run/go/goal_target), `WalksUi` com `LeashGo_<id>`/`Locked_LeashGo_<id>`/`LeashBest_<id>`/`CourageStrip`/selo `CourageReady`, `WalkResultSheet` com `LeashResult` (patinhas, `CourageGain`, `CourageUsed`, `FirstRoute`, `FriendMet_<id>`, `EnterWorld` verde + `CloseResult` Depois), DEV → Parque abre o minijogo. Testes: `leash_ui_test` (8 casos), `leash_test`, `courage_test`, `walks_test`, `park_test`, `walk_return_ui_test`, `notice_test`, `ui_style_test`, `texts_test` PASS; `text_budget_test` FAIL só por overrides de fonte antigos (dog_world, room, fishing_game, cook_v2, fish_result, meal_ui, yard_play, perf_recorder), nenhum dos arquivos novos. Capturas nas três resoluções e GIF em `build/screenshots/praca_02/` (`tests/leash_shots.gd`, `tools/leash_gif.py`). Arte provisória em `PROVISORIOS.md`. Pendências: postal do caminho ainda é o da Praça (borda desfocada pré-existente do `postcard_frame`), arte final na etapa 09, ainda sem caminho aberto pela história (etapa 03).
- 08/12/2026: **etapa 03 (Reordenar a história e jogar o capítulo 12) concluída, local, sem commit.** `SAVE_VERSION` 45 (saves zerados). Capítulos 12–17 novos (30 passos principais) e antigos 12–20 viram 18–25; `lais_forest` e `main_4_nina_chest` saíram, `guide_pebbles` e 27 missões novas entraram (105 principais, 182 no total); `chapters` com 25 entradas (cap. 11 entrega `first_leash`). Praça abre no primeiro Passear junto, Natureza pela trilha, Vila só no capítulo 18. `WorldSelector._hidden` (só Casa e Sítio antes do cap. 12; depois os trancados com `map_locked_hint`; `Places.unlock_hint` usa a dica do mapa). DEV `_dev_complete_quest` conta `leash_walk:*` e Coragem. Teste novo `praca_story_test`, capturas `tests/praca_story_shots.gd` → `build/screenshots/praca_03/` (3 resoluções, abertas).

  **Tabela de capítulos (antes → depois):**

  | antes | depois | conteúdo |
  |---|---|---|
  | 12 | 18 | `lais_village`, `first_sale`, `main_2_order` (Vila, feira, encomendas) |
  | 13 | 15 | `main_4_bench`, `main_4_materials` (`main_4_nina_chest` e `lais_forest` removidos) |
  | 14 | 16 / 17 / 19 | `lais_fish_stew` 16, `growth_6_explorer` 17 (ordem 40), `main_5_pickaxe`/`stone_path`/`main_5_cooking`/`main_5_bricks`/`explorer_6_eggs` 19 |
  | 15 | 20 | `market_day`, `main_6_commerce`, `own_business` |
  | 16 | 21 | `main_7_orchard`, `deep_earth`, `main_7_greenhouse`, `young_8_shampoo` |
  | 17 | 22 | `main_8_fiber`, `main_8_building`, `atelier_open`, `young_9_milk`, `lais_shiny_coat`, `growth_9_young` |
  | 18 | 23 | `community_10_*` (Banco da Praça) |
  | 19 | 24 | `community_11_*` (Jardim, Piquenique, Tiro) |
  | 20 | 25 | `community_12_*` + `growth_12_adult` |
  | novo | 12–17 | coleira/Praça/Nina (12), Pipoca (13), trilha/Guia (14), bancada/armazém/caixote/vara/Mel (15), curral/leite/Bolota (16), mirante (17) |

  Outros arquivos (só requisitos): `worlds.json` (Praça `stats leash_walk:to_park`, Natureza `leash_walk:forest_trail`, Vila `chapter 18`, lugares e `map_locked_hint`), `rooms/nature.json` (zona da Vila → Praça), `rooms/village.json` (portão saiu), `rooms/park.json`, `npcs.json`, `friends.json` (coragem 1/3/2/3), `walks.json` (novos caminhos e requisitos), `crops.json` (trigo pede `farm_first_cow`), `growth.json` (explorer 17, young 22, adult 25 e linha `leash`), `recipes.json`, `config.json` (galinheiro `story_day 4`, curral `cart_crate`, moinho/queijaria cap. 18), `finds.json`, `week_routine.json`, `week_tutorials.json`, `progression.json` (upgrades, atividades, lojas, truques, `features.weekly` etc.). Decisões: `first_leash` é entregue por `week_delivered` que lê qualquer fase (a 08 deve manter a linha `leash` do Aventureiro); `park_mel` usa `flower_street`; prêmios das missões `shared_with` seguem a tabela; `reel_rod_pack` fica no capítulo 18 até a etapa da bancada (então `build_reel_rod`/`merchant_fishing` do cap. 15 só se cumprem de verdade depois dela).

  **Testes (PASS):** praca_story, content, texts, journey, week_story, ato3_chapters, growth_story, park, walks, worlds, market, customers, nature, nature_routes, friends, npc_lines, quest_reward, animals_chain, fishing_rod2, fishing_rod3, keys, treasure, bench, garden_picnic, festival, growth, leash, leash_ui, courage; extras PASS: animals, animals_slots, care_story, petshop, tricks, absence, chest, mood, walk_return, walk_return_ui. Falhas antigas inalteradas: `tasks_test` (Humor do Tiro, Rolagem) e `world_selector_test` (toque no fundo, pinça, feira). Os dois testes que ficaram pendentes (`warehouse_test`, `dev_tools_test`) foram ajustados em seguida e passam, junto com `shop_test` (`lais_forest` → `trail_walk` na oferta do dia).

  **Testes ajustados e por quê:** `journey_test` (pares 19, capítulo 22 do ateliê, objetivo Coragem no `_satisfy`, trilha para as pedras), `week_story_test`/`week_story_route.gd`/`week_story_shots.gd` (a semana termina com `park_leash`, não com a Vila), `ato3_chapters_test` (25 capítulos, capítulo 12 novo, Vila no 18), `growth_story_test` (capítulos 17/22/25, 105/182, fluxo da Praça, Rola por coragem), `park_test`/`walks_test`/`absence_test`/`chest_test`/`courage_test`/`friends_test`/`mood_test`/`petshop_test`/`tricks_test`/`walk_return*_test`/`trick_gesture_shots.gd` (abertura da Praça agora é `park_leash` + `park_first_walk` + `leash_walk:to_park`; coragem para Flores/Pipoca/Mel; Rola por coragem 4; Nina com ordens novas; recompensas da tabela), `worlds_test`/`nature_test`/`nature_routes_test` (Natureza pela trilha, jump para o 17), `world_selector_test` (dicas novas e seletor por fase), `market_test`/`npc_lines_test`/`fishing_rod2_test`/`fishing_rod3_test`/`treasure_test`/`animals_*`/`tasks_test`/`festival_test`/`leash*` (capítulo 18+, `dev_content_day`, novas ordens e capítulos); nenhum teste foi apagado.

  **Ajustes de acompanhamento (08/12/2026):** `warehouse_test` (31 falhas → PASS): `_chapter_five` começa no capítulo 15 pela bancada (jump 14, fase Aventureiro para a Caverna), o armazém pede `main_4_bench` (antes `lais_forest`), `guide_meet`/`guide_wood` chegam pelos aliases da trilha, a caverna pede `growth explorer` (antes capítulo 13), `main_4_materials` virou só "armazém" (a madeira ficou na bancada: bancada 160 moedas + 6 madeiras, depois armazém 40 + 4 + 2, `build_planks` por `dev_complete_quest`), `storage_first_delivery` pede o capítulo 18 (`dev_content_day(18)`), `_setup_upgrades` usa jump 15. `dev_tools_test` (5 → PASS): concluir `main_2_order` agora abre `main_5_pickaxe` (era `main_4_nina_chest`) e o salto de capítulo vai ao 18 (alvo `cave_open`, no lugar de `workbench`). `shop_test`: oferta do dia abre após `trail_walk`. `progression_test` (campanha, não rodado): salto 13 → 14. `warehouse_shots.gd`: `trail_walk` no lugar de `lais_forest`. Nenhuma verificação foi apagada: cada uma trocou pela equivalente na ordem nova.
- 08/12/2026: **etapa 04 (Capítulo 13: a Pipoca, cumprimentar e Bolinha a dois) concluída, local, sem commit.** `GameState.greet_friend/greet_friend_error/friend_met` (1ª vez: `friend_met:<id>` + coragem `friend_first` + `Events.friend_met` + aviso info "Conheceu a Pipoca!" com o rosto, via `notice_requested(..., "friend:<id>")` tratado em `Notice._icon_for`; depois só `friend_greet:<id>`; nunca dá coração; `friends.json → friends.<id>.greet` e `article`). `_forced_friend()`: passo ativo (inclusive o principal `shared_with`) com objetivo `friend_met:`/`friend_gift:` de amigo visitante liberado e ainda não cumprido vira o visitante da janela. **Achado:** `active_steps()` omite o passo principal `shared_with`, então `_leash_story` nunca achava `park_pipoca`; agora soma `current_main_quest()`. Bolinha a dois: `duo_settings` (`friends.json → settings.duo`: `window_hours` 3, `friend_catch` 0,33, `far_ratio` 0,6; não foi para `growth.json`), `play_duo_error/start_duo/duo_finish`, `landing.friend` sorteado por semente (rodada+arremesso) nos pousos com alcance ≥ 60%, o amigo pega e leva a pontuação (Tiro 0, sem "Pula!"), `FriendState.entry.duo_window` (uma por amigo por janela), contadores `play_duo`, `play_duo:<id>`, mesmo limite/prêmio/momento de Esperteza da Bolinha (a Esperteza já vem do `_finish_yard_round`; não há fonte nova). `YardPlay.start("ball", amigo)` com `YardFriend` (sprite pixel em escala inteira, senta ao lado do tapete e corre atrás da bolinha), placar "Tiro N · Amigo M", sem "Jogar de novo". `FriendUi.tray`: `greet_friend` ao abrir, `FriendLikes_<id>`, `PlayDuo_<id>` (verde no passo `park_duo`, senão amarelo; bloqueado com o motivo e o tempo) e "Dar petisco" amarelo enquanto o passo da dupla está ativo. `LeashWalk`: Pipoca pulando ao se aproximar, "Calma, é só a Pipoca!" (`leash.json → texts.story_say/story_hint`), depois dos dois se cheirando (1,8 s) e a frase `greet`; cartão de volta "Conheceu a Pipoca!". Lições `leash_panel`, `courage_bar`, `duo` com `"late": true` (**`WeekTutorial` escondia tudo a partir do Dentinhos**; só as `late` seguem depois). Capítulo 13 jogado com ações reais (Passear junto com Pipoca → Bolinha a dois → Fala → Rua das flores com coragem 16 → capítulo 14 ativo). Testes PASS: praca_friends_test (novo, suite + áreas park/friends), praca_story, friends, tricks, trick_lesson, leash, leash_ui, courage, puppy_ball, play_week, week_tutorial (contagem de lições 39 → 42), content, texts, walks, park, walk_return_ui; linha de base antes: 13 PASS, sem falhas antigas. Capturas `build/screenshots/praca_04/` (a pipoca pulando, b Tiro travado, c os dois se cheirando, d volta "Conheceu a Pipoca!", e bandeja, f/g/h Bolinha a dois, i aviso "Conheceu o Fred!", j lição duo; 3 resoluções, abertas). Pendências: Pipoca de susto/amigos continuam sprite pixel provisório (E09/E10); a Bolinha a dois ainda não dá "coraçãozinho"; o balão da lição `duo` cobre a dica de bloqueio do "Dar petisco".
- 08/12/2026: **etapa 05 (Capítulo 14: a trilha e o Bosque) concluída, local, sem commit.** Motor `auto_grant` em `progression.json → upgrades` (`forest_open`/`meadow_open`/`cave_open`, custo 0, `auto_grant` com `stats`/`growth`/`courage`/`items`, `auto_hint`, `auto_notice`), concedido por `GameState._sync_auto_grants()` (no `update_week` e no `_changed_inner`, mesmo caminho do pomar; aviso dourado uma vez em `progress.seen[auto_notice:<id>]`); `upgrade_error` devolve "Abre sozinho: ..." e `buy_upgrade` não compra mais. Bosque abre com `leash_walk:forest_trail` ≥ 1; Prado (Aventureiro + coragem 90) e Caverna (Aventureiro + coragem 110 + `lantern`, item que chega na etapa 08) já deixados prontos. Pedrinhas (`pebbles`) agora são do Bosque (`place walk`, `owned [forest_open]`; `trees.resources` = wood/stone/hardwood) e a escolha de rota por material passou a considerar o local (`default_gathering_route/eligible_routes/best_route/route_choice(..., site)`), então a Caverna mantém as rotas de pedra dela. O Guia mora na Praça (`park.npcs`, ponto `npc_guide`) e na Natureza (`Database.npc_world` prefere o mundo aberto; `npc_view` resolve serviços em qualquer mundo do NPC); objeto `park_trail` (portão provisório `trail_gate.png`) + lugar `trail` (painel: `WalksUi.trail_panel()` = cartão único da `forest_trail`, bloqueado pela coragem/missão ou, depois do 1º passeio, atalho para a Natureza); lição `trail` (`quest trail_walk`, day 14, `late`, mão no portão `@trail`; 43 lições). Testes PASS: praca_trail_test (novo), nature, nature_routes, worlds, warehouse, dev_tools, content, week_tutorial (42 → 43), ato3_help (≤ 43), walks, npc_lines, leash_ui. Capturas `build/screenshots/praca_05/` (a Praça com portão e Guia, b/c painel da trilha bloqueado e liberado, d galho estalando, e volta com "Entrar na mata", f Natureza, g bandeja do Bosque, h/i Caverna e Prado fechados, j seletor; 3 resoluções, abertas). **Portão (`-Level portao`, 08/12/2026, `build/test_logs/r20261208_161514_a42ed214`): NÃO ficou limpo.** 42 falhas; 23 já falhavam no portão de 29/11 (antigas, não mexidas) e 19 eram novas. Todas as 19 foram triadas e corrigidas na "Triagem do portão E05" abaixo; o portão como um todo não foi repetido, só os 19 em lista fechada. Honestidade sobre a linha de base: editei arquivos enquanto ela rodava, então ela não é confiável; cada falha foi julgada pela causa. Pendências: `trail_gate.png` provisório; lanterna só na etapa 08; `progression_test`/robô da campanha esperam o fim do plano (E11); balão `Natureza` da Caverna/Prado fechados mostra o motivo em texto simples.

  **Triagem do portão E05 (08/12/2026).** Classe: (a) regra nova do plano, (b) outra mudança local fora do plano, (c) bug de código. Nenhuma verificação apagada; cada uma trocou pela equivalente.

  | teste | classe | o que mudou |
  |---|---|---|
  | `coins_test` | a | prêmios dos capítulos 12–25 conferidos com a tabela do `01_DESENHO` (20/30/30/40/50/0 e 18–25 renumerados); só o teste |
  | `flavors_test` | a | o liquidificador (`lais_blender`/compra) está no capítulo 19; o teste usa `dev_content_day(19)` |
  | `moments_test` | a | o passeio abre por `park_first_walk` (coleira); a Pipoca pede coragem 6 (gravada direto em `stats.courage` para o degrau não gastar o momento de Coragem do período) |
  | `item_sources_test`, `manual_test` | a + c | `first_leash` não tinha fonte: `TaskHelp.chapter_reward_step(item)` acha o passo que fecha o capítulo cujo prêmio dá o item; entra em `GameManual.sources` (`kind: quest`), em `_reward_step`/`reward_source_text` e, se o passo não tem destino, o Ir leva às Missões |
  | `growth_ui_test` | a + b | o requisito `leash` do Aventureiro agora tem ação/destino pela mesma fonte de capítulo (a); a lista de feitos usava `name`/`rope`, ids que o commit de 05/12 trocou por `catch`/`run` (b) |
  | `wish_moments_test` | a | o Rola abre pela coragem (`courage_level 4`), os outros truques da Nina seguem pela fase |
  | `album_secrets_test` | a | o `_fresh` do teste ganha coragem e `leash_walk:to_park/forest_trail` (Praça e Natureza abrem pela coleira/trilha; amigos pedem degrau) |
  | `ato1_test` | b | o requisito `name` saiu do Dentinhos em 05/12 (virou `catch` e `run`); o teste confere esses |
  | `products_test` | a | a fita do passeio da coleira vai para o baú: o teste enche o baú até o teto contando `storage_used` |
  | `album_rewards_test` | b | só falhou no portão (ordem/carga); passa isolado e na lista fechada, sem mudança de código |
  | `journey_test` | a | já estava corrigido; confirmado PASS |
  | `wish_lesson_test` | b | a animação do carinho (de barriga para cima) dura vários segundos e o balão só volta quando o Tiro descansa: espera com tempo máximo de 25 s em vez de 2,5 s fixos |
  | `nature_test` | c | `GrowthUi._animate_bar` recebia um `Control` já liberado numa chamada adiada ("Cannot convert argument 1 from Object to Object"): parâmetro `Variant` + `is_instance_valid` |
  | `pet_anchor_test` | b + c | travava (signal 11) ao abrir as Missões em tela larga e baixa (844×450): `TasksScreen._layout` calculava as margens a partir do próprio tamanho, que cresce com o conteúdo, e realimentava o crescimento (Missões v3, 06/12). A geometria agora parte do tamanho do pai (`CookV2.shell_geo(host, banner, reference)`) |
  | `intro_test` | b | arte da primeira fase tirou o aceno pixel da Laís (`intro_wave`); o teste confere o retrato ilustrado `ui/portraits/lais.png` |
  | `growth_visual_test`, `puppy_identity_test` | b | o Tiro da abertura virou a caixinha ilustrada (`Control`, não `TextureRect`); os testes deixam de tratá-lo como textura de fase |
  | `dev_tools_test_prod` | b | o treino da Nina virou cartões de gesto (05/12), sem `marker`/`dev_force_marker`; o teste confere que não há atalho DEV para forçar acertos |

  Os 19, rodados juntos em lista fechada (`test.ps1 -Level etapa -Exact -KeepGoing`, mais `scripts_check`, `content_test` e `texts_test`): **22/22 PASS** (`build/test_logs/r20261208_200231_399d0e1d`). Não rodei o portão inteiro de novo; as 23 falhas antigas ficaram como estavam.

**D16 aplicada (08/12/2026, Claude):** `leash_walk_finish` aplica `rewards` e `needs` do caminho (resultado ganha `coins`/`needs`, moedas voam com `items_gained`); `return_due_walk` multiplica `skill_xp` por `free_xp_factor` quando o caminho tem bloco `leash`. Caso 15 do `leash_test`; leash, leash_ui, walks, walk_return, park, moments, courage, praca_story, praca_friends, praca_trail e album_secrets PASS.
- 08/12/2026: **etapa 06 (Capítulo 15: bancada, pedidos de madeira, vara de molinete e peixe grande) concluída, local, sem commit.** Itens `crate/stool/birdhouse/garden_fence` (depósito armazém, venda 30/28/40/55) e material `fishing_line`; receitas da bancada `crate` (tábua 3, exige o armazém), `stool`, `birdhouse`, `garden_fence` (as duas últimas esperam o curral, cap. 16) e `reel_rod` (`output_rod`, tábua 2 + graveto 4 + carretel 1, nível de pesca 2, após `cart_crate`; some da lista da bancada depois de feita); carretel `fishing_line_pack` na banca da vovó (60 moedas, 1 por dia, após `cart_crate`). Bancada com quatro bolinhas (`CookPanel._craft_kind/_craft_name`: Materiais, Para vender, Para o Tiro, Ferramentas) e, com 3 ingredientes, cartões a 84% e botões estreitos (`CRAFT_BTN_W_COMPACT`). Carroça: `progression.json → cart_catalog` ganha `kind: "wood"` com `items` (`cart_wood_sticks/crate/stool/birdhouse/fence`, 50/90/80/120/160 moedas, sem estrelas nem gorjeta) e três pedidos de peixe grande (`cart_big_fish_soup` 70, `cart_fish_cakes` 110, `cart_special_stew` 165, `story_day 15`); `cart_order_ids` junta 2 comuns + 1 especial + UM de madeira por dia (enquanto `cart_crate` não foi recebido, o do dia é o caixote), `cart_is_wood`, `_cart_plan/cart_order_view/order_error/fulfill_order` aceitam `items`, contadores `cart_item`, `cart_item:<item>`, `cart_wood` (madeira não conta em `cart_special` nem abre página de receita), selo `WoodSeal` no cartão. Peixe grande no motor de pratos: ingrediente `peixe_grande` (carpa, pacu, tambaqui; abre no capítulo 15; `key_group: peixe` — conta como peixe para chaves `peixe`, nunca o contrário: `DishRules.key_group/matches_key`, `_dish_in_group`), dupla `forte_da_lagoa`, pratos `sopinha_peixe_grande`, `bolinho_peixe`, `papinha_do_lago` (as sopinhas `fish_stew_*` viram sopinha com peixe grande), `invent.json` com as três proteínas, contadores `cook_with:<ing>`/`cook_named:<id>`/`feed_with:<ing>`/`feed_named:<id>`, teto do Livro `GameState.DAY_LIMIT_BOOK` 15. Livro: página "Da lagoa funda" (`recipe_book.json → pages`, `GameState.recipe_book_pages()`, cartão `BookPage_<id>` no fim da grade) e origem do peixe grande. Lição `wood_order` (`quest cart_crate`, `day 15`, `late`, mão no pedido `Order_cart_wood_crate`; 44 lições). Capítulo 15 jogado com ações reais (bancada → tábuas → armazém → graveto → caixote entregue → vara de molinete → Mel → capítulo 16 ativo). Testes PASS: praca_workshop_test (novo, suite + áreas park/market/dishes/fishing), dish_engine, cook_dishes, recipe_book, cook_invent, cook_panel, cook_v2, cart, week_economy, fishing_rod2, fishing_rod3, warehouse, ato3_help, week_tutorial, praca_story, praca_trail, shop, chef_skills, item_sources, manual, content, texts; falhas antigas inalteradas: station_tray_test (comida do próximo crescimento) e text_budget_test (overrides de fonte fora da lista branca). Testes ajustados e por quê: `dish_engine_test` (14 ingredientes/duplas, 27–29 nomeados, ordem canônica com peixe grande, totais até o cap. 14 = 538), `content_test`/`week_economy_test` (pedido de madeira não tem prato nem capítulo de abertura; `cart_special_stew` 150 → 165 para pagar 2,3× a banca), `ato3_help_test`/`week_tutorial_test` (43 → 44 lições, `wood_order`). Capturas `build/screenshots/praca_06/` (a bancada, b Para vender, c caixote, d vara de molinete, e carroça com o pedido de madeira, f Livro com a página; 3 resoluções, abertas). Pendências: ícones dos cinco itens novos e selo/página são provisórios (`PROVISORIOS.md`); a Mel já é a etapa 08 (aqui só se conhece, passo `park_mel`); robô da campanha ainda não faz a vara de molinete nem o caixote (E11); `birdhouse`/`garden_fence` só abrem após `farm_cow_barn`.
- 08/12/2026: **etapa 07 (Capítulo 16: curral, leite e os pratos com leite) concluída, local, sem commit.** Leite como 15º ingrediente do motor de pratos (`dishes.json → ingredients.leite`: item `milk`, categoria nova `laticinio`, abre no cap. 16, `max_per_dish: 1`); `DishRules.evaluate` devolve `blocked` ("Só um leite por prato", `culprit`) em vez de Gororoba quando o limite estoura (`GameState.dish_plan` trata como erro), `allow {ingredient: leite}` em papinha e mingau, duplas `cremoso_banana` e `cafe_da_roca` (16), cinco pratos nomeados (`mingau_aveia_leite` e `picole_banana_leite` ensinados pela vovó no cap. 16, `papinha_cremosa`, `arroz_doce`, `biscoito_leite`); `invent.json` (`milk` → depósito `dairy`), `cooking.json → colors` ganhou `leite` e `peixe_grande`. Inventar: `CookInvent.limit_note` e a janelinha apaga o 2º leite (`Só 1`, toque avisa; nota `InvLimitNote`). Livro: ingrediente com origem "Curral" e página "Do curral" (`DAY_LIMIT_BOOK` 16). Amigos: `friends.json → likes` aceita `dish:<tipo>:<ingredientes>` (Mel = biscoito aveia+leite, Bolota = petisco banana+leite) por `GameState.friend_like_key/friend_like_item/friend_like_count/friend_like_name` (qualquer estrela serve, dá a de mais estrelas); `FriendUi` e `TaskHelp` usam os mesmos ajudantes, ícone do prato com gota de leite (provisório). Carroça: `cart_milk_porridge` (80) e `cart_milk_treats` (90), exigem `farm_milk`; `cart_special_stew` já existia da etapa 06. Lição `milk_dish` (`quest farm_milk_porridge`, `day 16`, `late`; 45 lições). Rotina diária de leite NÃO feita: o catálogo não tem modelo de ovos para espelhar. Ajustes da bancada: nome da bolinha com espaço que não cabe ("Para vender") vai para duas linhas de 12 px e a fileira/layout ganha 10 px (`CookV2.tab_label_wraps`, `CookPanel._tabs_tall`); receita de item único (`output_rod`, a vara) mostra só "Fazer" (sem "Fazer ×N"). Teste novo `praca_milk_test` (suite + áreas park/dishes/stations/friends): motor, pratos nomeados, Livro, favoritos, carroça e capítulo 16 jogado com ações reais até o 17 ativo. Ajustados: `dish_engine_test` (15 ingredientes, 16 duplas, 32–34 nomeados, 9 ensinados, totais do cap. 16), `content_test` (favorito por prato), `week_tutorial_test`/`ato3_help_test` (44 → 45 lições, `milk_dish`). PASS (30): praca_milk, animals, animals_slots, animals_chain, dish_engine, cook_dishes, recipe_book, cook_invent, cook_together, cart, week_economy, praca_workshop, praca_story, praca_friends, growth_story, content, item_sources, manual, ato3_help, week_tutorial, coins, cook_panel, cook_v2, friends, week_routine, texts, praca_trail, shop, chef_skills, flavors. Capturas `build/screenshots/praca_07/` (a curral com a vaca, b Inventar com leite, c "só um leite", d bancada, e vara só com Fazer, f Livro "Do curral", g/h Bolota, i carroça; 3 resoluções, abertas). Pendências: ícones/gota de leite e página do Livro provisórios (`PROVISORIOS.md`); robô da campanha não cozinha com leite (E11); sem rotina diária de leite.
- 08/12/2026: **etapa 08 (Capítulo 17: o Aventureiro) concluída, local, sem commit.** Aventureiro (`growth.json`, 12 requisitos): coleira (`leash`), `courage` 70 (novo tipo, `GameState._growth_have`), `leash_walks` 8, `routes` 4, `friends` (novo tipo, `friends_with_hearts`, 3 amigos com ♥), `tricks` 5 (Fala e Rola), Esperteza 3, ração 3, prato com leite (`key_groups.milk`), ensopado de peixe, 5 patinhas na fase e graveto; `pillars`/`walks` saíram. Passeio em dupla: `GameState.leash_buddies/leash_buddy_error/leash_buddy_text`, `start_leash_walk(rota, parceiro)` (degrau 4 + ♥; Pipoca +1 cheiro, Fred cheiros no começo, Mel achados em dobro e `first_finds` da rota, Bolota aviso maior em `plan.warn_seconds`), `LeashRules.plan(..., buddy)`, linha `LeashBuddy`/`LeashBuddy_<id>` na `WalksUi` (escolha só na sessão, `Engine` meta `leash_buddy`) e o amigo andando ao lado do Tiro (`LeashBuddyDog`). Mirante: `first_finds` da pedrinha brilhante; `creek_walk` = Caminho do Prado; lanterna (`lantern`, receita da bancada após o Aventureiro; Caverna = Aventureiro + coragem 110 + lanterna, Prado = coragem 90, ambos `auto_grant`). Interface: grupo `walks` "Passeios" no `GrowthUi` e `TaskHelp` (coragem, amigos, passeios, caminhos; `_walks_target`). Teste `praca_explorer_test` (suite + áreas), capturas `tests/praca_explorer_shots.gd` → `build/screenshots/praca_08/`. Ajustados `growth_ui_test` (Esperteza no lugar de Coragem). Falha esperada: `progression_test`/robô da campanha não sabe passear junto (até a E11). Provisórios: ícone da lanterna e cão-parceiro (sprite do mapa) em `PROVISORIOS.md`.

**Praça e mata — etapa 09, arte do passeio (09/12/2026, local, sem commit):** arte do Scenario (`tools/art/praca_e_mata/fonte/`, recorte `tools/praca_mata_art.py` → `ui/leash/` e `ui/courage/`, filtro suave em `UiKit.is_pixel`) ligada em `LeashWalk` (Tiro, Laís, sustos, amigos, cenário em 3 camadas com parallax, barra de ritmo, trilha), `CourageUi` (medalhas, patinhas) e `YardPlay` (amigos); só a praça tem camada do meio (as outras quatro rotas usam longe + chão recortado; pendente em `PROVISORIOS.md`). `leash_shots.gd --routes` grava cena e GIF de cada rota. Testes PASS: leash_ui, leash, praca_friends, ui_style; `text_budget_test` falha (antiga). Capturas `build/screenshots/praca_09/`, prancha `build/screenshots/prancha/praca_passeio.png`. ~51 CU.
- 09/12/2026: **etapa 11 (Ritmo, portão, campanha) feita ANTES da 10 — fechamento depois da 10; o plano NÃO está concluído.** Robô por sessões da Praça (`game/tests/helpers/praca_session_route.gd`, `economy_simulate.ps1 -Until praca`, `tools/praca_report.py`; só ações reais, sem `dev_*`). Ritmo medido em 3 sementes × 3 perfis (números e tabela em `RESULTADOS.md`): regular chega ao Aventureiro no dia 10–13 da Praça (meta 6–8: **não bate**, a cadeia de história e os visitantes seguram, não a coragem), muito no dia 5–6 (bate: não antes do 3º), perde_dia 10–13 (≤ +1 dia na média); degrau 2 do regular no dia 1–2 (bate); espera de moedas do curral 0–3 dias (bate numa semente de três). Ajustes só em JSON (3 rodadas): `walks.json` (moedas dos caminhos com coleira), `progression.json` (pedidos de madeira da carroça 70/120/110/150/200; `cow_barn.cost` 420 → 320), `courage.json` (`leash_walk` 3 → 5). Testes acompanharam os números novos (`leash_test`, `praca_explorer_test`, `praca_workshop_test`, `animals_chain_test`, `fishing_rod2_test`: Aventureiro pede 1 ensopado). Portão: ver `RESULTADOS.md`. Campanha (`progression_test`): NÃO passa — o robô acelerado cumpre os capítulos 12–17 e vira Aventureiro, mas trava no capítulo 19 (`explorer_6_eggs`/`bloblo_cart`, 133 de 182 missões); detalhes em `RESULTADOS.md`. Roteiro do celular Dentinhos → Aventureiro em `RESULTADOS.md`; `FUTURO.md` criado. Sem commit, push ou publicação.
- 09/12/2026: **etapa 10 (Arte da Praça, itens e pratos) fechada SEM arte nova, local, sem commit. Plano concluído (arte pendente, ver `PROVISORIOS.md`).** Decisão do Vitor: nenhuma imagem nova (Scenario sem cota). A Praça mantém `park.json` e as peças atuais: conferido que o portão da trilha (`park_trail`, `place:trail`), os passeios (`walk_gate`), Amigos/Treino, banco, piquenique, pet shop, costura e os pontos `npc_nina`/`npc_guide`/`npc_dog_pipoca`/`walk_marker`/`friend_1` já são tocáveis (o mirante é só um caminho do passeio, sem objeto). Ícones: todos os itens novos já tinham arquivo próprio; o único emprestado era `first_leash`, que ganhou `item_first_leash.png` (coleira azul recolorida para vermelho por `tools/praca_leash_icon.py`; `items.json` aponta para ele). Vacas já são ilustração (P9 nada a fazer). Pratos nomeados não têm campo `icon` (motor usa o ícone do tipo; só registrado). Miniaturas do seletor não refeitas (mapa não mudou). `PROVISORIOS.md` virou a lista de arte futura por folha; `FUTURO.md` ganhou a passada de arte e as decisões de ritmo. Prancha: `build/screenshots/prancha/praca_icones_sem_arte.png`.
