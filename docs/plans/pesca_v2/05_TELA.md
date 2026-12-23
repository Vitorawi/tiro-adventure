# Tela da lagoa (alvos: `alvo_atrair.png`, `alvo_briga.png`)

`LakeGame` (`scripts/ui/lake_game.gd`, casca/entrada/placar) + `LakeStage` (`scripts/ui/lake_stage.gd`, mundo). Molde: `yard_rain_game.gd`/`yard_rain_stage.gd`.
Tela cheia, sem HUD nem abas (`set_hud_hidden`/`set_tabs_hidden` "lake"), telas de trás escondidas e pausadas, interpolação entre passos.
Regra da casa: **pouco texto**, tudo se lê no desenho; toque responde no mesmo quadro.

## Entrada
Tocar na lagoa do mapa (ou "Ir"): a câmera do Sítio aproxima da lagoa 0,35 s, véu de água sobe e abre a cena. Não há mais painel antes.
A última vara, isca e peça já vêm escolhidas. Sem vara/dormindo/passeando: aviso atual. X no canto: sai na hora fora da briga; na briga pergunta.

## Camadas (de trás para a frente)
céu/margem (`shore`) · cachoeira com brilho em movimento · deque, Tiro, vara · superfície ondulando (linha branca + reflexo) · `water` com a câmera descendo ·
raios de luz em shader leve · plantas e pedras de trás · peixes · linha, isca, bichos, bolhas · plantas da frente (balançam pela base) · vinheta do fundo · placar.
- **Peixe nada de verdade:** shader `lake_swim.gdshader` ondula a imagem da cabeça (parada) à cauda (amplitude 0→6 px), frequência pela velocidade; inclina até 25° para onde vai;
  vira com achatamento de 0,12 s, nunca de estalo. Desconhecido = silhueta azul-escura com o olho claro. Longe do foco = levemente azulado.
- **Vara:** textura da vara deformada numa curva (Line2D texturizada ou malha): enverga com `heat`, vibra no vermelho, chicoteia ao lançar.
- **Linha:** da ponta à boca do peixe, com barriga quando frouxa e reta quando tensa; a cor é o medidor; os nós são contas douradas perto da ponta; nó que solta cai na água.
- **Tiro:** olha e abana esperando; vira a cabeça quando um peixe se interessa; orelhas em pé na mordida; ciclo de puxar durante a briga (segue o dedo: encostado puxa,
  solto alivia); patina no `heat` alto; `super` no puxão; estica com o puçá; pula de alegria; molhado quando o peixe salta perto; triste e já animado quando escapa.
- **Água viva:** bolhas subindo, brilho do sol, partículas; à noite (hora real ≥ 18h) tudo escurece com vaga-lumes e a lua no céu; de manhã névoa clara.

## Placar
Atrair: pílula isca ×N (tocar abre a caixa de pesca) · pílula ★ nível · botão do **almanaque** (livro) · X. Briga: nós + barra da patinha · X.
**Caixa de pesca** (`TackleBox`): bandeja que sobe, três fileiras curtas de ícones (varas, iscas, peças) com o escolhido em dourado; mostra embaixo as sombras de quem pode aparecer; fecha ao tocar fora.
Desafio do dia: pílula pequena sob o placar só ao entrar (2,5 s) e quando avança.

## Momentos
- Lançar: arco, "plop", anéis na água, câmera desce suave com a isca.
- Interesse: "?" pequeno que enche como anel; "!" grande na mordida, tela pulsa, vibração, boia afunda na superfície.
- Fisgada: "Boa!"/"Perfeita!", pausa de impacto 60 ms, o peixe troca para a pose `_pull` e solta um balãozinho ("Ei!"). Zoom 1,08.
- Aviso do golpe: seta coral na frente dele e o corpo curvando; salto em câmera lenta com arco de gotas; choque com luz amarela subindo no corpo.
- Rede: aro grande na beira, peixe passando; "Na rede!" com chafariz.
- **Cartão do peixe** (na própria cena, 1 toque para sair): o peixe grande pulando no meio, nome e apelido, a **fala** dele em balão, cm com régua que cresce, recorde, três patinhas
  acendendo uma a uma, "Novo no almanaque!" com o livro; botões **Pescar mais** (verde) e **Almanaque**. Escapou: sem cartão, balão do Tiro + "Agora você sabe o truque dele!" se aprendeu.
- Sequência: contador de escamas no canto ("3 seguidos") que brilha; lendário: escurece, vulto enorme cruza a tela, nome numa faixa.

## Tutorial (primeira vez, com a vovó; ≤ 40 s)
Mãozinha + uma frase por passo: "Arraste e solte" → "Dê pulinhos com a isca" → "Toque agora!" → "Puxe para o lado contrário" (o peixe espera parado até acertar) → "Ele cansou: recolha!" → rede.
Substitui o `AnglerTutorial`. O lambari não escapa.

## Almanaque (alvo: `alvo_almanaque.png`)
`FishAlmanac` (`scripts/ui/fish_almanac.gd`), tela cheia própria, por cima da lagoa ou do jogo. Página = `page.webp` esticada só pelo meio liso do papel; conteúdo dentro do retângulo útil.
Índice: título "Almanaque dos peixes", 4 marcadores à direita, grade 2×3 de cartões com o peixe nadando devagar, nome e patinhas; contador do fundo e o prêmio.
Página do peixe: como no alvo e em `02_PEIXES.md`; tudo cabe sem rolar em 360×780; a dica desenha o gesto **animado** (mãozinha e isca se mexendo; peixe e seta).
Virar a página: arrastar de lado ou setas, com a folha virando (0,25 s). Texto ≥ 12 px, nomes ≥ 14, alvo ≥ 44.
