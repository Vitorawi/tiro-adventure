# Pesca v2: "A lagoa viva" (implementada em 23/12/2026, local, sem publicação)

Desenho em `01_JOGO.md`, peixes/peças/almanaque em `02_PEIXES.md`, motor em `03_MOTOR.md`, medida em `04_MEDIDA.md`, tela em `05_TELA.md`.
Vale sobre tudo do plano antigo (`docs/plans/pesca/`).

## Onde está cada coisa
| O quê | Onde |
|---|---|
| Motor puro | `game/scripts/state/lake_fishing.gd` + `game/data/lake_fishing.json` |
| Catálogo (peixes, varas, iscas, peças, tamanhos, baú) | `game/data/fishing.json` |
| Regras, entrega e save | `game_state.gd`, seção Pesca (`start_lake_cast` → `lake_hook` → `lake_finish`) |
| Tela | `scripts/ui/lake_*.gd`, `tackle_box.gd` |
| Almanaque | `scripts/ui/fish_almanac.gd` |
| Convite no mapa (peixe que pula) | `scripts/ui/pond_hint.gd` (criado por `RoomView._setup_fishing`) |
| Missões | `quests.json`: linha da vovó e linha `almanac` (abrir o almanaque, pegar com a peça, primeira lenda) |
| Testes | `lake_fishing_test`, `lake_state_test`, `lake_game_test`, `fishing_test` (regras), `fishing_*_test` |
| Pescar em teste/robô | `game/tests/helpers/lake_play.gd` |

## Fluxo antigo
Apagado (painel, boia, bolhas quentes, barra com rede, tutorial antigo, protótipo, artes `ui/fishing*` e `fx/fishing_*`, chaves mortas do
`fishing.json` e do save). Está no git. Sobrou só o que vale: entrega do peixe, geladeira cheia (soltar ou guardar), contadores,
requisitos `rod`/`fishing_level`, `give_rod` e as ferramentas DEV.

## Ajustes 1 (24/12/2026, `06_AJUSTES_1.md`, publicado)
A a F feitas: cartão compacto e X sempre ativo, setas ilustradas, bancadinha com uma folha por escolha, aula fazendo, só o gesto certo faz morder
(motor), peixes menores e com folga, dicas antes de pegar. Capturas em `build/screenshots/pesca_v2/jogo/<resolução>/`, GIFs `tutorial.gif` e `setas.gif`.
Pendente: celular de verdade e revisão do Vitor.

## Ajustes 2 (24/12/2026, `07_AJUSTES_2.md`, local, não publicado)
Dicas ilustradas e X de isca/vara errada, controle novo (tela), raridade, janelas no padrão oficial e sem a plaquinha (almanaque direto).
Capturas: `lake_game_shots.gd -- --dicas | --aula-fotos | --aula | --gif-controle`, em `build/screenshots/pesca_v2/jogo/`. Pendente: celular de verdade e revisão do Vitor.
