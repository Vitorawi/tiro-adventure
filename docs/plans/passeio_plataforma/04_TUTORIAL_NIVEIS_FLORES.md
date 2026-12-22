# Segunda leva: pulo duplo, dez níveis, tutorial e Rua das Flores

Pedido do Vitor (22/12/2026), depois de jogar a Volta na praça: "ficou bem bom". Agora: (1) pulo duplo está "meio travadinho";
(2) o tutorial (treino da coleira) no padrão novo, curto e claro, explicando as etapas, os itens e a trilha cor-de-rosa;
(3) a dificuldade cresce de verdade nos 10 níveis: tipos de obstáculo e mais plataformas; (4) Rua das Flores no mesmo padrão, um pouco mais
complexa. Os outros três caminhos NÃO entram agora.

## 1. Pulo duplo solto

Causas achadas: `vy = double_v` SUBSTITUI a velocidade (tocar cedo quase não acrescenta altura); 470 sobe só 71 u contra 100 u do primeiro;
a regra do toque guardado engole o duplo perto do chão mesmo quando, ao pousar, já não há chão (cai na água); a cambalhota são 3 desenhos a 8 qps.

- `vy = min(double_max, max(double_v, vy + double_add))`: `double_v` 530, `double_add` 170, `double_max` 640 (ajuste pela medida; o segundo pulo tem de
  parecer tão forte quanto o primeiro em qualquer momento do ar, inclusive caindo rápido).
- Toque guardado em vez de duplo só se o pouso é em ≤ `buffer_air` 0,06 s E existe apoio no x do POUSO (x + velocidade·tempo), senão é duplo. O toque guardado
  normal (`buffer`) segue para quem já gastou o duplo.
- Dois toques entre dois passos não se perdem (contador, não booleano). Soltar e tocar de novo no mesmo quadro funciona.
- Leveza no alto: segurando Pular e |vy| < 90, gravidade ×0,6 (vale para o 1º e o 2º pulo). A mesma física vale para arcos de biscoitos e robô.
- Tela: a cambalhota gira de forma CONTÍNUA (um só desenho enrolado, 360° em 0,36 s com saída suave, em volta do `center`), entra e sai com os desenhos de
  subida/queda, anel de ar + folhinhas no ponto do toque, esticadinha na saída, rastro curto. Resposta visual no MESMO quadro do toque.
- Prova: em 20 momentos do ar (0,02 s depois do pulo até quase o chão), o duplo sempre acontece e sempre soma ≥ 70 u acima do ponto do toque.

## 2. Dez níveis que crescem

`levels[n]`: `speed`, `mix` (peso de d1..d5), `scares`, `new` (id da novidade), `text` (até 26 letras, aparece na faixa do nível: "Novo: ouriços!").
`d` dos trechos passa a ir de 1 a 5. Some `max_d/hard`.

| n | speed | mix d1–d5 | sustos | novidade (praça) |
|---|---|---|---|---|
| 1 | 1,00 | 100/0/0/0/0 | 1 | bancos, degraus, lago pequeno, toldo |
| 2 | 1,03 | 55/45 | 1 | ouriço que anda; lago grande (pulo duplo) |
| 3 | 1,06 | 25/70/5 | 1 | bola que rola; plataformas de balão |
| 4 | 1,09 | 5/70/25 | 1 | píer: tábuas sobre a água, dois andares |
| 5 | 1,12 | 0/50/50 | 2 | vitórias-régias; copas |
| 6 | 1,15 | 0/25/60/15 | 2 | abelhão que sobe e desce |
| 7 | 1,18 | 0/10/55/35 | 2 | tábua rachada que cai |
| 8 | 1,22 | 0/0/45/55 | 2 | rota longa toda no alto (3+ plataformas seguidas) |
| 9 | 1,26 | 0/0/20/60/20 | 2 | plataformas e obstáculos juntos em cima |
| 10 | 1,30 | 0/0/10/45/45 | 2 | tudo junto |

- A novidade do nível aparece GARANTIDA num trecho próprio e limpo (`intro: "<new>"`) entre o 2º e o 4º trecho do passeio daquele nível. Obstáculo ou mecânica com
  `new` de nível maior nunca aparece antes (campo `from` no trecho = nível mínimo).
- Fração do tempo do passeio em trechos com plataforma: ≥ 45% no nível 1, ≥ 60% no 5, ≥ 75% no 10. Meça e prove no teste.
- Curva DENTRO do passeio: começa abaixo da média, sobe em ondas, respiro antes do último terço, pico entre 65% e 90%, final. O `d` médio do terço final é maior que o do
  primeiro (prove). Trechos `find`, `bone`, `friend` e `final` também têm versões de d3–d5: no nível 8+ não saem os d1.
- Variedade: 3 passeios seguidos no mesmo nível (sementes diferentes) repetem no máximo 60% dos trechos.
- Mecânicas novas (motor):
  - `plats` com skin de `drop: true` (tabela `skins` do JSON): 0,45 s depois do pouso treme e cai (gravidade); estado na `Run`, `clone()` copia. Volta a existir no próximo passeio.
  - símbolo `v`/`V` abelhão: caixa 26×24 que sobe e desce em seno (período 1,5 s, 0 a 2,6 fileiras acima da fileira dele), fase fixada para chegar BAIXO (`v`: pule) ou ALTO
    (`V`: passe correndo por baixo, sem pular) quando o Tiro passa. Desenho mostra a linha pontilhada do vaivém.
  - `winds`: `[[col0, col1, fileira do topo]]` corrente de pétalas: dentro dela, caindo, gravidade ×0,3 e queda no máximo 150 u/s (o Tiro plana). Automático.
- Patinhas: jogador simulado médio 3 patinhas 60–75% no 1, 30–45% no 5, 10–20% no 10; bom 85%+, 60–75%, 35–55%. Ajuste `paws` por nível se preciso (`levels[n].paws`).
- Janelas: ≥ 0,26 s no nível 1, ≥ 0,20 s no 5, ≥ 0,16 s no 10.
- Trechos: a praça passa de 32 para ~50. Todos passam no `course_test`/`course_window_test`.
- Primeiro passeio de verdade (`first`): três ossos (`osso_andares`, `osso_tunel`, `toldo`), sem cheiro, susto nem amigo, ritmo 0,92.

## 3. Tutorial (treino da coleira) no motor novo

`leash_course.json → training`: lista fixa de trechos próprios (`tut_*`, papel `tutorial`), ~45 s correndo + paradas, ritmo 0,85, sem energia, sem prêmio, impossível perder.
Cada trecho pode ter `lesson: {col, need, text, item?}`; o motor devolve `world.lessons [{x, need, text, ...}]`; quem para é a tela.

| # | O que ensina | Como | Texto (≤ 34 letras) |
|---|---|---|---|
| 1 | biscoito | corre sozinho por 5; balão curto, sem parar | Pegue os biscoitos! |
| 2 | Pular | PARA antes do cacto, mãozinha no botão; depois um cacto sozinho | Toque em Pular! |
| 3 | pulo alto | PARA antes do banco; precisa segurar até pousar em cima | Segure para pular mais alto! |
| 4 | Agachar | PARA antes das bandeirinhas; segurar até passar; depois outra sozinha | Segure Agachar! |
| 5 | pulo duplo | PARA antes do lago grande e de novo no ar; depois outro lago sozinho | Pule e toque de novo no ar! |
| 6 | toldo + osso | sem parar no toldo; ao ver o osso, câmera lenta e anel no osso | Ossos dourados: são 3 por passeio! |
| 7 | rosinha | PARA na 1ª patinha com o anel nela, continua ao tocar; a trilha de 5 sobe num banco e desce; o placar das 5 patinhas pisca; estoura o achado | Siga as patinhas do cheiro! / Pegou 4? O Tiro acha um tesouro! |
| 8 | chegada | bandeira e cartão "Chegamos na Praça!" de hoje | — |

- Cada ação: 1 guiada + 1 sozinha, nunca mais. Errou a sozinha: "Quase!" e segue. Guiada não dá para errar (o mundo espera o gesto certo).
- No alto, no lugar do placar do passeio: quatro bolinhas com ícone (Pular, Alto, Agachar, Duplo) + osso + patinha, que acendem quando feitas. O combo e as 3 patinhas ficam para o passeio.
- Item explicado = anel dourado em volta dele + balão com ícone e uma linha. Nada de parágrafo, nada de janela.
- X pergunta "Parar o treino?" como hoje. Repetir pelo menu de Passeios termina em "Pronto!"/"Voltar". `GameState.start_leash_training/finish_leash_training`, contador `leash_training`,
  textos `leash.json → training` (títulos e botões), missões e guia NÃO mudam. As dicas do passeio (`course_hold`, `course_awning`, `course_bone`, `course_scent`) ficam vistas ao terminar.

## 4. Rua das Flores (`flower_street`)

Alvo: `tools/art/passeio_plataforma/fonte/flores_alvo.png`. Vila de pedra florida, mais vertical que a praça. 45 s, `speed` [172, 210], cheiros 4, susto regador, amiga Mel.
Tema por rota: `themes.<tema>.skins` traduz o nome genérico do trecho para o desenho (`bench`→caixotes, `leaf`→telhado, `plank`→sacada, `awning`→toldo rosa, `lily`→barquinho,
`raft` móvel→cesta de roldana, `^`→vaso de rosas, `h`→caracol, `b`→barril, `T`→varal/cesta/placa, `!`→regador, `drop`→tábua rachada). O motor não muda por tema.
Trechos: campo `routes` (ausente = todas). A rua usa ~20 trechos próprios + os comuns que façam sentido.
Assinaturas da rua (o que a praça não tem):
1. **Girassol-mola** (`flower`, `bounce` 860, mais alto que o toldo): do chão ao telhado; em sequência de dois ou três, cada um mais alto.
2. **Vento de pétalas** (`winds`): planar por cima de um canal comprido, de telhado a telhado.
3. **Telhados**: rota longa em cima, com degraus, e a rua embaixo com varais.
4. **Cestas de roldana** que se cruzam (uma sobe, outra desce).
Novidades por nível: 1 caixotes, sacadas, canal, toldo e girassol; 2 caracol e canal largo; 3 barril e cesta de roldana; 4 telhados; 5 vento de pétalas; 6 abelhão; 7 tábua que cai;
8 girassóis em sequência; 9 telhado com obstáculo em cima; 10 tudo. O nível 1 da rua equivale ao nível 2–3 da praça.
