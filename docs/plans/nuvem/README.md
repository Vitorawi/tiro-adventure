# Nuvem: contas, jogo salvo e histórico

Pedido do Vitor (02/01/2027): dados do jogo no Cloudflare, entrar e recuperar senha, e ver tudo o que cada um faz (tempos, ordem, o que tem, já teve e vendeu) para contabilizar a economia. **Ninguém pode sentir no jogo.** Estado: **ligado só no app de iPhone** (OK do Vitor, 02/01/2027, para o TestFlight); site e `/dev/` desligados. Usa o servidor de testes (`tiro-adventure-dev`).

**A chave** é `game/data/cloud.json → enabled` e `url`, por canal: `ios` (o app, `OS.has_feature("ios")`), `dev` e `prod` (o site). Ligar um não liga o outro.

## Hierarquia
conta → jogo (`GameState.game_id`, vai no save) → sessão (abrir até sair, ou 10 min fora) → passo (uma ação inteira).

## No jogo
- `autoload/cloud.gd` (`Cloud`): sessão, hora de mandar, conta. `scripts/cloud/step_recorder.gd`: um passo por `state_changed`, com os contadores de `GameState._count` (`count_tap`) e a diferença de moedas, itens, construções, coleção, animais e canteiros. `scripts/cloud/cloud_outbox.gd`: o que falta mandar, em `cloud/`.
- **Ação nova no jogo não precisa avisar nada.** Se mexer em moeda ou item sem contar nada, sai como `sem_motivo`: chame `GameState._tell("nome:alvo")` na ação. Confira com `tests/cloud_coverage.gd` (robô joga a semana, lista os nomes e fecha o livro).
- Nome do passo: primeiro contador que não esteja em `quiet_keys` (`cloud.json`), trocado por `names`.
- O save do aparelho sempre manda. Conflito entre aparelhos: `Cloud.save_conflict`, `keep_this_game()` ou `bring_game(uid)` (usa `SaveManager.adopt`, que nunca cobre outro jogo).
- Conta: `create_account`, `sign_in`, `ask_password_code`, `change_password`, `sign_out`, `delete_account`, `games` devolvem "" ou a frase pronta. Telas em `scripts/ui/account_box.gd` e `account_field.gd`, abertas pelas Configurações (a linha só existe com `Cloud.on`). Recuperar a senha por e-mail ainda responde que não está ligada (falta 2).
- **Ritmo:** missão, capítulo e fase viram `marco` com o tempo jogado (`t`) e, no capítulo, o que foi feito até ali; cada partida de minijogo vira um passo `jogo` (nível, estrelas, pontos, segundos, desistiu). Minijogo novo: avise por `GameState.note_play(fase, qual, dados)`, como fazem os outros. O painel mostra tudo na página Ritmo (tabelas `marcos` e `partidas`, migração `0002_ritmo.sql`).
- Pelo editor e nos testes a nuvem nunca liga sozinha.

## Medido (máquina de testes, `tests/cloud_weight.gd`)
Ação de 9 ms sem diferença com a nuvem ligada; batida de 1 s 0,007 ms; guardar no disco 1,3 ms; pacote com save 1,2 ms e 5,6 KB (120 passos). Semana do robô: 340 a 380 passos, sem contar telas.

## Testes
Jogo: `cloud_test`, `account_box_test`, `saves_test`, `content_test`. Servidor e jogo juntos, no motor do Cloudflare na própria máquina: `cd servidor && npm run testar`.

## Falta
1. Ver no iPhone de verdade: o endereço do servidor no ar não abre da máquina da nuvem, então o caminho inteiro até ele só foi testado na cópia local. 2. Domínio e plano pago para o e-mail de recuperar a senha. 3. Texto de privacidade (crianças), antes de abrir ao público. 4. Servidor prod. 5. Com muitos jogadores, mandar `passos` para o Basin/R2 e deixar só os resumos no D1. 6. Visitante que fica 180 dias sem abrir perde a entrada e o jogo dele passa a ser recusado (`jogo_de_outra_conta`): decidir antes do público. 7. O campo de escrever da versão Web não foi testado num navegador; testar antes de ligar o site.
