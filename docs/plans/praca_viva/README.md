# Praça viva: o conceito de "mapa vivo"

Pedido do Vitor (25/12/2026): repensar os mapas começando pela Praça, que ainda está em pixel.
Ele quer um mapa bem mais vivo, com animação no próprio terreno, boa resolução, geométrico, no
estilo de desenho que o jogo já usa, casado com o que fica em cima dele (as plantações da horta
ficaram bonitas, mas descasadas do mapa). Manter o que a Praça já tem e deixar espaços livres para
ela crescer depois, como no Sítio. O Sítio só vem depois de ele aprovar a Praça.

**Estado (26/12/2026): só o protótipo tocável, na QUARTA versão: um pedaço pequeno da praça feito por partes (chão pintado sozinho em alta resolução, cada coisa em pé como peça solta, nada pintado parado), esperando a opinião dele. Nada entrou no jogo.**

- Protótipo tocável (privado dele): https://claude.ai/artifact/TUeiy8K7CTMbSg4eZ7dhjp
- Vídeo e foto da versão atual: `praca_por_partes.mp4` e `praca_por_partes.jpg` (pasta do projeto, `praca/`). `praca_profissional.jpg` é da terceira versão; `praca_por_do_sol.jpg`, da segunda; `praca_viva.jpg` e `praca_viva_noite.jpg`, da primeira.
- A seção logo abaixo ("quarta versão") vale sobre tudo o que o resto deste arquivo diz de método, planta e arte.

## O que o Vitor disse da terceira versão (26/12/2026) e a quarta versão: "palco, não quadro"

"Ela não ficou tão bom não. Tem que botar o menos possível de personagem de prédio, porque se eles ficarem parados
fica muito estranho. Se tiver alguma coisa, ela tem que ser dinâmica. Não pode ser algo chumbado, que senão ficou
horrível. E a resolução também tá bem ruim. A qualidade não tá casando bem. Talvez tenha que fazer por partes, ou uma
imagem em alta resolução. Mas você tem que botar um pouco menos coisa. Por exemplo, esses cachorros não tem condição.
Eles vão ficar bloqueados lá."

O que isso ensina, para a Praça e para qualquer mapa daqui em diante:

1. **Nada vivo pintado.** Gente, cachorro e bicho desenhados na pintura ficam congelados e estragam o resto. Quem
   aparece no mapa é personagem de verdade, que anda (Tiro, Nina, amigos), ou não aparece.
2. **Pouco prédio.** Construção só a que tem função no jogo, e como peça própria. Nada de fachada de enfeite.
3. **Nitidez de verdade.** A pintura única de 3648 px, espalhada pela praça inteira, dava menos de 2 px de desenho por
   ponto do celular com a câmera perto. Agora o chão tem 4,76 px por unidade do mundo, e cada peça vem na mesma medida.
4. **Menos coisa, com mais acabamento.** Poucos elementos, todos com sombra própria, luz do mesmo sol e movimento.

**O método novo (o mesmo que o motor do jogo já usa nas salas):**

- **Chão pintado sozinho** (`arte/fonte/h_chao`, 2352 × 3520, fundo transparente): gramado, calçada de pedra com a
  estrela da rotunda, canteiros de flores, laguinho com vitórias-régias e um lote livre de terra. Sem nada em pé.
- **Tudo que fica em pé é peça solta** (`arte/fonte/i_pecas`, uma folha de 3648 × 2272): duas árvores grandes
  (sombra e ipê-amarelo), ipê-rosa, fonte, poste com cesta de flores, banco, bebedouro de pássaros e hortênsia.
  Cada peça é ordenada por Y junto com quem anda (o Tiro passa atrás e na frente) e tem a própria sombra projetada.
- **A vida é toda de coisas que se mexem:** copas e hortênsias balançando em fatias com rajadas de vento, pétalas e
  folhas caindo, flores dos canteiros ondulando, água da fonte (jatos, respingos, anéis e névoa), laguinho (faixa de
  luz, cinco carpas, anéis, duas libélulas), três pássaros que pousam no gramado, nos bancos, no bebedouro e na fonte
  e fogem do toque, oito borboletas, bandeirinhas entre os postes, sol com raios e poeira dourada, vaga-lumes e luz dos
  postes à noite, o Tiro bebê quadro a quadro passeando, sentando, farejando e latindo, e o lote livre com o
  tracejado andando e o "+" balançando. Tocar em cada coisa mostra o nome e faz ela reagir.
- A página desenha na nitidez do aparelho (até 3×), sem baixar a resolução para ganhar fluidez.

Nesta rodada foi feito **só um pedaço** (rotunda, canteiros, laguinho e um lote), como o coordenador sugeriu, para
acertar nitidez e movimento antes de fazer o resto. Gasto: 37 créditos do Scenario (18 do chão + 19 das peças);
130 no total das quatro versões.

**Como refazer a quarta versão:** fontes em `tools/art/praca_viva/arte/fonte/h_chao.webp` e `i_pecas.webp` (sem
perda), página em `previa4/src.html`, gerador `ferramentas/montar_v4.py` (recorta as peças, faz sombras e máscaras de
água, injeta as medidas e grava `previa4/index.html` + `previa4/arte/`):

```
python3 -I tools/art/praca_viva/ferramentas/montar_v4.py tools/art/praca_viva
```

Conferência: `ferramentas/ver_v4.js` (dez vistas em 390 × 844), `vivo_v4.js` (toques de verdade com a página
rodando) e `filme_v4.js` (filme de 22 s quadro a quadro), todos com Playwright sobre um servidor local na pasta
`previa4/`. A página aceita `window.__manual = true` antes de carregar (para o relógio) e expõe `window.__passo(dt)`
e `window.__praca`. Conferido só em Chrome no tamanho de celular, sem erro; **iPhone não medido**.

**Para o jogo (só depois do OK dele):** o chão vira o fundo da sala, cada peça vira objeto de `rooms/park.json` com
`pos` e `footprint` (é exatamente o formato das salas), a água e o vento viram um nó que desenha por cima e um shader
nas copas, e os lugares que a Praça já tem (portão dos Passeios, Trilha, treino da Nina, pet shop, costura, banco,
piquenique) entram como peças próprias, uma a uma, cada qual com alguma coisa que se mexe.

## O que o Vitor disse da primeira versão (26/12/2026)

"Achei a praça meio sem vida, sem detalhes. Muito verde. Eu gosto mais com mais vida, pôr do sol que tem, por exemplo, o Sítio."

A segunda versão responde a isso:

- **Luz do Sítio.** Uma paisagem pintada cobre o mundo (céu de pôr do sol, morros, a cidadezinha, campo dourado com
  flores e pedras, plantas grandes nos cantos de baixo), gerada com a cena do Sítio como referência. Como no Sítio, o
  zoom mais afastado mostra a altura inteira, então o céu aparece sempre. As peças ganham o tom dourado no preparo
  (`TARDE` em `montar_previa.py`; no jogo, um `CanvasModulate`). Sombras compridas, clarão e raios do sol, poeira
  dourada, postes já acesos.
- **Menos verde.** Gramado na cor do campo, mureta de pedra clara no lugar da cerca viva, árvores de outono e ipê
  roxo (recoloridos da árvore verde e do ipê rosa, sem custo), poucas árvores de fora, floreiras no lugar dos buxos.
- **Mais detalhe.** Florzinhas em moitas e pedrinhas na beira dos caminhos (desenhadas em código), estradinhas
  curvas que saem dos portões e somem na paisagem (a de cima vai até a cidade), laguinho com vitória-régia e taboas.
- **Mais vida.** Patos nadando (fogem do toque), pato na margem, gato dormindo no calçadão, esquilo, pipa presa
  na barreira do treino, balões, carrinho de sorvete, banca de flores, bicicleta, caixa de correio, carrinho de mão.
- Fonte do protótipo, arte e ferramentas: `tools/art/praca_viva/`.
- Branch: `claude/project-thread-sls9rw`.

## O que o Vitor disse da segunda versão (26/12/2026) e a terceira versão

"Quase lá a Praça Pôr do Sol, mas dado que a gente tá usando um Fable, tem um Scenario, a gente podia fazer ela bem
mais profissional. Tá bem pobrinha. Deixa ela bem robusta, bem divertida, bem detalhada, com vida."

O defeito da segunda versão era de método: peças soltas coladas num gramado liso sempre parecem adesivos, e a praça
ficava solta num campo vazio. **A terceira versão troca o método: a praça inteira é UMA pintura**, feita no Scenario
com a cena do Sítio como referência (mesmo traço e mesma luz), em fundo transparente, posta por cima da paisagem de
pôr do sol. É a mesma receita do Sítio (paisagem + ilha pintada). A vida vem de uma camada de código por cima.

- **A pintura** (`arte/fonte/g_praca.png`, 3648 × 2272): rotunda de pedra portuguesa com a fonte de dois andares,
  quatro bancos e lampiões; coreto com luzinhas e bandeirinhas; ipê amarelo, ipê rosa e jacarandá; fileira de três
  lojinhas (pet shop, costura, sorveteria); feirinha (banca de flores, pipoca, balões); pista de treino cercada;
  laguinho com ponte, píer e bebedouro; portão de pedra dos Passeios e portão de toras da Trilha; piquenique; dois
  lotes livres com corda e placa em branco; gente (menina lendo, sorveteiro, criança com balão, senhor dando comida
  aos pássaros) e três cachorros.
- **A vida por cima** (tudo em código, nada quadro a quadro): copas que balançam com o vento (a pintura é
  redesenhada em fatias dentro do retângulo de cada copa; a borda do retângulo fica parada, então não aparece
  emenda nem fantasma), pétalas e folhas caindo de cada árvore na cor dela, água da fonte e do laguinho (ondinhas,
  brilhos, fios, peixe que pula), pato nadando com rastro, pipoca pulando, luz dos lampiões e luzinhas do coreto
  piscando, notas de música saindo do coreto, balõezinhos de humor em cima das pessoas e dos cachorros pintados,
  passarinhos que pousam e fogem, borboletas, pipa, riscos de vento, sombra de nuvem, raios e poeira do sol, noite
  com janelas acesas e vaga-lumes. O Tiro bebê passeia por uma rede de pontos nos caminhos.
- **Toque:** cada lugar responde com o nome numa plaquinha e uma reação (fonte espirra, laguinho faz onda e o pato
  foge, coreto toca música, pipoca estoura, árvore sacode e chove pétala, lote livre brilha). O Tiro vai até onde
  se toca. Botões: Tarde/Noite, Vento, Música.
- **O que mudou de ideia:** o chão por dados com texturas repetidas (seções abaixo) deu um resultado pobre. Vale a
  pintura inteira, e o que cresce depois entra como peça nova pintada no mesmo estilo em cima dos lotes livres.
- **Medidas da pintura** (para quem for levar ao jogo): o mundo do protótipo usa `S = 0,575` por pixel da pintura,
  com a fonte em (0, 504); todas as posições (copas, lampiões, lugares de toque, lotes, pontos do caminho do Tiro,
  pousos) estão no topo de `previa/src.html`, em pixels da pintura.

## A ideia em uma frase (primeira e segunda versões)

O chão deixa de ser uma pintura única. Ele é desenhado a partir de dados, com poucas texturas que
se repetem sem emenda, e tudo o que é alto é uma peça ilustrada separada. Um único vento passa por
tudo ao mesmo tempo.

## O que isso resolve

| Problema de hoje | No mapa vivo |
|---|---|
| Fundo pintado em resolução baixa, coisas novas descasadas | Chão nítido em qualquer zoom (textura repetida) e peças no mesmo traço |
| Mapa parado | Vento em grama, árvores, flores, bandeirinhas e cata-vento; água da fonte; pássaros, borboletas, pétalas |
| Crescer o mapa pede repintar tudo | Lugar novo = uma peça + uma linha de dados; os lotes livres já existem no desenho |
| Peso | paisagem + 3 texturas de chão + 47 peças = 6,5 MB em WebP para a praça inteira (2,2 MB são o atlas do Tiro, que o jogo já tem) |

## A planta da Praça

Grade isométrica de 12 × 12 casas (casa de 84 × 42). Tudo que existe hoje continua existindo.

- **Centro:** fonte na calçada de pedras em ondas, quatro postes com bandeirinhas, canteiros de
  flores em arco, dois bancos (um é a obra do Banco da Praça).
- **Caminhos de areia em cruz**, que saem pelos portões: **Passeios** (borda de baixo, à esquerda)
  e **Trilha** do Bosque (borda de cima, à esquerda).
- **Lado direito:** pet shop com a costura ao lado.
- **Cima:** piquenique (obra) na grama.
- **Baixo, à esquerda:** treino da Nina (arco, barreira e cones num chão de areia).
- **Soltos:** bebedouro, Pipoca, cata-vento, moitas de capim, cerca viva em volta, bosque por fora.
- **Três lotes livres** marcados com tracejado e plaquinha, para o que vier depois.
- O botão **Começo | Completa** do protótipo mostra a praça antes e depois das obras: é assim que
  ela cresce junto com a história.

## O que se mexe (e quanto custa)

Tudo sai de uma função só, `vento(x, y)`: uma onda calma mais rajadas que atravessam a tela.

| Coisa | Como | Custo |
|---|---|---|
| Grama | umas 1.500 folhinhas desenhadas em código, inclinadas pelo vento | um desenho só |
| Árvores | copa entortada pelo vento (no protótipo, em fatias; no jogo, um shader de vértice) | nenhum quadro extra |
| Flores, moitas | inclinação pela base | nenhum quadro extra |
| Pétalas | caem da copa, viram tapete no chão; tocar na árvore faz chover | um desenho só |
| Fonte | água, gotas e ondas desenhadas em código; tocar espirra | um desenho só |
| Bandeirinhas e cata-vento | balançam e giram com o vento | código |
| Pássaros | pousam, bicam e fogem do toque e do Tiro (4 poses) | 4 desenhos pequenos |
| Borboletas, vaga-lumes, sombra de nuvem | código | código |
| Tiro bebê | o atlas de verdade (`tiro_bebe_quadros.png`), passeia e vai aonde se toca | já existe |
| Laguinho | água, ondas e brilhos em código; patos em duas peças que nadam em volta | um desenho só |
| Pipa, poeira dourada, raios do sol | código | código |
| Tarde e noite | escurece por multiplicação e acende os postes | extra do protótipo, o jogo não tem hoje |

Nenhuma peça tem animação quadro a quadro: o movimento vem de código. Isso mantém o peso baixo e
a troca de peça barata. O protótipo baixa a qualidade sozinho se o aparelho não acompanha.

## Arte

- Sempre no Scenario (`model_openai-gpt-image-2-5-sunburst`), com uma imagem do próprio jogo como
  referência de estilo. Gasto até aqui: **93 créditos** (27 na primeira versão, 31 na segunda, 35 na terceira).
- Três folhas em grade, em fundo liso: construções (3 × 2), árvores (3 × 2) e miudezas (4 × 4).
  Três texturas de chão vistas de cima: grama, areia e calçada de pedras.
- Segunda versão: `f_paisagem.png` (2400 × 1600, 15 créditos; referência = a cena do Sítio, para pegar a luz) e
  `d_detalhes.png` (folha 4 × 4 de carrinhos, bichos e miudezas, 16 créditos).
- Terceira versão: `g_praca.png` (a praça inteira, pedida em 3840 × 2400, fundo transparente, qualidade alta, duas
  opções por 35 créditos; a outra opção ficou só no Scenario). As folhas de peças não são mais usadas, só os
  passarinhos e o pato.
- Fontes em `tools/art/praca_viva/arte/fonte/`. São arte de **teste**: servem para julgar o
  conceito. A arte final da Praça pode aproveitar a maior parte, mas deve ser revista peça a peça.

## Como refazer o protótipo

Na pasta `tools/art/praca_viva/` (precisa de Python com Pillow e numpy):

```sh
mkdir -p arte/pecas arte/texturas previa/arte
python3 -I ferramentas/recortar.py arte/fonte arte/pecas          # folhas -> peças soltas + medidas.json
python3 -I ferramentas/texturas.py arte/fonte arte/texturas       # chãos sem emenda, em WebP
python3 -I ferramentas/montar_previa.py ../../.. .                # praça pintada, paisagem, bichos, Tiro bebê e previa/index.html
python3 -m http.server 8765 --directory previa                    # abrir http://localhost:8765
```

`previa/src.html` é a fonte da página (os dados entram no lugar de `/*DADOS*/null`). Para filmar ou
fotografar sem depender do relógio: `window.__manual = true`, depois `window.__passo(dt)` a cada
quadro; `window.__praca` expõe câmera, vento, noite, música, toque e `I(x, y)` (pixel da pintura para o mundo).
`ferramentas/ver4.js` (fotos com toques) e `ferramentas/filme.js` (filme quadro a quadro) usam Playwright e
esperam a página em `localhost:8765`; os caminhos de saída estão no topo de cada um.

## Como levar para o jogo (só depois do OK dele)

1. **Gerador** `tools/build_park.py`, no molde de `build_house.py` e `build_farm_figma.py`: uma
   tabela com a planta gera `rooms/park.json` (objetos, zonas, pontos, chão andável, lotes). Todos
   os lugares de hoje continuam com as mesmas ações: `walk`, `trail`, `training`, `petshop`,
   `sewing`, `community`/`bench`, piquenique, ponto dos amigos (`friend_1`), `npc_nina`, montinhos
   do faro. O teste é o que já existe (`park_test`, os `praca_*`) mais um de caminho como o
   `farm_walk_test`.
2. **Fundo e chão:** paisagem + praça pintada viram a cena da sala (como `figma_cena.webp` no Sítio). O que é alto
   na pintura (coreto, lojas, árvores, portões, postes, carrinhos) vira recorte com a base no chão, como os
   `figma_corte_*` do Sítio, para o Tiro passar atrás. Em cima, um nó `MapLife` desenha o que se mexe num `_draw`
   único (água, pétalas, luzes, notas, balõezinhos), como o `FarmFx` faz na horta.
3. **Vento nas copas:** cada copa é um recorte com um shader pequeno de `canvas_item` que desloca o UV com a mesma
   conta do protótipo (miolo anda, borda parada), com a rajada num parâmetro global. Vale no renderer Compatibility.
4. **Arte** em `game/assets/sprites/areas/park/viva/`, com a pasta em `ART` de
   `tools/web_lossy_imports.py` (regra do jogo: ilustração sempre comprimida).
5. **Sítio depois:** a mesma receita (gerador + chão assado + `MapLife` + shader do vento).

## Pontas soltas para decidir com o Vitor

- **Quem anda na Praça:** só o Tiro bebê tem desenho quadro a quadro fora da Casa. As outras fases
  do Tiro, a Nina e os amigos ainda são pixel no mapa e vão destoar da praça nova.
- **Dia e noite:** o jogo não tem isso nos mapas. No protótipo é só para mostrar a ideia.
- **Miniatura do mapa:** o desenho da Praça no mapa novo (`/mnt/project-files/mapa/arte/lugares_1.png`)
  precisa bater com esta praça. A fonte no centro e os ipês já seguem essa miniatura.
- **Gente e cachorros pintados:** na pintura há pessoas e cachorros parados. No jogo, decidir quais ficam (enfeite)
  e quais saem para dar lugar à Nina, aos amigos e aos visitantes de verdade.
- **Lojas novas:** sorveteria, banca de flores, pipoca, balões e coreto não existem no jogo. Podem entrar só como
  enfeite com toque, ou virar lugares de verdade depois.
- **Fluidez:** medida só em Chrome sem placa de vídeo. A pintura tem 3648 × 2272; no jogo ela entra comprimida e
  talvez menor. Falta o iPhone dele.
