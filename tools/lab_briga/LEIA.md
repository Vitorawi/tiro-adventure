# Laboratório da briga (página para testar ideias da pesca no celular)

Página de uma tela só, em pé, que o Vitor abre no iPhone para jogar as brigas dos peixes com a arte do jogo e dizer quais ficaram boas.
O motor (`motor.js`) já está pronto e testado por robôs (`robo.js`); **falta a tela**. Quando uma ideia for aprovada, o motor vira GDScript.

Arquivos: `index.html` (marcação e CSS), `tela.js` (canvas, dedo, telas), `motor.js` e `art.js` (não editar), `preparar.py` (monta `build/lab_briga/`: arte em webp + cópia dos arquivos).
Scripts comuns, sem build e sem biblioteca, carregados por caminho relativo nesta ordem: `art.js`, `motor.js`, `tela.js`. Imagens em `art/<nome>.webp`; tamanhos e âncoras em u em `self.ARTE[nome]`.
Fonte: Fredoka do Google Fonts (`https://fonts.googleapis.com/css2?family=Fredoka:wght@500;600;700&display=swap`), reserva `system-ui, sans-serif`. Nenhuma outra coisa de fora.

## A regra do jogo (três cores, três verbos do dedo)
**Dourada: siga. Azul: toque rápido. Vermelha: solte (não toque).**
Dourada: o dedo encosta em qualquer lugar; a argola nasce na patinha e anda com o dedo, presa por uma cordinha (o dedo fica embaixo e não tampa). Argola na patinha enche o anel azul em volta dela.
Anel cheio: ele cansou. Some tudo e a patinha azul vira um **botão grande**; cada toque puxa o peixe um pouco, e vale **quantos toques couberem no tempo** (sem limite). O anel azul é o tempo que resta. Acabou o tempo: um respiro neutro com o total de toques.
Depois ele fica bravo (vermelha): dedo fora da tela. E começa a rodada seguinte, mais difícil.

*Por que mudou (24/12):* na primeira versão o azul era "Puxe!" com o dedo para cima várias vezes. O Vitor não entendeu: a corda pendurada pede para puxar para baixo, as setas mandavam para cima e era preciso repetir. Na partida dele foi 1 puxão de 5, com 1,65 s até o primeiro, e todos os vermelhos perdidos (reação real de 0,57 a 0,68 s contra 0,5 s de aviso). Regra que fica: **toda palavra na tela é um verbo do dedo, um objeto só para tocar, nada de seta.**
Imagem da primeira ideia: `docs/plans/pesca_v2/img/alvo_desafio.png`. A tela do jogo de hoje: `game/scripts/ui/lake_duel_view.gd`.

## Medidas
Tudo em **u**: 360 u = largura do palco. `k = min(largura da janela, altura × 0,54) / 360`; em janela larga o palco fica centrado, com o fundo na cor da água funda nas laterais. `H = altura / k` (limite 560 a 860).
Canvas único com `devicePixelRatio` (máx. 3). Centro do quadro da patinha: x = 180, y = H − 215 − reserva de baixo (`env(safe-area-inset-bottom)`). Superfície da água: `S = clamp(H × 0,30 + 24, 220, 322)`.
60 quadros por segundo no iPhone: nada de `shadowBlur`, `filter` ou leitura de pixels no desenho; brilhos prontos em canvas fora da tela.

## Ligação com o motor (`self.Briga`)
`const d = new Briga.Duel('lambari', { diff: 'normal', seed })`. A cada quadro some o tempo e chame `d.step()` em passos de `Briga.STEP` (1/60); desenhe com interpolação entre `pawPrev/ringPrev` e `paw/ring` (a argola do dedo pode usar o valor atual, para responder na hora). Consuma `d.events` a cada quadro.
Entradas: `d.press()` (no azul é um toque; `true` se contou), `d.tap()` (toque do segundo dedo, só no azul), `d.move(dx, dy)` em u de argola (no azul, riscar 46 u também conta um toque e devolve `true`), `d.release()`, `d.tapDog()`.
Ler: `phase` (`wait|play|pull|cheer|warn|red|rest`; `cheer` = respiro depois do azul, tocar não faz nada), `danger` (0 nada, 1 pisca, 2 vermelho; use isto, não a fase, para o vermelho: o pacu e o poraquê têm os deles), `paw`, `ring`, `grip` (onde desenhar a argola), `attached`, `holding`, `on`, `good`, `gold`, `tire` (anel azul 0..1; no azul é o tempo que resta), `heat` (cordinha 0..1), `knots/knotsMax`, `length/total`, `stage/rounds`, `pumpCount/pumpAge/lastTaps` (toques do azul, sem limite), `pulling` (já deu o primeiro toque; antes disso o tempo espera até 0,9 s), `power` (0..1) e `powerLeft`, `prize` ({x, y, prev} ou null), `ghosts` ([{x, y, fake?}]), `goal/goalR`, `center/rx/ry/spin` (roda oval), `places` (lugares possíveis, [{x, y}]), `crouch`, `lean`, `pull` (força), `clouds` ([{x, y, r}]) e `hidden`, `charge` ({n, lit, k}), `stuck/rock`, `airborne`, `fleeing`, `state` (`fight|won|lost`), `reason`, `lastFail`, `stars()`, `report()`.
Eventos (`type`): `round warn red safe letgo touch pull pump stop power fury snap won lost on off gold hop land turn stop goal stuck shake unstuck dig hehe leap splash perfect spark shock prize prizeGot prizeGone`.

### Dedo → argola
Copie a regra de `press_at`/`drag_to` do `lake_duel_view.gd`: ganho 1,2, maior no lado onde não cabe o curso até a borda (alcance `BASE.region.x + 6` de lado e `BASE.region.y + 6` para cima e para baixo), e ao passar do limite a âncora vai junto (voltar responde na hora).
No azul (`phase === 'pull'`) mande só o deslocamento cru × 1,2, e **todo dedo que encosta na tela conta**: o primeiro por `press()`, os outros por `tap()` (dá para bater com dois polegares). **Reancore sempre que a fase mudar** (âncora = dedo agora, âncora da argola = `d.ring`).
Pointer Events, `touch-action: none`, só o primeiro dedo, `preventDefault` em tudo do canvas; sair da janela ou `pointercancel` = soltar. Rato também joga.

## O que desenhar, de trás para frente
1. **Lagoa.** Água `agua_raso` (lambari, tilápia), `agua_meio` (carpa, pacu, tambaqui, cascudo) ou `agua_fundo` (traíra, pintado, poraquê) de S para baixo, 360 u de largura; `margem` com a base em S (o que passar do topo é cortado). Linha branca fina e viva na superfície. Bolhinhas subindo devagar.
2. **Deque e Tiro.** `pier` com a âncora `end` em (122, S − 62); `bucket` a 0,82 em (4, S − 62), base no deque; Tiro com a âncora `feet` em (76, S − 60). Poses: `tiro_pull_0,1,2,1` em laço (6 por segundo) segurando e no acerto; `tiro_pull_3` com o dedo fora; `tiro_super` em cada puxão e na "Força!"; `tiro_joy` pulando ao ganhar; `tiro_sad` ao perder; `tiro_alert` no vermelho.
3. **Vara e linha.** Vara: curva grossa marrom com contorno escuro da boca do Tiro (âncora `mouth`) até a ponta perto de (170, S − 172), que verga com a força (`pull`, `heat`) e em cada puxão. Linha da ponta à boca do peixe: creme, amarela, laranja, vermelha conforme `heat` (0, 0,34, 0,62, 0,86), frouxa com o dedo fora, tremendo quente.
4. **Peixe.** `peixe_<id>` calmo, `peixe_<id>_forca` quando `pull > 0,55`, `heat > 0,6`, `danger` ou azul; comprimento 105 (lambari) a 170 u (pintado); x = 180 + paw.x (atraso macio, nunca sai pela borda), y entre S + 45 (quase fora) e H − 400 (linha cheia) conforme `length / total`, sobe aos pulos em cada puxão; espelha para o lado que nada; balanço de nado leve. No vermelho se debate e solta bolhas. Marcas `raiva` em cima da cabeça: uma por rodada passada (`stage`), com pulo ao nascer; `vapor` dos dois lados na fúria. No azul, tonto (cor mais clara e duas `spark` girando).
5. **Quadro da patinha** (centro acima; patinha de 80 u, argola de 118 u na largura do aro; no cabo de guerra 76/102 e na roda 66/97):
   - **Região** (24/12, pedido do Vitor: mais espaço para andar). A patinha anda até `BASE.region` = ±118 u para os lados e ±58 u para cima e para baixo (no salto sobe mais, saindo por cima). Fundo: peça `regiao`, cercado de corda com boias de 348 x 220 u centrado no quadro, atrás de tudo; some para 25% no azul e no `cheer`; no vermelho fica com um brilho vermelho em volta. Não existe mais o trilho de madeira (só o cabo de guerra tem um, com 300 u, esticado só no meio).
     Lugares possíveis (`places`, no pulinho, no engana e nas pedras): discos claros de 58 u a 16% no chão da região, para a pessoa saber onde ele pode parar; nas pedras, a peça `pedra` a 35% em cada lugar.
     Roda: caminho pontilhado oval (`rx`, `ry`) andando no sentido, `duel_stump` 36 u no meio, duas setinhas do sentido.
   - **Anel azul** em volta da patinha: trilho escuro translúcido de 9 u no raio da argola + 9, preenchido do topo no sentido do relógio em `#5ccdff` com contorno `#4a2408`; brilho na ponta quando enche, mais forte no dourado. Some com `danger === 2`.
   - Patinha: `hold`; `duel_paw_red` com `danger` (piscando 12 por segundo no aviso, tranco e tremor no vermelho); `duel_paw_tired` no azul. Achata com `crouch`, estica no pulo, balança ao cair; inclina com `lean`. Brilho macio atrás.
   - Argola: `duel_ring` (fora), `duel_ring_ok` (dentro), `duel_ring_gold` (`gold`, e sempre no azul), trocando em 0,1 s; pulinho ao encaixar. O centro e o ponto da corda estão nas âncoras `center` e `loop`.
   - Cordinha da argola até o dedo (curva solta; reta e tremendo no cabo de guerra e na pedra), cor de corda indo a laranja e vermelho com `heat`, tremendo acima de 0,65; `duel_knob` 36 u e um brilho no dedo.
   - **Azul = botão.** Em 0,18 s somem trilho, argola, cordinha, bolinha da corda, fantasmas e tudo do jeito; fica UM objeto. A patinha vai ao meio e cresce de 80 para 132 u com pulo, em cima de uma base fixa (disco de raio 70 u, `#17639f`, contorno `#4a2408` de 4 u, 9 u mais baixo), para parecer botão de apertar. A cada toque a face desce 8 u em 0,04 s, achata 6% e volta em 0,12 s; com o dedo na tela fica embaixo.
     Anel do tempo em volta da base (raio 86, 9 u de grossura), esvaziando; nos últimos 30% fica coral e pisca.
     Mãozinha **batendo no botão** 3,3 vezes por segundo (a face desce junto com ela, um círculo branco abre a cada batida) desde o começo até o primeiro toque, e de novo depois de 0,6 s sem tocar. Sem setas.
     Cada toque: número dourado saltando no canto de cima do botão (1, 2, 3..., maior a cada um), poucas faíscas da borda, círculo branco onde o dedo bateu, o peixe dá um solavanco e sobe, o Tiro alterna `tiro_super` e `tiro_pull_2`, a vara verga. Nos últimos 0,9 s o anel fica coral, pulsa e o botão treme.
     **Respiro (`cheer`, 0,45 s):** o botão salta e encolhe para 96 u ainda azul, faíscas, Tiro contente e o total em dourado: "16 toques!", ou "Recorde! 16" se passou o guardado em `lab.toques` (a partir de 8). Nada de vermelho aqui.
   - **Fantasmas** (`ghosts`): próxima posição a 40%, as seguintes a 26% e 18%, com aro branco fino e um arco pontilhado ligando. `fake: true` usa a peça `fake` (medalhão roxo "?") a 85%.
   - **Cabo de guerra:** `duel_goal` de 128 u no `goal`, atrás da patinha.
   - **Pedra (cascudo):** `pedra` de 120 u embaixo da patinha enquanto `stuck`; a cada sacudida ela treme, solta lascas e a palavra dá um pulo; mãozinha indo de um lado ao outro se ele ficar 0,8 s parado.
   - **Lodo (carpa):** peça `mud` por nuvem (diâmetro 2,3 × r), por cima da patinha e **por baixo** da argola; escondida, a patinha some (alfa 0) e solta `bubbles` pequenas a cada 0,25 s acima do lodo.
   - **Faíscas (poraquê):** `charge.n` orbes (`orbe_off`/`orbe`, 26 u) em fila acima da patinha, acendendo no ritmo; no choque, raios (`spark`) em volta e clarão curto.
   - **Salto (pacu):** no ar a patinha cresce 12% no alto, com sombra no trilho embaixo e o fantasma no lugar da queda; ao cair, `splash`.
   - **Bolha de prêmio:** `bubble` de 50 u com `moeda` dentro; pega = estoura em faíscas e a moeda voa para o placar de moedas.
   - **Vermelho = não toque.** A patinha (do botão ela encolhe para 96 u) pisca 8 vezes por segundo no aviso e fica fixa, tremendo, no vermelho. Do lado direito dela, `hand` de 54 u com `mark_x` de 30 u por cima (mão + X). Se a pessoa tocar (`touch`): tremida curta, a palavra dá um pulo maior e a patinha pisca branca.
     Banho vermelho macio subindo da borda de baixo até H − 170 (entra em 0,16 s, sai em 0,2 s).
6. **Palavra única** acima do quadro (y do centro − 118; − 146 na roda e no salto), Fredoka 700, 40 px (31 se tiver 12 letras ou mais), contorno marrom grosso, creme; verde nas de ação, coral no vermelho, azul-claro no azul; entra com pulo. Uma por vez, nesta ordem de prioridade:
   vermelho ou aviso: "Solte!" com o dedo na tela, "Não toque!" com o dedo fora; nó perdido (1,2 s) dizendo o motivo de `snap.why`: red "Solte mais cedo!", off "Fique na patinha!", free "Segure e siga!", edge "Leve para o verde!", idle "Sacuda mais!"; `cheer` "16 toques!" ou "Recorde! 16"; `perfect` "Perfeito!"; `power` "Força!"; `wait` e dourada com o dedo fora "Segure!" com a mãozinha encostando na patinha; azul "Toque rápido!"; fora da patinha por 0,5 s, e nos dois primeiros movimentos da primeira luta, "Siga a patinha!"; e a do jeito, só até a pessoa acertar pela primeira vez na luta: pintado "Gire junto!", tambaqui "Leve para o verde!", cascudo "Sacuda!" (sempre que grudar), traíra "? é mentira!" (nos dois primeiros "?"), carpa "Siga as bolhas!" (no primeiro sumiço). "Puxe!", "Vá junto!", "Agora!" e "Um nó!" não existem mais.
7. **Placar** (em cima, respeitando `safe-area-inset-top`): botão redondo de voltar (44 px) à esquerda; no meio uma placa creme com nome e apelido do peixe e, embaixo, uma bolinha por rodada (a atual cheia); à direita os nós (contas douradas, apagam ao perder; a que cai solta e cai) e a patinha do Tiro (`paw_off` enchendo até `paw_on`; cheia pulsa e o Tiro ganha um aro piscando: tocar no Tiro = `tapDog()`).
   Régua fina vertical na borda direita, da superfície até H − 400: um traço por puxão (`total`) e o peixinho na altura certa.

Efeitos: faíscas, espirros, bolhas e poeira com pouca coisa (até ~80 partículas). Pausa de 0,05 s no último puxão da janela; tremida leve na fúria, no nó e no choque. Com `prefers-reduced-motion`: sem tremor, sem onda, sem mola, troca na hora.

## Primeira vez congela
Guardado em `localStorage` (`lab.v2.toque`, `lab.v2.solte`; ler e gravar sempre com try/catch).
Toque: no primeiro azul da vida, com o botão já no meio e grande, o motor para. A cada toque ande só 6 passos (para o peixe subir) e solte de vez **depois do terceiro toque**: a pessoa precisa entender que é para repetir. O anel do tempo não corre parado.
Solte: no primeiro vermelho com o dedo na tela, pare 0,1 s depois de ficar vermelho até a pessoa soltar. Se o primeiro vermelho vier com o dedo já fora, não congela.

## Telas (HTML por cima do canvas, no estilo do jogo: papel creme `#fff3d6`, borda madeira `#9a6430`, tinta `#4a2408`, verde `#5fae2e`, dourado `#ffc93c`, coral `#e8553f`)
- **Começo.** O canvas vivo atrás (lagoa com o Tiro). Título "Laboratório da pesca" e a linha "Escolha um peixe e brigue com ele". Três ícones pequenos com a regra: patinha dourada "Siga", azul "Toque rápido", vermelha "Solte". Grade 3 × 3 com um cartão por peixe (imagem, nome, jeito curto em `FISH[id].style`, estrelas do melhor resultado nesta dificuldade). Embaixo, um seletor de três: Calmo, Normal, Bravo (lembra o último; padrão Normal). Cabe em 390 × 844 sem rolar; em tela menor rola.
- **Resultado.** Folha que sobe: "Pegou!" ou "Escapou!", o peixe, três estrelas (3 = nenhum nó perdido), tempo. Se perdeu, a dica por `lastFail`: off "Siga a patinha com o dedo", edge "Não deixe ele chegar na ponta", red "Ficou vermelha? Tire o dedo", free "Dourada? Segure e siga", idle "Grudou? Sacuda sem parar". Pergunta "Como foi?" com três botões (Fácil demais, Na medida, Difícil demais) e um coração "Gostei" que liga e desliga. Depois "De novo" (verde, principal) e "Outro peixe"; se ganhou com 3 estrelas e não está no Bravo, também "Mais difícil".
- Textos em português simples, sem travessão e sem emoji. Alvos de 44 px ou mais, foco visível, texto de 13 px ou mais.

## Guardar o que aconteceu
Cada briga terminada vira um registro para eu calibrar com gente de verdade: `d.report()` + `{ vote, liked, at: Date.now(), w: innerWidth, h: innerHeight, fps }`.
`const db = await claude.use('db')` (só se `self.claude?.use` existir; `null` = sem banco; nunca espere por ele para jogar). `db.doc('brigas/' + id).set(registro)` ao terminar, ao desistir no meio (voltar depois de 3 s de luta: `reason: 'quit'`) e de novo ao votar (mesmo id, uma gravação por vez, erros calados). `id` = data em base 36 + 4 letras sorteadas.
Uma linha pequena no começo: "As partidas ficam guardadas aqui para afinar a dificuldade." Estrelas e dificuldade ficam em `localStorage`.
Registre `self.claude?.hot?.snapshot(() => ({ fish, diff }))` e comece por `self.claude?.hot?.ready ? claude.hot.ready(comecar) : comecar(self.claude?.hot?.data ?? {})`.

## Cabeça do HTML
`<!DOCTYPE html>`, `<html lang="pt-BR">`, `<title>Laboratório da pesca</title>`, logo depois `<meta name="claude:search" content="...">` (2 a 4 frases em português: o que é, o que se faz, como parece), viewport `width=device-width, initial-scale=1, viewport-fit=cover, user-scalable=no`, `html, body { height: 100% }`, sem rolagem lateral. Mesma aparência em tema claro e escuro (`color-scheme: light`, fundo próprio).

## Para testar
`py -X utf8 tools/lab_briga/preparar.py` e um servidor simples em `build/lab_briga`. Exponha `self.Lab = { start(id, diff, seed), menu(), get duel(), step(n), pause(on), finger(tipo, x, y) }` (x, y em u de tela) para o Playwright.

## Ajudas na briga (24/12)
`new Duel(id, { help })` com os números de `ajudas.js`: `d.d.reach` (argola, verde do cabo de guerra e sacudida do cascudo), `d.d.warn` (avisos, agachada do pacu e ritmo do poraquê), `d.d.blue` (segundos a mais no azul), `d.d.knots` e `d.d.heat` (linha de aço). A tela aumenta a argola por `d.d.reach` e mostra a ajuda ao lado do nome.
