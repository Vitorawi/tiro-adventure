extends Node

## Roupa produzida/conquistada fora do passeio; entra na fila de cartões da casca.
signal cosmetic_received(id: String)
signal trick_learned(id: String)
## Baú da Clareira aberto; `rewards` já foi entregue.
signal treasure_opened(rewards: Dictionary)
## Barramento global de sinais (autoload "Events").
##
## Sistemas que não se conhecem conversam por aqui: um emite, outro escuta.
## Declare aqui apenas sinais que cruzam fronteiras entre sistemas;
## sinais locais de uma cena ficam na própria cena.

@warning_ignore_start("unused_signal")

## Emitido pelo SaveManager depois de gravar o save no disco.
signal game_saved
## Um save vai ser excluído: o texto dele, pela última vez (a nuvem guarda a cópia final).
signal save_deleting(slot: int, text: String)
## Emitido pelo SaveManager depois de carregar (ou criar) o save.
signal game_loaded
## Emitido pelo GameState quando qualquer dado do estado muda.
signal state_changed
signal quest_completed(id: String)
## O jogador deu ao Tiro um item pedido para crescer; `advanced` = a entrega também concluiu o passo da história.
signal keepsake_given(item: String, advanced: bool)
signal chapter_completed(index: int)
## Um prêmio entrou na fila de espera; a lista foi pega; a caixinha do capítulo foi aberta (GameState).
signal prize_ready(entry: Dictionary)
signal prizes_taken(result: Dictionary)
signal chapter_box_opened(result: Dictionary)
## Subiu de nível; `rewards` já foi entregue (soma dos níveis atingidos).
signal level_up(level: int, rewards: Dictionary)
## O desejo do Tiro mudou (chegou um novo ou foi atendido).
signal wish_changed

## Emitido pelo GameState quando o jogador cuida do Tiro ("feed", "play", "bathe", "pet").
signal dog_action(action: StringName)
## O compasso do começo (`HomePace`): o Tiro está terminando de curtir o cuidado (corações e estrela), terminou (a próxima
## coisa pode aparecer) e, um instante depois, a faixa e o balão voltam ao normal.
signal home_cheered
signal home_eased
signal home_settled
## Ação concluída no mundo; reação visual do Tiro, sem efeito no save.
signal world_activity(kind: StringName, subject: String, plot_index: int)

## Obra comunitária: uma fase ficou completa (emitido uma vez, depois de salvar o estado).
signal project_phase_completed(id: String, phase_id: String, index: int)
## Obra concluída; `result` = o que o `_grant_automatic` devolveu (itens guardados/em recibo). Uma vez por obra.
signal project_completed(id: String, result: Dictionary)
## Uso da obra pronta; `first` só na primeira vez (as demais são só visuais).
signal project_used(id: String, first: bool)
## Um ciclo do "Encontro da turma" (opção repetível depois da obra) acabou de ser confirmado.
signal project_gathered(id: String, cycle: int)

## Pede para a tela principal mostrar uma mensagem curta.
signal toast_requested(text: String)
## Aviso da central `Notice`: `kind` = "error" | "moment" | "photo" | "info"; `item` = id do item cujo ícone vai
## no aviso ("" = sem ícone). `toast_requested` continua valendo e chega como "info".
signal notice_requested(kind: String, text: String, item: String)
## Balão do Tiro (o que ele faz ou sente): aparece no balão de humor da tela do Tiro e sobre ele no mapa. Se ele
## não está à vista, não mostra nada (o diário guarda). `kind` extra de `notice_requested`: "gold" (conquista rara,
## pílula dourada) e "info_away" (texto só quando a tela do Tiro não está aberta).
signal tiro_said(text: String)
## Recolheu algo: itens (id → qtd) e moedas; a tela mostra miniaturas saltando de `origin`
## (coordenadas da tela; Vector2(-1, -1) = meio da tela). Ver CollectFx.
signal items_gained(items: Dictionary, coins: int, origin: Vector2)
## Novo item do álbum ou mudas iniciais: cartão na fila de comemorações.
signal find_discovered(result: Dictionary)
signal find_shown  # a escavação acabou: o achado já saiu da terra
## Recolheu um passeio: resumo para o cartão "Volta do passeio" (ver WalkResult).
signal walk_collected(result: Dictionary)
## Tocou no balão "Ver" da volta do passeio: a casca abre o cartão (`GameState.walk_result_view`).
signal walk_result_requested()
## Pede para abrir o painel inferior (sheet) com um conteúdo.
signal sheet_requested(title: String, content: Control)
## Pede para fechar o painel inferior.
signal sheet_close_requested
## O painel inferior acabou de fechar (por qualquer caminho: botão, arrasto ou pedido).
signal sheet_closed
## Pede para trocar de aba ("pet", "map", "tasks", "bag").
signal screen_requested(screen: StringName)
## Aponta para um cuidado na tela do Tiro depois de usar Ir.
signal care_requested(item: String)
## Pede para ir a um mundo (aba Mapa) e, se `place` vier, abrir um lugar ("stove")
## ou personagem ("npc:bloblo") dele. Usado pelos botões "Ir" das Missões e da Mochila.
signal world_requested(world: String, place: String)
## Pede a bandeja de ação da horta (Sítio): `crop_id` = planta a destacar ("" = nenhuma);
## `plot_index` = canteiro (−1 = o primeiro vazio que aceite a planta). Usado pelo "Ir" e pelo painel de canteiros.
signal plot_tray_requested(crop_id: String, plot_index: int)
## Emitido pelo PwaUpdater quando há uma versão nova do jogo pronta para instalar.
signal update_available

@warning_ignore_restore("unused_signal")

# Crescimento do Tiro (fases e ganhos dos quatro atributos).
signal grew(phase: String)
signal growth_ready(phase: String)
## Refeição do filhote registrada: `period` = "sun"/"moon" (metade do dia), `on_time` = contou como ✓ da metade.
signal meal_given(period: String, on_time: bool)
## O dia ficou bem alimentado e rendeu a patinha (dia do jogo).
signal paw_earned(day: int)
## Refeição guardada (Deixar pronto) e, depois, comida pelo Tiro quando a janela abre.
signal meal_stored(period: String)
signal stored_meal_eaten(period: String)
## Prato do motor feito pela primeira vez (E03): chave `dish:<tipo>:<ingredientes>` e nome.
signal recipe_piece_found(id: String, count: int)
signal key_dish_ready(group_id: String)  # prato com ovo, fruta... pronto, que ele ainda precisa provar para crescer
signal recipe_title_up(type_id: String, level: int)  # título novo de um tipo de prato no Livro (1 a 5)
signal dish_discovered(key: String, dish_name: String)
signal silk_up(level: int)
## Subiu de nível de cozinheiro (índice 0 a 8); abre a comemoração com a habilidade nova.
signal chef_level_up(level: int)
signal growth_requirement_done(phase: String, req_id: String)
signal taste_discovered(item: String, reaction: String)
signal taste_reacted(item: String, reaction: String)
signal moment_gained(pillar: String, source: String)
## Coragem: pontos totais, ganho e fonte; degrau novo (índice 1 a 5) anunciado uma vez.
signal courage_changed(points: int, gained: int, source: String)
signal courage_level_up(level: int)
## Passear junto terminou: {route, paws, best, courage, courage_before, items, greeted, first_route, level_up, end_world, story}.
signal leash_walk_finished(result: Dictionary)
signal friend_met(id: String)
signal friend_gifted(id: String, info: Dictionary)
signal favorite_spot_loved(zone: String, first: bool)
signal photo_taken(id: String)
## Uma carta fechada nova (retomada natural de foto repetível) está esperando para abrir.
signal photo_sealed(id: String)
## Nível ganho: {rarity, previous, new_photo, improved, new_variant, rolled, kind: open|reroll|upgrade|tutorial}.
signal photo_rolled(id: String, result: Dictionary)
## Marco de coleção pago: kind = section | styles | rare | holo; key = seção, foto, quantidade ou "first".
signal album_milestone(kind: String, key: String)
signal house_item_arrived(id: String)

# --- Pesca ---
signal fish_caught(fish_id: String, cm: float, size_class: String, previous_cm: float)

## Passos do tutorial não remontam a interface.
signal week_tutorial_changed
