# O caderno do Tiro (o Codex novo)

Pedido do Vitor em 25/12/2026: repensar o Caderninho inteiro (o almanaque, com os materiais, as estações e o resto) do
mesmo jeito que a Mochila foi repensada, com referências de bons codex, animado e fácil de usar.

**Situação:** aprovado em 26/12/2026 e **pronto no jogo, só na branch** `claude/project-thread-9z5tum`. Publicar pede outro
OK. Protótipo que ele aprovou: https://claude.ai/artifact/3mkKqFTXNteF3nYWsi5cq5.

| Quando (São Paulo) | O que ele disse |
|---|---|
| 25/12, 23:20 | Gostou muito do desenho a lápis que se completa (fica). O livro precisava da madeira do jogo. **Prato de cozinha não entra**, porque a lista ficaria gigante |
| 26/12, 01:57 | A versão com capa de tábuas ainda não era a referência certa: quer mais amadeirado, arredondado, aconchegante, bem animado e bonito, como as telas que já estão no ar |
| 26/12, 10:15 | "Gostei do códex. Pode implementar" (a terceira versão, de 04:38) |

## O que estava ruim

- Moldura e placa de madeira, X no canto, cabeçalho grande: o espaço útil sobra no meio.
- A sexta seção e os últimos filtros ficam escondidos fora da tela; a pessoa não sabe que existem.
- Repete a Mochila (a mesma lista de coisas) e não mostra o que falta conhecer.
- Tocar numa coisa abre um cartão com a tela escurecida atrás.
- Tutoriais são uma parede de botões verdes; Missões aparece duas vezes no jogo.
- Não há descoberta: nada muda quando se conhece algo novo.

## Para que serve cada tela

| Tela | Pergunta que ela responde |
|---|---|
| Mochila | O que eu tenho na mão agora? |
| Caderno | O que existe no mundo, o que já conhecemos, de onde vem e para que serve? |
| Álbum | O que já vivemos juntos? |
| Missões | O que estão pedindo agora? |

## O que aprendemos com outros jogos

- **Pokémon Scarlet/Violet:** a coleção é uma estante bonita de folhear, não uma lista ([Destructoid](https://www.destructoid.com/how-does-the-pokedex-work-in-pokemon-scarlet-and-violet/)).
- **Pokémon Legends: Arceus:** a página nasce sem cor e se completa com o uso ([Bulbapedia](https://bulbapedia.bulbagarden.net/wiki/Research_task_(Legends:_Arceus))).
- **Animal Crossing:** a silhueta do que falta já diz onde procurar ([Nookipedia](https://nookipedia.com/wiki/Critterpedia)).
- **Zelda, Breath of the Wild:** do compêndio sai uma ação útil: ir atrás daquilo ([Zelda Dungeon](https://www.zeldadungeon.net/wiki/Hyrule_Compendium)).
- **JEI, do Minecraft:** toque no ingrediente e vá andando pela cadeia de receitas ([Modrinth](https://modrinth.com/mod/jei)).
- **Alba:** guia de campo que se preenche passeando ([Women Love Tech](https://womenlovetech.com/game-review-alba-a-wildlife-adventure)).
- **Dave the Diver:** separar por lugar, não por tipo de dado ([Dot Esports](https://dotesports.com/dave-the-diver/news/all-fish-in-dave-the-diver)).
- **Stardew Valley** é o aviso do que evitar: menus que obrigam a decorar onde está cada coisa ([fórum](https://forums.stardewvalley.net/goto/post?id=51942)).

## A ideia

Um cantinho de leitura na casa da árvore: janela, luzinhas, almofadas, a mesa de madeira e **o Tiro lendo com a pessoa, com as
patinhas em cima do livro**. **Uma regra só: o que vocês já conhecem é colorido; o que falta está a lápis.** Nada fica
escondido: tudo que existe está desenhado, dá para tocar e ver de onde vem.

Tudo cabe numa tela, sempre no mesmo lugar, e nada abre por cima:

| Lugar | O que é |
|---|---|
| Alto | O Tiro, que reage e fala num balão curto; três bilhetes no varal com o que estão pedindo e o rosto de quem pede |
| Meio | O livro redondo aberto, com duas páginas: tudo o que se toca aparece aqui |
| Embaixo | A caixa de madeira da horta e da cozinha: bolinhas dos lugares e cartões em páginas |
| Barra | **Mundo · Tiro · Ajuda · Sair**, igual às outras telas novas |

1. **Abrir.** O livro fechado sobe para a mesa, abre, e a caixa, a barra e os bilhetes chegam. O que é novo leva a **flor**
   (`Marks.novelty`, a mesma do resto do jogo); ao tocar, a tinta entra no desenho, a flor cai e a conta do lugar sobe.
2. **Mundo.** Onze lugares: Horta, Criações, Lagoa, Bancada, Natureza, Passeios, Vila, Feira, Tesouros, Presentes e Amigos. A
   cena do lugar ocupa as duas páginas e ganha cor conforme se conhece ("5 de 24"), com UM botão laranja ("Ir pescar").
3. **Uma coisa.** O cartão voa da caixa para a página, a folha vira de verdade, e a página da direita diz de onde vem, o que
   precisa (tem/precisa), para que serve e leva até lá. Tocar em qualquer desenho pequeno vai para ele. Ingrediente de prato
   mostra só "Cozinhar"; as receitas continuam no Livro de receitas.
4. **Tiro.** Truques (ele faz na página e a mãozinha mostra o gesto; os que faltam mostram quem ensina), Roupas ("Vestir": a
   roupa voa da página para o Tiro e fica nele) e Diário.
5. **Ajuda.** Seis demonstrações em laço dentro do livro e "Quero fazer!". No lugar da lista de tutoriais.

Passar o dedo no livro vira a folha acompanhando o dedo; passar na caixa troca a página de cartões. Se a tela é baixa, o livro e
os cartões encolhem juntos, e nada fica atrás da barra. Com "Menos animação" a folha troca direto e as mãozinhas ficam paradas.

**Madeira:** a caixa, a barra, as bolinhas, os cartões e o botão são as peças das telas publicadas (`montar.py` diz quais); só a
sala, o livro e o Tiro leitor são novos. Sem placa de título no alto.

Textos: nome da coisa, número e um botão. Sem parágrafo.

## Regras que não mudam

- O Caderno mostra o catálogo inteiro desde o começo (pedido antigo do Vitor), agora a lápis.
- Não dá prêmio nem trava nada; "conhecer" é só ter tido a coisa uma vez, contado pelo que o jogo já guarda.
- Entradas que outras telas usam continuam valendo na versão do jogo: `collection:finds` abre Tesouros; `recipes` abre o Livro; `album` abre
  o Álbum; `tutorials` abre Ajuda; `missions` leva à aba Missões.

## No jogo

| Peça | Arquivo |
|---|---|
| Porta (botão da home, "Ir" que levam a uma folha) | `scripts/ui/pet_notebook.gd` |
| Tela, abertura e barra de baixo | `scripts/ui/notebook/notebook_screen.gd` |
| Cantinho com os bilhetes; o Tiro lendo | `notebook_room.gd`, `notebook_reader.gd` |
| Livro que vira a folha; o que vai em cada folha | `notebook_book.gd`, `notebook_page.gd` |
| Caixa de cartões e fileira de lugares | `notebook_tray.gd`, `notebook_strip.gd`, `notebook_card.gd` |
| Demonstração das ajudas; o truque na folha | `notebook_demo.gd`, `notebook_trick.gd` |
| O que mostrar (só consulta) | `notebook_model.gd` + `data/codex.json` |
| O que já se conhece e o que já ganhou cor (save) | `scripts/state/notebook_state.gd` |
| Lápis que vira cor | `ink_pic.gd` + `assets/shaders/notebook_ink.gdshader` |
| Arte | `assets/sprites/ui/notebook/`, por `tools/caderno_art.py` |

**Mudou em relação ao protótipo:** entrou o grupo Medalhas em Tiro (o que se conta no jogo, que antes ficava em Missões do
caderninho) e a lista escrita de tutoriais virou as seis ajudas animadas.

**Coisa nova no jogo:** o arrumado é pôr o id na lista do lugar dela em `data/codex.json`. Se ninguém puser, o item entra
sozinho no lugar de onde sai; peixe, roupa e truque também entram sozinhos. Animal, amigo e pessoa precisam da lista. O
`caderno_test` acusa item sem lugar, sem desenho ou sem jeito de conseguir.

**Tamanhos (27/12/2026, pedido do Vitor com foto do iPhone).** Na folha a figura tem 92 (`NotebookPage.BIG`), sempre com folga
do lombo e do nome; cada faixa da direita tem ícone, nome e quantidade na mesma linha. O desenho de um item é o da Mochila
(`BagModel.picture`, 320 px); bichos, amigos e rostos têm o próprio, de 240 px (`tools/caderno_art.py`). Desenho com menos de
180 px estoura no iPhone, e o teste acusa. A tela é medida em 360 e ampliada a partir do canto (`_canvas`, pivô no zero). No
peito do Tiro que lê cabe uma roupa só.

**Peso:** na nuvem, sem placa de vídeo, a tela gasta 23 ms por quadro e a home 17 ms (eram 28 antes de pintar a mesa, a parede
e o lápis só onde aparecem). Falta medir no iPhone.

## Protótipo

`docs/plans/codex/prototipo/`: `index.html`, `estilo.css`, `app.js` e `montar.py`, que recorta a arte e escreve os dados a
partir dos JSON do jogo. Precisa de Pillow, numpy, scipy, fonttools e brotli.

```
python3 docs/plans/codex/prototipo/montar.py /tmp/caderno   # depois abra /tmp/caderno/index.html
```

Arte do Scenario em `tools/art/codex/fonte/` (WebP a 95; os PNG originais ficam em `/mnt/project-files/codex/arte/`).
