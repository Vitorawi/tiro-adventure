# O caderno do Tiro (o Codex novo)

Pedido do Vitor em 25/12/2026: repensar o Caderninho inteiro (o almanaque, com os materiais, as estações e o resto) do
mesmo jeito que a Mochila foi repensada, com referências de bons codex, animado e fácil de usar.

**Situação:** protótipo tocável mostrado a ele em 25/12/2026, às 18:26 (São Paulo): https://claude.ai/artifact/3mkKqFTXNteF3nYWsi5cq5.
Em 25/12, às 23:20, ele respondeu: gostou muito do desenho a lápis que se completa; o livro precisava da madeira do resto do
jogo; e **prato de cozinha não entra no Caderno**, porque a lista ficaria gigante. O protótipo foi atualizado com isso em
26/12/2026 e espera o OK dele. A tela do jogo continua a antiga; o que já existe por dentro está em "No jogo".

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

Um caderno de campo de verdade, em tela cheia. **Uma regra só: o que vocês já conhecem é colorido; o que falta está a lápis.**
Nada fica escondido: tudo que existe está desenhado, dá para tocar e ver de onde vem.

Embaixo, a barra de madeira com quatro bolinhas, igual às outras telas novas: **Mundo · Tiro · Ajuda · Sair**.

1. **Abrir.** A capa vira. O que é novo desde a última vez cai na página como figurinha, ganha cor e voa para o lugar dele.
2. **Mundo.** "Estão pedindo" (até três pedidos abertos, com o rosto de quem pede) e doze lugares, cada um um desenho que
   ganha cor conforme se conhece: Horta, Receitas, Criações, Lagoa, Bancada, Natureza, Passeios, Vila, Feira, Tesouros,
   Presentes e Amigos. **Receitas é só uma porta:** abre o Livro de receitas, sem lista nem conta aqui.
3. **Página do lugar.** O desenho grande, "7 de 13", as coisas em prateleiras de madeira e UM botão laranja ("Ir para a horta"). Passar o dedo de lado vira a folha.
4. **O caminho.** Tocar numa coisa mostra a linha inteira: o que precisa (tem/precisa), onde se faz e em quanto tempo, a coisa
   grande no meio e para que serve. Tocar em qualquer vizinho leva o caminho para ele. Um botão laranja leva até lá. Ingrediente mostra só "Cozinhar" no lugar dos pratos.
5. **Tiro.** Truques (tocou, ele faz), Roupas (tocou, ele veste) e Diário.
6. **Ajuda.** Seis demonstrações com a mãozinha, em laço, e "Quero fazer!". No lugar da lista de tutoriais.

**Madeira:** capa de tábuas com dobradiças, folha com moldura e argolas, cenas em quadrinhos, nomes em plaquinhas e a prateleira da
Mochila. As peças são as do jogo (`montar.py` diz quais); só a capa e a folha são novas. Sem placa de título no alto.

Textos: nome da coisa, número e um botão. Sem parágrafo.

## Regras que não mudam

- O Caderno mostra o catálogo inteiro desde o começo (pedido antigo do Vitor), agora a lápis.
- Não dá prêmio nem trava nada; "conhecer" é só ter tido a coisa uma vez, contado pelo que o jogo já guarda.
- Entradas que outras telas usam continuam valendo: `collection:finds` abre Tesouros; `recipes` abre o Livro; `album` abre
  o Álbum; `tutorials` abre Ajuda; `missions` leva à aba Missões.

## Protótipo

`docs/plans/codex/prototipo/`: `index.html`, `estilo.css`, `app.js` e `montar.py`, que recorta a arte e escreve os dados a
partir dos JSON do jogo. Precisa de Pillow, numpy, scipy, fonttools e brotli.

```
python3 docs/plans/codex/prototipo/montar.py /tmp/caderno   # depois abra /tmp/caderno/index.html
```

Arte do Scenario em `tools/art/codex/fonte/` (WebP a 95; os PNG originais ficam em `/mnt/project-files/codex/arte/`).
