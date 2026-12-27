# Sítio novo

Pedido do Vitor (27/12/2026): repensar todo o mapa do Sítio, "o mais delicado de todos". Primeiro a ideia em 3D, sem arte nenhuma, como na Praça, para ver a organização. **Nada do jogo mudou ainda.** O mapa atual continua sendo o de `tools/build_farm_figma.py`.

## O que ele pediu

- Exatamente a mesma isometria da Praça (e da Casa): losango 0,577, linhas a 30°.
- A cara do sítio é a casinha com as plantações: é a primeira coisa que aparece.
- Plantações fáceis de expandir.
- Uma parte só para os animais (vão crescer), uma para a produção, uma para o que guarda.
- O rio corta o sítio inteiro e termina na lagoa de pescar.
- O melhor mapa do jogo: o mais intuitivo, o mais comfy.

## A planta

| Área | O que tem hoje | Como cresce |
|---|---|---|
| Casa da vovó | casa e terreiro, de onde saem os caminhos | não cresce, nunca muda de lugar |
| Horta | 2 canteiros no começo, 9 hoje | um quadro de 9 por vez, para a frente; poço no meio |
| Vender | banca da vovó e barraca do Feirante | mais uma barraca |
| Guardar | silo e armazém no mesmo pátio | o silo ganha irmãos, o armazém fica mais comprido |
| Animais | galinheiro e curral, do outro lado do rio | o cercado estica para trás; bicho novo no fim da fila |
| Produção | rua com bancada, queijaria e moinho | o outro lado da rua |
| Pomar e estufa | macieira, bananeira, estufa | mais árvores |
| Lagoa | píer, no fim do rio | margem para um segundo píer |
| Cantinho do Tiro | quintal de brincar e palco | brinquedos novos |

Regra: quando cresce, nada que já existe muda de lugar. Na maquete, o que ainda é ideia (36 canteiros, ovelhas, duas oficinas, silo a mais) só aparece em "Crescido".

## Maquete

- Página: `tools/art/sitio_opus/planta/pagina/` (privada dele no Claude, "Planta do sítio"). `lugares.js` tem posições, textos, rio e estradas; `construcoes.js`, as peças por fase.
- Fotos: `NODE_PATH=$(npm root -g) node tools/art/sitio_opus/planta/ver.js <saída> 390 844 1:primeira,1:toda`; toques: o mesmo com `toque.js` no fim; sítio inteiro: `inteiro.js`.

## Depois do OK dele

1. Uma área por vez em desenho de verdade, começando pela casa com a horta, no método da Praça (`docs/plans/praca_opus/README.md`): peças soltas, só fica parado o que na vida real fica parado.
2. No jogo: mapa gerado por um script novo, com os mesmos ids de objetos, para história, guia e saves não mudarem. A horta passar de 9 canteiros é mudança de regra e precisa de conversa própria.
