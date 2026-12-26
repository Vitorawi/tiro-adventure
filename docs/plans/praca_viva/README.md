# Praça viva: o conceito de "mapa vivo"

Pedido do Vitor (25/12/2026): repensar os mapas começando pela Praça, que ainda está em pixel.
Ele quer um mapa bem mais vivo, com animação no próprio terreno, boa resolução, geométrico, no
estilo de desenho que o jogo já usa, casado com o que fica em cima dele (as plantações da horta
ficaram bonitas, mas descasadas do mapa). Manter o que a Praça já tem e deixar espaços livres para
ela crescer depois, como no Sítio. O Sítio só vem depois de ele aprovar a Praça.

**Estado (26/12/2026): só o protótipo tocável, na segunda versão, esperando a opinião dele. Nada entrou no jogo.**

- Protótipo tocável (privado dele): https://claude.ai/artifact/TUeiy8K7CTMbSg4eZ7dhjp
- Fotos: `praca_por_do_sol.jpg` (versão atual). `praca_viva.jpg` e `praca_viva_noite.jpg` são da primeira versão.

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

## A ideia em uma frase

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
  referência de estilo. Gasto até aqui: **58 créditos** (27 na primeira versão, 31 na segunda).
- Três folhas em grade, em fundo liso: construções (3 × 2), árvores (3 × 2) e miudezas (4 × 4).
  Três texturas de chão vistas de cima: grama, areia e calçada de pedras.
- Segunda versão: `f_paisagem.png` (2400 × 1600, 15 créditos; referência = a cena do Sítio, para pegar a luz) e
  `d_detalhes.png` (folha 4 × 4 de carrinhos, bichos e miudezas, 16 créditos).
- Fontes em `tools/art/praca_viva/arte/fonte/`. São arte de **teste**: servem para julgar o
  conceito. A arte final da Praça pode aproveitar a maior parte, mas deve ser revista peça a peça.

## Como refazer o protótipo

Na pasta `tools/art/praca_viva/` (precisa de Python com Pillow e numpy):

```sh
mkdir -p arte/pecas arte/texturas previa/arte
python3 -I ferramentas/recortar.py arte/fonte arte/pecas          # folhas -> peças soltas + medidas.json
python3 -I ferramentas/texturas.py arte/fonte arte/texturas       # chãos sem emenda, em WebP
python3 -I ferramentas/montar_previa.py ../../.. .                # peças na luz da tarde, paisagem, Tiro bebê e previa/index.html
python3 -m http.server 8765 --directory previa                    # abrir http://localhost:8765
```

`previa/src.html` é a fonte da página (os dados entram no lugar de `/*DADOS*/null`). Para filmar ou
fotografar sem depender do relógio: `window.__manual = true`, depois `window.__passo(dt)` a cada
quadro; `window.__praca` expõe câmera, vento, noite, fase e toque.

## Como levar para o jogo (só depois do OK dele)

1. **Gerador** `tools/build_park.py`, no molde de `build_house.py` e `build_farm_figma.py`: uma
   tabela com a planta gera `rooms/park.json` (objetos, zonas, pontos, chão andável, lotes). Todos
   os lugares de hoje continuam com as mesmas ações: `walk`, `trail`, `training`, `petshop`,
   `sewing`, `community`/`bench`, piquenique, ponto dos amigos (`friend_1`), `npc_nina`, montinhos
   do faro. O teste é o que já existe (`park_test`, os `praca_*`) mais um de caminho como o
   `farm_walk_test`.
2. **Fundo e chão:** a paisagem pintada entra como o fundo da sala (como `figma_cena.webp` no Sítio). O gerador assa o chão parado (grama, caminhos, calçada, canteiros) numa textura só,
   no dobro da resolução. Em cima dele, um nó `MapLife` desenha o que se mexe num `_draw` único
   (grama, pétalas, água), como o `FarmFx` faz na horta.
3. **Vento nas peças:** um shader pequeno de `canvas_item` que entorta o vértice pela altura
   (`sway.gdshader`), com a rajada num parâmetro global. Vale no renderer Compatibility.
4. **Arte** em `game/assets/sprites/areas/park/viva/`, com a pasta em `ART` de
   `tools/web_lossy_imports.py` (regra do jogo: ilustração sempre comprimida).
5. **Sítio depois:** a mesma receita (gerador + chão assado + `MapLife` + shader do vento).

## Pontas soltas para decidir com o Vitor

- **Quem anda na Praça:** só o Tiro bebê tem desenho quadro a quadro fora da Casa. As outras fases
  do Tiro, a Nina e os amigos ainda são pixel no mapa e vão destoar da praça nova.
- **Dia e noite:** o jogo não tem isso nos mapas. No protótipo é só para mostrar a ideia.
- **Miniatura do mapa:** o desenho da Praça no mapa novo (`/mnt/project-files/mapa/arte/lugares_1.png`)
  precisa bater com esta praça. A fonte no centro e os ipês já seguem essa miniatura.
- **Fluidez:** medida só em Chrome sem placa de vídeo. Falta o iPhone dele.
