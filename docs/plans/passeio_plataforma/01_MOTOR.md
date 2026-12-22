# Etapa A — motor puro `LeashCourse` (sem tela)

Arquivo novo `game/scripts/state/leash_course.gd` (`class_name LeashCourse extends RefCounted`, tudo estático + classe interna `Run`).
`Database.leash_course` lê `data/leash_course.json` (+ `leash_course_problems()` chamado onde `leash_problems()` é).

## Plano
`static func plan(route, leash_block, seed, level, story, friend, buddy, walks) -> Dictionary` com as MESMAS chaves que `LeashRules.plan`
devolve e o resto do código lê (`seed, duration, events, story, segments, unlocks, level, final_at, speed, hit_window, buddy?`) mais
`course: {route, chunks: [{id, x, tile, speed}], length, seconds}` (compacto: vai para o save).
`events` só para o que o `GameState.leash_walk_finish` paga: `scent` (um por trilha), `scare`, `friend`, `story`, `bone`; `t` = fração.
`duration` = segundos do percurso (arredonda para baixo).
- Monta por semente: start, depois alterna; exatamente `leash.scents` (+1 do `more_scents`) trechos `find` diferentes; `leash.scare_count`
  (nível ≥5: +1; use `levels[n].scares` como teto só se o bloco tem sustos) trechos `scare`; o trecho `friend` se há amigo no passeio (o do caminho ou o
  parceiro); 3 ossos: trechos `bone` + `copas`-likes (se faltar trecho `bone` permitido pela dificuldade, repita um com pelo menos 3 trechos entre eles);
  enche com `play` até `seconds`; último = final. Nunca dois iguais seguidos, nunca dois `find` seguidos; `d` ≤ `max_d`, chance `hard` de pegar o d mais alto; um
  `rest` depois de cada ~5 trechos. `early_scents` põe os `find` na primeira metade. Mesma semente = mesmo plano.
- `leash_block.has("first") aplicado` (1ª vez, o `GameState` já faz o merge: detecte por `leash_block.force`): lista `routes[route].first`, sem cheiro, susto nem amigo, ritmo ×0.92.
- Poderes (`magnet`, `bandana`, `turbo`): `powers` por passeio, `walks` ≥ 2, flutuando a 60 u do chão em trechos `play`/`rest`.

## Mundo e simulação
`static func world(plan) -> Dictionary`: listas ordenadas por x: `blocks {x0,x1,top}` (colunas vizinhas de mesma altura fundidas, também entre trechos), `waters {x0,x1}`,
`plats {i,x0,x1,top,skin,bounce,launch}`, `movers`, `hazards {i,kind: pot|hedgehog|ball|bunting|branch|hive|pigeons, x, y, box, vx, sign}`, `treats {i,x,y}`,
`puffs {i,trail,n,x,y}`, `digs {trail,event,x,y}`, `bones {i,event,x,y}`, `friends {event,id,x,y}`, `powers {i,id,x,y}`, `end`.
`class Run`: `_init(plan, world, rules)`; `step()` (passo fixo **1/60 s**), `press_jump()`, `release_jump()`, `press_duck()`, `release_duck()`, `clone()` (barato, para o robô),
estado público `t, x, y, vy, grounded, ducking, state ("run"|"air"|"rescue"), air_jumps, hurt_left, on (id da plataforma), done`, `out: Array` de acontecimentos do último passo
(`{kind: "jump"|"double"|"land"|"treat"|"puff"|"trail"|"bone"|"hurt"|"splash"|"rescued"|"bounce"|"launch"|"scare_ok"|"scare_miss"|"friend"|"power"|"shield"|"clear"|"end", ...}`), e os totais
`score, chain, mult, max_chain, treats, bones, trails, dug[], held[], greeted[], powers_got[], hurts`.
- Física de `physics`. Coiote, toque guardado (`buffer`), corte do pulo ao soltar (`jump_cut`, só no pulo simples), pulo duplo 1 por salto (toldo e gangorra
  devolvem), Agachar no ar = `fall_fast_v` e pousa agachado se o botão segue apertado. Agachado o corpo mede `duck_h`.
- Mão única: só pousa descendo, se os pés estavam acima do topo no passo anterior (tolerância 6 u). Pés contam com ±10 u de folga nas bordas (perdoa).
  Em cima de `mover` o Tiro sobe e desce junto. Fim da plataforma = cai.
- Bloco de chão mais alto na frente e pés abaixo do topo: se faltam ≤ 16 u, sobe sozinho; senão `hurt` e um pulinho automático o põe em cima (nunca trava).
- Obstáculo: caixa menor que o desenho (perdoa 6 u). Bateu: `hurt`, combo volta a ×1, `hurt_seconds` sem bater de novo; x NÃO muda (o relógio é determinístico). Bandana salva um. Bolota (`plan.aids.forgive`)
  e Nuvem (`forgive_scare`) como hoje. Turbo = invencível e pontos ×2.
- Caixas: cacto/ouriço/bola 26×28 no chão; de cima: base a 26 u da superfície e 90 u para cima (não dá para pular por cima; agachado passa folgado); a de bandeirinhas 26→70.
- Pombos: vêm da direita a 1,5× quando faltam ~1,2 s; acontecimento `warn` nesse instante; caixa 24→120 u; agachado na passagem = `scare_ok` (`held`), senão `scare_miss`.
- Lago: pés < `water_y` = `splash`; `rescue`: sobe suave até `rescue_h`, segue por cima até haver bloco de chão com 40 u à frente e 40 u atrás e `rescue_min` s, e solta (`rescued`). Sem coletar nem bater durante.
- Coleta por raio `pick_r` a partir do centro do corpo (y+20); ímã `magnet_r`; com amigo correndo junto 60 u.
- Trilha: ao passar o x do montinho com ≥ `scent_need` patinhas = `trail` e o índice do evento em `dug`.
- Amigo: ao passar perto do x dele (qualquer altura) = `friend`, `greeted`; vai junto por `friend_seconds`. O parceiro (`plan.buddy`) corre junto o passeio todo, mas só puxa com 40 u.
- Pontos de `points`; `mult = 1 + chain / mult_every` até `mult_max`; a cadeia soma 1 por biscoito, patinha, osso e obstáculo vencido; perder um biscoito não quebra.
- `static func par(plan) -> int`: pontos de referência (melhor caminho por trecho: some o que está em `rows`/`arcs` separando fileira ≥ 4 e fileira < 4 e fique com o maior + o comum; aplique o multiplicador em ordem).
  `paws` = frações do par (calibrar pelas medidas).

## Relatório e contrato com o GameState
Relatório da tela = as chaves de hoje (`elapsed, results, dug, held, powers, greeted, level, score, max_combo, inputs?, early?, progress?`) + `course: {treats, bones, trails, hurts, score, max_mult}`.
`results` leva `{índice do osso: "perfect"}`. Em `LeashRules`, `validate/tally/paws/score_fraction/report_for/plan_friends` começam com `if plan.has("course"): return LeashCourse.<igual>(...)`:
`validate` confere índices, tipos e limites (nada acima do que existe no mundo; pontos ≤ teto), sem refazer a corrida; `report_for` monta relatório perfeito/nenhum/early coerente.
`GameState.start_leash_walk` usa `LeashCourse.plan` quando `Database.leash_course.routes` tem a rota (preserva id, route, aids, story...). `leash_walk_finish` devolve também `bones` (0–3), `bones_total`, `treats`. `LeashRules.plan` NÃO muda.
Sem subir `SAVE_VERSION`: um passeio aberto antigo já é descartado depois de 10 min; se `leash_open.plan` de `park_loop` não tem `course` ao carregar, descarte devolvendo a energia.

## Robô e provas
`game/tests/helpers/course_bot.gd`: robô de olhar à frente sobre `Run.clone()` (candidatos: nada, toque, segurar, duplo, agachar 0,3/0,6 s; horizonte ~1,2 s; decide a cada 4 passos; nota =
pontos + osso 60 + trilha − 200 por `hurt`/`splash`), `play(plan, sigma, lapse, rng)` com erro de tempo para o jogador médio, e `inputs` gravados (passo + ação).
Se ficar lento, reduza candidatos/horizonte: cada teste ≤ 60 s.
`game/tests/course_test.gd` (registrar em `tools/test_areas.json`: `suite` e áreas `walks`/`park`/onde estão os `leash_*`):
1. todo trecho sozinho, em velocidade de nível 1, 5 e 10: o robô passa sem `hurt`/`splash`; 2. todo osso e toda trilha (≥4) são alcançáveis; 3. planos de 12 sementes × níveis 1, 5, 10: cota de cheiro, susto, ossos, sem repetidos seguidos,
duração 38–48 s, evento ordenado; 4. 1ª vez = lista fixa e calma; 5. mesma semente e mesmas entradas = mesmo resultado; 6. quem não aperta nada termina com 1 patinha; 7. física: toque < segurado < duplo, coiote, toque guardado, mão única, queda rápida, resgate;
8. relatório da corrida passa em `validate`, `leash_walk_finish` paga; relatório com número inventado é recusado.
Se um trecho for impossível ou injusto, **ajuste o JSON do trecho** (mantendo a ideia) e anote. `game/tests/course_measure.gd`: patinhas por nível (bom/médio) para calibrar `paws`: meta nível 1 médio 55–75% de 3 patinhas, bom 85%+; nível 10 médio 10–25%, bom 45–65%.
