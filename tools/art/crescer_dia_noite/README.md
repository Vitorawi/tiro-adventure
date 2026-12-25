# Arte da tela Dia e noite

Gerada no Scenario (modelo `model_openai-gpt-image-2-5-sunburst`, 24 CU) e recortada por `tools/crescer_art.py` para
`game/assets/sprites/ui/day/`.

| Fonte | O que é | Uso |
|---|---|---|
| `fonte/dia_1.png` | a varanda com o quintal, de dia (escolhida) | `day.webp` |
| `fonte/dia_2.png` | segunda opção do dia | não usada |
| `fonte/noite_1.png` | a MESMA varanda à noite, gerada a partir da `dia_1` para casar ponto a ponto | `night.webp` |
| `fonte/pecas_1.png` | sol, lua, estrelas e a patinha dourada, azul e vazia, numa folha só | os PNGs soltos |

`refs/` são as referências de estilo mandadas ao modelo (uma cena e os ícones do próprio jogo).

O que o pedido precisa dizer, se for refazer:

- **Dia:** varanda de madeira vazia vista de frente, cerquinha com girassóis, árvore à esquerda, casinha à direita, montes ao
  fundo, céu limpo no alto (é onde ficam o sol, a lua e as horas) e chão liso embaixo (é onde ficam o Tiro e as tigelas).
- **Noite:** mandar a imagem do dia e pedir a mesma cena, sem mudar nenhum contorno, só com luz de noite, estrelas e janelas acesas.
- **Peças:** fundo transparente, contorno marrom escuro igual ao dos ícones, as três patinhas com a mesma forma e tamanho.

O jogo mistura as duas varandas com `game/assets/shaders/day_night.gdshader` (`split` = até onde vai o dia).
