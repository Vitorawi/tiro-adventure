# Um pedacinho da praça (contraprova)

Pedido do Vitor em 26/12/2026: o mesmo desafio da conversa "Dar vida à praça", num pedaço ainda menor,
feito por outro modelo, só para comparar. **É só uma prévia para tocar no celular. Nada disto está no jogo.**

## O que ele já tinha dito das outras versões
- "Meio sem vida, sem detalhes", "muito verde"; gosta do pôr do sol do Sítio.
- "Bem mais profissional", robusta e detalhada.
- "Botar o menos possível de personagem e prédio, porque se eles ficarem parados fica muito estranho";
  "se tiver alguma coisa, ela tem que ser dinâmica"; nada "chumbado"; resolução ruim; "um pouco menos coisa".

## A ideia
Um canto só: uma fonte, uma árvore de ipê, um poste, um banco, o chão de pedra e o pôr do sol.
**O que é desenhado parado é o que na vida real fica parado** (pedra, banco, poste, morros).
O que na vida real se mexe é peça separada e se mexe de verdade. Não há nenhuma pessoa nem prédio.

| Coisa | Como vive |
|---|---|
| Ipê | o galho é uma malha que verga; 17 cachos soltos balançam como pêndulo, cada um no seu tempo |
| Pétalas | caem com o vento, pousam no chão e na água, e voam quando o Tiro passa ou o vento sopra |
| Fonte | a água é um programa (ondas, véus, gotas, brilho); a pedra é o único desenho |
| Pombas | andam, bicam, pousam na borda, voam quando chegam perto e voltam |
| Tiro bebê | os desenhos que já estão no jogo (`tools/art/casa_iso/tiro_bebe`); passeia, senta, fareja, late |
| Luz | raios do sol, sombra das folhas que se mexe no chão, nuvens, varal de luzes, vaga-lumes |

Toques: chão (o Tiro vai), Tiro (late e solta corações), pomba (voa), árvore (vento e chuva de pétalas),
fonte (jato alto e as pombas fogem), poste (anoitece e amanhece). Arrastar para o lado mostra o resto.

## Resolução
A cena é desenhada na resolução do próprio aparelho (até 3 vezes), e cada peça foi gerada sozinha e grande,
por isso o traço fica nítido de perto. Uma pintura única da praça inteira nunca chega a isso.
Se o aparelho não der conta, a página baixa a nitidez sozinha (de 1 até 0,6).

## Arquivos
- `tools/art/praca_opus/fonte/`: folhas originais do Scenario.
- `tools/art/praca_opus/preparar.py`: recorta, monta o atlas e grava `previa/arte.js` (`python3 preparar.py`).
- `tools/art/praca_opus/previa/`: `index.html`, `cena.js` (a cena, WebGL2) e `arte.js` (gerado).
- Teste por código: `PRACA.parar()`, `PRACA.avancar(segundos)`, `PRACA.toca(x, y)`, `PRACA.camera(x)`,
  `PRACA.estado()`; abrir com `#quadros` para poder copiar a tela.

Custo no Scenario: 41 créditos (modelo `model_openai-gpt-image-2-5-sunburst`).

## Conferido e não conferido
- Conferido em Chrome sem placa de vídeo: 390×844 (nitidez 1, 2 e 3), 360×640, janela larga e celular deitado;
  toque e arrasto de verdade; todos os toques acima; dia e noite.
- **Não medido:** fluidez no iPhone.

## Se ele gostar: como iria para o jogo
1. Mesma receita no Godot: paisagem e chão como fundo da sala, cada peça alta como objeto com pé no chão
   (o Tiro passa atrás e na frente), copa com `MeshInstance2D` + cachos como `Sprite2D` em pêndulo.
2. A água, os raios e a sombra das folhas viram `canvas_item` shaders (o jogo usa o renderer Compatibility).
3. Crescer por cantos: cada canto da praça é uma cena pequena e bem composta como esta, ligada à vizinha,
   em vez de um mapa grande cheio de coisas. Um canto novo custa perto de 40 créditos.
4. A decidir com ele: quais lugares de hoje (passeios, trilha, treino, amigos) entram em cada canto; a noite
   não existe no jogo; as outras fases do Tiro ainda são pixel fora da Casa.

## Avaliação: o mesmo pedaço no ângulo da Casa (26/12/2026)
O Vitor "amou a qualidade, os detalhes, as sombras e a física" e perguntou se dá para manter tudo isso num ângulo mais
isométrico, "meio de lado", igual ao da Casa, porque o mapa vai ser maior. Pediu para avaliar antes de fazer.

- **Medido:** a prévia vê o chão quase de frente (uns 14°); a Casa vê de cima e de lado (uns 35°, losango de proporção
  0,577, paredes a 30°).
- **Por que ajuda num mapa maior:** no ângulo de hoje o céu ocupa quase metade da tela, o que está atrás encolhe e
  some atrás do que está na frente. No da Casa tudo tem o mesmo tamanho em qualquer lugar e o mapa cresce para os
  quatro lados. Comparação em blocos: `tools/art/praca_opus/maquete/` (sem crédito nenhum).
- **Fica igual:** vento nos cachos, pétalas, programa da água, pombas, sombras (ficam até mais simples, porque a luz
  corre no chão sempre no mesmo sentido), noite, nitidez de peças separadas. O Tiro bebê e a Laís já foram desenhados
  para esse ângulo.
- **Precisa ser redesenhado:** chão, fonte, árvore, poste, banco e mureta, vistos de cima e de lado (perto de 40
  créditos). O chão vira pedras que se repetem, com luz, sombra e pétalas por cima, para continuar nítido num mapa
  grande.
- **O que se perde:** o horizonte. O sol e o céu saem da vista principal; o fim de tarde passa a ser luz dourada e
  sombras compridas, com o pôr do sol aparecendo na beirada de trás do mapa, como no Sítio.
- **Usar a maquete como guia:** a foto em blocos vai como referência para o Scenario, para o ângulo sair certo.
- **Risco a medir:** mapa maior tem mais coisa se mexendo; só anima o que está na tela, e a fluidez se mede no iPhone.

## Planta da praça inteira (26/12/2026, 10:40)
O Vitor gostou do ângulo da Casa e pediu, antes da arte, um planejamento mais legal da praça, lembrando o que ela já
tem (passeios etc.) e deixando lugar para espaços novos. **Só planejamento: nada no jogo, nenhum crédito gasto.**

Maquete tocável (privada dele): https://claude.ai/artifact/CTQiky5TyC9EMBX1WN6Ajo. Código: `tools/art/praca_opus/planta/` (`pagina/` é o que se publica; `figuras.py` monta os cachorros a partir
da arte do jogo; `ver.js` fotografa). Os textos, a posição e o capítulo de cada lugar ficam em `pagina/lugares.js`.

**Forma:** 13 quadras em pé, no formato do celular, com ruas de pedra entre elas e a fonte no meio.

| Lugar | Abre | O que já existe hoje e mora ali |
|---|---|---|
| Portão da rua | 12 | Volta na praça (12), Rua das flores (13), Feirinha da Vila (18) |
| Largo da fonte | 12 | O centro; o canto da prévia. Ideia antiga: uma moedinha por dia |
| Cantinho da Nina | 13 | Treino: Fala, Rola, Pula, Gira |
| Gramado dos amigos | 13 | Seis amigos, petiscos, corações, Bolinha a dois |
| Pet shop | 13 | Loja, bolsinha e mesa de costura (único prédio) |
| Trilha do bosque | 14 | Trilha (14), Prado (Aventureiro + coragem), Clareira (Mocinho + 15 passeios) |
| Subida do mirante | 16 | Pôr do sol (16, das 17h às 21h), Mirante da Praça (17), Mirante do morro (adulto + 25 passeios) |
| Banco da Praça | 23 | Obra em três fases |
| Piquenique da turma | 24 | Obra em três fases |
| Quatro espaços livres | 19 a 22 | Hoje não há nada novo na praça do capítulo 18 ao 22 |

**Mudança proposta nos passeios:** hoje os nove saem do mesmo portão e do mesmo menu; na planta cada um sai do lugar
que combina com ele (rua, bosque, mirante). Requisitos, prêmios e capítulos não mudam.

**Ideias para os livres** (trocáveis na maquete): parquinho, laguinho, jardim da turma, coreto, pista de obstáculos.
Lugar ainda fechado aparece como gramado com sombra, sem placa de "em breve".

**Ordem e custo (estimativa, no Scenario):**
1. Portão e fonte no ângulo da Casa: perto de 40 créditos. Prova a qualidade antes do resto.
2. Nina, amigos e pet shop: uns 40.
3. Trilha e mirante: uns 30.
4. Banco e piquenique: uns 20.
5. Cada espaço novo, quando ele quiser: uns 20.

Conferido em Chrome no tamanho de celular (390×844 e 360×640): toque em lugar e em placa, arrasto, pinça, troca de
ideia e passagem dos capítulos. Fluidez no iPhone não medida.
