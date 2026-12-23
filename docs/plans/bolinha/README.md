# Bolinha, versão 3: "Vai buscar!" (PROPOSTA, em discussão com o Vitor, 22/12/2026)

Pedido: repensar a Bolinha toda; estética de bebezinho; tela cheia sem barra de abas; bem dinâmica, com coisas que andam,
obstáculos e coisas que atrapalham; níveis de dificuldade; diferente a cada vez.

## O que é fraco hoje
- 5 arremessos por partida e uma espera entre cada um.
- Tudo parado no campo; o desvio do pouso é sorte, não habilidade.
- Nada para fazer enquanto ele busca, só um botão "Pula!". Muito texto e barra embaixo.

## Ideia central
Partida de ~50 s com um cesto de **3 bolinhas**. Joga uma atrás da outra; o Tiro corre, busca e devolve uma por vez.
Bolinha longe demora mais a voltar. Então a pessoa escolhe: alvo longe que vale muito ou perto que mantém o ritmo.
- **Mirar:** puxar para trás e soltar, com pontilhado mostrando o caminho. Sem sorte: cai onde a mira mostra.
- **Pegou no ar!** Se a bolinha passa perto do Tiro correndo, ele salta e pega: vale o dobro e já volta.
- **Distração de bebê:** às vezes ele para por uma borboleta, tropeça, senta para se coçar. Um toque nele chama de volta.
- **Combo:** acertos seguidos ×2 a ×5; errar quebra.
- Três momentos por partida (cada um com um arranjo) e no fim 6 s de **Festa**: bolinhas sem limite.

## Quintal de bebê
Tapete macio, blocos de montar, bichinhos de pelúcia, piscininha com patinho, cata-vento, balões, varal com roupinhas.
Cores claras e arredondadas, o Tiro filhote gordinho e desastrado.

## O que há no campo
| Alvos | Atrapalham |
|---|---|
| Torre de blocos (desmonta), balões (sobem), patinho (nada), bichinhos que espiam atrás do arbusto, arco de flores, estrela dourada rara | Galinha que cruza e leva a bolinha, varal balançando que barra, cata-vento que rebate, vento que entorta, poça que suja e atrasa o Tiro, gatinho que rouba a bolinha se demorar |

## Níveis (3 patinhas sobem de nível, como no passeio)
| Nível | Novidade |
|---|---|
| 1 | Blocos e balões parados |
| 2 | Balões subindo |
| 3 | Patinho nadando de um lado ao outro |
| 4 | Galinha cruzando |
| 5 | Bichinhos que aparecem e somem |
| 6 | Varal balançando |
| 7 | Cata-vento que rebate |
| 8 | Vento |
| 9 | Gatinho ladrão |
| 10 | Tudo junto, mais rápido |

Arranjos feitos à mão e sorteados por nível, para nunca repetir igual.

## A decidir com o Vitor
1. Partida por tempo com 3 bolinhas (recomendado) ou por número de arremessos.
2. Depois da Bolinha, repetir a fórmula nas outras brincadeiras de bebê.

## Revisão da vista (22/12/2026, depois do comentário do Vitor)
O Vitor achou a vista em profundidade complexa demais para animar. Vale agora a **vista de lado, plana**, como o passeio
(alvos: `tools/art/bolinha_v3/fonte/alvo_lado_facil.png` e `alvo_lado_cheio.png`; os `alvo_facil/alvo_cheio.png` ficam só de histórico).
- Um plano só: nada muda de tamanho com a distância. Chão reto embaixo, alvos em três alturas.
- A bolinha sai do meio do chão, sobe em arco e CAI: o Tiro corre de lado até onde ela vai cair e salta para pegar.
  "Pegou no ar" vira parte natural de todo arremesso.
- "Longe" vira "alto": alvo alto vale mais e a bolinha demora mais a cair.
- A faixa de terra é o lugar do polegar: puxar a bolinha para baixo e soltar. Sem mão desenhada.
- Reaproveita os ciclos prontos do filhote (`ui/yard/anim/run`, `carry`, `jump`, `catch`); `back` deixa de ser usado.
- Peças simples: balanço com patinho (desliza de lado), balões (sobem), blocos (desmontam), varal (barra a passagem, com vãos),
  cata-vento (rebate), galinha (leva a bolinha caída), passarinho (cruza), estrela dourada (rara, no alto).
- Fundo claro e apagado, para os alvos saltarem.

## Revisão 3: jogar para a frente, com quique (22/12/2026) — VALE ESTA
O Vitor recusou a vista de lado: quer jogar a bolinha PARA A FRENTE, com as coisas andando, câmera menos de cima, e um
"negócio que faz quicar e ir mais longe", obrigatório para acertar lá no fundo.
Alvos: `alvo_gramado.png` (campo e movimento) + `alvo_quique.png` (mecânica). `alvo_fileiras.png` é a alternativa em cercas.
- **Três distâncias fixas** (perto, meio, fundo). Cada coisa mora numa distância, tem um tamanho só e anda apenas de lado.
  Só a bolinha e o Tiro mudam de tamanho, entre essas três medidas: é o que mantém a animação simples.
- **Alcance:** arremesso direto chega em perto e no meio. O fundo só com **um quique** no trampolim; a estrela dourada, no alto,
  só com **dois quiques** (trampolim de perto e o do meio).
- **Trampolim anda:** nos primeiros níveis é grande e lento; depois encolhe, acelera, muda de lado, e aparece um segundo.
- A mira mostra o caminho até onde a bolinha cai e, se cair no trampolim, o começo do quique.
- Quicar soma no multiplicador: um quique ×2, dois ×3.
- **Tiro:** fica ao lado da bolinha, sai correndo de costas (`back`, já existe), pega e volta com ela na boca. Se a bolinha
  passa por cima dele, salta e pega no ar.
- Novidades por nível: 1 trampolim grande e blocos · 2 patinhos andando · 3 trampolim que anda · 4 galinha · 5 trenzinho ·
  6 segundo trampolim e estrela · 7 varal · 8 cata-vento que rebate · 9 gatinho ladrão · 10 tudo junto.
