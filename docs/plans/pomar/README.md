# Pomar: popup simples (protótipo, nada no jogo ainda)

**Pedido do Vitor (01/01/2027):** não quer jogo novo (a primeira ideia, juntar frutas no caixote, foi recusada). Quer um
popup simples, no nosso padrão e bem trabalhado, com o topo do jogo (Tiro, moedas, pedido) à vista, que mostre quais frutas
dá para pegar, o tempo de cada uma e quais estão trancadas.

## Como é
- Moldura da caixa de sementes (`horta/box3`) entre a faixa do pedido e as abas; nada escurece atrás. X fecha.
- Dentro, um pomar só, com quatro árvores e uma etiqueta embaixo de cada uma:
  - **dá para pegar:** fruta colorida que brilha e "Pegar" verde; tocar na árvore ou passar o dedo pega;
  - **crescendo:** fruta verde que vai aumentando e a etiqueta marrom com o tempo, que enche;
  - **trancada:** árvore pálida, cadeado vivo e quando abre.
- Com duas ou mais prontas aparece "Pegar tudo". As frutas voam até a Mochila.

## O que é exemplo
Hoje só existem maçã e banana (capítulo 7, 2 h, 2 de cada). Laranja e limão trancados, e os capítulos deles, são exemplo:
falta o Vitor dizer quais frutas entram.

## Para montar no jogo
Entrada `RoomView.open_orchard_tray`; regras em `GameState.orchard_remaining/orchard_amount/harvest_orchard` (a colheita pode
ser parcial). A bandeja de hoje também vende a muda `week_sweet_potato_seed`: achar lugar para ela. Lição `orchard` e missões
`week_orchard`/`main_7_orchard` apontam para essa tela.

Arte e fontes em `/mnt/project-files/pomar/tela/` (`py montar.py saida.html`; precisa da pasta `arte/`).

# No jogo (01/01/2027)

O Vitor aprovou o popup e pediu **só as frutas que já existem**: maçã e banana. Laranja, limão e cadeado ficaram fora.

- **Tela:** `OrchardBox` (`scripts/ui/orchard_box.gd`, extends `PlayBox`, `kind` `"orchard"`), aberta por `PlayBox.open("orchard")` / `RoomView.open_orchard_tray()`. Nós: `OrchardBox`, `Tree_<fruta>`, `Pick_<fruta>`, `Time_<fruta>`, `PickAll`, `CloseBox`.
- **Não cobre o alto nem as abas:** `_has_point` só pega a faixa entre o pedido e a barra; não bloqueia a linha 2, não mexe na câmera. Por isso o aviso e a fala da lição continuam na faixa (exceções para `kind == "orchard"` em `notice.gd` e `tutorial_guide.gd`).
- **Regras intactas:** `GameState.harvest_orchard` (2 h, 2 frutas, resto parcial). A tela só lê `week.orchard_ready` e `orchard_amount`: sobrou uma, aparece uma.
- **Voo:** a fruta que o pedido da faixa quer vai para ele; as outras vão à Mochila, com o "+N" (`CollectFx.quiet` enquanto isso).
- **Fruta nova:** desenhos em `tools/pomar_art.py` (laranja e limão já estão nas fontes), lugar das frutas em `OrchardBox.TREES` e a fruta em `config.json → farm.orchard_fruit`. Com três ou mais, rever a largura das árvores.
- A muda de batata-doce, que aparecia na bandeja antiga, continua à venda na banca da vovó.
- Teste `orchard_box_test` (`-- --shots`, `-- --movie`).
