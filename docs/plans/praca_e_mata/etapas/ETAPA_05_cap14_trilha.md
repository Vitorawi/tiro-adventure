# Etapa 05 — Capítulo 14: a trilha e o Bosque (portão)

Plano: `README.md`. Desenho: `01_DESENHO.md` seções 2 (cap. 14), 4, 7 (`forest_trail`), 9.
Interface: `02_INTERFACE_E_ARTE.md` A7, A8, A14. Base: etapa 04 pronta (cap. 13 jogável).
**Etapa de portão:** no fim, rode o nível `portao`.

## Objetivo

O capítulo 14 joga do início ao fim: Fred na Praça, Guia na entrada da trilha, o primeiro passeio da
Trilha do Bosque termina **dentro** da Natureza, o Bosque abre sozinho, a coleta de madeira e de
pedrinhas (agora no riacho do Bosque) funciona, e a volta da mata leva à Praça.

## Arquivos

| Arquivo | O que fazer |
|---|---|
| `game/autoload/game_state.gd` | `_sync_auto_grants()`; `buy_upgrade_error` para `auto_grant`; chamada no tick e ao carregar |
| `game/data/progression.json` | `auto_grant`/`auto_hint`/`cost: 0` em `forest_open`, `meadow_open`, `cave_open`; `activities.pebbles` → Bosque; atividades sem `chapter: 13`; `nature_sites.trees.resources` + `stone` |
| `game/data/rooms/park.json` | objeto/zona `park_trail` (`action: "place:trail"`), ponto `npc_guide` |
| `game/data/worlds.json` | `park.places.trail`; `park.npcs` + `guide` (se o motor aceitar NPC em dois mundos) |
| `game/data/rooms/nature.json` | marcador de `pebbles` na área do Bosque; ponto de chegada do passeio perto da entrada |
| `game/scripts/ui/nature_ui.gd`, `station_tray.gd` | bloqueio de área com `auto_hint`; `Material_stone` no Bosque |
| `game/data/quests.json` | passos do cap. 14 (já escritos na 03): confira `go` de cada um |

## Passo a passo

1. **`auto_grant`** (código genérico): `_sync_auto_grants() -> bool` percorre `Database.progression.upgrades`,
   e para cada um com `auto_grant` que ainda não é seu e cujos requisitos valem (`requirement_error(auto_grant) == ""`;
   aceite `"items": {item: n}` = ter no inventário, sem consumir — se `requirement_error` não aceitar
   `items`, acrescente) chama `_grant_upgrade(id)` (o mesmo do pomar, `game_state.gd:~7984`). Chame-o
   no tick de 1 s (junto do `_sync_week_farm`) e ao carregar. `buy_upgrade_error(id)` de upgrade com
   `auto_grant` → `"Abre sozinho: " + auto_hint`. A UI que mostra o "+ preço" esconde quem tem
   `auto_grant` (procure onde o balão `buy` e os cartões de compra da Natureza nascem).
2. **Bosque**: `forest_open.auto_grant = {"stats": {"leash_walk:forest_trail": 1}}`. Confira a região
   `forest_area` do `rooms/nature.json` (requisito `owned forest_open`) e que ela abre no próximo
   quadro depois da volta.
3. **Pedrinhas no Bosque**: `activities.pebbles.place = "walk"`, requisito `{"owned": ["forest_open"]}`;
   `nature_sites.trees.resources` ganha `stone`. Mova o marcador (`route_markers`/objeto) do riacho para
   a beira do riacho **dentro** da área do Bosque (confira no mapa: se o riacho não passa pela área,
   ponha o marcador perto da água mais próxima dentro dela). Confira a bandeja do Bosque mostrando
   madeira e pedra (`Material_wood`, `Material_stone`).
4. **Trilha na Praça**: objeto `park_trail` (provisório: placa `figma_cadeado.png` + portãozinho em
   código; registre) no canto atrás do mirante desenhado (no `park.png` pixel, escolha um canto livre
   do fundo; a etapa 10 reposiciona na Praça ilustrada). Lugar `trail` (seção 4): antes do degrau 2 →
   botão bloqueado "Coragem: Corajosinho"; com `trail_guide` concluído → painel com o cartão da Trilha
   do Bosque; depois do 1º passeio → atalho de viagem para a Natureza.
5. **Guia na Praça**: tente pôr o `guide` em `park.npcs` com o ponto `npc_guide` ao lado da trilha
   (o `NpcWorld` nasce onde há o ponto). Se o motor só aceitar um mundo por NPC, faça a placa abrir
   `npc:guide` (conversa) e registre a decisão. O "Ir" de `trail_guide` aponta para ele.
6. **Fred**: `trail_fred` usa o amigo forçado da etapa 04 e o encontro ao abrir a bandeja ou no
   Passear junto (Fred aparece na Volta na praça quando forçado: confira o plano).
7. **Chegada na mata**: `forest_trail` termina com `EnterWorld` "Entrar na mata"; a Natureza abre
   pela regra do mundo (`stats leash_walk:forest_trail`), o Bosque pelo `auto_grant`; o Tiro nasce
   perto da entrada (ponto de chegada); o Guia está lá com o "!" de `trail_wood`.
8. **Volta**: o lugar `park` da Natureza (`travel:park`) leva à Praça; a Vila não aparece.
9. **Lição** `trail` (mão na entrada da trilha no passo `trail_walk`).

## Não fazer

- Não abrir Prado nem Caverna (eles já ganham `auto_grant`, mas os requisitos pedem o Aventureiro).
- Não redesenhar a Praça (etapa 10).

## Armadilhas

- `_grant_upgrade` pode emitir avisos/"Novo!" de construção comprada: para áreas que abrem sozinhas,
  o aviso certo é "O Bosque abriu!" (uma vez), não "Você comprou...". Confira o caminho do pomar.
- Saves de teste que já tinham `forest_open` comprado continuam valendo (não é migração: é a regra).
- `nature_xp`/níveis do Bosque usam `forest_open` como primeiro nível: confira `ProgressionState.nature_level`.
- Rotas com `chapter: 13` que somem do requisito: confira que `woodcutting`, `lane`, `trail` continuam
  pedindo a área certa.

## Testes

Teste novo `game/tests/praca_trail_test.gd` (suite + áreas `park`, `nature`):

1. `auto_grant`: sem o passeio, `forest_open` não é seu e não é comprável ("Abre sozinho"); depois de
   um `forest_trail` válido, o tick concede; a região abre; só um aviso.
2. Pedrinhas: `start_gathering` do Bosque com `pebbles` funciona sem `cave_open`; dá pedra.
3. Cap. 14 inteiro com ações reais: Fred (encontro), Guia (`talk_to("guide")` na Praça), passeio da
   trilha (start + finish), madeira (`lane`), pedrinhas (`pebbles`), coragem 30 → cap. 15 ativo.
4. Volta da Natureza vai à Praça; Vila trancada; Prado e Caverna trancados com o `auto_hint`.
5. Lugar `trail` da Praça: bloqueado antes do degrau 2; atalho depois do 1º passeio.

Rodar (antes e depois):
`powershell -ExecutionPolicy Bypass -File tools\test.ps1 -Level etapa -Exact -Tests praca_trail_test,praca_friends_test,praca_story_test,nature_test,nature_routes_test,worlds_test,world_selector_test,world_view_test,navigation_test,warehouse_test,storage_test,leash_test,leash_ui_test,content_test -KeepGoing`

**Portão:** `powershell -ExecutionPolicy Bypass -File tools\test.ps1 -Level portao -KeepGoing`.
Registre o resultado completo (PASS, falhas antigas, falhas esperadas por capítulos ainda não
jogáveis com "até E0N").

## Capturas

`build/screenshots/praca_05/`: Praça com a placa da trilha e o Guia, painel da trilha bloqueado e
liberado, passeio da trilha (galho estalando), volta com "Entrar na mata", Natureza com o Bosque
aberto e o Guia, bandeja do Bosque com madeira e pedra, Prado/Caverna trancados com o motivo,
seletor de mundos. Três resoluções; abra e confira.

## Pronto quando

- Entra na mata pelo passeio, coleta madeira e pedra, volta pela Praça; cap. 14 completo.
- Teste novo PASS; portão rodado e registrado; capturas conferidas. Registros. Sem commit.

## Prompt pronto

> Você vai executar a **etapa 05 (Capítulo 14: a trilha e o Bosque)** do plano "Praça e mata" do jogo
> Tiro Adventure (Godot 4.7.2, `C:\Users\Vitor\Documents\ClaudeGame`). As etapas 00–04 estão prontas.
> Leia primeiro: `CLAUDE.md`; `docs/plans/praca_e_mata/README.md` (seções 3 e 4);
> `docs/plans/praca_e_mata/etapas/ETAPA_05_cap14_trilha.md`; seções 2, 4, 7 e 9 do `01_DESENHO.md`;
> A7, A8 e A14 do `02_INTERFACE_E_ARTE.md`. Veja como o pomar abre sozinho (`_sync_week_farm`) antes
> de criar o `auto_grant`. Rode os testes antes e depois e, no fim, o nível **portao**. Tire as
> capturas e **abra**. Sem commit, push ou publicação. Ao terminar: registros (README do plano,
> ROADMAP, `CLAUDE.md` = `AGENTS.md`) e resposta com o que ficou pronto, PASS/FAIL (inclusive o
> portão), capturas e pendências.
