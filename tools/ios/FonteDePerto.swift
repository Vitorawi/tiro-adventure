
// Tiro Adventure: a fonte da Praça de perto dentro do app. É a mesma página da versão Web (game/web/fonte.js), num
// navegador embutido por cima do jogo. O jogo (scripts/world/park/fountain_close_up.gd) e esta parte conversam por dois
// arquivos em Documents/fonte: "pedido" (o jogo escreve) e "resposta" (daqui). "app" diz que esta parte existe.
// tools/ios/fonte.py põe a página em fonte/, dentro do app. Entra no projeto do Xcode por tools/ios/projeto.sh.
import WebKit

private final class FonteDePerto: NSObject, WKURLSchemeHandler, WKScriptMessageHandler, WKNavigationDelegate {
	static let unica = FonteDePerto()
	private static let esquema = "tirofonte"
	private static let tipos = ["html": "text/html; charset=utf-8", "js": "text/javascript; charset=utf-8", "webp": "image/webp"]

	private let caixa = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("fonte", isDirectory: true)
	private let pagina = Bundle.main.bundleURL.appendingPathComponent("fonte", isDirectory: true)
	private var vigia: DispatchSourceFileSystemObject?
	private var ultimo = "" // último pedido atendido: a pasta avisa mais de uma vez pelo mesmo arquivo
	private var numero = "" // pedido "abre" em andamento
	private var web: WKWebView?
	private var carregou = false
	private var espera: String? // o que rodar quando a página terminar de carregar

	// Vai para o registro do aparelho; é por aqui que se descobre em que passo a cena parou.
	private func anota(_ passo: String) { NSLog("Fonte de perto: %@", passo) }

	func liga() {
		try? FileManager.default.removeItem(at: caixa)
		try? FileManager.default.createDirectory(at: caixa, withIntermediateDirectories: true)
		let pasta = open(caixa.path, O_EVTONLY)
		guard pasta >= 0, FileManager.default.fileExists(atPath: pagina.appendingPathComponent("app.html").path) else { return anota("sem a pasta ou sem a página") }
		let novo = DispatchSource.makeFileSystemObjectSource(fileDescriptor: pasta, eventMask: .write, queue: .main)
		novo.setEventHandler { [weak self] in self?.le() }
		novo.resume()
		vigia = novo
		try? "1".write(to: caixa.appendingPathComponent("app"), atomically: true, encoding: .utf8)
	}

	// "<número> prepara", "<número> abre <calmo> <dica> <ms da câmera>" ou "<número> fecha".
	private func le() {
		guard let texto = try? String(contentsOf: caixa.appendingPathComponent("pedido"), encoding: .utf8) else { return }
		let partes = texto.split(whereSeparator: { $0.isWhitespace }).map(String.init)
		guard partes.count >= 2, partes[0] != ultimo else { return }
		ultimo = partes[0]
		anota("pedido \(partes[1])")
		switch partes[1] {
		case "prepara":
			if web == nil { monta() }
		case "abre":
			guard partes.count == 5, let chegada = Int(partes[4]) else { return }
			if web == nil || !numero.isEmpty { monta() }
			guard let web = web else { return responde("falhou", a: partes[0]) }
			numero = partes[0]
			web.isHidden = false
			roda("abrir(\(partes[2] == "true"), \(partes[3] == "true"), \(chegada))")
		case "fecha":
			desmonta()
		default:
			break
		}
	}

	private func responde(_ palavra: String, a pedido: String) {
		anota("resposta \(palavra)")
		try? "\(pedido) \(palavra)".write(to: caixa.appendingPathComponent("resposta"), atomically: true, encoding: .utf8)
	}

	private func monta() {
		desmonta()
		guard let janela = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
			.flatMap({ $0.windows }).first(where: { $0.windowLevel == .normal && $0.rootViewController != nil }) else { return anota("sem janela") }
		let ajustes = WKWebViewConfiguration()
		ajustes.setURLSchemeHandler(self, forURLScheme: Self.esquema)
		ajustes.userContentController.add(self, name: "fonte")
		ajustes.websiteDataStore = .nonPersistent()
		let nova = WKWebView(frame: janela.bounds, configuration: ajustes)
		nova.autoresizingMask = [.flexibleWidth, .flexibleHeight]
		nova.isOpaque = false
		nova.backgroundColor = .clear
		nova.scrollView.backgroundColor = .clear
		nova.scrollView.isScrollEnabled = false
		nova.scrollView.contentInsetAdjustmentBehavior = .never
		nova.navigationDelegate = self
		nova.isHidden = true
		// Direto na janela, e não na tela do Godot: assim nenhum toque da cena chega ao jogo.
		janela.addSubview(nova)
		web = nova
		carregou = false
		nova.load(URLRequest(url: URL(string: "\(Self.esquema)://jogo/app.html")!))
	}

	private func desmonta() {
		numero = ""
		espera = nil
		guard let velha = web else { return }
		web = nil
		velha.navigationDelegate = nil
		velha.configuration.userContentController.removeScriptMessageHandler(forName: "fonte")
		velha.stopLoading()
		velha.removeFromSuperview()
	}

	private func roda(_ codigo: String) {
		if carregou { web?.evaluateJavaScript(codigo) } else { espera = codigo }
	}

	private func falhou() {
		let pedido = numero
		desmonta()
		if !pedido.isEmpty { responde("falhou", a: pedido) }
	}

	// MARK: a página

	func userContentController(_ controle: WKUserContentController, didReceive recado: WKScriptMessage) {
		guard recado.webView === web, !numero.isEmpty, let palavra = recado.body as? String else { return }
		switch palavra {
		case "pronta":
			responde("pronta", a: numero)
		case "saiu":
			responde("saiu", a: numero)
			// A cena ainda está sumindo por cima do jogo.
			let velha = web
			DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
				if let self = self, self.web === velha { self.desmonta() }
			}
		default:
			falhou()
		}
	}

	func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
		guard webView === web else { return }
		carregou = true
		anota("página carregada")
		if let codigo = espera { espera = nil; roda(codigo) }
	}

	func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { anota("\(error)"); falhou() }
	func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { anota("\(error)"); falhou() }
	func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { anota("o navegador caiu"); falhou() }

	func webView(_ webView: WKWebView, start tarefa: WKURLSchemeTask) {
		let url = tarefa.request.url!
		let arquivo = pagina.appendingPathComponent(url.lastPathComponent)
		guard let dados = try? Data(contentsOf: arquivo), let tipo = Self.tipos[arquivo.pathExtension],
			let resposta = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1",
				headerFields: ["Content-Type": tipo, "Content-Length": String(dados.count)]) else {
			return tarefa.didFailWithError(URLError(.fileDoesNotExist))
		}
		anota("entrega \(url.lastPathComponent)")
		tarefa.didReceive(resposta)
		tarefa.didReceive(dados)
		tarefa.didFinish()
	}

	func webView(_ webView: WKWebView, stop tarefa: WKURLSchemeTask) {}
}

@_cdecl("tiro_fonte_de_perto")
public func tiroFonteDePerto() {
	FonteDePerto.unica.liga()
}
