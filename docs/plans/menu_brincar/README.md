# Menu de brincar

Aprovado pelo Vitor em 26/12/2026, depois de duas versões recusadas:

1. Caixote com quatro brinquedos e um botão Brincar: "as pessoas não vão conseguir entender que é uma barra".
2. Quatro quadros em página inteira: "bem fraco", parecia uma tela nova.

O que ele quer: as quatro brincadeiras já claras, animadas, tocar e jogar; rápido, "um menu que vai abrir no sítio".
A bolinha e o cestinho saíram do menu e são escolhidos no começo de cada jogo.

## No jogo

- **`PlayBox`** (`scripts/ui/play_box.gd`, `open/current/close_current`): a caixa de madeira sobe por cima do Sítio (ou do
  Tiro, quando vem do Brincar), sem escurecer; a câmera chega perto do quintal (`RoomView.place_bounds("week_yard")`).
  Entrada: `Places.open("farm", "week_yard")` ou `YardPlay.menu()`. Nós `YardMenu`, `CloseBox`, `BoxTitle`.
- **`PlayCard`** (`play_card.gd`, nós `YardBall/YardCatch/YardRun/YardAir`): a cena anda sozinha (`PlayActs`, `play_acts.gd`);
  tocar faz o cartão crescer até virar a brincadeira. Trancada: parada, apagada, com cadeado e o que falta (`Hint`).
- **`YardStart`** (`yard_start.gd`): dentro da Bolinha e da Chuva, antes da primeira partida: nível, desafio de hoje, as oito
  bolinhas (ou cestinhos) e Jogar. O campo sobe para o Tiro ficar à vista e já troca de bolinha ao tocar (`set_skin` dos
  dois mundos). Estado `"ready"` das telas; `skip_start()` pula (testes). Não aparece na aula, no "Jogar de novo" nem na
  Bolinha a dois. Corrida e Pega no ar! começam direto.
- Arte em `assets/sprites/ui/play/`, do Scenario, por `tools/menu_brincar_art.py` (fontes em `tools/art/menu_brincar/fonte/`).
- Capturas: `tests/play_box_shots.gd` (`-- --all` com as quatro abertas) → `build/screenshots/menu_brincar/`.

Nenhuma regra, prêmio ou save mudou.

## Truques e Nina (só na branch, até o Vitor ver)

- A mesma `PlayBox`, com `kind`: `stage` (palco do Sítio: Senta, Dá a pata, Deita e Show do Tiro) e `nina` (Fala, Rola,
  Pula, Gira, com ela atrás da caixa, `Teacher`). `PlayBox.items(kind)` monta os cartões.
- O gesto se desenha no disco e o Tiro faz o truque, em laço. Estrelas ou etiqueta embaixo do disco, nunca na cabeça dele.
- Biscoitos no canto esquerdo (`CookieCount`): cada aula gasta um; tocar diz como conseguir.
- Fantasias no começo do Show (`YardStart` "show"). Sair da aula ou do show volta à caixa.
- O treino da Nina (`TrickTraining`) continua a mesma janela.
