extends Node
## Atualização do PWA (autoload "PwaUpdater"). Só tem efeito na Web.
##
## O service worker do Godot serve o jogo do cache primeiro; uma versão nova
## publicada fica "esperando" até o app fechar de vez (o que quase nunca acontece
## no iPhone). Por isso o jogo pergunta ao site qual é a versão publicada
## (version.json, ao lado do index.html) e compara com a dele: ao abrir, sempre que
## o app volta para a tela e de tempos em tempos. Diferente = Events.update_available,
## e a interface oferece apply_update().
##
## O Godot não manda NOTIFICATION_APPLICATION_FOCUS_IN quando o app volta do segundo
## plano na Web, e o aviso do service worker (pwa_update_available) não funciona logo
## depois de uma atualização: os eventos da página e o version.json cobrem os dois casos.

const CHECK_INTERVAL := 300.0
## A volta para o app dispara vários eventos juntos: uma pergunta só.
const MIN_GAP_MS := 5000
## Ao acordar, o celular pode ainda estar sem rede.
const RETRY_SECONDS := 4.0
const MAX_RETRIES := 3
## Prefixo dos caches do service worker por canal. "prod" é o padrão do Godot
## ("<nome do projeto>-sw-cache-"); o deploy troca pelo de "dev" na build /dev/.
const CACHE_PREFIXES := {
	"prod": "Tiro Adventure-sw-cache-",
	"dev": "Tiro Adventure DEV-sw-cache-",
}

var update_ready := false
var updating := false
var _last_check := -MIN_GAP_MS
var _retries := 0
## Guardados aqui: o navegador só alcança o retorno enquanto a referência existir.
var _on_return_js: JavaScriptObject
var _on_version_js: JavaScriptObject


func _ready() -> void:
	if not OS.has_feature("web"):
		return
	JavaScriptBridge.pwa_update_available.connect(_on_update_available)
	_on_return_js = JavaScriptBridge.create_callback(func(_args: Array) -> void: check_for_update())
	_on_version_js = JavaScriptBridge.create_callback(_on_version_text)
	var window := JavaScriptBridge.get_interface("window")
	window.tiroOnReturn = _on_return_js
	window.tiroOnVersion = _on_version_js
	JavaScriptBridge.eval("""
		document.addEventListener('visibilitychange', () => { if (!document.hidden) window.tiroOnReturn(); });
		for (const name of ['pageshow', 'focus', 'online']) window.addEventListener(name, () => window.tiroOnReturn());
	""", true)
	var timer := Timer.new()
	timer.wait_time = CHECK_INTERVAL
	timer.autostart = true
	timer.timeout.connect(check_for_update)
	add_child(timer)
	check_for_update()
	if JavaScriptBridge.pwa_needs_update():
		_on_update_available()


## Pergunta ao site qual é a versão publicada e pede ao navegador o service worker novo.
func check_for_update() -> void:
	if update_ready or Time.get_ticks_msec() - _last_check < MIN_GAP_MS:
		return
	_last_check = Time.get_ticks_msec()
	_retries = 0
	_ask()


func _ask() -> void:
	JavaScriptBridge.eval("""
		navigator.serviceWorker && navigator.serviceWorker.getRegistration().then((r) => r && r.update()).catch(() => null);
		fetch('version.json?t=' + Date.now(), { cache: 'no-store' })
			.then((r) => r.ok ? r.text() : '').catch(() => '').then((text) => window.tiroOnVersion(text));
	""", true)


func _on_version_text(args: Array) -> void:
	var text := str(args[0]) if not args.is_empty() else ""
	if is_new_version(text, Database.version):
		_on_update_available()
	elif text.is_empty() and _retries < MAX_RETRIES:
		_retries += 1
		await get_tree().create_timer(RETRY_SECONDS).timeout
		_ask()


## O version.json do site é de outra publicação? Resposta vazia ou estranha = não.
static func is_new_version(published: String, running: Dictionary) -> bool:
	var json := JSON.new()
	if published.is_empty() or json.parse(published) != OK or not json.data is Dictionary:
		return false
	var site: Dictionary = json.data
	if str(site.get("version", "")).is_empty():
		return false
	return str(site.version) != str(running.get("version", "")) or str(site.get("date", "")) != str(running.get("date", ""))


## Salva o progresso, troca para a versão nova e recarrega a página.
##
## Não usamos JavaScriptBridge.pwa_update(): ela manda uma mensagem ao service
## worker que ele ignora quando o navegador não informa a origem (Safari/iOS),
## e nada acontece. Em vez disso: remove o service worker e o cache do jogo,
## baixa os arquivos direto do servidor e recarrega. O save (IndexedDB) fica intacto.
##
## Só mexe no service worker DESTA página e nos caches DESTE canal: a versão publicada
## (/) e a dev (/dev/) ficam no mesmo site e não podem apagar o cache uma da outra.
## O deploy dá prefixos de cache diferentes a cada canal (ver CACHE_PREFIXES).
func apply_update() -> void:
	if updating or not OS.has_feature("web"):
		return
	updating = true
	Events.toast_requested.emit("Baixando a versão nova...")
	SaveManager.save_game()
	# Dá tempo do save ser sincronizado com o IndexedDB antes de recarregar.
	await get_tree().create_timer(1.0).timeout
	JavaScriptBridge.eval("""
		(async () => {
			try {
				const reg = await navigator.serviceWorker.getRegistration();
				// Na /dev/ sem SW próprio, getRegistration() devolveria o da versão publicada.
				if (reg && reg.scope === new URL('./', location.href).href) await reg.unregister();
				const keys = await caches.keys();
				await Promise.all(keys.filter((k) => k.startsWith('%s')).map((k) => caches.delete(k)));
				const files = ['index.html', 'index.js', 'index.pck', 'index.wasm', 'index.service.worker.js'];
				await Promise.all(files.map((f) => fetch(f, { cache: 'reload' }).catch(() => null)));
			} catch (e) {
				console.error('Falha ao atualizar', e);
			}
			location.reload();
		})();
	""" % CACHE_PREFIXES.get(BuildInfo.channel(), CACHE_PREFIXES.prod), true)


func _on_update_available() -> void:
	if update_ready:
		return
	update_ready = true
	Events.update_available.emit()
