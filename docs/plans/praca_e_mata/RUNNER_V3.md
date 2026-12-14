# Passear junto v3: corrida sem paradas (13/12/2026)

Pedido do Vitor: o cheirar (parar e bater no botão) é chato e bugado (se pulou, o Tiro fareja no ar); quer um jogo bem
dinâmico, no estilo dos corredores/plataformas difíceis: mais pulo, mais agachar.

## O que os jogos do estilo fazem (referências)
- **Canabalt / Dino do Chrome**: o mundo nunca para; a velocidade sobe sozinha; o obstáculo aparece com ~1,2–1,5 s de aviso.
- **BIT.TRIP RUNNER**: dois verbos que se encaixam (pular, deslizar) em frases de ritmo; o prêmio está NO caminho do pulo.
- **Subway Surfers / Super Mario Run**: pular e, no ar, apertar para baixo = cai na hora e já sai deslizando; moedas desenham
  o arco certo do pulo.
- **Celeste**: controle que perdoa (toque um pouquinho antes de pousar ainda vira pulo), dificuldade que vem do desafio e não
  do botão.
- **Trechos montados à mão** e encadeados: ensina, varia, combina, respira.

## Regras de ouro
1. **O passeio NUNCA para** por causa de evento comum (só nas dicas de primeira vez, no treino e no evento de história com
   `forced_calm`). Nesses, o Tiro termina de pousar antes ou congela só na dica; nunca fica parado no ar fora da dica/treino.
2. **Algo para fazer o tempo todo**: ~1 ação a cada 1,2–1,4 s no nível 1, ~1 a cada 0,9–1,0 s no nível 10. Vão livre máximo
   sem nada: 2,5 s (fora do começo e do fim).
3. **Tudo é possível**: o robô de tempo perfeito passa TODO plano (rotas × níveis × sementes) sem nenhum "miss".
4. Errar não encerra (tropeço + zera combo), como hoje. Coragem, moedas, achados, patinhas, níveis e save: mesmas regras.

## Física e câmera (valores de partida; ajustar medindo)
- `jump_seconds` 1,0 → **0,85** com a MESMA altura em px (pulo mais firme, sem encurtar a distância porque o mundo corre mais).
- `PX_PER_SECOND` 125 → **165**. `TIRO_X` 0,44 → **~0,34** e `LAIS_X` → ~0,10 para enxergar mais à frente. Velocidade dos
  níveis/rotas reescalada: visão mínima de um obstáculo comum ≥ 0,7 s no pior caso (nível 10, fim da rota mais rápida).
- **Buffer de pulo** em `LeashRules` (`motion_tap`/`motion_step`, física única): toque a menos de ~0,13 s de pousar (descendo, pulo
  duplo já usado, OU altura < 0,15) vale como pulo assim que pousar, em vez de gastar o duplo rente ao chão ou sumir.
- **Descida rápida**: Agachar no ar já existe; ganha peso: poeira, achatada e uma tremidinha ao pousar; segurando, sai agachado.
- `hit_window` dos níveis: 0,18 → no máx. ~0,27.

## Trechos em batidas
`game.segments` passa a medir em **batidas** (`beat` por nível: 0,60 s no 1 → 0,45 s no 10), não em segundos × escala. Vão
entre trechos também em batidas (1,5–2 no nível 1; 1–1,5 no 10). Espaços mínimos: pulo→pulo 2 batidas; pulo→agachar 1,5–1,75
(descida rápida); agachar→pulo 1,5; duplo→qualquer 2,25+.

Famílias: `low`, `high`, `air` como hoje, mais:
- `wide` (poça comprida / riachinho): precisa do pulo duplo pela LARGURA (janela própria ±0,42 s, altura de `low`).
- itens `fast` (bola rolando, passarinho rasante): mesma regra de `low`/`air`, mas chegam visualmente ~1,6× mais rápido.

Catálogo mínimo (dificuldade 1 · 2 · 3), batidas entre parênteses:
1: `hop` low(0)+arco de petiscos em cima · `hop_hop` low(0) low(2) · `slide` air(0)+petiscos no túnel · `treat_wave` arcos(0, 2)
2: `hop_slide` low(0) air(1.75) · `slide_hop` air(0) low(1.5) · `triple` low(0,2,4) · `big_step` high(0)+escada · `long_slide`
   air(0, .75, 1.5) segurando o botão · `ball_hop` low fast(0) low(2.25) · `pond` wide(0)+petiscos no arco grande
3: `slam` high(0) air(2.25) · `zigzag` low(0) air(1.75) low(3.25) air(5) · `gauntlet` low(0) low(2) air(3.75) low(5.25) ·
   `bird_ball` air fast(0) low fast(1.75) · `stairs` low(0) high(2.25) air(4.5) · `pond_hop` wide(0) low(2.75) ·
   `wave` air(0) low(1.5) low(3.5) air(5.25) · o do osso dourado.
Onda: fácil → médio → difícil → respiro (petiscos) e recomeça mais alto; os últimos ~20% são a **"Reta final!"** (aviso rápido,
trechos 2–3 no nível 1 até o teto do nível, linhas de velocidade).

## Cheiro → achado na corrida
- O `scent` continua existindo no plano e em `dug` (mesmos achados/recompensas), mas vira um **brilho no chão que o Tiro pega
  AGACHADO ao passar** (focinho no chão), sem parar, sem bater no botão. Passou em pé ou no ar: só não pega (não zera combo).
- Sai o estado `dig` inteiro (`dig_taps`, `dig_seconds`, `hint_dig`, `_dig_*`, "Toque rápido").
- Entram como trechos com cota (quantidade do caminho garantida, espalhados): `find_slide` air(0) achado(1.25) "segura mais um
  pouquinho" · `find_hop` low(0) achado(1.75) · `find_solo` achado(0). `_check_inputs` confere `dug` pela física (agachado).
- Dica de primeira vez: "Agache para pegar o achado!". Textos dos amigos falam em achado, não em cheiro.

## Susto
Vira parte da corrida: `hold_seconds` 1,2 → **0,7**, espaço reservado menor (≈1,1 s antes, 0,9 s depois). Continua no botão
Agachar/"Segurar". Só a bicicleta do Mirante (`forced_calm`) espera o jogador.

## Como ficou (implementado)

- **Sem paradas:** o estado `dig` e tudo dele saiu (`dig_taps`, `dig_seconds`, `hint_dig`, "Toque rápido"). O achado (`scent`, plano e relatório `dug` iguais) brilha no chão e é pego ao passar AGACHADO dentro de `physics.scent_window` (±0,25 s); em pé ou no ar só passa, sem punir. A dica de primeira vez é "Agache para pegar o achado!" (mão e brilho no Agachar). No susto da história (`standoff`) a física segue (o Tiro termina de pousar); só dicas e treino congelam.
- **Física:** `jump_seconds` 0,85 (mesma altura em pixels), `PX_PER_SECOND` 165, `TIRO_X` 0,34, `LAIS_X` 0,10. Buffer de pulo (`jump_buffer` 0,13 s ou altura < `buffer_height` 0,15, descendo): o toque vira pulo ao pousar e não gasta o duplo. Descida rápida pousa com poeira, achatadinho e tremidinho e sai agachada se o botão segue apertado. `LeashRules.ideal(game)`: pulo simples a 0,425 s do evento; duplo a 0,65 e 0,30; agachar começa 0,15 antes e termina 0,08 depois da janela.
- **Plano em batidas** (`levels[n].beat` 0,60 a 0,45 s; `gap_beats` 1,5 a 1,0; 22 trechos em `game.segments`): ondas fácil, médio, difícil, respiro; 20% finais (`final_from` 0,8) só trechos 2 a 3 e faixa "Reta final!" com riscos de velocidade. Folga entre ações em `game.rest_after` × `levels[n].rest`. Famílias novas: `wide` (poça comprida/riacho, duplo, janela ±0,42 s) e `fast` (bola e passarinho, `fast_factor` 1,6 na posição). Achados são trechos de cota (`find_slide`, `find_hop`, `find_solo`) e o que não couber vira `find_solo` no maior vão; a quantidade por caminho (+1 do parceiro) é exata. Susto: segurar 0,7 s; reserva de 1,1 s antes e 1,2 s depois. Primeiro passeio da Praça: `force` `hop`, `slide`, `big_step`.
- **Dificuldade (bot probabilístico, 300 passeios por nível, `leash_level_measure.gd`):** janela `hit_window` 0,12 a 0,295; velocidade visual 1,0 a 1,25. Tabela e ações por segundo abaixo.
- **Testes:** `leash_flow_test` (invariante: robô perfeito sem nenhum "miss" em todas as rotas x níveis x 25 sementes, cota de achados, vão máximo, ritmo, relógio nunca para na tela real, buffer, descida rápida, famílias novas, `validate` recusa `dug` sem agachar); `leash_test`, `leash_game_test`, `leash_training_test` ajustados. Capturas: `tests/leash_v3_shots.gd` -> `build/screenshots/leash_v3/`.

| Nível | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 |
|---|---|---|---|---|---|---|---|---|---|---|
| Bom (3 patinhas) | 83% | 86% | 81% | 86% | 83% | 81% | 79% | 80% | 64% | 38% |
| Médio (3 patinhas) | 49% | 54% | 43% | 56% | 38% | 37% | 45% | 18% | 14% | 4% |
| Ações por segundo (robô perfeito) | 0,74 | 0,72 | 0,72 | 0,69 | 0,71 | 0,73 | 0,78 | 0,83 | 0,85 | 0,82 |

Medido com 300 passeios por nível depois da revisão (a folga fixa de 1,0 a 1,4 s virou `game.rest_after[antes][depois]` × `levels[n].rest`). A conta por segundo inclui aquecimento, fim e sustos e junta agachares seguidos; entre um evento e outro o intervalo mais comum é 1,0 a 1,4 s no nível 1 e 0,8 a 1,0 s no 10, quase o tempo de um pulo inteiro no ar. A subida não é lisa: do nível 1 ao 7 a dificuldade quase não muda para os robôs e só aperta de verdade do 8 em diante. O jogador médio ficou abaixo da meta no nível 1 (49%, meta 60 a 75%).
