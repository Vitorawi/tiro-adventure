# Natureza e "construir": as duas telas novas

Pedido do Vitor (25/12/2026): repensar a tela da Natureza (pegar madeira e o resto) e a da bancada, e fazer da bancada o
**padrão de tudo que é construir** (bancada, ateliê, costura, moinho, queijaria, liquidificador).

**Situação (26/12/2026):** a bancada foi aprovada e está no jogo, na branch, sem publicar (`WorkshopPanel`; ver o fim do CLAUDE.md).
A Natureza (castores) está só no protótipo e **parada a pedido do Vitor**, que não tem certeza se gostou. No protótipo v2 ela é um
menu sobre o mapa (`prototipo/natureza.js`), não mais a janela da oficina nem um lugar em que se entra.

## O protótipo
- `prototipo/index.html` + `base.js` (desenho, toque, voos), `dados.js` (receitas e tempos do jogo), `oficina.js`, `bosque.js`,
  `sitio.js`, `app.js` (relógio e a passagem entre os lugares). Medidas em 360 de largura. Tempo acelerado (`tempoRapido`).
- `arte.py` recorta as folhas de `tools/art/oficina_natureza/fonte/`; `pacote.py` junta as imagens para a página publicada.
- **Lápis = falta, cor = já tem.** Projeto no papel, encaixes, cartões da gaveta e peça na mesa seguem essa regra só.
- **O botão do papel é sempre o próximo passo:** "Fazer tábua" (entra no pedaço que falta e volta sozinho), "Ir ao Bosque", "Fazer 2".
- **A passagem:** a janela da oficina cresce até virar o Bosque, e a madeira volta voando por ela até os encaixes.
- Bosque com castores (um por espaço de busca; o segundo dorme até o nível 2): tocar na coisa ou arrastar o castor até ela.
- Quatro oficinas no mesmo modelo (Bancada, Ateliê, Costura, Moinho). A bancada tem 2 lugares sem ampliação, como no jogo; o lugar à
  venda aparece no Ateliê. Caverna e Prado ficam trancados: serão a mesma tela.
- Conferência: `?manual` para o relógio e `window.__proto` anda quadro a quadro. Um robô que só segue a mãozinha entregou três
  pedidos seguidos; caminho inteiro com toque em 43 s; 360×640, 360×780, 390×844 e 412×915 olhados.

## O que incomoda hoje
- **Bosque, Caverna e Prado** são a mesma folha de madeira por cima do mapa: barra de nível, espaços com cadeado em texto,
  escolher material, depois escolher o tempo. Muita leitura para "quero madeira", e nada do lugar aparece.
- **Bancada**: banner, placa com nome, "Fila de produção", bolinhas de tipo, grade pequena com ícones de pixel no meio dos
  ilustrados, rolagem fina e dois botões. A peça que está sendo feita aparece menor que o resto.

## Natureza: entrar no lugar, e quem busca são os ajudantes
Segue o galinheiro novo (`PenScreen`): a câmera chega perto e você **entra** no Bosque, com a faixa do pedido e as abas à vista e a
plaquinha "‹ Natureza" para voltar. Nada escurece.

1. **Cada coisa da cena é uma busca.** Em vez de escolher material e tempo numa lista, você toca no que está vendo. As rotas de
   hoje viram objetos, com os mesmos números:

   | Lugar | Coisa na cena | Rota | Tempo | Traz |
   |---|---|---|---|---|
   | Bosque | Galhos caídos | `lane` | 2 min | 2 madeiras |
   | Bosque | Tronco | `woodcutting` | 15 min | 8 madeiras |
   | Bosque | Riacho | `pebbles` | 2 min | 2 pedras |
   | Bosque | Carvalho velho (nível 3) | `timber` | 1 h | 8 madeiras + 3 madeiras duras |
   | Caverna | Pedras | `quarry` | 10 min | 6 pedras |
   | Caverna | Entrada da trilha | `trail` | 10 min | 4 madeiras + 3 pedras |
   | Caverna | Veio de cobre (nível 2) | `copper_vein` | 20 min | 3 pedras + 3 cobres |
   | Caverna | Túnel fundo (nível 2) | `deep_quarry` | 1 h | 8 pedras + 5 cobres |
   | Caverna | Cristais (nível 3) | `crystal_cave` | 40 min | 2 cristais + 2 cobres |
   | Caverna | Gruta (nível 3) | `crystal_deep` | 2 h | 5 cristais + 4 cobres |
   | Prado | Capim alto | `meadow` | 10 min | 4 fibras + 2 madeiras |
   | Prado | Taboas do laguinho (nível 2) | `reeds` | 1 h | 10 fibras + 3 madeiras |

2. **Quem busca são bichinhos.** Castores no Bosque, toupeiras na Caverna, coelhos no Prado. Cada "espaço de busca" de hoje é um
   ajudante: 1 no começo, 2 no nível 2, 3 no nível 4. Livre, ele descansa na toca, à vista. Assim dá para ver quantos sobram sem
   ler número.
3. **Mandar buscar:** tocar na coisa (o ajudante corre até lá e o balão diz o que vem e quanto demora, com um botão "Buscar") ou
   arrastar o ajudante até ela.
4. **O tempo se vê na pilha.** Ele trabalha ali, e a pilha cresce ao lado, uma tora de cada vez, até o total. Só uma pílula
   pequena com o tempo que falta, como nos ninhos.
5. **Pegar:** passar o dedo nas pilhas ou tocar no cesto; as toras saltam para o cesto, que vai para a Mochila. O que não couber
   fica na pilha. O ajudante fica no lugar com um balãozinho "de novo".
6. **O nível fica no que ele abre.** Some a barra de XP com lista de patamares: o próximo prêmio está na cena, dormindo ou na
   sombra (o segundo castor, o carvalho), com o cadeado vivo e um anel que enche a cada busca. Encheu, o cadeado abre e ele acorda.
7. Setas nos lados passam do Bosque para a Caverna e o Prado sem voltar ao mapa.

## Construir: a peça nasce na mesa
Um esqueleto só para as seis oficinas; muda o fundo, quem trabalha, a ferramenta e o verbo.

De cima para baixo (360 de largura, ampliado junto):
1. **Varal de pedidos** (`KitchenRail` da cozinha nova), só quando alguém pediu algo que se faz ali.
2. **A oficina** (os fundos que já existem), com quem trabalha atrás da mesa e o **projeto** pregado na parede: o desenho a lápis
   da peça escolhida, os encaixes do que ela gasta (o que você tem aparece pintado; o que falta fica tracejado) e o botão.
3. **A mesa**, com um lugar por espaço da fila. A peça em produção é o próprio progresso: começa no lápis e vai ganhando cor de
   baixo para cima, com a ferramenta trabalhando na linha da tinta. A próxima espera ainda no lápis. Pronta, ela brilha e pula:
   tocar guarda. Espaço à venda = cadeado vivo e o balão de comprar no próprio lugar.
4. **Gaveta de cartões** em páginas (`CardPager` + `PageCard`): o que pediram primeiro, depois o que dá para fazer, depois o que
   falta, e o trancado na sombra.
5. **Barra de discos** no lugar das abas, com Sair no fim, igual à cozinha e à banca.

**Fazer:** as peças gastas voam dos encaixes, o desenho desce para a mesa e começa a ser pintado. Segurar o botão faz mais, até
encher a mesa. **Falta material:** o botão vira "Ir ao Bosque" e a cena abre com a coisa certa acesa; pegou, o caminho de volta
para a bancada está ali. Esse vai e vem é o centro das duas telas.

Nenhuma receita, tempo, vaga, preço ou `SAVE_VERSION` muda: tudo passa por `GameState.cook_many/collect` e
`start_next_gathering/collect_gathering`.

## Reaproveitado
`CardPager`, `PageCard`, `Padlock`, `BuyMark`, `BuyBalloon`, `CornerButton` e o cesto da horta, `PenScreen` (molde de entrar no
lugar), `KitchenRail`; fundos `ui/stage/scene_*`, personagens `ui/stage/char_*`, itens de `ui/missions/` e `ui/market/`.

## Imagens que faltam (Scenario, sem resolução máxima)
Já feitas (5 folhas, `tools/art/oficina_natureza/LISTA_DE_IMAGENS.md`): Bosque, coisas do Bosque, castor, papel e ferramentas. Faltam:
1. Cenas em pé: Caverna, Prado (mesmo traço do `quintal.png` do galinheiro).
2. As coisas de cada cena (tabela acima) e as pilhas prontas de cada material.
3. Toupeira e coelho: parado, trabalhando, carregando, comemorando, dormindo.
4. Toca de cada ajudante.
5. Itens que ainda são pixel: lanterna, escova macia, chumbinho, girador, linha de aço, boia que brilha, roupas da costura, picolé e
   suco.
6. O Guia ilustrado (na faixa ele ainda usa o retrato de pixel).
