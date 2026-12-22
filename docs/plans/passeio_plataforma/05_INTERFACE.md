# Interface nova do passeio (22/12/2026)

Pedido do Vitor: "mudar a interface do joguinho: cabeçalho de cima, os botões, deixar mais moderno, mais bonitinho".
Vale para a `LeashRun` (treino, Volta na praça e Rua das Flores). Os três caminhos do motor antigo não mudam.

Alvo: `tools/art/passeio_plataforma/fonte/ui_alvo_a.png`. Peças: `ui_pecas.png` (fundo transparente).
(`ui_alvo_b.png` foi a alternativa recusada.)

## Princípios
- Nada de faixa escura. Plaquinhas creme pequenas e soltas, com céu entre elas.
- Um só jeito de ler: moeda = biscoitos, ossos = 3 lugares, medalhas = as 3 patinhas do passeio.
- Sem a barra de abas durante a corrida: a tela é do jogo. O X do canto é a única saída (com a confirmação de hoje).

## Medidas (k = largura / 360, limitado a 1,25; margem lateral 12)
| Peça | Medida |
|---|---|
| Linha 1 | centro em `Hud.ROW1_TOP` + 22. Trilho de 24 px de altura da margem até o X (12 px de folga). X com desenho de 40 e alvo de 48 |
| Trilho | trilho creme com sulco; preenchimento mel esticado só no meio; marcador = rosto do Tiro no aro (34 px); bandeirinha de 30 px no fim; ossos do caminho pequenos (16 px) pousados no trilho, apagados até pegar; os que ficarem a menos de 14 px um do outro se afastam |
| Linha 2 | 10 px abaixo; três plaquinhas de 36 px de altura: biscoitos (esquerda), ossos (centro), medalhas (direita). A largura acompanha o conteúdo |
| Medalhas | a próxima medalha ENCHE de baixo para cima com o ouro conforme os pontos (sai a barrinha de baixo). Ao encher: pulo, brilho e som/vibração de sempre |
| Linha 3 | só quando existe: patinhas rosa da trilha e poderes, na mesma plaquinha creme, centrada, 30 px. Some sozinha |
| Combo | pastilha junto do Tiro (como hoje), com o acabamento novo, nunca no topo |
| Botões | redondos, 112 px de diâmetro, centros a 74 px da borda lateral, base a 20 px do fim da tela (mais a área segura do celular). Agachar laranja à esquerda, Pular verde à direita; ícone branco grande e o nome numa etiqueta creme dentro do botão |
| Toque | a metade esquerda inteira e a metade direita inteira da faixa de baixo (do topo dos botões − 24 px até o fim da tela) |
| Chão | sobe ou desce para ficar 14 px acima do topo dos botões; a câmera reaproveita o espaço ganho |

## Comportamento
- Aperta no MESMO quadro do toque: troca para o desenho apertado, desce 4 px e volta com mola curta (0,12 s). Nunca atrasa o pulo.
- Susto: o Agachar vira vermelho "Segurar" com a coleira, pulsa devagar e um anel em volta enche enquanto segura.
- Pulo duplo disponível: a segunda seta do Pular acende; já usado no ar: fica clara (45%).
- Biscoito pego voa até a moeda e o número dá um pulinho; osso voa ao lugar dele. Sem criar nada por quadro.
- Entrada: linha 1 e plaquinhas descem e os botões sobem em 0,3 s. Na chegada, os botões saem e o cartão entra.
- Menos animação: sem mola, sem pulso, sem entrada.
- Tutorial: o topo mostra o trilho (com X) e, no lugar das três plaquinhas, uma plaquinha creme com as etapas em medalhinhas (feita = ouro, da vez = aro mel pulsando, próxima = bege), só com o ícone; o nome aparece só na etapa da vez. No véu, o botão certo fica aceso e a mãozinha não cobre o nome.
- Balões de explicação e faixa do nível usam o mesmo creme com contorno marrom das plaquinhas.
- Texto nunca abaixo de 12 px; número dos biscoitos com 20.
