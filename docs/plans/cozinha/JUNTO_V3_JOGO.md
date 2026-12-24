# Cozinhar junto v3 no jogo (etapa 1)

Pedido do Vitor (24/12/2026): "Gostei, porém o Tiro ainda está meio estranho, capricha mais nele para ficar fofo e mais
legal os movimentos, foca em deixar bem intuitivo e bonitos os botões etc. e principalmente as ajudas. Não precisa fazer
todos os elementos de primeira no jogo, pode focar nos primeiros que aparecem."

**Referência obrigatória:** a prévia jogável `tools/art/cozinha_v3/previa/game.js` (regras, tempos, posições e números no
`CONFIG`) e `COZINHAR_JUNTO_V3.md` (as "Prévias 2 a 5" no fim valem sobre o resto). Esta etapa leva a prévia para o Godot,
trocando o Tiro, os botões e as ajudas pelo que está aqui. O que este arquivo diz vale sobre a prévia.

## 1. O que muda e o que fica
- Substitui o miolo de `CookTogether` (Picar, Mexer, Servir antigos). **A API não muda:** `open(host, spec)`, `current()`,
  `cancel()`, `skip()`, `closing`, `phase`, `tutorial_rect()`, o checkpoint `week.tutorial.cooking`, `spec.cook(stars, together)`
  uma única vez, `spec.on_done`, `WeekTutorial.finish("cook")`, "Dar ao Tiro" (`_give`, com os casos da aula da comida) e "Guardar".
  Quem abre (`CookPanel.start_together`, `CookInvent`, `WeekTutorial`, `LessonGuide`, `main.gd`) segue funcionando.
- Sem mudança de economia, save, JSON de receitas ou falas da história. Estrelas cortam o tempo como hoje (25/50/75%).
- Tela cheia sem HUD e sem barra de abas, como Bolinha, Chuva, Truques e lagoa (`set_hud_hidden`, `set_tabs_hidden`,
  `set_row2_blocker`; devolver tudo ao fechar, inclusive em `_exit_tree`).

## 2. Arquivos
| Arquivo | Papel |
|---|---|
| `game/data/cook_play.json` | todos os números (cópia do `CONFIG` da prévia), gesto por ingrediente, desenho por tipo de prato, textos |
| `game/scripts/state/cook_play.gd` (`CookPlay`) | motor puro, passo fixo 1/120, sem nós: `new_run(items, level, options)`, `Run.step(dt)`, `press/move/release(ponto)`, eventos para a tela, `fraction()`, `stars()`. O robô dos testes joga por ele |
| `game/scripts/ui/cook_together.gd` | casca: abre, fecha, toque, pausa, cartões, gravar o resultado |
| `game/scripts/ui/cook_stage.gd` | desenho do mundo (cozinha, tábua, panela, tigela, peças, creme, efeitos) |
| `game/scripts/ui/cook_chef.gd` | o Tiro cozinheiro (seção 4) |
| `game/scripts/ui/cook_help.gd` | balão, mãozinha e demonstração (seção 5) |
Arte já recortada em `game/assets/sprites/ui/cook_together/v3/` (62 PNG) e a mãozinha, tábua, cenoura, fatias, cubos,
vapor, brilho e purê em `ui/cook_together/`. Não gere nem altere imagens. `CookRules` continua dono de `time_cut/time_factor`;
o que ficar sem uso (corte/giro/servir antigos e a arte antiga só deles) sai, conferindo com busca antes.

## 3. Ingredientes desta etapa
| Gesto | Ingredientes | Arte |
|---|---|---|
| Fatiar (anel) | cenoura (6), batata (5), abobrinha (5), batata-doce (5), banana (5) | `carrot`, `potato`, `zucchini`, `sweet_potato`, `banana` + `_slice` |
| Abrir (anel) e tocar nas sementes | abóbora | `pumpkin`, `pumpkin_open` |
| Tocar 2x (anel) e puxar para o lado | ovo | `egg`, `egg_crack`, `egg_open` |
| Esfregar | milho | `corn`, `corn_bare` |
| Segurar e soltar | aveia, arroz, trigo/farinha, leite | `oat` (aveia) ou o ícone do item no lugar do saco; `cup` |
| **Qualquer outro** | o resto do jogo | fatiar 4 vezes sobre o ícone ilustrado do item, grande, nítido, sem esticar |
O jogo começa com cenoura + batata: é a combinação que tem de ficar impecável. Ingrediente repetido na receita entra uma vez só.
Desenho do prato por tipo (`dishes.json → types` ou `dish_type` da receita): papinha = Carinha do Tiro; sopinha = Ossinho;
os outros = Patinha. Cor do molho por `cooking.json → colors`.
Dificuldade = nível de cozinheiro (`GameState.chef_info`, 1 a 9). `light_hand` e a maestria da receita alargam as folgas como hoje.

## 4. O Tiro (capricho)
16 quadros `chef_*.png` (460x460, mesma linha do balcão e mesmo eixo): idle, blink_1, blink_2, tilt, happy, laugh, party_1,
party_2, sniff_1, sniff_2, lick_1, lick_2, oops, shy, point, wave. Troca de quadro seca, **nunca misturando dois desenhos**.
- **Parado:** respira (escala Y até 1,5% com as patas presas no balcão), pisca de verdade (`blink_1` 50 ms, `blink_2` 90 ms,
  `blink_1` 50 ms) a cada 2,5 a 5 s, às vezes pisca duas vezes; a cada 6 a 10 s inclina a cabeça (`tilt` ~1 s).
- **Olha o que você faz:** o corpo escorrega até 5 u para o lado do dedo, com mola suave.
- **Boa:** `happy` 0,6 s com pulinho de 6 u. **Perfeito:** `laugh` com pulinho de 12 u, achatar e esticar. **Sequência subiu ou
  estrela nova:** `party_1`/`party_2` alternando a cada 0,14 s por 0,9 s. **Fraco:** `oops` 0,5 s e, no segundo seguido, `shy`.
- **Mexer no verde:** `sniff_1`/`sniff_2` alternando devagar. **Montar:** `lick_1`/`lick_2` de vez em quando. **Tampa sobe:** festa.
- **Entrada da tela:** aparece de baixo do balcão com mola e acena (`wave`). **Cada ajuda nova:** `point` por 1,2 s.
- Toda reação entra com um achatadinho (90 ms) e volta com mola; nada de tranco. `Motion.reduced`: só troca de quadro.
- Vale para todas as fases de crescimento nesta etapa (é o Tiro cozinheiro).

## 5. As ajudas (o mais importante)
Regra: **quem nunca jogou entende sem ler duas vezes, e toda ajuda aparece sempre no mesmo lugar.**
1. **Balão do Tiro** (`bubble.png`, rabinho para cima, logo abaixo das patas dele, centralizado, largura do texto + folga):
   um desenho pequeno do gesto (mãozinha + seta) e **uma frase curta** (até 4 ou 5 palavras, 17 px ou mais). Fica o tempo todo.
   Na hora certa o balão dá lugar à placa verde (`plate_green.png`) com a ordem em letras grandes ("Corte!", "Toque!",
   "Solte!"), com pulinho; passou a hora, continua verde até a pessoa agir.
2. **Demonstração:** na primeira vez de cada gesto (guardar em `progress.seen["ui:cook_<gesto>"]` pelo caminho que os outros
   minijogos usam) o tempo para e a mãozinha **faz o gesto em cima do objeto de verdade**, com rastro dourado, em laço, até a
   pessoa começar. Nada em volta escurece demais; o objeto do gesto ganha contorno/brilho.
3. **Ajuda que volta:** parado 2,5 s, ou dois fracos seguidos no mesmo gesto, a demonstração volta uma vez sozinha, sem parar o jogo.
4. **Botão "?"** ao lado do X: repete a demonstração do passo atual com o tempo parado. Nunca custa nada.
5. **Setas** `arrow.png` (puxar, esfregar) e `arrow_turn.png` (girar; espelhada para o outro lado) no lugar das desenhadas em código.
6. "Comece aqui" no creme, faixa verde e medidor na tigela e no copo, "Gire ao contrário!": como na prévia 5.
Frases: "Corte na linha", "Espere o anel...", "Toque no ovo", "Puxe para o lado", "Toque nas sementes", "Esfregue o milho",
"Segure para encher", "Gire o dedo", "Fique no verde", "Gire ao contrário!", "Comece no ponto verde", "Siga a linha",
"Toque para soltar". O balão nunca cobre o objeto, o medidor nem a faixa onde o dedo trabalha.

## 6. Botões
- **Grande de segurar** (`btn_green`/`btn_green_down`, `btn_red`/`btn_red_down`, uns 210x72 u): afunda de verdade (troca a arte,
  desce 5 u, `Haptics.tap`), texto na fonte da madeira com contorno, creme sobre verde/vermelho; parado, respira e a mãozinha aperta.
  Vale tocar em qualquer lugar da área de trabalho, não só no botão.
- **Todos os botões de cartão** usam as peças oficiais (`FrameCard`/`CookV2`), 48 px ou mais, um verde por cartão, ícone + palavra.
- X e "?" redondos, 44 px ou mais, na mesma linha da barra de estrelas. Barra de estrelas e selo de sequência como na prévia.
- Nada de botão cinza, texto menor que 12 px (cartões) ou 16 px (durante o jogo), nem texto cortado.

## 7. Fluxo
1. **Cartão de abertura** (`FrameCard`): nome do prato, o desenho pronto na tigela, melhor resultado (estrelas) e o ganho
   ("3 estrelas: pronto em 1/4 do tempo"), **Cozinhar!** (verde) e **Pular** (amarelo). Na aula guiada da história
   (primeira vez, `WeekTutorial` conduzindo) entra direto, sem cartão.
2. Picar → Mexer → Montar (despejar, creme, pinça, tampa de prata), com troca de etapa deslizando e a palavra "Pique!" etc.
3. **Cartão final:** o prato como ficou, estrelas que entram uma a uma, tempo que sobrou, barrinhas por etapa, **uma** dica do que
   melhorar. Menos de 3 estrelas: "Tentar de novo" verde e "Dar ao Tiro" amarelo, com "Guardar" menor; 3 estrelas: "Dar ao Tiro" verde.
   Tentar de novo é livre e **vale a melhor tentativa**. Os ingredientes só são gastos ao escolher Dar ou Guardar. Se a tela
   for fechada nesse cartão por qualquer motivo, o resultado é gravado como "Guardar" (nunca se perde nem se duplica).
4. **X = pausa:** Continuar (verde), Pular, Sair sem gastar. App em segundo plano também pausa.
5. Aula guiada: `WeekTutorial` tem os passos atuais de `cook` apontando `tutorial_rect()`. As ajudas novas já ensinam:
   durante o minijogo o véu/balão da lição não pode aparecer por cima; a lição só continua antes de abrir e depois de fechar.
   Retomar no meio (checkpoint) volta ao começo da etapa salva.

## 8. Qualidade
- 360x640, 360x780, 390x844, 412x915 e uma tela larga: nada cortado, balão sem cobrir o objeto, alvos de 44 px ou mais.
- Fluido: 60 qps no computador, sem criar textura/material por quadro (cache; ver a regra de texturas dentro de `_draw`).
  A tela de trás fica escondida e pausada como em `YardBallGame`/`YardRainGame`.
- Toque por ponteiro com um dedo; segundo dedo ignorado; mouse emulado não conta duas vezes; dedo que sai da tela solta.
- Sons e vibração pelos caminhos que o jogo já tem; se não houver som pronto, nada de criar arquivo.
- `Motion.reduced` respeitado.
- `tools/web_lossy_imports.py` cobre `ui/cook_together` (recursivo): rodar depois de `--import`, e `--import` de novo. Mipmaps ligados
  como nas outras pastas ilustradas.

## 9. Testes (cada comando em até ~1 minuto; os independentes em paralelo)
- `cook_play_test` (novo, `suite` + área `dishes` e a dos painéis de cozinha): motor puro. Robôs lento/médio/perfeito × níveis 1/5/9 ×
  cenoura+batata, cenoura×1, abóbora+batata, aveia+cenoura, ovo+batata, três ingredientes; perfeito sempre 3 estrelas; médio perto de
  100/95/80%; lento quase nunca 3; giro torto e fora do centro fica no verde; soltar 0,6 s não derruba; despejo volta à altura.
- `cook_together_test` reescrito com toque real por `push_input`: abrir, cartão, partida inteira por ações reais, tentar de novo vale a
  melhor, grava uma vez só, fechar no cartão grava, X/Sair não gasta, Pular = 1 estrela, Dar/Guardar, aula guiada do começo ao fim.
- Ajustar os outros que usam a tela antiga (`cook_dishes`, `cook_panel`, `cook_invent`, `cook_v2`, `recipe_book`, `week_tutorial`,
  `ato2`, `food_lesson`, `secret_stew`, `play_week`...): buscar por `CookTogether`, `strip_`, `servir_`, `stir_` em `game/tests`.
- Capturas `cook_together_shots` nas resoluções acima: abertura, cada gesto (demonstração, espera, hora certa), Mexer, troca de lado,
  despejo, creme, pinça, dourada, tampa, cartões, pausa → `build/screenshots/cook_v3/`. Abrir e olhar.

## 10. Resultado (24/12/2026, publicado a pedido do Vitor)
- **No jogo:** as três etapas com os cinco gestos do Picar, Tiro em 16 quadros, ajudas, cartões e pausa. DEV → Praça → "Cozinhar
  junto" abre quatro pratos direto (precisa do fogão; o protótipo do capítulo 12 já tem).
- **Robôs (3 estrelas, lento/médio/perfeito):** nível 1 = 0/100/100%, nível 5 = 0/100/100%, nível 9 = 0/83/100%. Partida de 35 a 45 s.
- **Revisão visual:** molho com cor própria (`soup`), face do corte na cor do legume, um selo de acerto por vez e abaixo do balão,
  pausa sem vazar pela moldura, chamas arredondadas, véu mais leve na troca de lado.
- **Fluidez na Web (Chrome emulado, toque, 390x844):** normal, 2 quadros acima de 33 ms em 1.850 no Picar e nenhum no Mexer. Com o
  processador 4x mais lento, eram 438 (Picar) e 305 (Mexer) e ficaram 93 e 2, depois de separar as camadas que quase não mudam e
  guardar formas prontas. O Montar não foi medido na Web; no computador o desenho dele caiu de 6,4 para 0,3 ms por quadro.
- **Testes PASS:** `cook_play`, `cook_together`, `cook_panel`, `cook_invent`, `secret_stew`, `chef_skills`, `week_tutorial`,
  `food_lesson`, `ui_style`, `perf_budget`, `content`, `texts`, `scripts_check`. `text_budget_test` falha por motivos antigos (procura a
  bandeja antiga do fogão e fontes de outras telas), sem nada desta etapa.
- **Pendente:** celular de verdade, sons e revisão do Vitor.

## 11. Ajustes depois do celular (24/12/2026, publicado a pedido do Vitor; valem sobre o resto)
O Vitor jogou, gostou e pediu: textos fora da frente do jogo, barras no padrão visual e o Tiro sem flutuar.
- **Textos em volta do Tiro:** o balão fica entre a barra de estrelas e o chapéu, com o rabinho para baixo (`CookHelp.tail_y`,
  `balloon_h`); na hora certa é o mesmo balão em verde. A palavra do acerto pula ao lado da orelha (`CookStage.word_point`); no objeto
  só brilho. "Comece aqui" fica na madeira, acima da tigela. Nada de texto por cima de tábua, panela, colher ou tigela.
- **Barras:** moldura creme com o perfil lido de `ui/leash/hud/track.png` e miolo vazado; faixas azul, verde e vermelha por baixo;
  ponteiro dourado. Barra de estrelas, "?", X, ×2 e ingredientes usam as peças do Passeio, da cozinha v2 e a estrelinha da Bolinha.
  Fogão de bancada ilustrado, com o reloginho da etapa no painel. Peças em `tools/art/cozinha_v3/barras.py` (precisa de numpy);
  fogão e cubos de batata em `fonte/fogao.png` (Scenario, 4 CU).
- **Tiro na mesa:** as patas passam por cima da beirada e o tronco acaba na linha dela (`barras.py --tiro`, sempre depois de
  `recorte.py --jogo tiro_chef2.png`). `CookChef._draw` é uma malha presa nas patas: pulinho, respiração e inclinação esticam o
  corpo. Na entrada ele sobe por trás da mesa e então põe as patas. Nunca volte a mover o desenho inteiro para cima.
