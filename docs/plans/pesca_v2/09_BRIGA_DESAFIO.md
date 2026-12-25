# A briga com desafio: canse, puxe, solte (24/12/2026)

Pedido do Vitor depois de testar a argola na patinha: "ficou mais óbvio, mas ainda não tá legal, acaba ficando muito fácil". Quer **mais desafio**,
mantendo a clareza e **cada peixe com o seu jeito**. Alvo: `img/alvo_desafio.png`. Vale sobre o `08_BRIGA_NOVA.md` onde for diferente.
Primeira entrega: os mesmos três peixes (Lambari, Tambaqui, Pintado). Os outros, as lendas e a aula seguem na briga antiga até ele aprovar.

## Por que estava fácil
Só havia uma coisa a fazer (acompanhar uma patinha lenta), errar quase não custava e nada mudava até o fim. O robô iniciante ganhava 97 a 100%.

## O estudo (o que os jogos bons fazem)
- Sea of Thieves, Ace Fishing: o peixe tem fôlego; canse primeiro, puxe quando ele para. Puxar na hora errada perde a linha.
- Stardew: a mesma regra e um comportamento por peixe; o baú no meio da briga tenta a pessoa a sair do lugar. O autor diz que o erro foi começar difícil demais: começar fácil e apertar.
- Dredge: um botão só, muda o que se mexe; o pedaço dourado paga mais para quem acerta em cheio.
- Hades: acerto em cheio é festejado. Genshin: dentro enche, fora esvazia.

## A regra (três cores, três verbos)
**Dourada: vá junto. Azul: puxe para cima. Vermelha: tire o dedo.**

1. **Canse (dourada).** A argola na patinha enche o **anel azul** em volta dela (cansaço do peixe). Bem no meio a argola fica **dourada** e enche mais rápido. Fora, o anel esvazia, o peixe leva linha e a cordinha esquenta.
2. **Puxe (azul).** Anel cheio: a patinha fica azul e parada no meio, a argola gruda nela sozinha. **Dedo para cima, várias vezes, rápido**: cada puxão traz um pedaço da linha. O anel azul vai esvaziando: é o tempo que resta.
3. **Solte (vermelha).** Acabou o tempo ou deu todos os puxões: ele fica **bravo**, a patinha fica vermelha. Tirou o dedo, começa a rodada seguinte, mais difícil.

Cada peixe tem um número de rodadas (Lambari 2, Tambaqui 3, Pintado 3) e de puxões por rodada (4, 5, 5). A linha só encurta com puxão.
Quem não dá todos os puxões precisa de uma rodada a mais.

Para quem é bom: argola dourada (mais rápido), **bolha com prêmio** que sobe ao lado (pegar custa sair da patinha) e a patinha do Tiro (enche com acerto; tocar no Tiro = "Força!").

## Motor: `LakeDuel` (`game/scripts/state/lake_duel.gd`)
Continua puro, passo fixo de `LakeFishing.STEP`, determinístico (sorteio só com o `_rng` da corrida, refeito pelo `replay`). Coordenadas em u, origem no centro do quadro, x −95..95.

### Estado público (a tela só lê)
`paw/paw_prev`, `ring/ring_prev`, `holding`, `on`, `phase`, `phase_left/phase_dur`, `ghost`, `goal`, `center`, `spin`, `crouch`, `pull`, `speed`, `off_time`, `reeling`, `trick` como hoje, mais:
- `phase`: `wait | play | pull | warn | red | rest` (**`pull` entra no lugar de `tired`**).
- `rounds: int`, `stage: int` (rodada, 0..rounds−1), `pumps: int` (puxões por rodada), `pump_need: int` (os desta janela), `pump_count: int`, `pump_age: float` (s desde o último), `pump_lift: float` 0..1 (quanto o dedo já subiu neste puxão).
- `tire: float` 0..1 = o anel azul. Em `play` enche; em `pull` é o tempo que resta (`phase_left / phase_dur`).
- `gold: bool` (argola no meio), `fury: bool` (este vermelho veio depois dos puxões), `last_fail: String` ("off" | "edge" | "red" | "free", a causa do último erro que esquentou ou levou linha).
- `ghosts: Array[Vector2]` (próximos pulos em ordem; `ghost` = o primeiro ou INF).
- `prize: Dictionary` ({} ou {id, pos, prev}): a bolha de prêmio, em coordenadas do quadro.
- Saem `goal_fill`, `_goals` e as contas do recolhimento contínuo.

### Linha
A unidade agora é o **puxão**: `line.total = pumps × rounds`, `line.length` começa igual. O tamanho do peixe (`size_mult` 0,85 a 1,15) multiplica o **fôlego** (tempo para encher o anel), não a linha.
`stage = clampi(floor((total − length) / pumps + stage_round), 0, rounds − 1)`, com `stage_round` 0,35, recalculado só ao fim de cada janela azul e nunca menor que o atual.

### Fases
- **`wait`**: como hoje (nada anda nem pune até um toque novo). Primeiro toque: `_begin_round`, `play`.
- **`play`**: o jeito do peixe move a patinha. Contato:
  - Segurando e `on` (no cabo de guerra: patinha dentro do verde): `tire += dt / breath` (× `gold_mult` 1,6 se `gold`), linha esfria `cool_on` (ou `cool_gold`).
  - Segurando e fora: até `off_grace` (0,3 s) nada; depois `tire` cai `off_drain/breath`, o peixe leva `off_flee` puxões por segundo e a linha esquenta `off_heat`. `last_fail = "off"`.
  - Sem segurar: até `free_grace` (0,7 s, para dar tempo de encostar depois do vermelho) nada; depois o peixe leva `free_flee` e `tire` cai `free_drain/breath`. Esfria `cool_free` sempre. `last_fail = "free"`.
  - `tire >= 1`: `_begin_pull`.
  - Vermelho no meio do jeito: cada rodada tem `reds` (0 ou 1). O momento é quando `tire` passa de um valor sorteado em `red_span` [0,35, 0,7] **e** o jeito está num ponto calmo (pulinhos: parado no lugar; cabo de guerra: fora do verde e sem tranco nos últimos 0,3 s; roda: qualquer hora).
- **`pull`**: dura `pull_seconds` da espécie. A patinha vai macia ao centro, a argola fica grudada (`ring = paw`), `on = holding`. Nada esquenta nem foge. `fight.mood = "tired"` (o palco já desenha o peixe tonto) e o evento `tired` continua saindo.
  - **Puxão** = dedo sobe `pull.rise` (24 u de argola) desde o ponto mais baixo; para armar de novo o dedo desce `pull.back` (12 u) ou levanta e encosta. No mínimo `pull.gap` (0,16 s) entre um e outro. Só o `dy` conta. Ver código abaixo.
  - Cada puxão: `pump_count += 1`, a linha encurta 1 unidade em `pull.seconds` (0,16 s, suave), evento `duel_pump {n, of}`.
  - `pump_need = mini(pumps, ceili(line.length − 0,02))` calculado na entrada.
  - Acaba quando `pump_count >= pump_need` (espera o pedaço terminar de entrar) ou o tempo zera. Linha ≤ 0,02: `line.length = 0` e a corrida abre a rede como hoje. Senão: recalcula `stage`, `fury = true`, evento `duel_fury {stage, full}`, e vai para `warn` com `fury_warn`. Janela completa soma `full_power` (0,15) à patinha do Tiro.
- **`warn` → `red` → `rest` → `play`**: como hoje (patinha parada; tolerância `red_tolerance` 0,3 s; segurando esquenta `red_heat`; `last_fail = "red"`). Soltar a tempo: `duel_let_go`, + `let_go_power` na patinha do Tiro e a rodada seguinte já começa com `tire = let_go_tire` (0,12). No fim do vermelho de fúria: `_begin_round`.
- **`_begin_round`**: `t` = ajustes do jeito + `rounds[stage]` por cima; zera o estado do jeito (pulinhos no lugar do meio, raio 0 crescendo, verde no lugar), sorteia o vermelho da rodada e a espera da bolha.

```gdscript
## Devolve verdadeiro quando completou um puxão (a corrida emite o evento).
func move(dx: float, dy: float) -> bool:
	if not holding: return false
	if phase != "pull":
		... como hoje ...
		return false
	_swing += dy                      # negativo = para cima
	if _armed_up:
		_low = maxf(_low, _swing)
		pump_lift = clampf((_low - _swing) / rise, 0.0, 1.0)
		if _low - _swing >= rise and _pull_clock - _last_pump >= gap and pump_count < pump_need:
			_armed_up = false; _high = _swing; _last_pump = _pull_clock
			pump_count += 1; pump_age = 0.0; _chunk += 1.0; _chunk_rate = _chunk / seconds
			return true
	else:
		_high = minf(_high, _swing)
		if _swing - _high >= back:
			_armed_up = true; _low = _swing
	return false
```
`press()` dentro do `pull` arma de novo (`_armed_up = true`, `_swing = 0`, `_low = 0`). `pump_lift` volta a 0 macio no passo depois do puxão.

### Força do Tiro (patinha cheia, toque no Tiro)
No `pull` ou no `play`: `_chunk += power_pumps` (2) em 0,5 s e, por `power_seconds`, o jeito anda a 35% da velocidade e nada esquenta nem foge.

### Bolha de prêmio
As bolhas do plano (`run.bubbles`) deixam de ficar na água durante a briga nova: sobem no quadro, uma por vez, uma chance cada.
Só em `play`, com `tire < 0,75`, depois de uma espera sorteada em `prize.wait` [1,2, 2,4] desde o começo da rodada ou da última bolha. Nasce em y = +92 do lado oposto ao da patinha
(|x| 52 a 84; no cabo de guerra 44 a 62), sobe a `prize.speed` (52 u/s) balançando 6 u e some em y = −82 (`duel_prize_gone`). Segurando com a argola (no cabo de guerra, a patinha) a até `prize.reach` (34 u): marca `taken` e
emite `bubble` com os mesmos campos de hoje mais `"frame": true` (x e y do quadro). O `_collect` antigo não roda na briga nova.

### Os três jeitos, por rodada (`species.<id>.rounds[]` por cima de `tricks.<jeito>`)
- **`hops` (Lambari, 2 rodadas, 4 puxões).** Fica (`stay`), agacha (`crouch`) mostrando para onde vai e pula em arco. `chain` [mín, máx] = pulos seguidos sem parar (entre eles só `chain_stay` 0,12 s de agachada); todos os lugares da sequência aparecem em `ghosts` desde a primeira agachada. `leap` = pode pular de ponta a ponta (pulo 1,35× mais longo e 1,4× mais alto).
  - Rodada 1: um pulo por vez, `stay` 0,65–0,95. Rodada 2: pula-pula de 2 a 3 pulos, `stay` 0,45–0,7, `hop_seconds` 0,32.
- **`tug` (Tambaqui, 3 rodadas, 5 puxões).** Como hoje, mas o anel enche enquanto a patinha está **dentro do verde**. A cada `flip` s dentro, ele dá um tranco para o outro lado (`duel_goal`) e o verde troca de lugar entre `goals` (desliza a 320 u/s); só volta a contar depois de a patinha sair do verde. Na beirada (`edge`) por mais de `edge_seconds`: esquenta `edge_heat` e o peixe leva linha.
  - Rodada 1: verde no meio. Rodada 2: verde em −36 ou 36, mais força. Rodada 3: verde em −44, 0 ou 44 e balançando 14 u, mais força, um vermelho.
- **`orbit` (Pintado, 3 rodadas, 5 puxões).** Gira e, a cada `turns` voltas, freia e inverte. `wobble` [raio mín, raio máx, período]: o raio respira (redemoinho).
  - Rodada 1: 0,24 volta/s. Rodada 2: 0,32, inverte mais, um vermelho. Rodada 3: 0,36, redemoinho de 34 a 72, um vermelho.

Números de partida (vou afinar pela medida; todos no JSON): `radius` 34/42, `gold` 15 (sai em 19), `gold_mult` 1,6, `off_grace` 0,3, `off_heat` 0,62, `off_flee` 0,35, `off_drain` 0,35, `free_grace` 0,7, `free_flee` 0,5, `free_drain` 0,2, `cool_on` 0,12, `cool_gold` 0,22, `cool_free` 0,5,
`warn` 0,5, `fury_warn` 0,6, `red` [0,8, 1,2], `red_tolerance` 0,3, `red_heat` 1,6, `rest` 0,35, `let_go_power` 0,2, `let_go_tire` 0,12; fôlego (`breath`, s de contato) Lambari 4,6/5,0, Tambaqui 2,4/2,8/3,2 (só dentro do verde), Pintado 5,5/6,0/6,5; `pull_seconds` 2,6 nos três.
O nível do pescador só acelera até 15%. Ajuda pela tentativa: `warn_scale` do peixe (1,0 a 1,3) multiplica `warn`/`fury_warn` e divide o que esquenta; os nós extras continuam.

## Robô (`game/tests/helpers/lake_bot.gd → _duel`)
Joga como gente: vê com atraso, **prevê** o movimento liso (posição vista + velocidade vista × atraso × `predict`), treme, tem velocidade de dedo, reage ao vermelho com tempo sorteado e às vezes se distrai.

| | atraso | predict | tremor | velocidade | reage ao vermelho | distrai (+0,45 s) | puxões/s | reage ao azul | volta a encostar | quer a bolha |
|---|---|---|---|---|---|---|---|---|---|---|
| iniciante | 0,30 | 0,45 | 13 | 300 | 0,42 ± 0,12 | 12% | 2,4 | 0,55 | 0,45 | 20% |
| médio | 0,22 | 0,70 | 9 | 420 | 0,32 ± 0,08 | 6% | 3,2 | 0,40 | 0,30 | 50% |
| bom | 0,17 | 0,85 | 6 | 560 | 0,26 ± 0,05 | 2% | 4,2 | 0,30 | 0,22 | 80% |

Puxão do robô: sobe e desce o dedo 34 u em vaivém no ritmo dele, sem levantar. "holder" encosta e nunca mais mexe nem solta; "untouched"/"idle" nunca encostam. O pulinho visto (`ghosts`) o robô médio e o bom antecipam: vão para o lugar do próximo pulo quando ele sai do chão.

**Metas** (60 brigas, `lake_duel_measure.gd`): na rede iniciante/médio/bom: Lambari 90/98/100, Tambaqui 65/88/97, Pintado 45/78/95 (± 8). Nós perdidos do médio: 0,3 a 0,8 / 0,8 a 1,5 / 1,2 a 2,2. Duração do médio: Lambari 14 a 20 s, Tambaqui 25 a 35 s, Pintado 32 a 45 s. Só segurar ou nunca tocar: 0%.
A medida imprime também, por linha: rodadas jogadas, puxões por janela, % do tempo com a argola dourada, vermelhos soltos a tempo e bolhas pegas.

## Tela (`game/scripts/ui/lake_duel_view.gd`)
Tudo o que já existe continua (quadro, cordinha, dedo embaixo, molas, banho vermelho, uma palavra por vez). Muda:

- **Anel azul** em volta da **patinha** (não da argola): trilho escuro translúcido de 9 u com raio = metade da argola + 9 (`SIZES[..].y * 0.5 + 9`), preenchido no sentido do relógio a partir do topo em azul `#5ccdff` com contorno `INK`, ponta com um brilho que acende enquanto enche (mais forte com a argola dourada). A argola encaixa entre a patinha e o anel: ele também mostra onde ela deve ficar. Some em `warn`, `red` e `rest`.
- **Argola dourada**: `duel_ring_gold` por cima da verde com a mola `_gold` (0..1) quando `gold`; faíscas amarelas de leve ao entrar no dourado (no máximo uma vez por 0,8 s) e `Haptics.tap()`.
- **Azul (`pull`)**: patinha `duel_paw_tired`, argola dourada grudada nela; as duas sobem junto com o dedo (`-40 u × pump_lift`, mola) e voltam. Dos **dois lados** (x = ±(metade da argola + 40)), uma coluna de `pump_need` chevrons apontando para cima (peça `chevron` girada, 26 u, um a cada 24 u, de +44 para cima): apagados a 35%, com uma onda de brilho subindo por eles; cada puxão acende o seguinte dos dois lados com um pulo (dourado). Palavra **"Puxe!"** (azul-claro) que dá um pulinho a cada puxão. Se passar 0,7 s sem puxão, a mãozinha `hand` faz o gesto de deslizar para cima embaixo da patinha, em laço (para no primeiro puxão).
- **Fúria**: no `duel_fury` a palavra é "Solte!" como em todo vermelho. O peixe se debate; em cima da cabeça dele aparecem as marcas de raiva `duel_angry`, uma por rodada passada (1 ou 2), com pulo ao nascer e pulsando de leve até o fim da briga, e dois tufos `duel_steam` saindo na hora da fúria. A posição vem de `game.stage.fish_view(run.hooked).position`.
- **Cordinha quente**: a cor vai de corda a laranja e vermelho com `run.line.heat` (acima de 0,45), tremendo acima de 0,65. Nó perdido: a argola dá um coice e "Um nó!" como hoje.
- **Pulinhos**: todos os `ghosts` aparecem, o primeiro a 40% e os seguintes a 26%, 18%, ligados por um arco pontilhado.
- **Verde do cabo de guerra**: sem o anel próprio (o azul da patinha basta); desliza ao trocar de lugar.
- **Bolha de prêmio**: peça `bubble` com 46 u e o ícone do prêmio dentro (moeda, item ou `chest_closed`), balançando; pega = estoura em faíscas e o prêmio voa ao placar como hoje. `lake_game.gd` converte `frame: true` com `duel_view.center()`.
- **Palavras**: espera "Segure!"; fora por 0,5 s "Vá junto!"; roda "Gire junto!" (até a 1ª meia volta); cabo de guerra "Leve para o verde!" (não mais "Puxe para o verde!", para "Puxe!" ser só do azul); azul "Puxe!"; vermelho "Solte!"; depois dele "Agora!"; toque no Tiro "Força!"; "Um nó!".
- **Primeira vez congela** (só fora de `manual`/`robot`): no primeiro azul da vida o jogo para até o primeiro puxão, com a mãozinha fazendo o gesto; no primeiro vermelho, para até soltar. Marcas `lake_duel:pull` e `lake_duel:red` em `GameState.progress.seen` (`mark_seen`). O `LakeGame` pergunta `duel_view.call("frozen")` junto com a do guia. Um puxão acontece em `move`, sem passo: congelado ainda funciona.
- **Tiro e lagoa** (`lake_game.gd`): `duel_pump` → o Tiro dá um puxão curto (`stage.tug_left = 0.3`, a pose de força já existe), espirro pequeno na superfície, vibração curta; o último puxão da janela → espirro grande, tremida leve e pausa de 0,05 s. `duel_fury` → tremida e vibração forte. `duel_goal` continua sem o puxão grande (só faíscas e vibração).
- **Dica ao escapar**: por `duel.last_fail`: off "Leve a argola junto da patinha!", edge "Não deixe ele chegar na ponta!", red "Ficou vermelha? Tire o dedo!", free "Dourada? Encoste e vá junto!".
- As bolhas do plano não aparecem na água durante a briga nova (`lake_stage.gd`, `lake_fx.gd`).
- Menos animação: sem onda nos chevrons, sem tremor nem mola; tudo troca na hora.

Arte nova (eu faço; use `LakeArt.has(...)` e desenhe sem ela enquanto não chega): `duel_ring_gold` (mesmas âncoras da `duel_ring_ok`), `duel_angry`, `duel_steam`.

## Testes
- `lake_duel_test` atualizado para tudo acima: cada jeito vai até a rede com quem joga certo e sem perder nó; o anel só enche no contato e mais rápido no dourado; fora esvazia, leva linha e esquenta; no azul só o dedo para cima conta (parado, de lado e para baixo não puxam; vaivém e levantar-e-encostar puxam; respeita o intervalo; nunca passa de `pump_need`); janela incompleta pede rodada a mais; rodadas mudam o jeito (pula-pula, verde em outro lugar, raio que respira); vermelho depois do azul sempre; soltar a tempo dá o bônus; bolha pega e bolha perdida; força do Tiro; replay igual; briga antiga intacta. Na tela com toque de verdade: puxões por deslize, primeira vez congela e solta, chevrons, palavras na ordem.
- `lake_duel_shots.gd` com os momentos novos (anel enchendo, dourada, azul com 0 e 3 puxões, fúria com marca de raiva, bolha, pula-pula, verde na ponta, redemoinho) e o modo `--gif`.
