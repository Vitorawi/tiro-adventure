# O caderno do Tiro (o Codex novo)

Pedido do Vitor em 25/12/2026: repensar o Caderninho inteiro (o almanaque, com os materiais, as estações e o resto) do
mesmo jeito que a Mochila foi repensada, com referências de bons codex, animado e fácil de usar.

**Situação:** é um **protótipo**; a tela do jogo continua a antiga. Endereço: https://claude.ai/artifact/3mkKqFTXNteF3nYWsi5cq5.
Só vai para o jogo depois do OK dele, e publicar o jogo pede outro OK.

| Quando (São Paulo) | O que ele disse |
|---|---|
| 25/12, 23:20 | Gostou muito do desenho a lápis que se completa (fica). O livro precisava da madeira do jogo. **Prato de cozinha não entra**, porque a lista ficaria gigante |
| 26/12, 01:57 | A versão com capa de tábuas ainda não era a referência certa: quer mais amadeirado, arredondado, aconchegante, bem animado e bonito, como as telas que já estão no ar |

A terceira versão, de 26/12 às 04:38, responde ao segundo recado e espera a opinião dele.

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

## Protótipo

`docs/plans/codex/prototipo/`: `index.html`, `estilo.css`, `app.js` e `montar.py`, que recorta a arte e escreve os dados a
partir dos JSON do jogo. Precisa de Pillow, numpy, scipy, fonttools e brotli.

```
python3 docs/plans/codex/prototipo/montar.py /tmp/caderno   # depois abra /tmp/caderno/index.html
```

Arte do Scenario em `tools/art/codex/fonte/` (WebP a 95; os PNG originais ficam em `/mnt/project-files/codex/arte/`).
