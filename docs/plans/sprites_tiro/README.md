# Sprites do Tiro: um lugar só, três estilos

Pedido do Vitor (01/01/2027): tudo do cachorro separado e fácil de trocar, porque um dia haverá outros cachorros (a pessoa manda a
foto). Isso é futuro: aqui só a estrutura. Ele escolheu para os joguinhos o estilo "1. Bem perto da home".

**Três textos, um para cada coisa:**
- este README: como está organizado, as regras e onde o Tiro aparece;
- [FASE_NOVA.md](FASE_NOVA.md): o passo a passo para desenhar e ligar uma fase nova;
- [PROMPTS.md](PROMPTS.md): os pedidos ao Scenario que deram certo, com modelo e preço.

## Os três estilos

| Estilo | Para quê | Onde mora (bebê; o Dentinhos é igual, em `dogs/tiro/dentinhos/`) |
|---|---|---|
| `home` | principal, detalhado: home, rostinho, retratos, leitor do Caderno | `assets/sprites/dogs/tiro/puppy/home/` |
| `game` | joguinhos, cozinha, lagoa, cartões de brincar e truques, Caderno, Mochila | `assets/sprites/dogs/tiro/puppy/game/` (151 poses) |
| `map` | o pequeno que anda nos mapas | `assets/sprites/dogs/tiro/puppy/map/` |

### Qual desenho cada fase usa hoje

| Fase | Home | Joguinhos, cozinha, pesca, truques | Mapa |
|---|---|---|---|
| Recém-chegado e Filhotinho | bebê | bebê | bebê |
| Dentinhos | Dentinhos novo (e as roupas) | Dentinhos novo | bebê (mesma cara; um pouco maior) |
| Aventureiro | jovem antigo, em pixel | bebê | jovem antigo |
| Mocinho e Adulto | adulto antigo, em pixel | bebê | antigos |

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
- **Outra fase com desenho próprio:** [FASE_NOVA.md](FASE_NOVA.md). Nenhum joguinho muda.
- **Rostinho numa tela:** `DogArt.head()` (só a cabeça) ou `DogArt.front()` (corpo inteiro, de frente), sempre da fase de agora.
- **Outro cachorro:** uma entrada nova em `dogs`, com as mesmas chaves, e `active`.
- `DogArt.problems()` (testes `dog_art_test` e `content_test`) acusa pose ou arquivo que falta.

## Folhas do bebê (refeitas em 02/01/2027)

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
- Ainda deformam, todos de Dentinhos em diante ou que não são o Tiro bebê: o agachar do passeio de coleira nas fases sem passeio próprio (`leash_walk.gd`),
  `iso_figure.gd`, `iso_friend.gd`, `iso_person.gd`, quem vende ou ajuda nas bancas (`stage_scene.gd`, `box_board.gd`) e os brinquedos da
  Bolinha (ursinho, patinho).

## Figura de cada truque

`DogArt.trick_icon("sit")` é a figura usada em pedidos, prêmios, Caderno e crescer (cena `icon` do `dog_scenes.json`). Nas tabelas:
`"@trick:sit"` (`quest_art.json`) e `"trick:sit"` (`codex.json`). Os `ui/trick/menu_<truque>.png` não existem mais. Só o aviso
"Truque novo: Rola!" é um arquivo (`missions/open_rola.png`), feito da mesma pose por `tools/tiro_soltas_art.py`.

## O que ainda falta

- De Aventureiro em diante os joguinhos ainda mostram o bebê (`game: "puppy"`); o Dentinhos já tem o dele (abaixo).
- O passeio de coleira do Dentinhos é dele (`dentinhos/walk/`, `dog_walk_dentinhos.json`, 02/01/2027): corrida e andar são quadros de vídeo; o de Aventureiro em diante ainda é o antigo.
- As ilustrações de cena do Álbum, da história e das ajudas são pinturas inteiras com o Tiro dentro; não trocam pela ficha.
- 27 fotos do Álbum ainda com a orelha em pé ou o traço antigo (lista no [ALMANAQUE.md](ALMANAQUE.md)). **Não mexer:** decisão do Vitor em 02/01/2027.

## Clipes e truques do bebê (02/01/2027)

Poses desenhadas uma a uma não viram movimento: em laço o cachorro "samba". Distorcer a imagem também não vale (recusado).
Para um movimento novo: vídeo curto no Scenario a partir do desenho sentado do conjunto (primeiro e último quadro iguais, câmera
parada, fundo liso), escolher os quadros bons, tirar o fundo e guardar a tira em `tools/art/tiro/jogo/fonte/clipes/<clipe>.webp`
com a ficha em `clipes.json`. `tools/tiro_jogo_art.py` (`clips`) recorta todos na mesma caixa, então as patas não andam.
Prontos no Filhotinho: `wag`, `look`, `bliss`, `hop`, `sitdown` e os truques `give` (pata), `lie` (deita), `belly` (rola), `turn` (gira) e `bark` (fala).
`tools/tiro_clipe_cortar.py` tira o fundo do vídeo e monta a tira; `tools/tiro_clipe_pontos.py` grava onde ficam chapéu, bandana e boca em cada
quadro (`pontos.json`). `"assenta": true` no `clipes.json` desce o desenho inteiro até encostar no chão (rolar). Nos `.import` novos: com perda 0,8 e mipmaps ligados.

## Home do Dentinhos (02/01/2027)

O Dentinhos tem animações próprias na home, feitas no Scenario: respirar, cabeça de lado, olhinhos fechados, tristinho, lamber a pata,
carinho na cabeça e barriga para cima (deitar, ficar e levantar), aprovadas pelo Vitor em vídeo; e comer, banho, brincar com a bolinha e dormir deitado.

- **Ligação:** `dogs.json -> phases.teething.clips` aponta para `data/dog_home_dentinhos.json`; `DogArt.home_clips()` devolve a ficha da fase de
  agora e o `PetAnimator` a usa no lugar do Animaref. O rostinho do alto (`portrait`) sai da mesma ficha. Fase sem `clips` segue como era.
- **Gerar:** vídeos em `tools/art/tiro/home/dentinhos/fonte/`, `python3 tools/tiro_home_art.py`, depois `--import`. Todos começam na mesma pose,
  então patas e tamanho batem. Deitado ele é mais comprido que a tela: o desenho inteiro encolhe por igual (`LYING`) enquanto rola.
- **Receita barata:** modelo `model_minimax-h3-fast`, 480P, 4 s, a mesma imagem no primeiro e no último quadro (`asset_GNbcvsYg4bnzk7j1gKtC5eix`):
  16 créditos. Diga o que NÃO se mexe (patas, corpo, câmera). Nunca escreva "carinho", "petting" ou "hand": o modelo desenha a mão.
  Para deitar, imagem alargada (`asset_tqBy3rgy9kJED3wCeCDXp7tP`, 4:3), 8 s, 32 créditos; a 16:9 mudou as orelhas dele.
- **Roupa num movimento complexo:** `model_bytedance-seedance-2-6-flash` sobre o vídeo pronto (34 créditos; entrada com 408 mil pixels ou mais).
- **Objetos no vídeo** (pote, espuma, bolinha): vêm desenhados no próprio vídeo e passam na frente da roupa. Dormindo, a roupa de corpo some, como na barriga.
- **Bolinha do bebê:** a antiga virava outro cachorro no meio. Refeita por `tools/tiro_bolinha_bebe.py` (16 créditos).
- Teste `dentinhos_home_test`; fotos e filme `tests/dentinhos_home_shots.gd` (`-- --frames`).

## Roupas na home do Dentinhos (02/01/2027)

As 23 roupas que vestem (e o chapéu do Dia do Tiro) foram redesenhadas no traço da home: duas folhas, 10 créditos. Cada peça é UM desenho preso à
cabeça, ao pescoço ou ao peito; em cada quadro ela só anda e gira junto, nunca estica, e não é preciso animar nada de novo por causa de roupa.

- **Ligação:** `dogs.json -> phases.teething.wear` → `data/dog_wear_dentinhos.json` (`DogArt.home_wear()`); `PetAnimator._dress` desenha, também no
  provador da loja. `over_*` (máscara por quadro, shader `dog_wear`) faz o queixo, a língua e a pata passarem na frente.
- **Gerar:** `python3 tools/tiro_roupas_art.py [--conferir /tmp/x]` depois do `tiro_home_art.py`, e `--import`. Tamanho e lugar de cada peça em `ITEMS`.
- **Peça nova:** de cabeça ou pescoço, desenho de frente, nivelado, sem cachorro, na folha `acessorios.webp`. De corpo, peça ele vestido ao lado dele
  sem nada no mesmo desenho (`corpo.webp`): a roupa é recortada pela diferença. Referência `asset_GNbcvsYg4bnzk7j1gKtC5eix`.
- **Limite:** de barriga para cima a roupa de corpo some enquanto ele rola (foi desenhada para ele sentado); chapéu, óculos e lenço continuam.
- Os ícones das roupas na Mochila e na loja saem dos mesmos desenhos (`tools/tiro_soltas_art.py`).
- Teste `dentinhos_wear_test` (`-- --shots`: prancha com as 23); `dentinhos_home_shots.gd -- --wear=red_scarf,explorer_hat`.

## Dentinhos nos joguinhos (02/01/2027)

O Dentinhos tem o conjunto inteiro dele: 154 poses de folha, rabo da pesca, piscadas e os clipes, com os MESMOS nomes do bebê. Corpo `dentinhos`
em `dogs.json` (`phases.teething.game`); nenhum joguinho mudou. Custo: 185 créditos para tudo.

- **Aparência:** sempre as poses aprovadas da home (`asset_XaysgbHn8LTXBg9YHBGKcPup`) e a folha sentado aprovada (`asset_R5wft8AZPCva3vH1eXR8JAwi`) como
  imagens 1 e 2, e um guia cinza das poses do bebê como imagem 3 (só para pose e lugar). Nunca dê o bebê nítido de referência: ele puxa a cara.
- **Folhas** em `tools/art/tiro/jogo/dentinhos/fonte/` e acertos em `ajustes.json` (escala, tamanho, pontos à mão). `python3 tools/tiro_jogo_fases.py
  dentinhos [--folha /tmp/x]` recorta tudo e, com `--folha`, mostra o bebê e ele lado a lado com boca, chapéu, lenço, rabo e dentes marcados.
  Os pontos vêm do bebê pela mesma fração da caixa. Outra fase: mesma pasta com outro nome.
- **Clipes** (`fonte/clipes/clipes.json`): `wag`, `hop`, `look`, `bliss`, `sitdown`, `give`, `lie`, `turn` e `bark` saem de vídeos (16 créditos cada; `look`,
  `bliss` e `belly` são os da home). Nos vídeos 4:3 o desenho só acerta a altura no fim: `"regua": -1` mede pelo último quadro e os quadros do
  começo não se usam. Pontos de chapéu, boca e lenço em px do vídeo com 24 px de folga dos lados; `"back"` = de costas.
- **Corrida de costas:** folha `run_back2.webp` (oito poses `run2_*`, 5 créditos).
- **Cerimônia:** `DogArt.pose(..., fase)` abre poses de outra fase; `DogArt.has_own_game(fase)` diz se ela tem os clipes. `Pup.dress` troca de corpo no
  mesmo quadro do movimento.
- **Figuras soltas** (rostinho, carinhas do paladar, leitor, tela do crescer colorida e a lápis): `tools/art/tiro/figuras/dentinhos/` +
  `python3 tools/tiro_figuras_art.py dentinhos` → `dogs/tiro/dentinhos/ui/`.
- **Ver numa fase:** `SHOT_PHASE=teething` nas capturas da cozinha, lagoa, Bolinha, Chuva e menus de truque; `trick_hat_sheet.gd -- --phase=teething`.
- **No mapa** ele usa o pequeno do bebê, com altura 70: o jovem antigo tinha a orelha em pé e parecia outro cachorro.

## Mapa completo: todo lugar com o Tiro até Dentinhos (02/01/2027)

**Comece pelo [ALMANAQUE.md](ALMANAQUE.md):** 45 lugares, com a foto do bebê e a do Dentinhos lado a lado. Para refazer depois de mexer em desenho:
`tests/dog_almanac_shots.gd` nas duas fases (sem `--headless`) e `python3 tools/tiro_almanaque.py <pasta>`. A tabela abaixo diz de onde cada desenho vem.

"Ficha" = muda sozinho com a fase ou com outro cachorro, porque o caminho vem de `data/dogs.json` pelo `DogArt`. Lugar novo entra nesta tabela.

| Onde aparece | De onde vem | Situação |
|---|---|---|
| Home, chegada, comer, banho, dormir | ficha `home` (clipes); peças da caixinha em `home.pictures.arrival_*` | certo |
| Rostinho do alto, avatares, falas, balões | ficha `home` (cabeça, `DogArt.head()`) | certo |
| Missões, pedidos da cozinha e da oficina, conversas, caderneta do crescimento, postal do passeio | `DogArt.head()` / `front()` | Dentinhos ligado em 02/01/2027 (mostravam o antigo em pixel) |
| Provador da loja, treino da Nina, Copinhos | home da fase, com as roupas | certo |
| Crescimento e cerimônia | ficha `home.growth` + poses do conjunto | certo |
| Caderno: o Tiro que lê (8 poses) | ficha `home.reader` | refeito em 02/01/2027 (`tools/caderno_art.py`) |
| Caderno: aba Tiro, disco Truques, "Serve" | ficha `home.pictures.face` | ligado em 02/01/2027 |
| Carinhas de gosto (cozinha, roda da comida, Livro, Caderno) | ficha `home.pictures.taste_*` | ligado em 02/01/2027; o coração da favorita vale para todos |
| Quintal, truques, pesca, cozinha, menus de brincar | ficha `game` (poses por jogo em `dog_scenes.json`) | certo |
| Cozinha: habilidade "Faro de cozinha" | `ui/kitchen/skill_sniff.png` | refeito em 02/01/2027; figura fixa |
| Tirinho do Mapa, da trilha das Missões e do caminho do quintal | ficha `map` (`DogArt.mini`) | refeito em 02/01/2027: eram dois jogos de desenhos, agora é um só, tirado do atlas do mapa |
| Casa, Sítio e Praça | ficha `map` (atlas `tiro_bebe_quadros.png`) | certo |

**Pinturas inteiras (não trocam pela ficha; outro cachorro pede pintura nova):** fotos do Álbum; cenas do Caderno `scene_amigos`, `scene_passeios`, `scene_tesouros`; cartões `ui/yard/menu_*`; `ui/missions/open_rola.png`; abertura do jogo (`web/loading/`, a de Dentinhos em diante refeita em 02/01/2027) e ícone do app.

**Depois de Dentinhos, ainda com o desenho antigo:** passeio de coleira de Aventureiro em diante (`ui/leash/`), rostinhos e corpos das fases seguintes.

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
