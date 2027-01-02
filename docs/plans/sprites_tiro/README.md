# Sprites do Tiro: um lugar só, três estilos

Pedido do Vitor (01/01/2027): tudo do cachorro separado e fácil de trocar, porque um dia haverá outros cachorros (a pessoa manda a
foto). Isso é futuro: aqui só a estrutura. Ele escolheu para os joguinhos o estilo "1. Bem perto da home".

## Os três estilos

| Estilo | Para quê | Onde mora (bebê) |
|---|---|---|
| `home` | principal, detalhado: home, rostinho, retratos, leitor do Caderno | `assets/sprites/dogs/tiro/puppy/home/` |
| `game` | joguinhos, cozinha, lagoa, cartões de brincar e truques, Caderno, Mochila | `assets/sprites/dogs/tiro/puppy/game/` (151 poses) |
| `map` | o pequeno que anda nos mapas | `assets/sprites/dogs/tiro/puppy/map/` |

## Os arquivos que mandam

- `game/data/dogs.json`: a ficha do cachorro. `active` diz qual está no jogo; `phases` diz qual corpo cada fase usa em cada estilo;
  `bodies` diz onde está cada desenho. É o único lugar com caminhos.
- `game/data/dog_scenes.json`: qual pose cada joguinho usa e o tamanho dele ali. Vale para qualquer cachorro.
- `game/data/dog_tiro_puppy.json`: tamanho e pontos (pé, pescoço, cabeça) de cada pose. GERADO por `tools/tiro_jogo_art.py`.

No código, só `DogArt` (`scripts/ui/dog_art.gd`) lê esses arquivos. Quem desenha usa `DogPoses.new("<cena>")`
(`scripts/ui/dog_poses.gd`), que troca sozinho quando a fase muda. **Nunca escreva o caminho de um desenho do Tiro em outro lugar**,
nem crie um desenho dele só para uma tela: use uma pose que já existe ou acrescente uma ao conjunto.

## Como fazer

- **Trocar um desenho dos joguinhos:** troque a folha em `tools/art/tiro/jogo/fonte/`, rode `python3 tools/tiro_jogo_art.py` e o
  `--import`. Muda em todas as telas juntas.
- **Pose nova:** ponha na folha, dê o nome em `tools/tiro_jogo_art.py` e use em `dog_scenes.json`.
- **Outra fase com desenho próprio (Dentinhos em diante):** faça o conjunto com os mesmos nomes de pose, ligue em
  `bodies.<corpo>.game` e mude `phases.<fase>.game`. Nenhum joguinho muda.
- **Outro cachorro:** uma entrada nova em `dogs`, com as mesmas chaves, e `active`.
- `DogArt.problems()` (testes `dog_art_test` e `content_test`) acusa pose ou arquivo que falta.

## O que ainda falta

- De Dentinhos em diante os joguinhos ainda mostram o bebê (`game: "puppy"`), como já era.
- O passeio de coleira (depois do Dentinhos) usa os desenhos antigos; só o endereço já está na ficha (`walk`).
- As ilustrações de cena do Álbum, da história e das ajudas são pinturas inteiras com o Tiro dentro; não trocam pela ficha.

## Animar de verdade (clipes, 02/01/2027)

Poses desenhadas uma a uma não viram movimento: em laço o cachorro "samba". Distorcer a imagem também não vale (recusado).
Para um movimento novo: vídeo curto no Scenario a partir do desenho sentado do conjunto (primeiro e último quadro iguais, câmera
parada, fundo liso), escolher os quadros bons, tirar o fundo e guardar a tira em `tools/art/tiro/jogo/fonte/clipes/<clipe>.webp`
com a ficha em `clipes.json`. `tools/tiro_jogo_art.py` (`clips`) recorta todos na mesma caixa, então as patas não andam.
Prontos no Filhotinho: `wag`, `look`, `bliss`, `hop`, `sitdown`. Nos `.import` novos: com perda 0,8 e mipmaps ligados.
