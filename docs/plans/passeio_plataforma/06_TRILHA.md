# Trilha do Bosque no passeio de plataforma (27/12/2026)

Pedido do Vitor: a trilha "ainda tá na versão antiga"; fazer como a Rua das Flores. `forest_trail` saiu do motor antigo
(`LeashWalk`/`LeashRules`) e usa `LeashCourse` + `LeashRun`. Só `sunset_walk` e `park_lookout` seguem no antigo.

## O que tem
- **Cenário** (`ui/leash/course/mata/`): serra com pinheiros, névoa sobre o rio, portinhas nas árvores, chão de musgo e
  folhas caindo. Arte do Scenario em `tools/art/passeio_plataforma/fonte/mata_*.png`, recorte `tools/passeio_mata_art.py`.
- **As mesmas mecânicas com roupa da mata:** cogumelo (mola), rede entre árvores (toldo), ninho (cesta que sobe), tora (jangada),
  toco que sopra folhas (vento), tronco rachado (tábua que cai), espinheiro e tatu (pular), colmeia e casinha (agachar), coruja (susto).
- **Fred** é o amigo do caminho. Dicas de primeira vez com as palavras da mata em `themes.forest_trail.hints` (`LeashRun._hint_text`).
- **62 trechos `mata_*`** e dez níveis com uma novidade cada: cogumelo, tatus, ninhos, copas, toco, abelhões, tronco que cai,
  cogumelos em fila, ponte de folhas e a mata inteira.
- **Menu de passeios:** a trilha é cena em camadas, com folhas caindo (`WalkStage.FALLING`).

Prêmios, energia, coragem, história e save não mudaram.

## Testes
`course_trail_test`, `course_trail2_test`, `course_window_trail_test` (todo trecho passa, com folga justa de toque),
`course_plan_test` e `leash_run_trail_test` (a tela). `leash_test`, `leash_game_test` e `leash_ui_test` devolvem a trilha ao
motor antigo em memória, porque ele ainda serve os outros dois passeios.
Fotos `tests/leash_run_scene_shots.gd -- --set=mata1|mata2|mata3`; filme `tests/leash_trail_film.gd`.
