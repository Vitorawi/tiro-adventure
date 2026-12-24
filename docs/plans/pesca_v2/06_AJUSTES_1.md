# Ajustes 1 (24/12/2026, pedido do Vitor depois de jogar no iPhone)

"Muito bom. Essa tela [cartão do peixe] dá para deixar menorzinha, mais enxuta; o X não funciona lá em cima; as setinhas que me ajudam a direcionar, mais para o lado
e mais bonitinhas; um tutorial bem explicativo de como funciona a pesca, os básicos, e explicar que cada peixe tem um pouco da sua personalidade."

## A. Cartão do peixe compacto
- Cartão de ~300 × no máximo 380 u, centrado um pouco abaixo do meio; o Tiro comemorando no deque continua à vista e o fundo escurece pouco (alfa 0,35).
- De cima para baixo: faixa (Novo no almanaque! / Gigante! / Perfeito!...) mordendo a borda · vinheta baixa (~264 × 132) com o peixe nadando e a fala num balão pequeno ao lado da boca ·
  uma linha: **Tilápia** + "a professora" · uma linha: "21,5 cm" + régua fina ao lado + selo Recorde · uma linha: 3 patinhas de ~34 u + pílula de ganhos (×2, +5 XP, moedas) ·
  linha dos prêmios de almanaque/desafio só quando existem · **uma linha de botões**: livro redondo (Almanaque, 52 u) + "Pescar mais" verde.
- Papel do almanaque como fundo, mas inteiro e com cantos próprios (nine-patch de `card`), nunca a página do livro cortada pela tela.
- Tudo entra em até 1,2 s; tocar no cartão adianta.
- **O X de cima funciona sempre** (com o cartão, na geladeira cheia, na caixa de pesca e no tutorial): fica por cima do escuro, aceso, alvo ≥ 44, e sai da lagoa na hora (na briga, pergunta).
  Área segura do iPhone: nada tocável debaixo da barra do relógio.

## B. Setas de direção (arte nova: `fonte/setas.png`)
`arrow_go` (dourada), `arrow_ok` (verde), `arrow_fish` (coral), `chevron`, `hold` (segure), `let_go` (solte).
- Sai o arco do meio. Quando é para puxar, a seta grande (~76 u) aparece **na beirada do lado certo**, na altura do polegar, entrando da borda com pulo e pulsando para fora;
  três `chevron` correm do dedo até ela. Puxou para o lado certo: vira verde e cresce um pouco; lado errado: treme. Sem o dedo cobrir: se o dedo estiver em cima, ela sobe.
- A palavra ("Puxe!") acompanha a seta, do lado de dentro.
- A seta coral do peixe vai para a beirada para onde ele corre, na altura dele, sem encostar na régua de profundidade nem cobrir o peixe.
- "Segure" e "Solte!" usam `hold`/`let_go` no centro, embaixo.

## C. Tutorial da vovó: aprender fazendo (primeira pescaria, ~70 s; tem "Pular")
O tempo **congela** em cada passo até a pessoa fazer. Balão maior (até 2 linhas curtas, 18 px), retrato da vovó, resto da tela escurecido com buraco no que importa, bolinhas de progresso.
1. Mirar: "Arraste para escolher onde a isca cai. Solte!"
2. Isca: "Segure: a isca sobe." (faz) → "Solte: ela desce." (faz) → "Suba e desça: ele acha que ela está viva!"
3. O "?" enche: "Olha o ?: ele está gostando!" (aponta para o anel)
4. "!" congelado: "Apareceu o ! Toque!"
5. Briga: "Segure para puxar ele para cima." (aponta a régua) → a linha esquenta de propósito: "Linha vermelha? Solte um pouquinho!" (faz) →
   aponta os nós: "São três nós. Se soltarem todos, ele foge."
6. Corrida: "Ele correu para lá? Puxe para o outro lado!" (faz com a seta nova)
7. "Ele cansou! Segure e recolha." 8. Rede: "Toque quando ele passar no aro."
9. No cartão: "Esse é o Lambari, o apressadinho. **Cada peixe tem um jeito!**" → aponta o livro → abre a página dele → destaca "Para chamar" e "Para vencer":
   "Aqui fica o truque de cada um." → mostra três peixinhos (Mandi chorão "Buááá!", Cascudo teimoso "Daqui eu não saio!", Pirarara roncadora "Zzz...") →
   "Uns correm, uns se escondem, uns até fingem. Descubra!" → Pescar mais.
Interrompeu: volta do começo na próxima ida, sem gastar isca.

**Quem já fez o tutorial antigo** vê uma vez só a parte 9 (personalidade) depois do próximo peixe pego.
**Rever:** botão "?" na caixa de pesca: refaz a aula na próxima linha, sem prêmio e sem risco.

## D. A personalidade aparece jogando
- **Primeiro encontro:** ao fisgar uma espécie pela primeira vez, a cena para 1,6 s (toque adianta): faixa com o nome, o apelido e a fala. "Cascudo, o teimoso — Daqui eu não saio!".
  Nas outras vezes, só o nome e o apelido pequenos sob o placar por 1,5 s.
- **Primeira vez de cada golpe** (salto, tranco, lodo, preso na pedra/planta, choque, choro, soneca, fingir, escuro, enrolar): congela, a vovó diz uma linha e a pessoa faz:
  "Pulou? Solte!", "Tranco! Puxe para o outro lado.", "Lodo: siga a linha.", "Grudou! Puxe de um lado e do outro.", "Brilhou? Solte antes do choque!",
  "Ele chora só para dar pena. Puxe!", "Dormiu? Recolha rápido!", "Era fingimento! Espere ele correr de verdade." Uma vez por golpe (`progress.seen["lake_tip:<golpe>"]`).
  Também tartaruga ("Toque nela, senão rói a linha!") e lontra ("Espante a lontra!").
O congelamento é da tela: não entra no relatório do motor nem conta tempo.

## E. Escolher vara, isca e ajuda (pedido do Vitor: "não está muito claro onde eu tenho que clicar")
Sai a pílula da isca no alto como entrada escondida e a caixa com três fileiras de ícones sem nome.
1. **Bancadinha embaixo, sempre à vista enquanto mira** (some ao lançar, volta ao recolher): três botões grandes e iguais (~108 × 84 u, acima da borda segura do iPhone),
   cada um com título pequeno, ícone grande, nome e o selinho de trocar (duas setinhas): **Vara** "Bambu" · **Isca** "Minhoca ×20" · **Ajuda** "Nenhuma" (com "+" quando há alguma para pôr).
   Parecem botões de verdade (madeira/papel com relevo, afundam ao toque). Sem isca: o botão Isca fica vermelho com "Acabou!" e pulsa. Os toques nela nunca lançam a linha.
2. **Tocar abre só aquela escolha**, numa folha que sobe dali: título "Escolha a isca" (ou a vara / a ajuda), cartões grandes em 2 colunas (ou lista de linhas inteiras para a ajuda), cada um com
   ícone, **nome**, uma linha do que faz ("Peixes do Raso", "Chega ao Meio", "A isca desce rápido") e quantidade. O em uso: borda dourada + "Usando". Um toque escolhe e fecha, com o item voando
   para o botão. Trancado: apagado, cadeado e onde conseguir ("Banca da vovó · 25"), com "Ir". Ajuda tem também o cartão "Nenhuma".
3. **"Quem pode aparecer"** no pé da folha: os peixinhos (sombra se desconhecido) mudam na hora conforme a escolha; peixe que ficou fora some com um apagadinho. Isca que não combina com a vara
   aparece apagada com o motivo ("Precisa do molinete").
4. **Sugestão:** se um peixe do desafio, da missão ou da página que a pessoa abriu no almanaque pede outra coisa, o botão certo ganha uma estrelinha e o cartão certo, a fita "Boa para o Mandi".
   No almanaque, a página do peixe ganha o botão **"Usar"** nos três quadradinhos: prepara vara, isca e ajuda de uma vez (o que faltar diz onde conseguir).
5. **No tutorial**, antes de mirar (passo 0): aponta os três botões, um por vez: "A vara diz até onde a isca vai." · "A isca chama o peixe certo." · "A ajuda é um truque a mais." (Ajuda só quando já tem uma peça;
   na primeira ganha, a vovó mostra uma vez). O botão "?" de rever mora no canto da folha.

## F. As dicas chegam ANTES (pedido do Vitor: "é ruim saber as dicas só quando pegar, porque aí não me ajuda a entender"). Vale sobre 02_PEIXES (níveis de conhecimento)
O almanaque abre pelo que a pessoa **vê e tenta**, não pelo que pega:

| Momento | O que abre na página |
|---|---|
| **Viu** (o peixe apareceu na água, na tela, por ~1 s) | cor, nome, apelido, onde e quando vive, vara + isca + ajuda e **"Para chamar"** |
| **Tentou** (o "?" dele encheu pela metade, mordeu ou foi fisgado) | **"Para vencer"** |
| **Escapou** | uma linha "Da última vez" com o motivo de verdade ("A linha ficou vermelha: solte antes", "Ele correu e você foi junto: puxe para o lado contrário", "Enrolou no tronco: puxe para o meio", "Passou da rede: toque quando estiver no aro") |
| **Pegou** | recorde, curiosidade, a 2ª patinha |
| **Perfeito** | carimbo, a 3ª patinha |

Só fica em sombra quem nunca apareceu na água; mesmo aí a página diz o fundo, a hora e a isca ("Vive no Fundo · à noite · isca artificial"), para saber o que procurar.

**Dicas dentro da pescaria, sem abrir o livro:**
1. **Primeira vez que vê uma espécie:** a sombra ganha cor com um brilho e uma etiqueta pequena ("Mandi, o chorão") por 1,5 s, sem parar o jogo; o livro no alto dá um pulinho.
2. **O que ele quer:** ao lado do "?" aparece um desenhinho do gesto que agrada (pulinhos, parada, parada no chão, rápida, subindo, perto da planta/tronco/pedra). Fica verde quando a pessoa está fazendo certo
   e o anel do "?" enche mais rápido à vista; cinza quando não. Some só para peixe já dominado (3 patinhas).
3. **Tocar num peixe enquanto mira** (ou segurar o dedo nele) abre uma plaquinha: nome, "Para chamar" com o desenho animado, a isca certa (com "Trocar" se for outra). Tocar fora fecha. Não lança a linha.
4. **Fisgou um que nunca pegou:** a faixa de apresentação traz a dica da briga em uma linha ("Gruda na pedra: puxe de um lado e do outro"). A dica volta em toda tentativa até pegar o primeiro.
5. **Escapou:** no balão do Tiro, o motivo real e o que fazer. Botão "Ver dica" abre a página já no truque.

**Ajuda pela tentativa:** cada vez que a mesma espécie escapa sem nunca ter sido pega, a próxima linha contra ela vem com **+1 nó** (até +2) e o aviso do golpe ~15% mais longo por vez (até +30%).
A vovó diz uma vez: "Reforcei a linha para você!". Pegou, volta ao normal. Não vale para lendas (só +1 nó) nem conta como Perfeita sem merecer: a regra da Perfeita não muda.

Dados: `fishing.met[id] = {"seen": bool, "tried": n, "lost": n, "why": motivo}` (campo opcional; quem já tem `known` ≥ 1 entra como visto e tentado). `fish_known` continua 0..3.
`GameState.note_fish_sighted(id)`, `fish_tips(id) -> {call, fight, last}`; `LakeFishing.plan` aceita `extra_knots` e `warn_scale` por peixe (padrão 0 e 1) e o `replay` os respeita.

## G. Atrair de verdade e peixes menos amontoados (pedido do Vitor: "os peixes tudo amontoados quando são maiores"; "mordem cedo demais, às vezes só estou tentando reposicionar"; "sinto que todos se atraem do mesmo jeito")
Causa: hoje qualquer isca por perto enche o "?" (`attract.base` 0,16/s para todos) e o gesto só acelera; 4 a 5 dos 5 a 7 peixes aceitam a isca.

**Regra nova: só o jeito certo faz morder.**
1. **Curioso:** isca certa por perto sem o gesto → o "?" sobe só até ~35% e para. Depois de ~4 s sem o gesto ele perde o interesse e volta para casa (espera ~3 s). Nunca morde sozinho.
2. **Gosta:** fazendo o gesto dele, enche até morder em ~2,5 a 3,5 s de gesto somado (parar um instante não zera; esvazia devagar).
3. **Detesta:** cada espécie tem também um `hates`. Fazendo isso, o "?" cai depressa e ele se afasta. Tímidos (cará, mandi, carpa, pintado, tilápia) detestam isca rápida; agitados (lambari, matrinxã, tucunaré, traíra)
   se entediam com isca parada; cascudo e curimbatá não ligam para isca longe do chão; aruanã, barrigudinho e pacu ignoram isca funda.
4. **Reposicionar é seguro:** isca descendo até o lugar, ou sendo levada de lado/para cima por um trecho longo, é "viagem": ninguém enche (só os que gostam de fuga, e depois de ~0,8 s de perseguição de verdade).
   Os que gostam da flor da água só começam depois de ~1 s com a isca parando por ali, nunca no instante em que ela cai.
5. **Um de cada vez:** só o mais interessado chega perto; os outros curiosos ficam na distância deles. Dá para trocar de peixe indo fazer o jeito de outro.
6. **Gestos bem diferentes dentro do mesmo fundo:** nenhum par de espécies do mesmo fundo pode ser atendido pelo mesmo gesto no mesmo lugar (testar com um robô que faz cada gesto: quem morde tem de ser quem gosta).
   O piau deixa de ser "quase parada em qualquer lugar" e passa a gostar da isca parada **junto do tronco/galho**.
   No tutorial, os três lambaris continuam mordendo com os pulinhos.
7. **Menos peixes e mais espalhados:** 4 a 5 na lagoa (3 da sua isca, de espécies diferentes entre si sempre que der), casas a pelo menos ~110 u uma da outra; nunca dois na mesma toca.

**Tamanho na tela:** comprimento = `52 + 0,85 × cm`, de 62 a 150 u para os livres (o pintado de 100 cm fica ~137); o fisgado cresce só 15% (máx. 175); lendas ~215.
Folga mínima entre peixes no desenho: meia altura do maior. Plantas e pedras não mudam.

**Medida nova dos robôs:** "faz nada" (isca largada) e "reposiciona sem parar" fisgam **0**; quem faz o gesto certo é mordido em 5 a 10 s (Raso) e 7 a 12 s (Meio/Fundo); gesto de outro peixe ≤ 5%.
As metas da briga continuam as de `04_MEDIDA.md`.
