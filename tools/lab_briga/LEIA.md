# Laboratório da briga (página para testar ideias da pesca no celular)

Página de uma tela só, em pé, que o Vitor abre no iPhone para jogar as brigas dos peixes com a arte do jogo e dizer quais ficaram boas.
O motor (`motor.js`) já está pronto e testado por robôs (`robo.js`); **falta a tela**. Quando uma ideia for aprovada, o motor vira GDScript.

Arquivos: `index.html` (marcação e CSS), `tela.js` (canvas, dedo, telas), `motor.js` e `art.js` (não editar), `preparar.py` (monta `build/lab_briga/`: arte em webp + cópia dos arquivos).
Scripts comuns, sem build e sem biblioteca, carregados por caminho relativo nesta ordem: `art.js`, `motor.js`, `tela.js`. Imagens em `art/<nome>.webp`; tamanhos e âncoras em u em `self.ARTE[nome]`.
Fonte: Fredoka do Google Fonts (`https://fonts.googleapis.com/css2?family=Fredoka:wght@500;600;700&display=swap`), reserva `system-ui, sans-serif`. Nenhuma outra coisa de fora.

## A regra do jogo (três cores, três verbos)
**Dourada: vá junto. Azul: puxe para cima. Vermelha: tire o dedo.**
O dedo encosta em qualquer lugar; a argola nasce na patinha e anda com o dedo, presa por uma cordinha (o dedo fica embaixo e não tampa).
Argola na patinha enche o anel azul em volta dela. Anel cheio: a patinha fica azul e parada; dedo para cima várias vezes puxa o peixe. Acabou: fica vermelha (ele ficou bravo), solte. E começa a rodada seguinte, mais difícil.
Imagem da ideia: `docs/plans/pesca_v2/img/alvo_desafio.png`. A tela do jogo de hoje, para copiar a aparência e o dedo: `game/scripts/ui/lake_duel_view.gd` e as capturas em `build/screenshots/pesca_v2/duel/390x844/`.

## Medidas
Tudo em **u**: 360 u = largura do palco. `k = min(largura da janela, altura × 0,54) / 360`; em janela larga o palco fica centrado, com o fundo na cor da água funda nas laterais. `H = altura / k` (limite 560 a 860).
Canvas único com `devicePixelRatio` (máx. 3). Centro do quadro da patinha: x = 180, y = H − 215 − reserva de baixo (`env(safe-area-inset-bottom)`). Superfície da água: `S = clamp(H × 0,30 + 24, 220, 322)`.
60 quadros por segundo no iPhone: nada de `shadowBlur`, `filter` ou leitura de pixels no desenho; brilhos prontos em canvas fora da tela.

## Ligação com o motor (`self.Briga`)
`const d = new Briga.Duel('lambari', { diff: 'normal', seed })`. A cada quadro some o tempo e chame `d.step()` em passos de `Briga.STEP` (1/60); desenhe com interpolação entre `pawPrev/ringPrev` e `paw/ring` (a argola do dedo pode usar o valor atual, para responder na hora). Consuma `d.events` a cada quadro.
Entradas: `d.press()`, `d.move(dx, dy)` em u de argola (devolve `true` quando completou um puxão), `d.release()`, `d.tapDog()`.
Ler: `phase` (`wait|play|pull|warn|red|rest`), `danger` (0 nada, 1 pisca, 2 vermelho; use isto, não a fase, para o vermelho: o pacu e o poraquê têm os deles), `paw`, `ring`, `grip` (onde desenhar a argola), `attached`, `holding`, `on`, `good`, `gold`, `tire` (anel azul 0..1; no azul é o tempo que resta), `heat` (cordinha 0..1), `knots/knotsMax`, `length/total`, `stage/rounds`, `pumpNeed/pumpCount/pumpAge/pumpLift`, `power` (0..1) e `powerLeft`, `prize` ({x, y, prev} ou null), `ghosts` ([{x, y, fake?}]), `goal/goalR`, `center/radius/spin`, `crouch`, `lean`, `pull` (força), `clouds` ([{x, y, r}]) e `hidden`, `charge` ({n, lit, k}), `stuck/rock`, `airborne`, `fleeing`, `state` (`fight|won|lost`), `reason`, `lastFail`, `stars()`, `report()`.
Eventos (`type`): `round warn red safe letgo pull pump power fury snap won lost on off gold hop land turn stop goal stuck shake unstuck dig hehe leap splash perfect spark shock prize prizeGot prizeGone`.

### Dedo → argola
Copie a regra de `press_at`/`drag_to` do `lake_duel_view.gd`: ganho 1,2, maior no lado onde não cabe o curso até a borda (alcance 100 u de lado, 50 u para baixo ou raio + 14 na roda), e ao passar do limite a âncora vai junto (voltar responde na hora).
No azul (`phase === 'pull'`) mande só o deslocamento cru × 1,2. **Reancore sempre que a fase mudar** (âncora = dedo agora, âncora da argola = `d.ring`).
Pointer Events, `touch-action: none`, só o primeiro dedo, `preventDefault` em tudo do canvas; sair da janela ou `pointercancel` = soltar. Rato também joga.

## O que desenhar, de trás para frente
1. **Lagoa.** Água `agua_raso` (lambari, tilápia), `agua_meio` (carpa, pacu, tambaqui, cascudo) ou `agua_fundo` (traíra, pintado, poraquê) de S para baixo, 360 u de largura; `margem` com a base em S (o que passar do topo é cortado). Linha branca fina e viva na superfície. Bolhinhas subindo devagar.
2. **Deque e Tiro.** `pier` com a âncora `end` em (122, S − 62); `bucket` a 0,82 em (4, S − 62), base no deque; Tiro com a âncora `feet` em (76, S − 60). Poses: `tiro_pull_0,1,2,1` em laço (6 por segundo) segurando e no acerto; `tiro_pull_3` com o dedo fora; `tiro_super` em cada puxão e na "Força!"; `tiro_joy` pulando ao ganhar; `tiro_sad` ao perder; `tiro_alert` no vermelho.
3. **Vara e linha.** Vara: curva grossa marrom com contorno escuro da boca do Tiro (âncora `mouth`) até a ponta perto de (170, S − 172), que verga com a força (`pull`, `heat`) e em cada puxão. Linha da ponta à boca do peixe: creme, amarela, laranja, vermelha conforme `heat` (0, 0,34, 0,62, 0,86), frouxa com o dedo fora, tremendo quente.
4. **Peixe.** `peixe_<id>` calmo, `peixe_<id>_forca` quando `pull > 0,55`, `heat > 0,6`, `danger` ou azul; comprimento 105 (lambari) a 170 u (pintado); x = 180 + paw.x (atraso macio, nunca sai pela borda), y entre S + 45 (quase fora) e H − 400 (linha cheia) conforme `length / total`, sobe aos pulos em cada puxão; espelha para o lado que nada; balanço de nado leve. No vermelho se debate e solta bolhas. Marcas `raiva` em cima da cabeça: uma por rodada passada (`stage`), com pulo ao nascer; `vapor` dos dois lados na fúria. No azul, tonto (cor mais clara e duas `spark` girando).
5. **Quadro da patinha** (centro acima; patinha de 80 u, argola de 118 u na largura do aro; no cabo de guerra 76/102 e na roda 66/97):
   - Trilho `duel_rail` 252 u (pulinhos, vai e vem, salto, engana, choque, lodo, gruda e cabo de guerra). Roda: caminho pontilhado no raio atual andando no sentido, `duel_stump` 36 u no meio, duas setinhas do sentido.
   - **Anel azul** em volta da patinha: trilho escuro translúcido de 9 u no raio da argola + 9, preenchido do topo no sentido do relógio em `#5ccdff` com contorno `#4a2408`; brilho na ponta quando enche, mais forte no dourado. Some com `danger === 2`.
   - Patinha: `hold`; `duel_paw_red` com `danger` (piscando 12 por segundo no aviso, tranco e tremor no vermelho); `duel_paw_tired` no azul. Achata com `crouch`, estica no pulo, balança ao cair; inclina com `lean`. Brilho macio atrás.
   - Argola: `duel_ring` (fora), `duel_ring_ok` (dentro), `duel_ring_gold` (`gold`, e sempre no azul), trocando em 0,1 s; pulinho ao encaixar. O centro e o ponto da corda estão nas âncoras `center` e `loop`.
   - Cordinha da argola até o dedo (curva solta; reta e tremendo no cabo de guerra e na pedra), cor de corda indo a laranja e vermelho com `heat`, tremendo acima de 0,65; `duel_knob` 36 u e um brilho no dedo.
   - **Azul:** patinha e argola sobem com o dedo (`-40 × pumpLift`, mola). De cada lado (x = ±100) uma coluna de `pumpNeed` setas para cima (`seta_off`, 28 u, uma a cada 24 u a partir de +44 para cima) com uma onda de brilho subindo; cada puxão acende a seguinte dos dois lados (`seta`) com um pulo. Depois de 0,7 s sem puxar, a mãozinha `hand` desliza para cima em laço embaixo da patinha.
   - **Fantasmas** (`ghosts`): próxima posição a 40%, as seguintes a 26% e 18%, com aro branco fino e um arco pontilhado ligando. `fake: true` usa a peça `fake` (medalhão roxo "?") a 85%.
   - **Cabo de guerra:** `duel_goal` de 128 u no `goal`, atrás da patinha.
   - **Pedra (cascudo):** `pedra` de 120 u embaixo da patinha enquanto `stuck`; a cada sacudida ela treme, solta lascas e a palavra dá um pulo; mãozinha indo de um lado ao outro se ele ficar 0,8 s parado.
   - **Lodo (carpa):** peça `mud` por nuvem (diâmetro 2,3 × r), por cima da patinha e **por baixo** da argola; escondida, a patinha some (alfa 0) e solta `bubbles` pequenas a cada 0,25 s acima do lodo.
   - **Faíscas (poraquê):** `charge.n` orbes (`orbe_off`/`orbe`, 26 u) em fila acima da patinha, acendendo no ritmo; no choque, raios (`spark`) em volta e clarão curto.
   - **Salto (pacu):** no ar a patinha cresce 12% no alto, com sombra no trilho embaixo e o fantasma no lugar da queda; ao cair, `splash`.
   - **Bolha de prêmio:** `bubble` de 50 u com `moeda` dentro; pega = estoura em faíscas e a moeda voa para o placar de moedas.
   - **Vermelho:** banho vermelho macio subindo da borda de baixo até H − 170 (entra em 0,16 s, sai em 0,2 s).
6. **Palavra única** acima do quadro (y do centro − 118; − 146 na roda e no salto), Fredoka 700, 40 px (31 se tiver 12 letras ou mais), contorno marrom grosso, creme; verde nas de ação, coral no vermelho, azul-claro no azul; entra com pulo. Uma por vez, nesta ordem de prioridade:
   vermelho/aviso com o dedo na tela "Solte!"; nó perdido "Um nó!" (1 s); `perfect` "Perfeito!" (0,6 s); `power` "Força!"; `wait` "Segure!" com a mãozinha encostando; azul "Puxe!" (pulinho a cada puxão); dedo fora na dourada "Agora!"; fora da patinha por 0,5 s "Vá junto!"; e a do jeito, só até a pessoa acertar pela primeira vez na luta: pintado "Gire junto!", tambaqui "Leve para o verde!", cascudo "Sacuda!" (sempre que grudar), traíra "? é mentira!" (nos dois primeiros "?"), carpa "Siga as bolhas!" (no primeiro sumiço).
7. **Placar** (em cima, respeitando `safe-area-inset-top`): botão redondo de voltar (44 px) à esquerda; no meio uma placa creme com nome e apelido do peixe e, embaixo, uma bolinha por rodada (a atual cheia); à direita os nós (contas douradas, apagam ao perder; a que cai solta e cai) e a patinha do Tiro (`paw_off` enchendo até `paw_on`; cheia pulsa e o Tiro ganha um aro piscando: tocar no Tiro = `tapDog()`).
   Régua fina vertical na borda direita, da superfície até H − 400: um traço por puxão (`total`) e o peixinho na altura certa.

Efeitos: faíscas, espirros, bolhas e poeira com pouca coisa (até ~80 partículas). Pausa de 0,05 s no último puxão da janela; tremida leve na fúria, no nó e no choque. Com `prefers-reduced-motion`: sem tremor, sem onda, sem mola, troca na hora.

## Primeira vez congela
Guardado em `localStorage` (`lab.puxe`, `lab.solte`; ler e gravar sempre com try/catch). No primeiro azul da vida o motor para (não chame `step`) até o primeiro puxão, com a mãozinha fazendo o gesto; no primeiro vermelho, para até soltar. O puxão e o soltar funcionam sem passo.

## Telas (HTML por cima do canvas, no estilo do jogo: papel creme `#fff3d6`, borda madeira `#9a6430`, tinta `#4a2408`, verde `#5fae2e`, dourado `#ffc93c`, coral `#e8553f`)
- **Começo.** O canvas vivo atrás (lagoa com o Tiro). Título "Laboratório da pesca" e a linha "Escolha um peixe e brigue com ele". Três ícones pequenos com a regra: patinha dourada "Vá junto", azul "Puxe para cima", vermelha "Solte". Grade 3 × 3 com um cartão por peixe (imagem, nome, jeito curto em `FISH[id].style`, estrelas do melhor resultado nesta dificuldade). Embaixo, um seletor de três: Calmo, Normal, Bravo (lembra o último; padrão Normal). Cabe em 390 × 844 sem rolar; em tela menor rola.
- **Resultado.** Folha que sobe: "Pegou!" ou "Escapou!", o peixe, três estrelas (3 = nenhum nó perdido), tempo. Se perdeu, a dica por `lastFail`: off "Leve a argola junto da patinha", edge "Não deixe ele chegar na ponta", red "Ficou vermelha? Tire o dedo", free "Dourada? Encoste e vá junto", idle "Grudou? Sacuda sem parar". Pergunta "Como foi?" com três botões (Fácil demais, Na medida, Difícil demais) e um coração "Gostei" que liga e desliga. Depois "De novo" (verde, principal) e "Outro peixe"; se ganhou com 3 estrelas e não está no Bravo, também "Mais difícil".
- Textos em português simples, sem travessão e sem emoji. Alvos de 44 px ou mais, foco visível, texto de 13 px ou mais.

## Guardar o que aconteceu
Cada briga terminada vira um registro para eu calibrar com gente de verdade: `d.report()` + `{ vote, liked, at: Date.now(), w: innerWidth, h: innerHeight, fps }`.
`const db = await claude.use('db')` (só se `self.claude?.use` existir; `null` = sem banco; nunca espere por ele para jogar). `db.doc('brigas/' + id).set(registro)` ao terminar e de novo ao votar (mesmo id, uma gravação por vez, erros calados). `id` = data em base 36 + 4 letras sorteadas.
Uma linha pequena no começo: "As partidas ficam guardadas aqui para afinar a dificuldade." Estrelas e dificuldade ficam em `localStorage`.
Registre `self.claude?.hot?.snapshot(() => ({ fish, diff }))` e comece por `self.claude?.hot?.ready ? claude.hot.ready(comecar) : comecar(self.claude?.hot?.data ?? {})`.

## Cabeça do HTML
`<!DOCTYPE html>`, `<html lang="pt-BR">`, `<title>Laboratório da pesca</title>`, logo depois `<meta name="claude:search" content="...">` (2 a 4 frases em português: o que é, o que se faz, como parece), viewport `width=device-width, initial-scale=1, viewport-fit=cover, user-scalable=no`, `html, body { height: 100% }`, sem rolagem lateral. Mesma aparência em tema claro e escuro (`color-scheme: light`, fundo próprio).

## Para testar
`py -X utf8 tools/lab_briga/preparar.py` e um servidor simples em `build/lab_briga`. Exponha `self.Lab = { start(id, diff, seed), menu(), get duel(), step(n), pause(on), finger(tipo, x, y) }` (x, y em u de tela) para o Playwright.
