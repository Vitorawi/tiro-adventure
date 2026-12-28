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

**Segunda planta (11:24).** O Vitor achou a primeira (13 quadras coladas) "amontoada" e pediu que a tela de abertura
mostre fácil "a praça e os amigos e o portão". Agora é um gramado só, com caminhos e grama vazia entre os lugares:
sete lugares e dois espaços livres.

**Tela de abertura:** fonte em cima, amigos à direita, portão embaixo, perto do polegar, e nada na frente deles. O resto
aparece arrastando para cima.

| Lugar | Abre | O que mora ali |
|---|---|---|
| Portão da rua (abertura) | 12 | Volta na praça (12), Rua das flores (13), Feirinha da Vila (18) |
| Fonte (abertura) | 12 | O centro, com a moedinha do dia (ideia). O Banco da Praça (23) fica ao lado |
| Gramado dos amigos (abertura) | 13 | Dois ou três amigos do dia; a Nina e o treino na beirada |
| Pet shop | 13 | Loja, bolsinha e costura (único prédio), lá atrás |
| Trilha do bosque | 14 | Trilha (14), Prado (Aventureiro + coragem), Clareira (Mocinho + 15 passeios) |
| Subida do mirante | 16 | Pôr do sol (16, das 17h às 21h), Mirante da Praça (17), Mirante do morro (adulto + 25 passeios) |
| Piquenique da turma | 24 | Uma toalha na grama; antes da obra é gramado |
| Dois espaços livres | quando ele quiser | Grama. Ideias: parquinho, laguinho, jardim da turma, coreto, pista |

**Mudança proposta nos passeios:** hoje os nove saem do mesmo portão e do mesmo menu; na planta cada um sai do lugar
que combina com ele (rua, bosque, mirante). Requisitos, prêmios e capítulos não mudam.

**Ordem e custo (estimativa, no Scenario):**
1. A tela de abertura (portão, fonte e gramado dos amigos): de 40 a 50 créditos.
2. Pet shop, Nina e treino: uns 30.
3. Trilha e mirante: uns 30.
4. Piquenique: uns 10. Cada espaço novo, quando ele quiser: uns 20.

Conferido em Chrome no tamanho de celular (390×844 e 360×640): toque em lugar e em placa, arrasto, pinça, troca de
ideia e os botões Primeira tela e Praça toda. Fluidez no iPhone não medida.

## Em etapas (combinado em 26/12/2026)

Cada etapa troca um bloco da maquete por arte viva, no mesmo link. Ele vê o desenho e o movimento, experimenta no
iPhone e só então começa a próxima. Em 26/12, 12:34, ele mandou seguir ("Vai mandando bala"), e as etapas 3 a 5 foram feitas em
sequência. Por enquanto sem Nina e sem amigos. Para o jogo só depois do conjunto aprovado.

1. **Ipê e chão** (feita; ele respondeu "Continua")
2. **Fonte** (feita; ele respondeu "Vai mandando bala ta ficando bom")
3. **Portão** (feita)
4. **Banco, postes, flores e a noite** (feita)
5. **Tudo junto, com o Tiro andando na tela inteira** (feita, esperando a opinião dele sobre o conjunto)

Depois, um por vez: trilha, mirante, pet shop, piquenique. Nina e amigos no fim, andando de verdade.

**Etapa 1.** 17 créditos (58 nesta conversa). Desenhos em `tools/art/praca_opus/fonte/` (`ipe_iso`, `chao_planta`, `grama`,
`matinhos`), recorte em `planta/preparar_ipe.py`, vida em `planta/pagina/ipe.js`: copa que se dobra no vento, cada cacho
preso como pêndulo, pétalas que caem, pousam e voam de novo, matinhos, sombra da copa com bolinhas de sol na pedra,
borboletas. Tocar no ipê sacode; tocar no chão chama o Tiro e levanta as pétalas. A página abre em "O ipê".

Conferido em Chrome no tamanho de celular (390×844 e 360×640), sem erro. A conta do movimento leva meio milésimo de
segundo por quadro; o desenho no iPhone não foi medido. `ver.js` agora usa sorteio fixo, para as fotos saírem iguais.

**Etapa 2.** 5 créditos (63 nesta conversa). Um desenho só de pedra, sem água (`fonte/fonte_iso.webp`), recorte e máscaras da
água em `planta/preparar_fonte.py`, vida em `planta/pagina/fonte.js`: jorro no alto, 13 fios que transbordam da taça e
balançam no vento, ondinhas onde cada fio cai, luz do sol na água, reflexo da coluna, gotas, sombra do ipê na pedra. As pétalas
que caem do ipê dentro do tanque passam a boiar. Quatro passarinhos andam na borda, bicam, cochilam, fogem do toque e do Tiro
e voltam. Tocar na água faz onda e respingo; tocar na pedra faz o jorro subir, e o Tiro vem pular perto. O passarinho reusa os
quadros da primeira prévia. A página abre em "De perto".

Conferido em Chrome no tamanho de celular (390×844, 360×780 e 360×640), sem erro. A conta do movimento, com o ipê junto, leva
0,7 milésimo de segundo por quadro; o desenho no iPhone não foi medido.

**Etapas 3 e 4.** 35 créditos (98 nesta conversa). Desenhos em `fonte/` (`portao`, `moveis`, `arvores`, `rua`), recorte num atlas
só em `planta/preparar_jardim.py`, vida em `planta/pagina/jardim.js`. O portão tem duas folhas de ferro presas por uma mola: abre
sozinho quando o Tiro chega perto e balança ao assentar. A mureta tem trepadeiras que pendem no vento, e do lado de fora passa a
rua de pedra. Bancos, quatro postes, canteiros, moitas, flores e a tigela de água são peças soltas: as plantas se dobram no vento,
tremem quando o Tiro passa e soltam pétalas ao toque. Tocar num poste anoitece a partir dele, com as lâmpadas acesas, poças de luz
no chão, mariposas e vaga-lumes. As posições ficam nas listas do começo de `jardim.js`.

**Etapa 5.** Sem crédito novo. `planta/pagina/tiro.js` usa os desenhos quadro a quadro do Tiro bebê que já estão na Casa
(`characters/iso/tiro_bebe_quadros.png`): anda em cinco vistas, vira de 15 em 15 graus, desvia de tudo por uma grade que prefere
as pedras à grama e resolve sozinho o que fazer (fareja flor, bebe na tigela, deita embaixo do ipê, espia no portão, cava, sobe no
banco, dorme à noite). A página abre em "A praça"; em "De perto" a câmera o acompanha. Os blocos só aparecem em "Praça toda".

Conferido em Chrome no tamanho de celular (390×844, 360×780 e 360×640) com toques de verdade, sem erro, e o Tiro andando sozinho
por 7 minutos simulados sem ficar preso. O desenho no iPhone não foi medido.

## A trilha e a paisagem

Pedido do Vitor (26/12/2026, 13:21): "Isso faça a trilha q eh algo q libera antes mesmo e pensa um fundo bem bonito e que vê uma
sensação de grandeza sabe e case onde o mapa está".

**Paisagem.** Uma pintura só (`fonte/paisagem.webp`) preparada por `planta/preparar_paisagem.py` e desenhada por
`planta/pagina/paisagem.js`. Segue o vale do mapa do jogo: a vila com a torre do relógio e a cachoeira atrás, o rio do lado direito,
a Casa embaixo à esquerda, montanhas e o sol se pondo no alto. Um mapa de máscaras diz onde há água, céu e mata, e o shader faz o
rio e a cachoeira correrem, as nuvens passarem, as copas balançarem e a noite chegar, com lua, estrelas e janelas acesas. A pintura
não tem gente nem bicho. Paisagem e peças da trilha custaram 12 créditos (110 nesta conversa). Ela é mais macia que as peças da praça de propósito, porque está longe.

**Trilha.** Peças em `fonte/trilha.webp` (recorte em `preparar_jardim.py`), lugar e vida em `planta/pagina/trilha.js`: estrada de
terra, arco de galhos com dois lampiões e a patinha, toco com lampião, placa, tronco caído, samambaias, cogumelos, raios de sol,
borboletas e folhas douradas. O arco é desenhado em duas metades, para o Tiro passar por dentro. Tocar num lampião anoitece. O
passeio do Tiro (`tiro.js`) ganhou a estrada e ideias novas na trilha.

Conferido em Chrome no tamanho de celular (390×844 e 360×640): toque real no lampião, os quatro cantos da vista arrastando com o
dedo e o Tiro andando sozinho por 400 segundos simulados, sem erro. O desenho no iPhone não foi medido, e a página ficou 2,3 MB
mais pesada.

## A fonte que abre de perto, os lugares óbvios e o fundo nítido

Pedido do Vitor (26/12/2026, 14:19): "ao clicar na fonte, meio que a imagem ia para aquela outra animação que você tinha feito [...]
reaproveitando tudo, sem refazer nada"; "tem que ficar mais claro onde é a entrada da natureza, o portão, que essas coisas são
clicáveis [...] não quero mexer na arte"; "o fundo lá atrás, só achei que ficou meio embaçado [...] botar um pouquinho de movimento".

**Fonte de perto.** Tocar na fonte leva a câmera até ela, um clarão dourado com pétalas passa e a primeira prévia aparece no lugar,
com as duas fontes no mesmo ponto da tela. Nada foi redesenhado: `planta/montar_fonte.py` copia `previa/` para dentro da página (as
cópias ficam fora do git; rode-o depois de baixar o projeto ou de mudar a prévia). `planta/pagina/perto.js` conduz a ida e a volta. A
arte de perto só carrega depois que a praça já abriu, e a noite passa de uma para a outra.

**Lugares óbvios.** `planta/pagina/chamas.js`: balãozinho com pulinhos em cima da fonte, do portão ("Passear") e da trilha, e uma luz
dourada que abre no chão. Fora da tela, o balão vira uma seta na beirada, só quando o lugar está perto. O desenho não mudou.

**Fundo.** A metade de cima da pintura foi aumentada duas vezes (`fonte/paisagem_alto.webp`, SeedVR2 no Scenario, 3 créditos; 113
nesta conversa) e entra como imagem própria. `preparar_paisagem.py` calcula também o céu sem nuvens: a pintura menos esse céu dá só as
nuvens, que agora passam andando em duas alturas enquanto o sol e a serra ficam. O vento atravessa a mata em ondas, a neblina e as
sombras das nuvens andam mais, e os raios do sol giram devagar.

Conferido em Chrome em 390×844 e 360×640, com toques de verdade nos três balões e em Voltar, de dia e de noite, sem erro. O iPhone
não foi medido. A página ficou 1,2 MB mais pesada na abertura; a fonte de perto são mais 5 MB, baixados depois.

**Rio livre do lado direito.** O Vitor achou "quase perfeito", menos um pedaço da rua que atravessava o rio. Agora `ipe.js` guarda a
margem do rio pintado (`MARGEM`, em unidades da tela): a rua, a grama e os matinhos param nela, com a beirada irregular. Se a pintura
da paisagem mudar, a `MARGEM` precisa mudar junto.

## Leve, antes de entrar no jogo

Pedido do Vitor (26/12/2026, 15:06): "Gostei bastante antes de implementar garante q esta bem otimizado para não travar nem nada não
precisa melhorar a arte de nenhum personagem ainda". Nenhum desenho mudou; mudou a hora em que cada conta é feita.

- **`planta/pagina/leve.js`.** Três contas que se repetiam em cada ponto da tela agora ficam prontas em folhas na placa de vídeo: a
  sombra da copa do ipê (refeita quadro sim, quadro não), a sombra do que fica parado (refeita só quando o portão ou um lugar se mexe)
  e as manchas da grama (feitas uma vez).
- **Nada desenhado à toa.** A pintura escondida embaixo do gramado e os pedaços da rua que ninguém vê saíram da conta. O mapa de
  sombras ficou com um terço dos pontos, só em volta do que faz sombra.
- **Tudo pronto antes de abrir.** Imagens e shaders sobem com a tela de espera ainda à vista; o tempo de abertura não aumentou.
- **Fonte de perto.** `montar_fonte.py` agora abre as imagens fora da linha do jogo e sobe uma por quadro.
- **Aparelho apertado.** `Ritmo` baixa um pouco a nitidez se a tela não acompanha, e volta atrás se isso não adiantar.

| Medida (Chrome sem placa de vídeo; vale a comparação) | Antes | Agora |
|---|---|---|
| Pintar um quadro, visão de abertura | 628 ms | 240 ms |
| Pintar um quadro, mapa todo | 434 ms | 243 ms |
| Conta do jogo por quadro | 0,7 ms | 0,7 ms |
| Maior parada ao entrar na fonte, processador 4× mais lento | 3,8 s | 0,35 s |
| Abertura, processador 4× mais lento | 8,5 s | 8,5 s |

Memória igual depois de 4.000 quadros. Fotos de antes e depois comparadas ponto a ponto: só pétalas, água, folhas e balões, que se
mexem, saem diferentes. **Falta o iPhone de verdade:** aqui não há placa de vídeo, então os números servem só para comparar.

**No jogo (Godot).** As mesmas regras: chão e sombras paradas em imagem pronta, poucas camadas vivas (copa, água, pétalas, nuvens), a
sombra da copa numa folha pequena, a fonte de perto carregada sob demanda (`data/packs.json`) e a sala parada quando está escondida.
Medir na versão Web exportada antes de mostrar.

## No jogo (26/12/2026, publicada com o OK do Vitor às 17:02)

Pedido do Vitor (15:27): "Pode colocar a praça com esses cuidados aí no jogo."

- **De onde sai.** `tools/praca_art.py` recorta a arte da prévia para `game/assets/sprites/areas/park/praca/` (o que se vê) e `praca_dados/`
  (máscaras). `tools/build_park.py` grava `rooms/park.json` (chão, lugares, objetos) e `data/park_life.json` (peças vivas). Mudou a planta
  ou um desenho: rode os dois, depois `--import`.
- **Quem faz o quê** (`game/scripts/world/park/`): `ParkLife` monta e dá o compasso; `ParkWind` vento e rajadas; `ParkIpe`, `ParkPetals`,
  `ParkFountain`, `ParkGate`, `ParkPiece` (plantas, bancos e postes), `ParkValley` (paisagem, rio, nuvens, fumaça, revoada, matinhos),
  `PlaceMark` (plaquinhas dos lugares, as mesmas do Sítio, em `scripts/world/`), `WorldWarm` (preparo antes de entrar, o mesmo do Sítio). Os shaders são `park_*`.
- **O que continua igual.** Passeios, trilha, treino, amigos, banco, piquenique, pet shop, costura, faro e história: mesmas ações, só em
  lugares novos. A Nina e os amigos seguem com os desenhos de antes, como ele pediu.
- **Fonte.** Tocar nela (ou no balão Fonte) faz o jato subir, a câmera chega perto e a cena aprovada da primeira prévia aparece por cima
  do jogo, com a placa Voltar. Ver "A fonte de perto" abaixo.
- **Peso.** O pacote principal cresceu 4,4 MB (89,6 para 93,9 MB).

Medido na versão Web em modo celular (390×844, Chrome sem placa de vídeo; serve só para comparar):

| Medida | Praça antiga | Nova, primeira versão | Nova, agora | Sítio |
|---|---|---|---|---|
| Maior parada ao entrar pelo mapa | 433 ms | 1.883 ms | 433 a 609 ms | 700 a 800 ms |
| Quadros por segundo parado na sala | 33 | 17 | 17 a 18 | 18 |

O que baixou a parada: um segundo dela era o navegador montando os efeitos no primeiro uso. O `WorldWarm` (antes `ParkWarm`) desenha cada efeito e cada
imagem do tamanho de um ponto, atrás da sala em que a pessoa está, um a cada 0,12 s, depois de a aba Mapa abrir. Quem entra direto por
"Ir", sem ter passado pela aba Mapa, ainda pega a pausa inteira, atrás das nuvens da viagem. **Não medido: iPhone.**

### Ajustes depois de o Vitor ver no iPhone (26/12/2026, publicados com o OK do Vitor às 20:11)

- **Fundo travado.** O arrasto para na borda do desenho: não aparece mais nada além dele, nem no esticado do fim do gesto.
- **Mais leve.** Vale, nuvens e fonte com menos camadas transparentes por cima umas das outras, e a grama lisa de trás não é mais desenhada.
  Saiu também a linha escura fina nas montanhas, perto do sol.
- **Entrada.** Os efeitos são montados ainda na tela do Tiro, a sala é montada enquanto o Tirinho corre no mapa e a corrida ficou mais curta.
  Maior parada na Web sem placa de vídeo: de 2,3 a 2,5 s para 0,64 a 0,76 s abrindo o jogo e indo direto.
  A folha `vivo.png`, a maior, é preparada primeiro: por último, a sala esperava por ela e a parada voltava a 1,1 s.

### Tamanho de quem anda (27/12/2026, publicada a pedido do Vitor)

Pedido dele: o Tiro e a Nina estavam quase do tamanho do poste. Em `tools/build_park.py`, `dog_scale` 1,35 virou 0,92 e `sprite_scale` 0,82 virou
0,95: uma pessoa fica com uns 3/4 do poste e o Tiro com menos da metade. A altura dos bonecos ilustrados agora acompanha o `dog_scale` da sala
(`RoomView.HOME_SCALE` = 1,35, o da Casa, que não mudou). Balões e "!" continuam do mesmo tamanho, por causa do dedo.

### A fonte de perto

- **É a mesma cena**, sem refazer nada: `tools/art/praca_opus/previa/cena.js`. `python3 tools/fonte_de_perto.py` a leva para
  `game/web/fonte/` (desenhos separados, folha do Tiro só com os quadros usados e a 3/4 do tamanho, placa Voltar). Mudou a prévia: rode de novo.
- **Página própria.** `game/web/fonte.js` abre a cena num quadro (`iframe`) por cima do jogo; ao fechar o quadro sai inteiro, com a memória
  dele. `tools/package_web_loading.py` põe os arquivos em `art/fonte/` com o hash no nome e na lista do que funciona sem rede.
- **No jogo.** `FountainCloseUp` (`scripts/world/park/fountain_close_up.gd`): cinco segundos depois de entrar na Praça os 3,3 MB são guardados no
  aparelho; com a cena aberta o jogo atrás para de desenhar. Não abriu em 15 s, sem rede ou sem WebGL 2: a câmera volta e fica o jato de sempre.
  Depois de 2,5 s de espera um toque desiste. Fora da Web (testes, computador) ela não existe.
- **Memória (27/12/2026, publicada a pedido do Vitor).** O jogo às vezes fechava no iPhone dele ao abrir a fonte. Na Web em modo celular, cada visita
  deixava memória para trás: 200 MB em três visitas. Agora a cena só carrega depois que a câmera chega, abre um desenho por vez e solta cada um
  na hora (`createImageBitmap` + `close()`; com `<img>` sobravam 55 MB por visita), e ao fechar `PRACA.acaba()` devolve tudo à placa de vídeo.
  Desenhos menores (`ESCALAS` em `tools/fonte_de_perto.py`). Pico: de 1702 para uns 1400 MB; depois de fechar volta ao que a Praça gastava.
  O iPhone dele não foi medido.
- O Tiro da cena é o filhote da prévia, em qualquer fase. Desenho por fase fica para quando ele pedir arte de personagem.
