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
