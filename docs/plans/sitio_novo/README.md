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

"Tô gostando", mas: a horta mais perto da casa (leitura minha, a palavra se perdeu na voz); guardar pode ficar mais longe; faltou um comerciante; coisas "uma em cima da outra", "muito enxuto"; mais espaço para produção e animais, já preparado; mais detalhes no meio. A segunda versão da planta responde a isso e espera a opinião dele.

## A planta

| Área | O que tem hoje | Como cresce |
|---|---|---|
| Casa da vovó | casa e terreiro, de onde saem os caminhos | não cresce, nunca muda de lugar |
| Horta | 2 canteiros no começo, 9 hoje | um quadro de 9 por vez, para a frente; poço no meio |
| Vender | banca da vovó e o Feirante em pessoa, com a barraca e o burrinho | mais uma barraca |
| Guardar | silo e armazém num pátio só deles, mais longe da casa | o silo ganha irmãos, o armazém fica mais comprido |
| Animais | galinheiro e curral, do outro lado do rio | o cercado estica para trás; bicho novo no fim da fila |
| Produção | rua com bancada, queijaria e moinho | o outro lado da rua |
| Pomar e estufa | macieira, bananeira, estufa | mais árvores |
| Lagoa | píer, no fim do rio | margem para um segundo píer |
| Cantinho do Tiro | quintal de brincar e palco | brinquedos novos |

**Lotes prontos:** já em "Hoje" cada área mostra onde cresce, com estacas, corda e plaquinha: um quadro da horta, dois de produção, dois cercados de animais, a base do próximo silo e as mudas do pomar. No sítio crescido ainda sobra um de cada, menos na horta.

Regra: quando cresce, nada que já existe muda de lugar. Na maquete, o que ainda é ideia (36 canteiros, ovelhas, duas oficinas, silo a mais) só aparece em "Crescido".

## Maquete

- Página: `tools/art/sitio_opus/planta/pagina/` (privada dele no Claude, "Planta do sítio"). `lugares.js` tem posições, textos, rio e estradas; `construcoes.js`, as peças por fase; `detalhes.js`, os lotes, o Feirante e o que dá vida entre as áreas (varal, colmeias, patos, postes, piquenique, girassóis).
- Fotos: `NODE_PATH=$(npm root -g) node tools/art/sitio_opus/planta/ver.js <saída> 390 844 1:primeira,1:toda`; toques: o mesmo com `toque.js` no fim; sítio inteiro: `inteiro.js`.

## Depois do OK dele

1. Uma área por vez em desenho de verdade, começando pela casa com a horta, no método da Praça (`docs/plans/praca_opus/README.md`): peças soltas, só fica parado o que na vida real fica parado.
2. No jogo: mapa gerado por um script novo, com os mesmos ids de objetos, para história, guia e saves não mudarem. A horta passar de 9 canteiros é mudança de regra e precisa de conversa própria.
