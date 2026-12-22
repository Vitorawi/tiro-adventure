# Etapa B — tela `LeashRun` (depois do motor e da arte)

`game/scripts/ui/leash_run.gd` (`class_name LeashRun extends LeashWalk`), criado por `LeashWalk.open` quando `plan.has("course")` (com `load(...).new()`; o nome do nó continua `LeashWalk`, `LeashWalk.current`,
`cancel/hold_tab/finish_early/complete/confirming/finished/state/progress/live_score/lit_paws/combo_mult/tick/jump_press/duck_press/duck_release` continuam valendo). Novo: `jump_release()`.
As outras rotas e o treino seguem na tela antiga sem mudança.

## Fluidez (prioridade)
- Lógica em passo fixo 1/60 (`Run.step`), desenho **interpolado** entre os dois últimos passos. Nada de reconstruir texto/estilo por quadro.
- Mundo em nós: `LeashSky`, `LeashMid` (parallax por `position`, faixas repetidas com `texture_repeat`), `LeashWorld` (Node2D que anda) com um nó por trecho (desenha UMA vez no `_draw`;
  nasce ~1 tela antes, sai ~1 tela depois), animados à parte (`Sprite2D`). `LeashFront` (arbustos e flores desfocados na frente, parallax 1.25, só embaixo, atrás dos botões).
- Alvo: < 4 ms por quadro no PC; medir com `PerfRecorder` (`leash_run.tick/draw`) e com o contador do teste.

## Enquadramento
`k = largura / 360`. Tiro em x = 104 u. Chão (y=0) na tela em `topo dos botões − 62 u`. Solo e água continuam até embaixo da tela, atrás dos botões. Câmera sobe suave só quando o Tiro passa de 235 u de altura (até +90 u).
Tiro desenhado com ~60 u de altura parado (galope ~92 u de largura); Laís ~104 u, em x ≈ 34 u, correndo no chão da altura dela (sobe degraus e pula o lago sozinha, em arco, olhando o mundo à frente). A guia é uma curva macia da mão até a coleira que estica e balança.

## Vida
- Tiro: galope de 8 quadros com a cadência presa à distância (1 ciclo = 96 u), `takeoff → rise → apex → fall → land` pela velocidade, cambalhota (3 quadros girando) no pulo duplo, `fly` no toldo/gangorra, barriga no chão agachado, `hurt` piscando, molhado na bolha no resgate, inclinação leve pela velocidade vertical, esmaga/estica curto ao pousar, sombra na superfície de baixo.
- Biscoitos balançam e giram em onda; ao pegar, pulinho + brilho e o placar pulsa (texto flutuante só para osso, trilha, susto, tchibum: no máximo um por vez, na pílula de cima). Poeira ao correr/pousar, folhas quando pisa na copa, gotas na água, toldo afunda e volta com mola, banco/tábua cedem 3 u ao pisar, vitória-régia afunda 4 u, balsa balança, gangorra bate do outro lado com o amigo pulando. Osso com raios. Trilha de cheiro ligada por fumacinha rosa e 5 patinhas no placar que acendem.
- Reta final: bandeirinhas e biscoitos; bandeira de chegada; o Tiro atravessa, a Laís comemora (`cheer`), confete, ~1,2 s, e o cartão de volta de sempre.
- Dicas (`texts.hints`): sem parar; o mundo vai a 0,35 da velocidade por ~1,3 s, pílula escura embaixo do placar, botão certo aceso; uma vez cada (`GameState.leash_hint_seen/see_leash_hint` com `course_<id>`).
- `Motion.reduced`: sem tremida, sem parallax da frente, sem riscos; o jogo igual.

## Placar (tela limpa)
Linha 1: trilho do caminho com bandeira + X (como hoje). Linha 2: biscoito + contagem à esquerda; no meio 3 ossos (vazio/cheio); à direita as 3 patinhas com a barrinha. `×N` grande e curto ao subir, junto do Tiro. Bolinhas de ímã/bandana/turbo.
Botões: os mesmos `PadDuck`/`PadJump` (Pular agora mede apertar/soltar).

## Cartão de volta
`WalkResultSheet`: quando há `bones_total`, um quadradinho de osso "2/3" na fileira de ganhos (nada além disso).

## Provas
`game/tests/leash_run_test.gd` (toque real com `root.push_input`; abre pela história e pelo menu; primeira vez calma; segura = alto; robô termina a corrida na tela com o mesmo resultado do motor puro; X, aba, Esc; cartão de volta; Menos animação; sem nós vazados).
`game/tests/leash_run_shots.gd` (três resoluções, manual, robô; fotos: abertura, banco com dois andares, lago no ar, toldo, copa com osso, trilha de cheiro, montinho, pombos, gangorra com amigo, resgate na bolha, reta final, chegada; e quadros para GIF a 20 fps).
Testes antigos que usavam `park_loop` para provar a tela/plano ANTIGOS passam a usar `flower_street`; os que provam prêmio/história continuam em `park_loop` por `LeashRules.report_for`.
