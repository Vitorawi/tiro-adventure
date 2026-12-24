# Briga nova: a argola na patinha (24/12/2026)

Pedido do Vitor: na briga não dava para saber onde pôr o dedo, quando segurar e quando soltar (duas setas opostas). Aprovou a patinha que anda,
com **um jeito de brigar por peixe**, e pediu que o dedo não tampe nada. Alvos: `img/alvo_argola.png`, `img/alvo_dedo.png`, `img/alvo_brigas.png`.
Primeira entrega = **prévia com três peixes** (Lambari, Tambaqui, Pintado). Os outros continuam na briga antiga até ele aprovar.

## A regra (uma só)
**Mantenha a argola na patinha. Ficou vermelha, tire o dedo.**
- O dedo encosta em QUALQUER lugar da tela. A argola nasce em cima da patinha e anda junto com o dedo, presa nele por uma cordinha.
- O dedo fica embaixo; a patinha e a argola ficam acima dele, à vista.
- Argola na patinha = verde, o peixe sobe. Fora dela = creme, ele para de subir e a linha esquenta devagar.
- Patinha vermelha = tire o dedo. Voltou a ficar dourada = encoste de novo.
- Para os peixes da prévia **somem**: seta coral do peixe, seta curva do dedo, disco "Tire o dedo", contornos e rótulos antigos da briga.

## Motor: `LakeDuel` (`game/scripts/state/lake_duel.gd`, puro, passo fixo de `LakeFishing.STEP`, determinístico)
`LakeFishing.Run` ganha `duel: LakeDuel` (null na briga antiga). Existe quando `lake_fishing.json → duel.species` tem o peixe e o plano não é tutorial nem lenda.
Com ele, `_step_fight` chama só o duelo (mais `_move_hooked` próprio, `_collect`, rede e limites de tempo); galhos, lontra e tartaruga ficam desligados.
Tudo em "u" (tela de 360). Origem do quadro da patinha = centro dele. x −95..95, y −50..50.

Estado público para a tela: `paw/paw_prev`, `ring/ring_prev` (Vector2), `holding`, `on`, `trick` ("hops|tug|orbit"), `phase` ("wait|play|warn|red|rest|tired"),
`phase_left/phase_dur`, `ghost` (Vector2 ou INF: para onde vai pular), `goal` (Vector2 ou INF: círculo verde do cabo de guerra), `goal_fill` 0..1, `center` (centro da roda ou INF),
`spin` (−1|0|1), `crouch` 0..1, `pull` 0..1 (força do peixe agora). Eventos por `Run._emit`: `duel_on`, `duel_off`, `duel_hop {to}`, `duel_warn`, `duel_red`, `duel_gold`,
`duel_let_go` (soltou no vermelho a tempo), `duel_goal`, `duel_turn {spin}`, e os antigos `snap`, `tired`, `net`.

- **Começo `wait`:** patinha parada no meio, nada anda nem pune até o dedo encostar (o dedo que fisgou NÃO conta: exige um `press` novo).
- **Dedo:** `press` põe a argola na patinha. `move(dx, dy)` na briga nova recebe u DE ARGOLA (a tela já aplicou o ganho) e só soma, com limite ±110 / ±65. `release` some com a argola.
- **`on`** = segurando e distância argola–patinha ≤ `radius` (34; para sair, `radius_out` 42, para não piscar).
- **Contas (por segundo, em `duel` no JSON):** `on`: recolhe 1,0 e a linha esfria 0,10. Segurando fora: não recolhe; depois de 0,4 s seguidos esquenta 0,38. Solto sem ser vermelho: o peixe desce 0,30, linha esfria 0,5.
  Vermelho segurando: depois de 0,4 s de tolerância esquenta 1,2. Vermelho solto: não perde nada; soltou dentro da tolerância = `duel_let_go` e +patinha do Tiro.
  Multiplica o que esquenta por `_heat_mult` (com piso 0,7). Linha cheia = `_snap` como hoje (nós, folga, volta).
- **Vermelho:** aviso `warn` de 0,5 s (a patinha pisca) e depois 0,9 a 1,2 s de vermelho. A patinha fica parada durante aviso e vermelho, e por 0,35 s depois.
- **Cansado:** `breath` cai enquanto `on`; zerou = `tired` 2,5 s: patinha volta ao meio, brilha, recolhe ×3 e não há perigo.

### Os três jeitos (`duel.tricks`)
- **`hops` (Lambari):** três lugares x −78, 0, 78. Fica 0,8–1,1 s, agacha 0,28 s mostrando o `ghost` no próximo lugar e pula em arco (altura 34, 0,36 s, acelera e freia). Nunca pula dois lugares de uma vez. Vermelho 1× por briga, depois do 3º pulo. Duração boa: 9–12 s.
- **`tug` (Tambaqui):** o peixe leva a patinha devagar para um lado (alterna) enquanto o `goal` verde fica no meio. A argola fica PRESA na patinha (está sempre `on` enquanto segura); o dedo puxa: a patinha anda para onde o dedo está,
  com peso: `v = puxão_do_dedo − força_do_peixe`, com inércia. `puxão_do_dedo` cresce com o quanto o dedo passou da patinha (até 60 u) e a força do peixe pulsa (forte 0,7 s, fraca 0,6 s; `pull`). Aqui `ring` = onde o dedo está e a tela desenha a corda esticada.
  Patinha dentro do `goal` (≤ 26) enche `goal_fill` em 0,7 s → `duel_goal`: recolhe um pedaço grande (≈ 1/6 da linha, em 0,35 s, suave) e ele puxa para o outro lado. Só recolhe devagar (0,35) fora do `goal`. Patinha na ponta por mais de 0,5 s = esquenta 0,45. Vermelho a cada 2 `duel_goal`. Duração boa: 18–24 s.
- **`orbit` (Pintado):** `center` no meio, patinha gira num raio de 46, começa devagar (0,22 volta/s) e chega a 0,36 com a subida. A cada 1,5–2 voltas: ou freia 0,45 s e inverte (`duel_turn`), ou vermelho. Nunca muda de velocidade de repente (suavize). Duração boa: 24–32 s.
- Nível do pescador só acelera até 15%. Sorteios só com `_rng` da corrida.

### Metas (robôs novos em `game/tests/helpers/lake_bot.gd`: segue a argola com atraso, tremor e velocidade máxima de gente)
iniciante (atraso 0,32 s, tremor 14 u) na rede: Lambari ≥ 95%, Tambaqui ≥ 80%, Pintado ≥ 65%. Médio (0,22 s) ≥ 98/92/85. Só segura parado: ≤ 35/5/5. Nunca encosta: 0.

## Tela: `lake_duel_view.gd` (Control próprio, criado pelo `LakeGame` só na briga nova)
- **Quadro:** centro em x = meio da tela, y = altura − 215 u. O peixe e a linha ficam SEMPRE acima de altura − 300 u (ajuste a rolagem do palco só na briga nova). Régua, nós, barra da patinha e X continuam.
- **Dedo → argola:** `press` captura o ponto. Movimento 1:1 vezes 1,2, mas cada lado garante o curso inteiro: se do dedo até a borda da tela (menos 24 u) não cabe a distância que falta para a argola chegar a ±100, o ganho daquele lado sobe o necessário. Idem na vertical (embaixo deixe 40 u livres por causa da barra do iPhone).
- **Desenho, de trás para frente:** trilho (`hops`, `tug`) ou caminho pontilhado em círculo com setinha do sentido (`orbit`); `ghost` a 35%; `goal`; patinha 84 u; argola 104 u (creme → verde com mola, `on`); corda da argola até o dedo (curva solta; reta e tremendo no `tug`); brilho no dedo.
  Peças em `ui/lake/`: `hold` (patinha), `duel_paw_red`, `duel_ring`, `duel_ring_ok`, `duel_goal`, `duel_stump` (centro da roda), `duel_rail`, todas em `LakeArt`.
- **Vermelho:** troca para `duel_paw_red` com um tranco, e um banho vermelho macio sobe da borda de baixo até altura − 170 u (some em 0,2 s). Aviso: a patinha pisca dourado/vermelho 3×. Com Menos animação: sem piscar, só troca e banho parado.
- **Palavra única** acima do quadro (y centro − 82), mesma fonte de hoje: "Segure!" (wait, com a mão `hand` encostando em laço embaixo da patinha), "Vá junto!" (fora > 0,5 s), "Puxe para o verde!" (`tug`), "Gire junto!" (`orbit`, até a 1ª meia volta), "Solte!" (aviso e vermelho), "Agora!" (voltou a dourada e o dedo ainda não encostou), "Recolha!" (cansado). Nunca duas ao mesmo tempo; some quando a pessoa está certa há 1 s.
- **Peixe:** anda para o MESMO lado da patinha (x do peixe segue `paw.x` com atraso macio); no `orbit` ele dá a volta (sobe/desce de leve); no vermelho se debate e solta bolhas; no `duel_goal` o Tiro dá o puxão. Corpo, vara, Tiro e linha usam o que já existe.
- **Animação fluida:** tudo interpolado com `alpha`, molas para argola/patinha, sem saltos; achata ao agachar e estica no pulo; faíscas verdes quando a argola encaixa; `Haptics` como hoje.

## Medida do robô (60 brigas por linha)

`godot --headless --path game -s res://tests/lake_duel_measure.gd -- --rounds=60`

| Peixe | Robô | Na rede | Briga em s (mín–máx) | Nós perdidos | Vermelhos |
|---|---|---|---|---|---|
| Lambari | iniciante | 100% | 11,7 (10,5–13,0) | 0,00 | 1,0 |
| Lambari | médio | 100% | 10,8 (9,5–11,7) | 0,00 | 1,0 |
| Lambari | bom | 100% | 10,5 (9,4–11,5) | 0,00 | 1,0 |
| Lambari | só segura | 0% (linha) | – | 3,00 | 0,9 |
| Lambari | nunca toca | 0% (tempo) | – | 0,00 | 0 |
| Tambaqui | iniciante | 100% | 22,6 (21,7–23,5) | 0,00 | 3,0 |
| Tambaqui | médio | 100% | 21,3 (21,0–21,6) | 0,00 | 3,0 |
| Tambaqui | bom | 100% | 21,1 (20,8–21,5) | 0,00 | 3,0 |
| Tambaqui | só segura | 0% (linha) | – | 3,00 | 3,0 |
| Tambaqui | nunca toca | 0% (tempo) | – | 0,00 | 0 |
| Pintado | iniciante | 97% | 34,9 (25,6–42,7) | 1,15 | 1,8 |
| Pintado | médio | 100% | 25,7 (21,7–28,7) | 0,00 | 1,3 |
| Pintado | bom | 100% | 25,5 (21,5–28,6) | 0,00 | 1,3 |
| Pintado | só segura | 0% (linha) | – | 4,00 | 0 |
| Pintado | nunca toca | 0% (tempo) | – | 0,00 | 0 |

O robô acerta sempre: os números dizem que dá para passar e que só segurar não passa, não que uma pessoa passe fácil.
Falta medir com gente, no celular.

## O que ficou diferente do desenho acima

- Patinha e argola: 80/118 u no Lambari, 76/102 no Tambaqui e 66/97 na roda; o círculo verde tem 128 u e o toco 36 u.
- A roda tem raio 66 u (e gira 0,155 a 0,26 volta/s, freia ou fica vermelha a cada 1,1–1,45 volta): a velocidade do
  dedo é a mesma de antes. O dedo nunca precisa descer a menos de 45 u da borda de baixo.
- No cabo de guerra a argola fica verde só com a patinha dentro do círculo.
- Cabo de guerra: o recolhimento devagar só vale puxando o dedo além do verde; o peixe dá um tranco a cada puxão novo;
  sem gol por 9 s, fica vermelho.
- Tirar o dedo já no aviso não deixa o peixe levar linha.
- O peixe nunca fica abaixo de altura − 360 u, ou − 400 na roda (o desenho pedia − 300), para não brigar com a palavra.
- Palavra extra "Solte e segure!" quando o dedo da fisgada ainda está na tela.
- Nos peixes do fundo, o pé da imagem da água é espelhado para não sobrar uma faixa lisa.
