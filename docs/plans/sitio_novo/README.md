# Sítio novo

Pedido do Vitor (27/12/2026): repensar todo o mapa do Sítio, "o mais delicado de todos". Primeiro a ideia em 3D, sem arte nenhuma, como na Praça, para ver a organização. **Nada do jogo mudou ainda.** O mapa atual continua sendo o de `tools/build_farm_figma.py`.

## O que ele pediu

- Exatamente a mesma isometria da Praça (e da Casa): losango 0,577, linhas a 30°.
- A cara do sítio é a casinha com as plantações: é a primeira coisa que aparece.
- Plantações fáceis de expandir.
- Uma parte só para os animais (vão crescer), uma para a produção, uma para o que guarda.
- O rio corta o sítio inteiro e termina na lagoa de pescar.
- O melhor mapa do jogo: o mais intuitivo, o mais comfy.

### O que ele disse da primeira versão (27/12/2026)

"Tô gostando", mas: a horta mais perto da casa (leitura minha, a palavra se perdeu na voz); guardar pode ficar mais longe; faltou um comerciante; coisas "uma em cima da outra", "muito enxuto"; mais espaço para produção e animais, já preparado; mais detalhes no meio. A segunda versão da planta respondeu a isso.

### O que ele disse da segunda versão (27/12/2026)

"Tá ficando bom", com três pedidos: o Feirante no portão da fazenda, "como se eu estivesse indo fora"; Guardar não precisa ficar tão perto da casa; as coisas do Tiro mais perto dela, o palquinho e as brincadeiras juntos, "como se fosse o quintalzinho dele". A terceira versão respondeu a isso.

### O que ele disse da terceira versão (27/12/2026)

A expansão da produção e dos animais já pensada e fácil, e "um espacinho para tipo um pomar de flor", "com as florzinhas, para ter uns insetos mais próximos da casa". A quarta versão responde a isso e espera a opinião dele.

## A planta

| Área | O que tem hoje | Como cresce |
|---|---|---|
| Casa da vovó | casa e terreiro, de onde saem os caminhos | não cresce, nunca muda de lugar |
| Horta | 2 canteiros no começo, 9 hoje | um quadro de 9 por vez, para a frente; poço no meio |
| Jardim (ideia nova) | canteiros redondos de flor entre a casa e o rio, bebedouro, colmeias; borboletas, abelhas, joaninhas e libélulas | um canteiro redondo por vez, até 6; o próximo já aparece com brotinhos |
| Quintal do Tiro | colado na casa: casinha, brinquedos e palquinho juntos, com cerquinha | brinquedos novos |
| Vender | banca da vovó, ao lado da casa | fica como está |
| Feirante | em pessoa, com carroça e burrinho, no portão do outro lado da ponte | fica sempre ali |
| Guardar | silo e armazém num pátio só deles, no fundo do sítio | o silo ganha irmãos, o armazém fica mais comprido |
| Animais | galinheiro e curral, do outro lado do rio | cabem 8 cercados: 4 na rua da frente e 4 na rua de trás; cada um ainda estica |
| Produção | rua com bancada, queijaria e moinho | cabem 9 oficinas: 3 em frente e 3 numa segunda rua, embaixo |
| Pomar e estufa | macieira, bananeira, estufa | mais árvores |
| Lagoa | píer, no fim do rio | margem para um segundo píer |

**Lotes prontos:** já em "Hoje" cada área mostra onde cresce, com estacas, corda e plaquinha: um quadro da horta, três de produção, dois cercados de animais, a base do próximo silo e as mudas do pomar. A segunda rua da produção e a dos animais ficam só marcadas no chão, com bandeirinhas, e viram lotes prontos no "Crescido" (sobram 4 oficinas e 5 cercados).

Regra: quando cresce, nada que já existe muda de lugar. Na maquete, o que ainda é ideia (36 canteiros, ovelhas, duas oficinas, silo a mais) só aparece em "Crescido".

## Maquete

- Página: `tools/art/sitio_opus/planta/pagina/` (privada dele no Claude, "Planta do sítio"). `lugares.js` tem posições, textos, rio e estradas; `construcoes.js`, as peças por fase; `detalhes.js`, os lotes, o Feirante e o que dá vida entre as áreas (varal, colmeias, patos, postes, piquenique, girassóis); `jardim.js`, as flores e os insetos.
- Fotos: `NODE_PATH=$(npm root -g) node tools/art/sitio_opus/planta/ver.js <saída> 390 844 1:primeira,1:toda`; toques: o mesmo com `toque.js` no fim; sítio inteiro: `inteiro.js`.

## Depois do OK dele

1. Uma área por vez em desenho de verdade, começando pela casa com a horta, no método da Praça (`docs/plans/praca_opus/README.md`): peças soltas, só fica parado o que na vida real fica parado.
2. No jogo: mapa gerado por um script novo, com os mesmos ids de objetos, para história, guia e saves não mudarem. A horta passar de 9 canteiros é mudança de regra e precisa de conversa própria.
