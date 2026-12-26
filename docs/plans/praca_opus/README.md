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
