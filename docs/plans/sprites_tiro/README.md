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

## Receita das folhas (desenhos refeitos em 02/01/2027)

Regra do Vitor: "só a pose em si, porém tem que ser o Tiro da referência sempre". O desenho antigo nunca é referência de aparência.

- Scenario, modelo `model_openai-gpt-image-2-5-sunburst`, 2304×1536, qualidade média, fundo transparente (5 a 6 CU por folha). Três imagens:
  1. a home com a opção escolhida (`asset_Xpt5dS21BmxkoLA3N5NXawki`) e 2. a prova aprovada (`asset_4ZCFaLHxDa83xSVDTeCRtKXq`), as únicas
  que mandam na aparência; 3. um guia cinza e borrado, só para pose, direção, posição e altura.
- Pedir: filhote terrier peludo, costas pretas, cara, peito e patas dourados, tufo no alto, sem chapéu, lenço ou coleira, grade 4×2.
- Sem o borrão, o modelo copia a cara do desenho antigo.
- Pontos de boca, chapéu e bandana postos à mão: `tools/art/tiro/jogo/pontos_pose.json`; pé, rabo e lábio do cozinheiro e da pesca em
  `pontos_extra.json`. Folha refeita muda a posição: confira com `python3 tools/tiro_jogo_art.py --folha <pasta>`.

## Movimento é sempre quadro desenhado (regra do Vitor, 02/01/2027)

"Em nenhum momento ficar distorcendo imagem para parecer movimento, tem que animar a sprite de verdade com Scenario."

- **Proibido no cachorro:** esticar, achatar, entortar, inclinar ou "respirar" mudando a escala do desenho; malha que dobra a imagem.
- **Pode:** trocar de desenho, e mover o desenho inteiro de lugar (pulo, andar, entrar por trás da mesa).
- Parado é um desenho só, com as patas pregadas. O que se mexe (rabo, olhos) vem de quadros com corpo e patas idênticos.
  Nunca passar em laço poses desenhadas à parte: ele "samba".
- Receita: folha `tail.webp` (8 posições do rabo) e `blink.webp` (olhos fechados) em `tools/art/tiro/jogo/fonte/`, pedidas ao Scenario com
  a pose pronta como referência. `python3 tools/tiro_movimento_art.py` (depois do `tiro_jogo_art.py`) cola só o rabo ou os olhos novos no
  desenho de sempre e grava `lake_tail_0..7` e `<pose>_blink`.
- Saiu a deformação da lagoa (rabo torcido, corpo esticando na briga), do cozinheiro (malha), do treino e do show, da Bolinha, da Chuva,
  do Pega no ar, dos menus de brincar, Caderno, Mochila, loja de roupa, caminho do quintal, crescer, chegada, almoço da turma e do bebê no mapa.
- Ainda deformam, todos de Dentinhos em diante ou que não são o Tiro bebê: o agachar do passeio de coleira (`leash_walk.gd`, falta o desenho),
  `iso_figure.gd`, `iso_friend.gd`, `iso_person.gd`, quem vende ou ajuda nas bancas (`stage_scene.gd`, `box_board.gd`) e os brinquedos da
  Bolinha (ursinho, patinho).

## Figura de cada truque

`DogArt.trick_icon("sit")` é a figura usada em pedidos, prêmios, Caderno e crescer (cena `icon` do `dog_scenes.json`). Nas tabelas:
`"@trick:sit"` (`quest_art.json`) e `"trick:sit"` (`codex.json`). Os `ui/trick/menu_<truque>.png` não existem mais. Só o aviso
"Truque novo: Rola!" é um arquivo (`missions/open_rola.png`), feito da mesma pose por `tools/missoes_art.py`.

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

## Mapa completo: todo lugar com o Tiro até Dentinhos (02/01/2027)

"Ficha" = muda sozinho com a fase ou com outro cachorro, porque o caminho vem de `data/dogs.json` pelo `DogArt`. Lugar novo entra nesta tabela.

| Onde aparece | De onde vem | Situação |
|---|---|---|
| Home, chegada, comer, banho, dormir | ficha `home` (clipes); peças da caixinha em `home.pictures.arrival_*` | certo |
| Rostinho do alto, avatares, falas, balões | ficha `home` (cabeça) | certo |
| Crescimento e cerimônia | ficha `home.growth` + poses do conjunto | certo |
| Caderno: o Tiro que lê (8 poses) | ficha `home.reader` | refeito em 02/01/2027 (`tools/caderno_art.py`) |
| Caderno: aba Tiro, disco Truques, "Serve" | ficha `home.pictures.face` | ligado em 02/01/2027 |
| Carinhas de gosto (cozinha, roda da comida, Livro, Caderno) | ficha `home.pictures.taste_*` | ligado em 02/01/2027; o coração da favorita vale para todos |
| Quintal, truques, pesca, cozinha, menus de brincar | ficha `game` (poses por jogo em `dog_scenes.json`) | certo |
| Cozinha: habilidade "Faro de cozinha" | `ui/kitchen/skill_sniff.png` | refeito em 02/01/2027; figura fixa |
| Tirinho do Mapa, da trilha das Missões e do caminho do quintal | ficha `map` (`DogArt.mini`) | refeito em 02/01/2027: eram dois jogos de desenhos, agora é um só, tirado do atlas do mapa |
| Casa, Sítio e Praça | ficha `map` (atlas `tiro_bebe_quadros.png`) | certo |

**Pinturas inteiras (não trocam pela ficha; outro cachorro pede pintura nova):** fotos do Álbum; cenas do Caderno `scene_amigos`, `scene_passeios`, `scene_tesouros`; cartões `ui/yard/menu_*`; `ui/missions/open_rola.png`; abertura do jogo (`web/loading/`) e ícone do app. Ainda com o traço antigo no Álbum: `p_ball_king`, `s_golden_fish`, `f_dig`, `a_legend_barriguda`, `a_legend_relampago`, `a_legend_vovo`.

**Depois de Dentinhos, ainda com o desenho antigo:** passeio de coleira (`ui/leash/`), a fonte de perto (`web/fonte/tiro.webp`), rostinhos e corpos das fases seguintes.

O leitor do Caderno: as oito poses são encaixadas pelas patas (`PATAS` em `tools/caderno_art.py`), e as roupas se ajustam em `NotebookReader.WEAR`.

## Corrida de costas do quintal: como repetir em outra fase (02/01/2027)

O Tiro da corrida (`gallop_0..16`, 17 quadros) é um clipe desenhado, não poses soltas. Custo por fase: 16 créditos se a pose de costas já existe.

1. **Imagem inicial:** o Tiro daquela fase de costas, correndo, inteiro, sobre verde liso (a do bebê: `asset_51JYNCkuWmZxPJWeP4ziYpxT`).
   A aparência vem da home (preto com fogo, duas marcas no bumbum, rabo de ponta clara). Se não existir, peça ao
   `model_openai-gpt-image-2-5-sunburst` (15 créditos) com o desenho da home como referência.
2. **Vídeo:** `model_minimax-h3-fast`, 4 s, `480P`, a mesma imagem em `firstFrameImage` e `lastFrameImage` (16 créditos). Peça: galope visto
   exatamente de trás, no mesmo lugar, câmera parada, mesmo tamanho, orelhas e rabo balançando, sem virar a cabeça, fundo verde liso sem sombra.
3. **Escolher o ciclo:** o trecho em que o último quadro emenda no primeiro. No bebê, 17 quadros a partir do 14.
4. **Cortar:** `python3 tools/tiro_clipe_verde.py <video> gallop 14 17 0.627 240 420` (primeiro quadro, quantos, tamanho, meio e chão em px do
   vídeo) e depois `python3 tools/tiro_jogo_art.py`. O vídeo fica em `tools/art/tiro/jogo/fonte/clipes/`, então dá para refazer sem gastar.
5. **Ligar:** em `dog_scenes.json`, cena `run`: `"back_%d": ["gallop_%d", 17, "back_%d", 8, 2]` = usa o clipe de 17; o corpo que não tem
   o clipe cai nas 8 poses, cada uma por 2 quadros. Nenhum código muda.
6. **Importar** com mipmaps e conferir: `dog_art_test`, `yard_run_ui_test` e o filme `tests/yard_run_shots.gd`.

Abaixar é a pose dele deitando no chão (`run2_duck_*`), sem achatar. Quem avisa que é para abaixar é o obstáculo: faixa baixa e seta amarela para baixo.
