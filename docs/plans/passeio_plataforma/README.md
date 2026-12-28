# Passeio de plataforma (Passear junto v4) — primeiro mapa: Volta na praça

Pedido do Vitor (22/12/2026): passeio muito mais fluido, bonito e divertido; ficar claro o que se pula e o que se
passa por baixo; cheiro e amigos com dinâmica própria; plataformas de verdade, não uma reta. Só `park_loop` por enquanto.
Imagem-alvo: `tools/art/passeio_plataforma/fonte/alvo.png`. Conteúdo: `game/data/leash_course.json` (trechos à mão).

## Regras do jogo
- O Tiro corre sozinho; dois botões: **Pular** (toque = pulinho; segurar = alto; de novo no ar = cambalhota/pulo duplo) e
  **Agachar** (segurar; no ar = cai rápido). Nenhum evento para o mundo. Errar nunca encerra.
- **Plataformas de mão única** (banco, tábua, copa, balsa, vitória-régia, toldo): sobe por baixo, pisa por cima. Chão sólido em degraus.
- **Lago**: caiu = "Tchibum!", a Laís puxa o Tiro pela guia (bolha) e ele volta em cima do próximo chão; perde o combo.
- **Toldo** = trampolim. **Gangorra** = o amigo pula do outro lado e o Tiro voa até a copa cheia de biscoitos.
- **Cheiro** = trilha de 5 patinhas cor-de-rosa que sobe e desce as plataformas. Pegou 4 das 5, o montinho no fim da trilha estoura e o
  achado voa até o Tiro (ele cava correndo, sem parar).
- **Amigo**: espera sentado; ao passar, corre junto por alguns segundos pulando com o Tiro e puxando os biscoitos de perto.
- **3 ossos dourados** por passeio, sempre no caminho de cima. Biscoitos desenham o arco certo de cada pulo.
- **Dois caminhos**: em cima mais prêmio e mais pulo; embaixo mais fácil, com obstáculos.
- **Leitura**: o que é para pular está no chão e tem cor quente (cacto, ouriço, bola); o que é para passar por baixo vem de cima
  (bandeirinhas, galho, colmeia). O primeiro de cada tipo no passeio tem placa de seta (verde para cima, laranja para baixo).

## Unidades e mundo
- `u` = 1 px numa tela de 360 de largura. x cresce para a direita, **y cresce para cima** (0 = chão da altura 0; o Tiro é um ponto nos pés).
- Fileira = `tile.row` 35 u. Coluna = `tile.w * (velocidade_do_trecho / speed[0]) ^ speed_exp` u.
- Velocidade constante dentro de cada trecho: `lerp(speed[0], speed[1], fração do passeio) * levels[n].speed`.
- Trecho (`chunks`): `w` colunas; `ground` = altura do chão por coluna em fileiras, `~` = lago; `plats` = `[skin, col0, col1, fileira]`;
  `movers` = `[skin, col0, col1, fileiraA, fileiraB, período s]` (vai e volta em seno; começa em A quando o Tiro entra no trecho);
  `rows[fileira]` = um caractere por coluna, apoiado na altura da fileira: `.` nada, `o` biscoito, `:` dois biscoitos, `B` osso dourado,
  `^` cacto (pular), `h` ouriço (anda para a esquerda 25 u/s quando está perto), `b` bola (rola para a esquerda 80 u/s),
  `T` obstáculo de cima (agachar; skin sorteada bandeirinhas/galho/colmeia), `!` pombos (susto), `F` amigo sentado;
  `scent` = 5 pontos `[coluna, fileira]`; `dig` = montinho `[coluna, fileira]`;
  `arcs` = `[coluna do ponto alto, fileira de onde pula, "tap"|"full"|"double"|"bounce"|"launch"]`: biscoitos (5; 7 no duplo e nos saltos
  de toldo/gangorra) colocados na trajetória REAL da física na velocidade do trecho.
- `role`: start/final (1 de cada), rest, play, bone, friend (gangorra), scare, find.

## Estado (22/12/2026)

Etapas A (motor), B (tela) e C (arte) prontas para `park_loop`, publicadas a pedido do Vitor. `paws` final [0,25; 0,5].
Trechos de osso novos: `osso_duplo`, `osso_andares`, `osso_tunel` (três ossos sempre em trechos diferentes).
Medido: PC mediana 1,9 ms por quadro; Chrome emulado 60 qps, também com processador 4x mais lento.
Falta: jogar em celular de verdade, levar treino e os outros quatro caminhos para este motor, som.

27/12/2026: a Trilha do Bosque também veio para cá (`06_TRILHA.md`). Faltam `sunset_walk` e `park_lookout`.
