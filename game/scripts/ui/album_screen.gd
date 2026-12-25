class_name AlbumScreen
extends RefCounted
## Porta de entrada do Álbum. A tela é o `AlbumBook` (caderno em tela cheia); o botão da home (`AlbumButton`), a história
## e a Casa passam por aqui.


## Existe para o jogador quando já há alguma foto e a história chegou no passo da foto (`lais_photo`); antes disso as
## fotos são tiradas em silêncio.
static func available() -> bool:
	return GameState.album_available()


## Há foto nova, página cheia com a caixinha fechada ou a aula das estrelas esperando (selo do botão).
static func has_new() -> bool:
	if not GameState.photo_alerts_enabled() or not GameState.album_unlocked():
		return false
	return not GameState.photos_unseen().is_empty() or not GameState.sealed_photos().is_empty() or not GameState.album_gifts().is_empty() \
		or GameState.album_stars_pending()


## `target`: "" (a capa, ou a página da foto nova), id de página ou id de foto.
static func open(target: String = "") -> void:
	AlbumBook.open(target)


static func is_open() -> bool:
	return AlbumBook.current() != null


static func close() -> void:
	if is_open(): AlbumBook.current().close(true)
