# Elenco, peças e almanaque (aprovado pelo Vitor em 23/12/2026: "bem completo, mais peixes, almanaque bonito, dar personalidade")

19 peixes (6 por fundo + o dourado secreto) e 3 lendários. `*` = novo. Textos daqui vão para `fishing.json → fish.<id>` sem mudar.
Campos: `nick` (apelido), `hour` (any/morning/night), `piece` (peça que ajuda), `likes` (como chamar), `move` (golpe),
`tip_call` / `tip_fight` (os truques), `says` (fala ao ser pego), `fact` (curiosidade verdadeira).

## Raso (vara de bambu, minhoca)
| id | Nome · apelido | cm | Venda | Hora | Peça | likes | move | Para chamar | Na briga | Fala | Curiosidade |
|---|---|---|---|---|---|---|---|---|---|---|---|
| fish_lambari | Lambari · o apressadinho | 6–15 | 4 | any | tiny_hook | hops | zigzag | Dê pulinhos com a isca | Ele vai e volta: acompanhe | "Já? Mas eu nem comecei!" | Vive em cardume e mora em quase todo rio do Brasil. |
| fish_barrigudinho* | Barrigudinho · o comilão | 3–6 | 3 | any | tiny_hook | near_top | wiggle | Deixe a isca pertinho da superfície | É fraquinho: puxe de leve | "Tem mais um pedacinho?" | Os filhotes já nascem nadando. |
| fish_cara | Cará · o tímido | 8–22 | 6 | any | tiny_hook | still_plants | weeds | Pare a isca ao lado das plantas | Entrou na planta? Puxe de um lado e do outro | "Posso voltar para casa?" | O pai e a mãe cuidam dos filhotes juntos. |
| fish_tilapia | Tilápia · a professora | 15–40 | 9 | any | swivel | slow_rise | runs | Suba a isca bem devagar | Puxe sempre para o lado contrário | "Muito bem, nota dez!" | A mamãe guarda os ovos dentro da boca. |
| fish_piau* | Piau · o dentucinho | 15–35 | 8 | morning | tiny_hook | nibble_wait | nibbles | Ele belisca muito: espere a mordida de verdade | Trancos curtinhos: alivie a cada um | "Só estava provando!" | Tem dentinhos de coelho. |
| fish_mandi* | Mandi · o chorão | 12–28 | 8 | night | sinker | still_bottom | cries | Deixe a isca parada no chão, à noite | Ele chora e para: não tenha pena, puxe! | "Buááá!" | Fora da água ele faz um som que parece choro. |

## Meio (vara de molinete, massa de milho)
| id | Nome · apelido | cm | Venda | Hora | Peça | likes | move | Para chamar | Na briga | Fala | Curiosidade |
|---|---|---|---|---|---|---|---|---|---|---|---|
| fish_carp | Carpa · a sábia | 30–75 | 14 | any | sinker | still_bottom | mud | Paciência: isca parada no fundo | Ela levanta lodo: siga a linha | "A pressa é inimiga, meu bem." | Sente o gosto das coisas com os bigodes. |
| fish_pacu | Pacu · o saltitante | 25–60 | 16 | any | float | near_top | jumps | Ele come lá em cima: isca perto da superfície | Pulou? Solte o dedo | "Viu o meu pulo?" | Tem dentes parecidos com os de gente. |
| fish_tambaqui | Tambaqui · o fortão | 40–90 | 20 | any | swivel | still_then_pull | tug | Isca parada e, de repente, um puxão | Cabo de guerra: puxe contra e descanse | "Bora mais uma?" | Espera as frutas caírem da árvore para comer. |
| fish_curimbata* | Curimbatá · o faxineiro | 30–60 | 15 | any | sinker | drag_bottom | dive | Arraste a isca pelo chão | Mergulhou? Deixe a linha correr | "Limpe os pés antes de entrar!" | Come o lodinho do fundo e deixa tudo limpo. |
| fish_matrinxa* | Matrinxã · a exibida | 30–55 | 18 | morning | float | fast_side | jump_runs | Passe a isca depressa de lado | Ela corre e salta: contrário, depois solte | "Meu melhor lado é este!" | Pula para pegar frutinhas e insetos. |
| fish_cascudo* | Cascudo · o teimoso | 20–45 | 14 | night | sinker | still_rock | stuck | Encoste a isca na pedra | Gruda na pedra: balance para soltar | "Daqui eu não saio!" | O corpo é coberto de plaquinhas, como uma armadura. |

## Fundo (vara do pescador, isca artificial)
| id | Nome · apelido | cm | Venda | Hora | Peça | likes | move | Para chamar | Na briga | Fala | Curiosidade |
|---|---|---|---|---|---|---|---|---|---|---|---|
| fish_traira | Traíra · a malandra | 20–55 | 18 | any | steel_line | flee | feint_gnaw | Fuja dela com a isca | Finge um lado e vai para o outro | "Quase te enganei!" | Fica paradinha esperando a comida passar. |
| fish_tucunare | Tucunaré · o craque | 30–70 | 26 | any | swivel | fast_flee | runs_jumps | Isca rápida, sem parar | Corre e salta duas vezes: contrário, solte, solte | "Gol! Quer dizer… ué?" | A mancha na cauda parece um olho e confunde quem o persegue. |
| fish_pintado | Pintado · o silencioso | 50–110 | 34 | any | glow | still_bottom | wrap | Isca parada no escuro | Ele dá a volta no tronco: puxe para fora | "…" | Caça à noite, sentindo tudo com os bigodes. |
| fish_aruana* | Aruanã · a bailarina | 45–90 | 28 | morning | float | near_top | high_jumps | Isca lá em cima, bem cedinho | Saltos altos: solte e toque no alto | "E… reverência!" | Salta para fora da água para pegar insetos. |
| fish_pirarara* | Pirarara · a roncadora | 60–120 | 40 | night | glow | still_then_pull | sleepy_burst | Acorde ela com um puxão | Cochila e dispara: descanse quando ela descansa | "Cinco minutinhos…" | Tem a cauda vermelha como uma arara e ronca de verdade. |
| fish_poraque* | Poraquê · o elétrico | 60–140 | 44 | night | glow | slow_rise | shock | Suba o vaga-lume devagar | Brilhou? Solte antes do choque! | "Bzzz… desculpa!" | Parece uma enguia, mas não é: é parente dos peixes de rio daqui. |

`fish_golden` (minhoca gorda, regras atuais): Peixe dourado · a lenda da vovó. likes slow_rise, move golden (mistura).
Fala: "Shhh… é o nosso segredo!" Curiosidade: "Só a vovó sabia onde ele morava." Para chamar: "Só a minhoca gorda serve" · Na briga: "Sem perder nenhum nó!"

## Lendários (sem item: foto, moedas e volta para a água)
| id | Nome | De quem | Briga | Fala |
|---|---|---|---|---|
| legend_barriguda | Dona Barriguda | tambaqui gigante, 128 cm | cabo de guerra → lodo → cabo de guerra com correnteza | "Há trinta anos ninguém me tira do lugar!" |
| legend_relampago | Relâmpago | tucunaré prateado com raio na lateral, 104 cm | corre → três saltos → finta dupla | "Piscou, perdeu!" |
| legend_vovo | Vovô do Fundo | pintado velhinho de bigodes brancos, 190 cm | tronco → cochilo e disparo → apaga a luz | "No meu tempo o anzol era maior…" |
Prêmio na 1ª vez: 150 moedas + página dourada + troféu de madeira na Casa; depois 60 moedas. Um por dia no máximo, do nível 5 em diante.

## Peças da vara (uma por vez; ficam para sempre)
| id | Nome | O que faz no jogo | Como consegue |
|---|---|---|---|
| tiny_hook | Anzol miudinho | boca pequena não escapa: +0,25 s para tocar; mordida mais rápida no Raso | banca da vovó, 25 moedas (vara de bambu) |
| float | Boinha alta | a isca não afunda além de 120 u da superfície | banca da vovó, 40 moedas (nível 2) |
| sinker | Chumbada | desce 2,5× mais rápido e fica parada no chão | bancada: pedra 3 + fibra 1 |
| swivel | Girador | corridas esquentam a linha 30% menos | bancada: parafuso 1 + cobre 1 |
| steel_line | Linha de aço | ninguém rói a linha | bancada: cobre 3 (vara do pescador) |
| glow | Vaga-lume | luz em volta da isca; peixes da noite aparecem a qualquer hora | bancada: cristal 1 + fibra 2 (vara do pescador) |
Com a peça certa o peixe fica interessado 1,6× mais rápido e o golpe dele fica 25% mais leve. Nenhuma é obrigatória.
Peixe "night"/"morning" fora da hora: não aparece, salvo com o vaga-lume (night) ou se uma missão pede.

## Almanaque dos peixes
Livro ilustrado em tela própria, aberto pelo botão na lagoa e por Caderninho → Coleção → Peixes.
- **Índice:** abas Raso · Meio · Fundo · Lendas; cada peixe é um cartão com a arte, o nome e as três patinhas; faltante = sombra.
- **Página do peixe:** a arte grande nadando no lugar onde ele vive, nome e apelido, balão com a fala; faixa "Leve": vara, isca e **peça**
  (tocar leva a conseguir); hora (sol/lua); **os dois truques** com desenhinho do gesto; régua com o recorde e a pata do Tiro para comparar;
  curiosidade com o carimbo da vovó. Passar o dedo de lado troca de peixe.
- **O livro aprende com você:** 0 nunca visto = sombra, fundo e hora · 1 fisgou uma vez, mesmo que escape = nome, o que levar e os truques ·
  2 pegou = arte colorida, fala, recorde e curiosidade · 3 pegou com três patinhas = página com borda dourada. **Escapar também ensina.**
- Completar um fundo: 60 moedas e a boia daquele fundo. Completar tudo (sem lendas): boia do almanaque.
