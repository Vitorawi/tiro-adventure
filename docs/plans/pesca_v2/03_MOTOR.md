# Contrato do motor (para quem implementa)

Modelo a seguir: `scripts/state/yard_rain.gd` + `yard_rain_game.gd` (plano, `Run` em passo fixo 1/60, `replay`, tela só desenha).

## Arquivos
- `game/scripts/state/lake_fishing.gd` (`class_name LakeFishing`, puro) · `game/data/lake_fishing.json` (números) · `game/data/fishing.json` (catálogo: fish/rods/baits/pieces/legends).
- `LakeFishing.plan(opts) -> Dictionary` com `{level, seed, rod, bait, piece, hour, streak, wanted[], tutorial, legend}` → 5 a 7 peixes
  `{i, id, size_class, cm, x, y, home, speed}`, plantas/pedras/troncos por fundo, bolhas, bichos. Mesma semente = mesmo plano.
- `LakeFishing.new_run(plan) -> Run`; `run.press(x)`, `run.drag(dx)`, `run.release()`, `run.tap_dog()`, `run.tap_at(pos)`, `run.advance(delta)`, `run.report()`, `LakeFishing.replay(plan, report)`.
- `run.state`: `aim` (escolher onde cai) → `cast` (0,45 s) → `lure` (isca na água) → `nibble`/`bite` → `fight` → `net` → `caught`/`escaped`. `run.events` para a tela.

## Mundo
u = px a 360 de largura. x −170..170, y 0 = superfície, para baixo positivo. Fundos: Raso 0–340 · Meio 340–700 · Fundo 700–1060.
Vara de bambu: isca até 330; molinete 690; pescador 1050. Ponta da vara: (−20, −190). Deque termina em x −60. Rede: x −60..−10, y 0.
Controle: arrasto relativo × 1,5 em qualquer lugar da tela.

## Atrair
- Isca afunda 75 u/s (chumbada ×2,5), dedo encostado sobe 120 u/s, arrasto move x até 160 u/s. Dedo parado sem encostar = parada só no chão ou no teto da boia;
  `still` também vale segurando de leve: velocidade < 15 u/s por ≥ 0,6 s (toques curtos que mantêm a altura contam).
- Movimentos lidos nos últimos 1,5 s: `hops` (≥ 2 subidas curtas), `still*`, `slow_rise`, `fast_side`, `flee` (afasta-se do peixe), `near_top` (y < 90), `drag_bottom`...
- Peixe a ≤ 120 u percebe. Interesse 0→1: 0,16/s sempre, +0,55/s com o movimento certo, ×1,6 com a peça certa. ≥ 0,35 "?" e vira; 1 = chega e morde.
  Nunca impossível: qualquer peixe morde em ≤ 8 s de isca perto dele. Peixe de isca errada olha e vai embora.
- Belisca 0–2× (piau 2–3) e morde. Janela 1,0 s (nv 1) → 0,6 (nv 10); ≤ 0,3 s = fisgada perfeita (fôlego −20%). Perdeu/antes: assusta por 3 s.
- De lançar até morder: mediana de 5–9 s para um robô médio.

## Briga
Peixe `{x, y, breath 0..1, mood}`; linha `heat` 0..1; `knots` (3; pescador 4).
- Encostado = recolhe (sobe `reel` u/s conforme o peso). Lado = `lean` −1..1 pelo arrasto relativo (60 u = 1).
- Humores: `calm`, `run(dir)`, `dive`, `jump`, `tired` e os próprios do golpe. Todo golpe avisa ≥ 0,35 s antes (evento `warn` com direção).
- `run`: lean contrário ≥ 0,5 → `breath` cai rápido, heat estável; recolher sem lean → heat +0,55/s; mesmo lado → heat +0,8/s; solto → foge e desce, heat cai.
- `dive`/`jump`/`shock`: segurar esquenta muito; soltar é o certo. Tocar no alto do salto (±0,15 s) = +fôlego gasto e brilho.
- `tired` 2,5 s: recolhe ×3 sem esquentar; depois fôlego volta a 0,6 (0,45, 0,3…): toda briga termina.
- heat cai 0,5/s solto. heat 1 → perde um nó, peixe desce 90 u, heat 0,3, 0,6 s de folga. 0 nós = `escaped`.
- `power` (força do Tiro) sobe com puxada certa; `tap_dog()` cheio = 2 s de puxão ×2,5 sem esquentar.
- Galho/pedra: linha ou peixe encostou → preso (heat +0,4/s) até puxar para longe. Bolha: peixe a ≤ 26 u pega.
- `net`: peixe na beira passa pela rede em vaivém; toque com ele dentro = pega; 3 erros = pega assim mesmo sem a patinha.
- Patinhas: fisgada perfeita · nenhum nó perdido · rede de primeira. `perfect` = as três.
- Duração alvo (robô bom): lambari 6–8 s · Raso 8–16 · Meio 16–26 · Fundo 24–42 · lendário 55–80.
- Metas de captura: médio 95% Raso, 75% Meio, 55% Fundo, 30% lendário; bom ≥ 98/92/80/60; "só segura" (robô que nunca solta nem inclina) ≤ 60/10/2/0.
- A primeira captura do tutorial não falha.

## Níveis (XP: 0, 30, 90, 200, 400, 650, 950, 1300, 1700, 2150)
1 base · 2 bolhas · 3 galhos · 4 saltos valem toque no alto · 5 tartaruga (vai à isca; tocar espanta) e lendários · 6 correnteza · 7 fintas · 8 lontra (persegue o fisgado; tocar) ·
9 noite de peixe grande · 10 tudo. Cada nível: janela de mordida, velocidade das corridas +3%, peixes maiores.

## GameState (contrato público)
- `lake_open_error()`, `start_lake_cast(piece) -> plan`, `lake_plan()`, `lake_hook(i) -> String` (gasta a isca; grava o peixe), `lake_finish(report, live) -> Dictionary`
  (`{caught, fish, cm, class, qty, perfect, paws, first, record, previous_cm, xp, level_up, streak, bubbles, chest, coins, full}`), `cancel_lake()`.
- Entrega pelo MESMO código de `finish_fishing` (contadores `fish*`, recorde, momento, álbum, maestria…): extrair `_deliver_fish(...)`. Geladeira cheia = `pending_result`, como hoje.
- `FishingState` ganha (opcionais no save, `SAVE_VERSION` 47): `pieces`, `piece`, `known` (id → 1..3), `streak`, `legends` (id → {count, best_at, day}), `floats` (boias), `float_id`, `challenge`.
- Peças: `give_piece(id)`, `choose_piece(id)`, recompensa/loja `"pieces": [...]`, receita `output_piece` (espelho de `output_rod`), requisito `{"piece": id}`.
- `fish_known(id)`, `almanac_info()` (por fundo: total/pegos/ouro), `_note_fish_seen(id)`, prêmios por `_grant_automatic("almanac:<fundo>")`.
- Peixe pedido por missão ativa (`_quest_fish_wanted`, `fish_big`, `fish_size:large`) sempre entra no plano, com a hora ignorada.
- `fish_big` = peixe de `bait_dough`/`bait_lure`. Isca certa por fundo como hoje; `golden_worm` traz só o dourado.
