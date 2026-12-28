# Sítio novo

Pedido do Vitor (27/12/2026): repensar todo o mapa do Sítio, "o mais delicado de todos". Primeiro veio a ideia em 3D, sem arte nenhuma, como na Praça, para ver a organização; depois a arte, parte por parte, na mesma prévia. Ele aprovou às 17:43 do mesmo dia e o mapa está no jogo e no ar (21:01, "Publicar agora"): ver a última seção, "No jogo".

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

A expansão da produção e dos animais já pensada e fácil, e "um espacinho para tipo um pomar de flor", "com as florzinhas, para ter uns insetos mais próximos da casa". A quarta versão responde a isso.

### O que ele disse da quarta versão (27/12/2026, 14:27)

"Gostei bastante. Vamos começar por partes." Arte de verdade, bem detalhada, com movimento, "casado com os tamanhos do Tiro"; pode reinventar os canteiros e as plaquinhas de comprar; começar pela casa da vovó e pela horta. Ainda não vai para o jogo. Às 14:43 deu liberdade para seguir pelas partes sem esperar resposta a cada uma (publicar no jogo continua pedindo o OK dele).

### O que ele disse da arte (27/12/2026, 15:51 a 15:53)

- "A ponte do lago ficou meio quebrada... o caminho vem e aí a ponte que ela foi pro lado, não ficou legal." O caminho precisa chegar reto na ponte.
- Canteiros "um pouquinho mais clean"; gostava do canteiro do jogo, que mostra a progressão do lado: melhorar, naquele estilo.
- "Podemos deixar mais espaçado como um todo e mais detalhe, animação, para ficar bem bonito, confortável."

### O que ele disse da horta (27/12/2026, 17:09 e 17:33)

- "Achei estranho a horta, tem uma cerca no meio... legal se comprar o terreno grande e mostrar futuramente os próximos terrenos meio que fechados, que poderão abrir a cerca. O meio é feio." Nada passa pelo meio de um terreno: nem cerca, nem caminho, nem poço.
- "Só cuidado que o último canteiro ficou atrás da fonte de água do poço." Nada alto na frente de canteiro.

## A planta

| Área | O que tem hoje | Como cresce |
|---|---|---|
| Casa da vovó | casa e terreiro, de onde saem os caminhos | não cresce, nunca muda de lugar |
| Horta | 2 canteiros no começo, 9 hoje | um terreno inteiro de 9 por vez (300, 600 e 900 na prévia), até 4 terrenos; o próximo já aparece ao lado, fechado |
| Jardim (ideia nova) | canteiros redondos de flor entre a casa e o rio, bebedouro, colmeias; borboletas, abelhas, joaninhas e libélulas | um canteiro redondo por vez, até 6; o próximo já aparece com brotinhos |
| Quintal do Tiro | colado na casa: casinha, brinquedos e palquinho juntos, com cerquinha | brinquedos novos |
| Vender | banca da vovó, ao lado da casa | fica como está |
| Feirante | em pessoa, com carroça e burrinho, no portão do outro lado da ponte | fica sempre ali |
| Guardar | silo e armazém num pátio só deles, no fundo do sítio | o silo ganha irmãos, o armazém fica mais comprido |
| Animais | galinheiro e curral, do outro lado do rio | cabem 8 cercados: 4 na rua da frente e 4 na rua de trás; cada um ainda estica |
| Produção | rua com bancada, queijaria e moinho | cabem 9 oficinas: 3 em frente e 3 numa segunda rua, embaixo |
| Pomar e estufa | macieira, bananeira, estufa | mais árvores |
| Lagoa | píer, no fim do rio | margem para um segundo píer |

**Lotes prontos:** já em "Hoje" cada área mostra onde cresce, com estacas, corda e plaquinha: os próximos terrenos da horta (estes com cerca, porteira e mato), três de produção, dois cercados de animais, a base do próximo silo e as mudas do pomar. A segunda rua da produção e a dos animais ficam só marcadas no chão, com bandeirinhas, e viram lotes prontos no "Crescido" (sobram 4 oficinas e 5 cercados).

Regra: quando cresce, nada que já existe muda de lugar. Na maquete, o que ainda é ideia (36 canteiros, ovelhas, duas oficinas, silo a mais) só aparece em "Crescido".

## Arte, parte por parte

O mesmo link vai trocando blocos por desenho. **Parte 1 pronta (27/12/2026):** casa, vovó, horta, banca, jardim, cercas, lampiões. **Parte 2 pronta (27/12/2026):** quintal do Tiro (palco, casinha, argola, brinquedos, balanço) e água (rio, lagoa, pontes, píer, barco, patos, peixes). **Parte 3 pronta (27/12/2026):** galinheiro, curral, ovelhas e o portão com o Feirante, a carroça e o burrinho. 43 créditos no Scenario até aqui.

- Fontes do Scenario em `tools/art/sitio_opus/fonte/`; `planta/preparar_sitio.py` recorta tudo e grava o atlas `pagina/arte_sitio.js` (o Tiro e a vovó em `arte_tiro.js`).
- `viva.js` desenha todas as peças num lote só (`posta`, `chao`, `pe`, `bola`); `desenho(o, nome, x, z, opções)` põe uma peça dentro de uma construção por fase. `casa.js`, `horta.js`, `jardim.js` e `tiro.js` têm o movimento de cada parte.
- Horta: canteiro limpo, com moldura de madeira redonda; a ripa da frente enche de verde (dourada = pronta), gota = sede, regador segue o dedo, a colheita voa para o cesto e só o próximo canteiro tem plaquinha de preço, numa tabuinha que balança.
- Testes com toque: `ver.js <saída> 390 844 1:primeira horta_toque.js` e `toque.js`; vídeo: `filme.js`.
- `quintal.js`: peças do quintal, `degrau(x, z, fase)` (altura do Tiro no palco, na ponte e no pulo da argola) e o movimento (balanço, bolinha, bandeirinhas, luzes, papel picado). `agua.js`: a correnteza (`aguaViva`), `noLeito`/`beira` para pôr coisas no rio, pontes em duas camadas (o corrimão da frente cobre o Tiro), píer, barco e os bichos (`RIO_VIVO`).
- Fotos de perto: `FOTOS=quintal,ponte,lagoa,rio,balanco,patos` com `perto2.js`; vídeo da parte 2: `filme2.js`.
- `animais.js`: quem mora em cada cercado (`ANIMAIS.turma`), o passeio de cada bicho, `solta(x, z)` (milho: a roda de comer cabe inteira no cercado), ninhos com ovos e corações no toque. `portao.js`: porteira, carroça, Feirante e burrinho. Os cercados crescem por fase sem mudar de lugar.
- Vídeo da parte 3: `filme3.js` (`CENA=0|1|2` filma só um pedaço, para rodar os três juntos). Fotos: `portao,galinheiro,curral,ovelhas` em `perto2.js`.
- **Parte 4 pronta (27/12/2026), com o retorno dele:** mapa inteiro mais aberto, píer na direção do caminho (a madeira começa na terra e entra na água), canteiro novo e nenhum bloco sobrando. `producao.js`: moinho (as pás giram), queijaria, bancada, ateliê e docearia, celeiro e silo, estufa, macieira e bananeira, plaquinhas e fumaça. `recantos.js`: varal, fogueira, piquenique, placa de setas, tocos, cata-ventos, coelhos, esquilo, sapo e ouriço. Cinco folhas novas no Scenario (`oficinas`, `guardar`, `docearia`, `canteiro2`, `bichinhos`).
- `chao.js`: `SEM_FLOR` diz onde não nasce flor; `viva.js`: `SEM_MATO` e `NA_ILHA` fazem o mesmo com o capim. O lote aguenta 14 mil desenhos por quadro (o sítio crescido inteiro usa 6,2 mil); se passar, some o que está na frente. De longe, peça miúda não é desenhada.
- Teste novo: `reage.js` (tudo que se toca responde nas três fases, nenhum bicho some, lote longe do limite). Vídeo da parte 4: `filme4.js` (`CENA=0|1|2|3`).
- **Chão novo (27/12/2026), a pedido dele** ("um grama bem mais realista"): três folhas novas em `fonte/` (`relva`, `terra`, `tufos`), que `planta/preparar_chao.py` nivela, emenda e grava em `pagina/arte_chao.js`. `relva.js` desenha tudo: `chaoVivo` (grama em duas camadas trocadas por manchas, terra com pedrinhas, beirada torta dos caminhos), `barranco` (parede de terra na margem do rio e na borda do terreno) e `RELVA`, cerca de 3 mil tufos numa malha só, que a placa de vídeo balança com o mesmo vento do chão. O pé do tufo se desmancha no gramado: tufo com pé escuro parece almofadinha. `chao.js` só pinta onde é grama, terra ou canteiro.
- Vídeo do chão: `filme5.js` (`CENA=0|1|2`).
- **Horta em terrenos (27/12/2026), a pedido dele:** `terrenos.js` cuida dos quatro terrenos de 9 canteiros. As divisas ficam em `HORTA_LIN` (`viva.js`), e os lugares dos canteiros em `QS` (`horta.js`). Fechado: capim alto, moitas, cerca de madeira, porteira e a placa do preço no único que já se pode comprar. Comprou: a porteira gira, a cerca entre os dois some, o mato é aparado (uniforms do chão, sem repintar), os canteiros brotam, a borda de fora ganha cerca branca e o próximo terreno aparece. A câmera desliza até ele, sem mudar o zoom. O poço foi para o outro lado da estradinha. Folha nova no Scenario: `terreno` (4 créditos).
- Vídeo da horta: `filme6.js`. `horta_toque.js` compra os três terrenos por toque e planta num canteiro novo de cada um.
- Conferido em Chrome no tamanho de celular (390×844 e 360×640), sem placa de vídeo. iPhone não testado.

## Maquete

- Página: `tools/art/sitio_opus/planta/pagina/` (privada dele no Claude, "Planta do sítio"). `lugares.js` tem posições, textos, rio e estradas; `construcoes.js`, as peças por fase; `detalhes.js`, os lotes, o Feirante e o que dá vida entre as áreas (varal, colmeias, patos, postes, piquenique, girassóis); `jardim.js`, as flores e os insetos.
- Fotos: `NODE_PATH=$(npm root -g) node tools/art/sitio_opus/planta/ver.js <saída> 390 844 1:primeira,1:toda`; toques: o mesmo com `toque.js` no fim; sítio inteiro: `inteiro.js`.

## No jogo (27/12/2026, publicado a pedido dele)

Ele aprovou a prévia às 17:43 ("Gostei podemos implementar") e pediu, às 18:12, um indicador melhor e único para as áreas clicáveis.

- **De onde sai.** `tools/sitio_art.py` recorta a arte da prévia para `game/assets/sprites/areas/farm/sitio/`. `tools/build_farm.py` lê a planta
  exportada (`planta/sitio_pecas.json` e `sitio_capim.json`, feitos por `planta/exportar.js`) e grava `rooms/farm.json` (sala, chão, bloqueios,
  toques), `data/farm_life.json` (o que se mexe) e `data/farm_grass.bin` (o capim). Nada desses três se edita à mão: mude o gerador, rode e
  depois `--import` se a arte mudou. Os ids dos objetos são os de antes, então história, guia e saves não mudaram.
- **Quem faz o quê** (`game/scripts/world/farm/`): `FarmLife` monta e dá o compasso; `FarmLand` chão, rio, sombras e capim; `FarmCritters` e
  `FarmThing` os bichinhos e o que gira ou balança. `RoomLife` é o que o Sítio e a Praça têm em comum; `ParkWind`, `ParkPiece` e `ParkLayer`
  servem aos dois. Os shaders são `farm_*`.
- **O que dá para tocar.** `PlaceMark` (`scripts/world/place_mark.gd`) é a plaquinha única, no Sítio e na Praça: disco de papel com o desenho
  do lugar, que abre e mostra o nome quando ele entra bem na vista, com luz no chão; lugar novo leva a flor; some quando outro balão já fala
  por ele ou quando o alfinete do guia está ali. Lista em `rooms/farm.json → marks` (o Sítio) e em `ParkLife` (a Praça). O que ainda se compra mostra o
  cadeado ou o "+" no chão do próprio lote (`BuyMark`), sem a construção fantasma no caminho.
  Quando a faixa do pedido cobre o telhado, a plaquinha desce até 70 px e fica logo abaixo dela (`RoomView.head_room`); perto dos
  botões dos cantos o nome não abre, para nunca ficar cortado (`RoomLife._name_fits`).
- **O que só aparece na hora.** Construção, Feirante, quintal e palco seguem a regra de sempre: só existem no mapa quando já servem. As coisas
  soltas em volta deles (cesto de ovos, cones, bandeirinhas) vêm junto, pelo campo "dono" de cada peça.
- **Horta.** Um terreno de 9 canteiros sem cerca no meio. Os outros dois aparecem ao lado, fechados, com porteira, capim alto e flores. Abrir
  um deles é regra nova (hoje são 9 canteiros) e pede uma conversa própria.
- **Leve.** Só se desenha o que está na tela: o chão vem em quadradinhos (onde só há grama, um efeito mais leve; embaixo do rio, nada) e o
  capim em pedaços de 480 unidades. Escondido, o mapa não gasta nada. `WorldWarm` (`scripts/world/world_warm.gd`) prepara o Sítio e a Praça
  um desenho por vez, ainda na tela do Tiro, e monta a sala atrás do mapa aberto.

Medido na versão Web em modo celular (390×844, Chrome sem placa de vídeo; serve só para comparar):

| Medida | Sítio antigo | Sítio novo |
|---|---|---|
| Maior parada ao entrar pelo mapa | 700 a 800 ms | 170 a 180 ms (e uma de 670 ms com o mapa aberto) |
| Quadros por segundo parado na sala | 18 | 15 |
| Conta do jogo por quadro, sem desenhar | não medida | 1,5 a 1,9 ms |

O que sobra é pintura de tela, que aqui é feita sem placa de vídeo. **Não medido: iPhone.** Versão noite: adiada por ele (28/12).

Fotos: `tests/farm_life_shots.gd -- --out=<pasta> --only=abertura,horta,...` (`--stage=start` para o começo do jogo). Conferir o andar:
`tests/farm_walk_test.gd`.

## O vale, o campo da frente e os bichos (28/12/2026)

O que ele disse do mapa que foi ao ar (27/12, 23:32): "faltou coisa": as animações, a água da lagoa, o sapo, "todos os detalhes que você
mostrou no artefato deviam estar lá"; o Sítio "ficou meio travado", quase não dava para ver lá embaixo. Pediu parecido com a Praça: "um ótimo
zoom out", profundidade para trás e para a frente, um matinho na frente, e respeito ao fundo antigo ("parecia que o sítio estava num grande vale").

- **O que a câmera mostra.** `view_bleed` em `rooms/farm.json` ([esquerda, cima, direita, baixo], em unidades da sala) é o quanto há de desenho em
  volta: 1950 de vale e céu, 560 de campo. Os lugares da sala não mudaram de número. O menor zoom é o que ainda cobre a tela, e nele cabe o sítio inteiro.
- **Vale** (`FarmValley`, `farm_valley.gdshader`): pintura do Scenario feita sobre uma foto do próprio mapa, para o rio e a estrada casarem
  (`tools/art/sitio_opus/fonte/vale.webp`), no espírito do fundo antigo: sol baixo à esquerda, serra azulada, vila, moinho e celeiro. `tools/sitio_vale_art.py`
  separa céu, nuvens e pás do moinho, corta em três pedaços e faz o mapa do que é água, copa e céu. Quem está longe acompanha um pouco a câmera.
  O chão de verdade se desfaz na pintura nos primeiros 70 pontos do alto.
- **Campo da frente (refeito em 28/12, a pedido dele).** Curto e perto de quem olha: 560 unidades abaixo do Sítio, numa pintura única do Scenario
  (`fonte/campo_frente.webp`, feita sobre uma foto do mapa para a estrada, o rio e as árvores casarem). Montar a frente com peças repetidas foi recusado
  ("montagem bem porca"). `sitio_vale_art.py` corta em três e faz o mapa de rio, folha e emenda; `farm_field.gdshader` ondula a grama, corre o rio e
  passa a mesma sombra de nuvem do chão, com os fiapos da grama de verdade por cima quando a câmera chega perto.
- **Profundidade da prévia (28/12).** Ele não queria losangos, queria o volume da prévia: a beirada do caminho é recortada pelo capim e faz sombra na terra
  (`farm_ground.gdshaderinc`), a água fica mais baixa que a margem, com parede de barro (`farm_bank`), e a sombra das pontes, do píer e das árvores cai na água
  (`on_water` em `sitio_art.py`). A cor da grama é uma só, `SUNSET`, oliva dourado do fim da tarde: nunca voltar ao verde claro.
- **Água** igual à da prévia: cor, malha de luz (`agua_malha.png`, lida duas vezes), espuma que vai e volta, riscos de sol, ondinhas nas pedras e no barco.
- **Bichos.** `FarmActor` é um bicho com pé, sombra e desenho por vez; `FarmHen` é a galinha em peças. `FarmWild`: coelhos, esquilo, ouriço, sapo que troca de folha,
  passarinhos, gato, Feirante, burrinho. `FarmHerd`: as galinhas e vacas que a pessoa comprou (com pintinhos e bezerro a partir de dois), no lugar dos
  desenhos parados `hen_*`/`cow_*`. `FarmAir`: borboletas, abelhas, libélulas, folhas, pétalas, vaga-lumes, faíscas, corações, milho, papel picado do palco. As contas são as da prévia
  (`recantos.js`, `animais.js`, `quintal.js`, `agua.js`), na planta; `FarmLife.to_room/to_plan` traduz. Tocar num bicho faz carinho; o galinheiro e o curral abrem na construção ou na plaquinha.
- **Leve.** Com o mapa inteiro à vista o capim solto encolhe até sumir e o que é miudinho não é desenhado.

| Chrome em modo celular, sem placa de vídeo, na mesma hora | No ar (5e14fb8b) | Com o vale |
|---|---|---|
| Maior parada ao entrar | 217 ms | 217 ms |
| Quadros por segundo parado / arrastando | 14,5 / 15,6 a 16 | 13,5 / 13,8 a 15,5 |
| Mapa inteiro na tela | não existia | 8 |

**Não medido: iPhone.** Versão noite: adiada por ele (28/12). O pacote cresceu 3 MB. Scenario: 35 créditos (a primeira pintura do vale, com as árvores grandes demais, não foi usada).

Refazer: `exportar.js` → `sitio_art.py` → `sitio_vale_art.py` → `build_farm.py` → `--import`. Filme: `tests/farm_film.gd -- --cena=vale1|vale2|vale3`.
