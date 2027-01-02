# Truques v3: "Passe o dedo e ele faz" (23/12/2026)

Pedido do Vitor: ajustar o minijogo de truques do Sítio (aprender E show) como a Bolinha e a Chuva. "Gosto do estilo de gestos, porém está meio
complicado para a galera. Seria mais fácil se aparecesse na tela direto o gesto só. Muito mais visual e dinâmico, e usar a tela cheia."
Alvos visuais: `tools/art/truques_v3/fonte/alvo_aula.png` e `alvo_show.png`. Substitui o trilho de cartões (`GestureTrack`) na Aula, no Show, no truque da
refeição e na gorjeta da carroça. O treino da Nina na Praça (`TrickTraining`) NÃO muda agora e continua usando o `GestureTrack`.

## 0. De onde veio
| Referência | O que ela ensina | Aqui |
|---|---|---|
| Magic Cat Academy (doodle do Google) | o desenho aparece grande na tela, a pessoa copia e a mágica acontece; ninguém precisa de explicação | o **gesto gigante** |
| osu! / Elite Beat Agents | trilha que se segue com o dedo, anel que mostra o tempo, personagem dançando conforme você acerta | trilha + **anel que esvazia** |
| WarioWare | uma coisa por vez, um verbo só | um disco de cada vez |
| Adestramento de verdade | "fica!" com o biscoito no focinho | o **Fica!** |

Fraco hoje: cartão pequeno correndo no topo, longe do dedo e do Tiro; precisa ler, decorar o gesto E acertar a hora do anel; duas linhas de texto; metade da tela é moldura.

## 1. Ideia em uma linha
**Um gesto enorme aparece na grama. Passe o dedo por cima e o Tiro faz o truque na hora.** Quanto mais rápido e seguido, mais festa.

## 2. Tela (px a 360 de largura, 780 de altura; tela mais alta: o céu cresce, o resto desce junto)
| Faixa | y |
|---|---|
| Plaquinhas (abaixo da área segura) | 14–56 |
| Tiro (e plateia) | 205–440; o fundo desce 40 u na aula e 30 u no show (completa em cima com o `_top`), pés em 415 na aula e 405 no show, no meio do tapete; plateia no palco/grama com pés em ~415 |
| **Discos dos gestos** | centro em 600, raio 112 (um) ou 84 (dois lado a lado, x 94 e 266) |
| Cerca viva | 745–780 |
- Tela cheia, sem HUD nem abas (`set_hud_hidden`, `set_tabs_hidden`), igual à Bolinha e à Chuva. O dedo nunca cobre o Tiro.
- Texto durante o jogo: só número e no máximo uma frase curta de vez em quando.
- Aula de dia no quintal (`fundo_aula`); Show ao pôr do sol no palco (`fundo_show`): dá para saber onde está sem ler.

## 3. O gesto (o ponto principal)
Cada truque tem **forma e cor próprias**, sempre as mesmas (também no caderno e no balão da plateia):
| Truque | Forma | Cor |
|---|---|---|
| Senta | reta para cima | verde `#4FB34A` |
| Deita | reta para baixo | azul `#2F8BE6` |
| Dá a pata | desce e vira à direita (L arredondado) | rosa `#EC3F9B` |
| Rola | volta horária (~300°) | laranja `#F47A1F` |
| Gira | volta anti-horária (~300°) | roxo `#8E55D9` |
| Fala | zigue-zague de 3 pernas, deitado | vermelho `#E0453A` |
| Pula | sobe, desce e sobe (N arredondado, um traço só) | amarelo `#F2B01E` |
- Trilha grossa (36 px, borda creme de 5) com botão de patinha no começo e ponta de seta no fim. Um brilho corre do começo ao fim em laço, mostrando para onde vai.
- **A trilha se pinta embaixo do dedo** com a cor forte e faíscas. Chegou a 88% do caminho: pronto, NA HORA, sem precisar soltar.
- **Encostar em qualquer lugar vale.** Perto da patinha (≤ 60 px) o traço começa nela; em outro lugar, vale o desenho a partir de onde o dedo encostou
  (movimento relativo). Quem faz o gesto longe, menor ou maior também acerta: ao soltar, `GestureRules` confere a forma.
- Generoso: desvio até 46 px da trilha (nível 1) a 34 px (nível 10); saiu, a pintura só para de andar, não volta nem pune. Soltou no meio: a pintura escorre em
  0,35 s e pode tentar de novo enquanto houver tempo.
- Desenhou outra forma: o disco balança ("não é esse") e o tempo continua. Nunca perde ponto.
- Dedo que já estava na tela quando o disco nasce não conta até ser levantado OU andar 20 px (quem emenda um gesto no outro não trava).
- **Tempo:** o anel dourado do disco esvazia; nos últimos 25% fica coral e pulsa. Acabou: o disco murcha, o Tiro inclina a cabeça, segue o jogo.
- **Perfeito** = fechou com o anel acima da metade, num traço só. **Boa** = o resto.
- Acertou: o disco estoura em faíscas da cor (0,12 s) que voam até o Tiro; ele faz o truque com antecipação e assentada; o biscoito voa em arco e ele mastiga.
  O PRÓXIMO disco já nasce 0,25 s depois do estouro: a animação não segura o jogo; truque novo interrompe o anterior com um pulinho de passagem.

## 4. Aula (aprender um truque), ~25 s, sem relógio
10 gestos, como hoje (`trick_settings.lesson`): placa com 10 bolinhas no topo e o X. 1 biscoito por aula, gasto só no fim.
1. **"Olha!" (gestos 1–3, sem anel de tempo).** Só o truque da aula. Na primeira vez do truque, a mãozinha faz o gesto uma vez. O Tiro ainda está aprendendo:
   no 1º ele erra bonitinho (cai sentado / fica confuso e olha para você), no 2º quase, no 3º acerta e comemora. Não perde nada.
2. **Agora vai (4–7).** Com anel de tempo folgado; mistura com o que ele já sabe (regra de hoje). O disco nasce em lugares um pouco diferentes (±26 px).
3. **Com distração (8–9).** A **borboleta** pousa no focinho dele: o Tiro só olha para ela e o disco nasce cinza, com cadeadinho de borboleta; toque nela (ou no Tiro) e
   ela voa, o disco acende. Na primeira aula de todas não há borboleta.
4. **Final dourado (10).** Disco maior e dourado, vale por dois, confete e reverência.
Pontos continuam 0/1/2 por gesto e viram 1 a 3 estrelas (`star_points`). Quem refaz a aula de um truque de nível 2+ começa direto no passo 2 (sem os gestos sem tempo).

## 5. Show (45 s, níveis 1 a 10)
Dois atos de 18 s + **Grande final** de 9 s (cortina de luz, discos rápidos, sem castigo, tudo em dobro, confete).
Entram TODOS os truques aprendidos, inclusive os da Nina.
- **Plateia:** vovó à esquerda e Laís à direita; batem palma a cada acerto, comemoram no Perfeito, levam a mão ao rosto quando passa. Com 25/50/75% das patinhas chegam o esquilo,
  a galinha e o gatinho, um por vez, com um pulinho. É o medidor de aplauso, sem barra nem texto.
- **Pontos:** Boa 10, Perfeito 15; seguidos: ×1,5 com 4, ×2 com 8, ×3 com 14. Deixar passar zera a sequência. Disco dourado (1 a cada ~10) vale o dobro.
- **Empolgação:** com 8 seguidos o Tiro abana sem parar, luzes piscam no compasso e chovem flores da plateia. Quebrou, as luzes voltam ao normal.
### O que cada nível traz (e fica)
| Nível | Texto | Novidade |
|---|---|---|
| 1 | "Passe o dedo na trilha!" | um disco por vez, folgado |
| 2 | "Olha a borboleta!" | borboleta no focinho: toque nela |
| 3 | "A plateia pede!" | **dois discos**: balão mostra o truque que a vovó ou a Laís quer. Fez o pedido: +20 e corações. Fez o outro: vale normal. O que sobra estoura sozinho |
| 4 | "Fica!" | **biscoito no focinho**: disco redondo com pata; encoste e segure 1,0 s sem soltar. Soltou antes: ele come o biscoito (engraçado, só não ganha ponto) |
| 5 | "Discos que passeiam!" | o disco anda devagar de lado; o traço é relativo, então não atrapalha a mão |
| 6 | "Um atrás do outro!" | **dobradinha**: a trilha de dois truques emendados, com uma segunda patinha no meio; o Tiro faz um e já emenda o outro |
| 7 | "A galinha invadiu!" | ela atravessa o palco e para na frente do Tiro; toque nela para espantar (sai cacarejando). Enquanto está lá os acertos não contam para a plateia (disco cinza) |
| 8 | "De cabeça!" | o disco mostra a trilha 0,9 s e ela some: ficam a patinha e a cor. Desenhe de memória. Vale ×2 |
| 9 | "Luzes apagadas!" | 6 s por ato só com o holofote e o disco aceso; bem bonito, um pouco mais rápido |
| 10 | "O grande espetáculo!" | tudo junto |
Também crescem: tempo do anel (2,6 s → 1,35 s), pausa entre discos (0,55 → 0,25 s), tolerância. Nunca duas novidades de "toque" ao mesmo tempo (borboleta e galinha);
nada especial nos 3 primeiros discos de cada ato; o mesmo truque no máximo 2 vezes seguidas; a cada 6 discos aparecem pelo menos 3 truques diferentes.

### Prêmios
- O show do dia (o primeiro completo do dia do jogo) paga o que paga hoje: `trick_show`, 10 moedas, foto na primeira vez, Felicidade do gancho atual.
  Depois disso pode jogar à vontade: vale nível, barra, desafio e recorde, sem moedas de show. Sai o "Já teve show hoje. Volte amanhã!".
- `trick_show_perfect` (missão e prêmio de 3 biscoitos) = show com **3 patinhas**. O texto do desafio muda para "Fazer um show de 3 patinhas".
- **Barra de nível** igual à Bolinha: 3 patinhas sobem na hora; 2 = +50; 1 = +15 (com 8 acertos). Moedas de subir 3 × nível novo. Nunca desce.
- **Desafio do dia** (10 moedas + 1 selo), sorteado só entre o que o nível já tem: `perfect` 12 Perfeitos · `chain` 10 seguidos · `gold` 3 dourados · `wish` 4 pedidos (3+) ·
  `stay` 3 "Fica!" (4+) · `shoo` 3 borboletas ou galinhas (2+).
- **Coleção de 8 fantasias** (chapéus no Tiro, no show, na aula, no menu e no fim; só enfeite):
| id | Nome | Como ganha |
|---|---|---|
| `bow` | Lacinho | desde o começo |
| `party` | Festinha | nível 3 |
| `sailor` | Marinheiro | 3 desafios do dia |
| `tophat` | Cartola | nível 5 |
| `cowboy` | Vaqueiro | nível 7 |
| `jester` | Bobo da corte | 8 desafios do dia |
| `crown` | Coroa | nível 10 |
| `wizard` | Mago | mestre: `master_score` no nível 10 |
O chapéu é preso à cabeça por âncora (x, y, ângulo) em cada quadro; no Rola e no Gira de costas ele acompanha ou some por aquele quadro. Pode usar "Sem fantasia" (`none`).

## 6. Primeira vez
- **Aula:** a mãozinha do gesto 1 é o tutorial. Sem balão. Ela volta se a pessoa ficar 4 s sem fazer nada.
- **Show:** faixa "Nível 1 / Passe o dedo na trilha!" e pronto. Cada novidade, na primeira vez, tem uma frase curta de 1,4 s ("Toque na borboleta!", "Segure!", "A vovó pediu este!")
  e o anel espera parado até o primeiro acerto dela.

## 7. Refeição e gorjeta (um gesto só, ~3 s)
Sem a pergunta de hoje: abre a tela cheia (de dia), o Tiro no tapete com a tigela do prato na frente dele, UM disco sem anel de tempo e, embaixo, um botão
amarelo pequeno "Só dar" / "Só entregar". Fez o gesto: truque, biscoito não (é a comida), +Felicidade como hoje (Perfeito = `bonus_good`). 12 s sem nada: serve sozinho.
Nós `MealTrickSkip` continua; `MealTrickAsk` sai.

## 8. Menus
- **Caderno de truques:** igual, com o gesto novo (cor e forma) no lugar do símbolo antigo.
- **Show:** sai a escolha de 3/4/5 truques. Janela v2: palquinho com o Tiro e a fantasia escolhida, "Nível N" + barra, desafio do dia, recorde, botão "Fantasias" (selo quando há nova) e **Começar o show** (verde).
- **Fim do show:** a mesma janela da Bolinha/Chuva (patinhas, pontos, barra, desafio, prêmios, "De novo" verde, "Fechar").
- **Fim da aula:** `FrameCard` com o Tiro fazendo o truque, 3 estrelas, barrinha do nível do truque ("Sabe bem · 6/8"), "De novo" (se houver biscoito) e "Fechar".

## 9. Animação e imagem (padrão da Bolinha seção 14 e da Chuva seção 13)
- **Parado = em pé** (`sit_0`, respirando, rabo e orelhas por código): assim o Senta aparece de verdade. O Senta ganha um pulinho antes de assentar (8 px) e achatada ao cair.
- 8 quadros por truque, 12 a 14 quadros/s, com antecipação e assentada; achata/estica por código; pés sempre na mesma linha; cabeça do mesmo tamanho. Termina o truque, segura a pose 0,35 s e volta a ficar em pé;
  Deita e Rola voltam pelo quadro de levantar. Parado: respira, pisca, olha para o disco que nasceu.
- Só a trilha e o anel são desenhados por código (linhas grossas com antialias e pontas redondas); disco, patinha, Tiro, plateia e fundo são imagens com mipmap.
- Tremidinha leve e pausa de 40 ms só no dourado e na dobradinha. Vibração leve em cada acerto.
- Fundo vivo: nuvens, bandeirinhas, lâmpadas pulsando, vaga-lumes no show. Menos animação: sem tremor, sem vaga-lumes, sem disco andando na entrada.
- 60 quadros/s em celular: nada de redesenhar a tela inteira por quadro; trilha pré-montada em `Line2D`/malha por disco. Esconde e pausa as telas de trás (como a `YardBallGame`).

## 10. Motor e arquivos
- `scripts/state/trick_play.gd` (`TrickPlay`, puro, passo 1/60): `plan(mode, level, seed, options)` (mode `lesson`/`show`/`single`), `new_run(plan)`, `Run.step()`,
  `Run.finger_down/finger_move/finger_up(pos)`, `Run.events`, `Run.report()`, `replay(plan, report)`; formas em `TrickPlay.path(gesture)` (pontos normalizados −1..1).
  Dados em `data/trick_play.json` (truques: gesto e cor; tempos; níveis; pontos; desafio; fantasias) e âncoras em `data/trick_play_art.json`.
- Tela: `scripts/ui/trick_game.gd` (`TrickGame`), mundo `trick_game_stage.gd`, disco `trick_disc.gd`, menus e fim `trick_game_ui.gd`. `TrickLesson` vira fachada fina com a mesma API
  estática (`current()`, `open`, `open_show`, `offer_meal`, `cancel`, `tutorial_rect`) para `main.gd`, `week_tutorial.gd`, `meal_ui.gd` e `orders_ui.gd` não mudarem mais que o preciso.
- `GameState`: `trick_lesson_plan(id)`, `trick_lesson_finish(id, report, live)`; `trick_show_error()`, `start_trick_show()` (devolve o plano), `trick_show_finish(report, live)`, `trick_show_level`,
  `show_progress/show_challenge/show_hats/show_hat/use_show_hat/see_show_hats`, `dev_show_ready(level)`. O motor é refeito pelo relatório (não confia na tela).
  Campos opcionais em `week.play`: `show_level`, `show_xp`, `show_seals`, `show_hat`, `show_seen`, `show_challenge`, `show_master`, `show_best`. `SAVE_VERSION` fica 47.
- Arte: `tools/truques_art.py` → `assets/sprites/ui/trick/play/` + `data/trick_play_art.json`.
- Testes `trick_play_test` (motor), `trick_game_test` (tela por toque); robô `helpers/trick_play_bot.gd` (lento/médio/bom, com ruído de dedo), medida `trick_play_measure.gd`,
  capturas `trick_game_shots.gd` → `build/screenshots/truques_v3/`.

## 11. Metas do robô (3 patinhas médio/bom)
Nível 1 65/95 · nível 5 40/80 · nível 10 18/50. Lento (dedo devagar, 1 patinha pelo menos no nível 1 em ≥ 90%). Aula: médio tira 3 estrelas em ≥ 60%, lento ≥ 1 estrela sempre.
Prova do reconhecimento: 7 formas × 200 desenhos tortos (tamanho 0,6 a 1,5, giro ±18°, tremor) = ≥ 97% aceitos na certa e ≤ 1% numa forma errada.

## 12. Medidas (23/12/2026)
- **Robô (3 patinhas médio/bom), depois que a seta passou a caber na bolha:** nível 1 80/97 · nível 6 50/80 · nível 10 20/50. Falta conferir com gente de verdade.
- **Reconhecimento** (desenhos tortos sintéticos): 100% na forma certa, 0,08% numa forma errada.
- **Seta dentro do anel:** `TrickPlay.fit_size()` encolhe só o desenho de trilhas com canto longe do centro; o toque acompanha. Folga mínima conferida no `trick_game_test`: 0,3 u.
- **PC, show nível 10, 20 s:** 16,7 ms por quadro (mediana e p95), máximo 19,8 ms, até 202 desenhos.
- **Web em Chrome emulado (390×844) com o processador 4× mais lento e toque real:** aula p95 16,8 ms, show nível 10 p95 16,8 ms com 3 quadros acima de 33 ms em 1.470. O carregamento passa de 3,5 s nesse caso, atrás da capa com a fantasia balançando e o X.
- Não testado: celular de verdade (toque, vibração, área segura).
- Patinha quase cheia para em 80% no placar: só fica inteira quando é ganha.
- **Proporção no show (pedido do Vitor, 23/12):** o Tiro é um filhote perto de gente. Ele fica com 0,6 do tamanho da aula (`SHOW_UNIT`), no palco; a vovó e a Laís têm 250 u (`CROWD_HEIGHT`), nas laterais e na frente do palco, mais perto da câmera. Vale sobre os tamanhos da seção 2. O focinho e o corpo do Tiro no motor acompanham (`butterfly.show` em `trick_play.json`).
- **Pés no chão (pedido do Vitor, 23/12):** a plateia fica na grama na frente dos canteiros (`CROWD_FEET` 508), com sombra; o Tiro no meio do tapete (`SHOW_FEET` 423) e, empolgado, balança sem flutuar.
  Os quatro desenhos de cada pessoa encaixam no mesmo ponto do corpo (`FIT` em `tools/truques_art.py`): na palma só mexem braços e rosto (a Laís estava espelhada em três deles). Só a Laís pula
  (`JUMP_*`, sai do chão e pousa, com palmas entre um pulo e outro); a vovó comemora sem tirar os pés. O gatinho virou de corpo inteiro (`cat_watch`).

## 13. Mais variedade desde o nível 1 (pedido do Vitor, 23/12/2026; vale sobre as seções 5 e 6)
"Botar mais variações de tipo de movimento, até nos primeiros níveis, para não ficar tão igual sempre. Gosto da borboleta, de ter que clicar: põe algo disso, clicar no gato, pra ser rápido."
A primeira fantasia deixa de ser o lacinho e vira a **bandana** (`bandana`; escolha antiga `bow` cai nela sozinha).

### 13.1 O mesmo truque com desenhos diferentes
A cor continua dizendo o truque; a trilha varia. `tricks.<id>.shapes` = lista, a primeira é a de sempre (`gesture`). Sorteada no show em todos os níveis (metade das vezes a de sempre).
| Truque | Desenhos |
|---|---|
| Senta | `up` reta · `up_slant` inclinada · `up_arc` curva |
| Deita | `down` reta · `down_slant` inclinada · `down_arc` escorregador |
| Dá a pata | `hook` · `hook_left` espelhado · `smile` sorriso (U aberto) |
| Rola / Gira | `cw`/`ccw` · `cw_spiral`/`ccw_spiral` caracol (~1,4 volta) |
| Fala | `zigzag` · `wave` onda macia · `zigzag_down` em pé |
| Pula | `double_up` · `hop` dois arcos (bolinha quicando) |
Par, dobradinha, memória, dourado e "teach" usam só o desenho de sempre. Na aula, só com o truque já conhecido (`fresh` falso), nos cartões 5 e 7.

### 13.2 Quatro jogadas novas (não são gesto; entram na mesma fila, com o mesmo anel)
| `kind` | Texto na 1ª vez | O que faz | O Tiro |
|---|---|---|---|
| `tap` | "Toca aqui!" | bolha com a mão aberta: um toque (2 no nível 5+, 3 no 8+). Anel × 0,7 | bate a pata (quadros `paw_*`) |
| `cat` | "Pega o gatinho!" | o gatinho roubou o biscoito e aparece num canto da área dos discos: toque nele. Níveis 1–3: 1 ou 2 pulos (some numa nuvenzinha e aparece em outro canto), 4–7: até 3. Do nível 4 em diante às vezes **atravessa correndo** e é um toque só. Escapou = erro normal | late; quando pega, o biscoito volta voando para ele |
| `rub` | "Escova!" | bolha com a escova: esfregue de um lado para o outro (520 u de caminho dentro da bolha). Anel × 1,1. Pintura = brilho enchendo em volta | fica de olhinho fechado, corações |
| `pops` | "Estoura!" | 3 bolhas de sabão flutuando (4 no 5+, 5 no 8+): toque uma por uma OU passe o dedo por todas. Anel × 1,1 | dá um pulinho a cada uma |
- Entrada por nível: 1 `tap` e `cat`; 2 borboleta e `rub`; 3 pedido e `pops`; 4 "Fica!"... Textos dos níveis: 1 continua "Passe o dedo na trilha!", 2 "Olha a borboleta!" etc.
- `show.first_plain` 3 → 2. **Nunca mais de 2 gestos simples seguidos** depois disso (`show.max_plain`): o terceiro é sempre uma jogada especial liberada naquele nível. Nunca a mesma especial duas vezes seguidas.
- No grande final entram `tap`, `cat` (1 pulo) e `pops`, que são rápidas.
- Pontos iguais aos do gesto (Boa/Perfeito pelo anel). Contam sequência. `counts.cat` conta gatinhos pegos; desafio do dia novo `cat` "Pegar 4 gatinhos" (nível 1+).
- Borboleta e galinha não vêm junto com elas (só com gesto).
- Na aula, quando não é a primeira de todas, o cartão 6 é um gatinho (`lesson.cat_card` = 5), sem especiais nas outras.
- Metas do robô da seção 11 continuam; recalibrar `paws` e `master_score`.

### 13.3 Como ficou (23/12/2026)
- Bandana de pescoço, um desenho por pose, com patas e queixo passando na frente; de costas aparecem só a faixa e o nó.
- Nunca o mesmo desenho duas vezes seguidas; par e dobradinha contam como gesto. Gestos = 52 a 56% dos discos.
- Gato: cada pulo dá +35% de anel; 2 a 3 toques. Nível 5: terceiro corte 1720.
- Robô (60 partidas, 3 patinhas médio/bom): nível 1 72/97 · nível 5 52/68 · nível 10 22/45. `master_score` 2490. Falta conferir com gente e no celular.


## 14. A Aula virou um treino contra o relógio (01/01/2027; vale sobre as seções que descrevem a Aula de 10 gestos)

Pedido do Vitor: manter o jogo de hoje, com cara de treino, poses o mais rápido possível, variado e divertido logo de cara, mais interativo. Ele recusou trocar por outro jogo.

- **39 segundos em três partes** (`trick_play.json → lesson.parts`): Aquecer 12 s, Treinar 16 s, Turbo! 11 s (vale por dois). Fez a pose, a próxima vem na hora; a pessoa faz quantas conseguir, sem número certo.
- **Desenhos novos desde a primeira bolha:** coração, estrela, raio, montanha, laço, peixe, triângulo e oito, além dos que já existiam. Cada forma tem cor própria e solta uma figura quando acerta. Nunca mais de dois riscos simples seguidos (`max_plain`). Entre eles entram as jogadas de toque (Toca aqui, Estoura, gatinho, Escova) e, na primeira aula, ficam de fora "Fica!" e a dobradinha (`first_skip`).
- **Laís treina junto:** fica ao lado do Tiro, bate palma e pula nos acertos.
- **No alto:** só o relógio e três estrelas que enchem. Selo ×2, ×3 quando emenda acertos.
- **Estrelas por pontos** (`star_points`, um trio por nível do truque). Chegar ao fim sempre dá pelo menos 1 estrela. O nível do truque (3/8/15 estrelas somadas), o custo de um biscoito no fim e as missões não mudaram.
- O dedo pode emendar um desenho no outro sem levantar.
- Medido com robôs (`trick_play_measure.gd -- --mode=lesson`, 15 aulas cada): nível 1, devagar 2 estrelas (80%), médio 3 (87%), bem 3 (100%); nível 4, devagar 1 ou 2, médio 3 (60%), bem 3 (93%). Jogador médio faz uns 34 acertos por aula.
- Filme: `trick_game_shots.gd -- --only=filme`; telas: `--only=aula`.

## 15. Tiro animado de verdade e ambiente novo (02/01/2027; só visual)

Pedido do Vitor: manter o esquema e deixar o ambiente e a animação do bebê profissionais; ele parecia voar.

- **Um clipe por truque**, com quadros tirados de vídeo do Scenario: começa e termina no mesmo sentado, então um truque emenda no outro. Acerto novo no meio de um truque corta para o próximo; só o pulinho e o Pula! saem do chão.
- **Parado** ele abana o rabo; de vez em quando olha para o lado ou fecha os olhinhos e volta ao rabo.
- **Chão:** os pés vêm medidos em cada quadro (`foot`); rolar desce até encostar (`assenta`). A sombra é curta, colada nele, e encolhe no pulo.
- **Quintal:** uma plataforma redonda no meio, gramado liso e cerca ao fundo. **Palco:** mesma arte, com o fundo distante e as moitas da frente um pouco desfocados para o Tiro aparecer.
- Laís e vovó ficam inteiras na tela e nunca encostam nele, nem pulando.
- Conferir mudança de arte: `trick_game_shots.gd -- --only=aula|show|refeicao` e o filme `--only=filme`; chapéu e bandana em todos os quadros: `trick_hat_sheet.gd`.
