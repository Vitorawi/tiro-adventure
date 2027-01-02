
// Tiro Adventure: a tela de carregamento do app. É a mesma da versão Web (game/web/shell.html e loading.js, com as
// imagens de game/web/loading): mudou o desenho ou uma conta de lá, mude aqui. O motor ocupa o app inteiro enquanto
// monta o jogo, por isso tudo que se mexe é animação do sistema (Core Animation), que continua andando.
// O jogo e esta parte conversam por Documents/abertura: "fase" (o jogo escreve e vale na próxima vez que abrir) e
// "pronto" (o jogo escreve depois do primeiro quadro). Entra no projeto do Xcode por tools/ios/projeto.sh.
import UIKit

private final class AberturaDoTiro: UIView {
	private static let fases = ["newborn", "arrived", "puppy", "teething", "explorer", "young", "adult"]
	private static let desistencia = 120.0 // se o jogo nunca avisar, a tela sai sozinha

	static var atual: AberturaDoTiro?
	static let caixa = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("abertura", isDirectory: true)
	static var ligada = false

	private let quarto: Bool // primeira vez: o quarto escuro e a caixinha; depois, a ilustração
	private let rosto: CGPoint // rostinho na ilustração
	private let calmo: Bool
	private let inicio = CACurrentMediaTime()
	private let palco = UIView()
	private let cena = UIImageView()
	private let escuro = CAGradientLayer()
	private let sombra = CAGradientLayer()
	private let caixinha = UIImageView()
	private let logo = UIImageView()
	private let base = UIView()
	private let trilho = UIImageView()
	private let cheio = UIImageView()
	private let recorte = CALayer()
	private let faixa = UIView()
	private let brilho = CAGradientLayer()
	private let texto = UILabel()
	private var vigia: DispatchSourceFileSystemObject?
	private var montado = CGSize.zero
	private var saindo = false

	static func liga() {
		try? FileManager.default.createDirectory(at: caixa, withIntermediateDirectories: true)
		try? FileManager.default.removeItem(at: caixa.appendingPathComponent("pronto"))
		NotificationCenter.default.addObserver(forName: UIWindow.didBecomeVisibleNotification, object: nil, queue: nil) { aviso in
			guard !ligada, let janela = aviso.object as? UIWindow, janela.windowLevel == .normal else { return }
			ligada = true
			let tela = AberturaDoTiro(frame: janela.bounds)
			atual = tela
			janela.addSubview(tela)
			tela.layoutIfNeeded()
			tela.chega()
			tela.espera()
			CATransaction.flush() // manda já para a tela: logo depois o motor ocupa o app
		}
	}

	private static func lida() -> (fase: String, calmo: Bool) {
		let partes = ((try? String(contentsOf: caixa.appendingPathComponent("fase"), encoding: .utf8)) ?? "").split(separator: " ").map(String.init)
		if let fase = partes.first, fases.contains(fase) { return (fase, partes.contains("calmo")) }
		// Quem já jogava antes desta tela existir não vê de novo a caixinha fechada.
		let pasta = caixa.deletingLastPathComponent().path
		let jogou = (try? FileManager.default.contentsOfDirectory(atPath: pasta))?.contains { $0.hasPrefix("save") && $0.hasSuffix(".json") } ?? false
		return (jogou ? "puppy" : "newborn", false)
	}

	private static func imagem(_ nome: String) -> UIImage? {
		UIImage(contentsOfFile: Bundle.main.bundleURL.appendingPathComponent("loading/\(nome).webp").path)
	}

	private static func cor(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> UIColor {
		UIColor(red: r / 255, green: g / 255, blue: b / 255, alpha: a)
	}

	override init(frame: CGRect) {
		let (fase, pediuCalma) = Self.lida()
		quarto = fase == "newborn"
		let filhote = fase == "arrived" || fase == "puppy"
		rosto = filhote ? CGPoint(x: 646, y: 868) : CGPoint(x: 640, y: 943)
		calmo = pediuCalma || UIAccessibility.isReduceMotionEnabled
		super.init(frame: frame)
		NSLog("Abertura: fase %@", fase)
		autoresizingMask = [.flexibleWidth, .flexibleHeight]
		layer.zPosition = 1000 // acima da tela do Godot, que entra na janela depois
		backgroundColor = Self.cor(239, 208, 160)
		palco.clipsToBounds = true
		cena.image = quarto ? Self.noHorario(Self.imagem("room")) : Self.imagem(filhote ? "puppy" : "farm")
		cena.layer.anchorPoint = .zero
		addSubview(palco)
		palco.addSubview(cena)
		if quarto {
			escuro.type = .radial
			escuro.colors = [Self.cor(52, 18, 36, 0).cgColor, Self.cor(52, 18, 36, 0.665).cgColor]
			escuro.locations = [NSNumber(value: 90.0 / 350.0), 1]
			palco.layer.addSublayer(escuro)
			sombra.type = .radial
			sombra.startPoint = CGPoint(x: 0.5, y: 0.5)
			sombra.endPoint = CGPoint(x: 1, y: 1)
			sombra.colors = [Self.cor(86, 36, 8, 0.5).cgColor, Self.cor(86, 36, 8, 0).cgColor]
			palco.layer.addSublayer(sombra)
			caixinha.image = Self.imagem("box")
			caixinha.layer.anchorPoint = CGPoint(x: 0.5, y: 0.96)
			palco.addSubview(caixinha)
		}
		logo.image = Self.imagem("logo")
		logo.contentMode = .scaleAspectFit
		addSubview(logo)
		trilho.image = Self.imagem("track")
		cheio.image = Self.imagem("fill")
		recorte.backgroundColor = UIColor.black.cgColor
		recorte.anchorPoint = CGPoint(x: 0, y: 0.5)
		cheio.layer.mask = recorte
		faixa.clipsToBounds = true
		brilho.startPoint = CGPoint(x: 0, y: 0.5)
		brilho.endPoint = CGPoint(x: 1, y: 0.5)
		brilho.colors = [0, 0.75, 0].map { UIColor(white: 1, alpha: $0).cgColor }
		faixa.layer.addSublayer(brilho)
		texto.textAlignment = .center
		texto.text = "Preparando o cantinho do Tiro…"
		texto.textColor = Self.cor(255, 243, 220)
		// Creme com contorno escuro: legível sobre o quarto e sobre a madeira das ilustrações.
		texto.layer.shadowColor = Self.cor(44, 15, 2).cgColor
		texto.layer.shadowOffset = CGSize(width: 0, height: 1)
		texto.layer.shadowRadius = 2
		texto.layer.shadowOpacity = 1
		[trilho, cheio, faixa, texto].forEach(base.addSubview)
		addSubview(base)
		isAccessibilityElement = true
		accessibilityLabel = "As Aventuras de Tiro Tiro. Preparando o cantinho do Tiro."
	}

	required init?(coder: NSCoder) { nil }

	// Palette.PET_SUNSET / PET_NIGHT, nas horas do PetScreen: o quarto não muda de cor quando o jogo aparece.
	private static func noHorario(_ imagem: UIImage?) -> UIImage? {
		let hora = Calendar.current.component(.hour, from: Date())
		guard let imagem = imagem, hora >= 17 || hora < 6 else { return imagem }
		let tom = hora >= 19 || hora < 6 ? cor(107, 133, 189) : cor(255, 212, 168)
		let formato = UIGraphicsImageRendererFormat()
		formato.scale = 1
		formato.opaque = true
		let area = CGRect(origin: .zero, size: imagem.size)
		return UIGraphicsImageRenderer(size: imagem.size, format: formato).image { folha in
			imagem.draw(in: area)
			tom.setFill()
			folha.fill(area, blendMode: .multiply)
		}
	}

	// As mesmas contas do jogo: a tela vale 360x780 "unidades" ou mais. extra = quanto a barra de abas cresce em tela larga.
	private var medida: (u: CGFloat, h: CGFloat, extra: CGFloat) {
		let u = min(bounds.width / 360, bounds.height / 780)
		return (u, bounds.height / u, max(0, (bounds.width / u * 311 / 1080).rounded() - 104))
	}

	override func layoutSubviews() {
		super.layoutSubviews()
		guard !saindo, bounds.size != montado, bounds.width > 0 else { return }
		montado = bounds.size
		CATransaction.begin()
		CATransaction.setDisableActions(true)
		let (u, h, extra) = medida
		let largura = quarto ? bounds.width : min(bounds.width, bounds.height * 0.7)
		palco.frame = CGRect(x: (bounds.width - largura) / 2, y: 0, width: largura, height: bounds.height)
		let tamanho = cena.image?.size ?? CGSize(width: 941, height: 1672)
		let z = max(largura / tamanho.width, bounds.height / tamanho.height)
		cena.bounds = CGRect(x: 0, y: 0, width: tamanho.width * z, height: tamanho.height * z)
		cena.layer.position = CGPoint(x: (largura - tamanho.width * z) / 2, y: (bounds.height - tamanho.height * z) / 2)
		if quarto {
			let chao = h - 192 - extra // base da caixa
			let meio = CGPoint(x: 0.5, y: (chao - 90) * u / bounds.height)
			escuro.frame = palco.bounds
			escuro.startPoint = meio
			escuro.endPoint = CGPoint(x: meio.x + 350 * u / largura, y: meio.y + 350 * u / bounds.height)
			sombra.frame = CGRect(x: largura / 2 - 136 * u, y: (chao - 19) * u, width: 272 * u, height: 36 * u)
			caixinha.bounds = CGRect(x: 0, y: 0, width: 323 * u, height: 328 * u)
			caixinha.layer.position = CGPoint(x: largura / 2, y: (chao - 317.4 + 328 * 0.96) * u)
		}
		logo.frame = CGRect(x: bounds.width / 2 - 162 * u, y: 26 * u, width: 324 * u, height: 138.5 * u)
		let larga = 288 * u, alta = larga / 10
		texto.font = Self.letra(min(18, max(12, 14 * u)))
		let linha = (texto.font.lineHeight * 1.1).rounded(.up)
		let altura = alta + 8 + linha
		base.frame = CGRect(x: (bounds.width - larga) / 2, y: bounds.height - max(23 * u, window?.safeAreaInsets.bottom ?? 0) - altura, width: larga, height: altura)
		trilho.frame = CGRect(x: 0, y: 0, width: larga, height: alta)
		cheio.frame = CGRect(x: larga * 0.033, y: alta * 0.27, width: larga * 0.934, height: alta * 0.46)
		faixa.frame = cheio.frame
		faixa.layer.cornerRadius = cheio.frame.height / 2
		brilho.frame = CGRect(x: 0, y: 0, width: cheio.frame.width * 0.34, height: cheio.frame.height)
		recorte.bounds = CGRect(origin: .zero, size: cheio.bounds.size)
		recorte.position = CGPoint(x: 0, y: cheio.bounds.midY)
		texto.frame = CGRect(x: -20, y: alta + 8, width: larga + 40, height: linha)
		CATransaction.commit()
		anima(u)
	}

	private static func letra(_ tamanho: CGFloat) -> UIFont {
		let comum = UIFont.systemFont(ofSize: tamanho, weight: .bold)
		guard let redonda = comum.fontDescriptor.withDesign(.rounded) else { return comum }
		return UIFont(descriptor: redonda, size: tamanho)
	}

	private func poe(_ animacao: CAAnimation, em camada: CALayer, _ nome: String) {
		animacao.isRemovedOnCompletion = false // continua se a pessoa sair do app e voltar
		animacao.fillMode = .both
		camada.add(animacao, forKey: nome)
	}

	// A barra enche no tempo que o jogo levou para abrir da última vez, e para perto do fim até ele avisar.
	private func anima(_ u: CGFloat) {
		let passado = CACurrentMediaTime() - inicio
		let guardado = UserDefaults.standard.double(forKey: "abertura_segundos")
		let enche = CABasicAnimation(keyPath: "transform.scale.x")
		enche.fromValue = 0.04
		enche.toValue = 0.93
		enche.duration = guardado > 0 ? min(max(guardado, 1), 30) : 6
		enche.beginTime = recorte.convertTime(CACurrentMediaTime(), from: nil) - passado
		enche.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.5, 0.5, 1)
		poe(enche, em: recorte, "enche")
		guard !calmo else { brilho.isHidden = true; return }
		let passa = CABasicAnimation(keyPath: "transform.translation.x")
		passa.fromValue = -1.1 * brilho.frame.width
		passa.toValue = 4 * brilho.frame.width
		passa.duration = 1.25
		passa.repeatCount = .infinity
		poe(passa, em: brilho, "passa")
		guard quarto else { return }
		let balanca = CAKeyframeAnimation(keyPath: "transform")
		balanca.values = [(0, 0), (-1.24, -2.2), (1.24, 2), (-0.93, -1.6), (0.62, 1), (0, 0), (0, 0)].map { (lado: CGFloat, graus: CGFloat) in
			NSValue(caTransform3D: CATransform3DRotate(CATransform3DMakeTranslation(lado / 100 * 323 * u, 0, 0), graus * .pi / 180, 0, 0, 1))
		}
		balanca.keyTimes = [0, 0.038, 0.077, 0.115, 0.153, 0.192, 1]
		balanca.timingFunctions = Array(repeating: CAMediaTimingFunction(name: .easeInEaseOut), count: 6)
		balanca.duration = 2.3
		balanca.repeatCount = .infinity
		balanca.beginTime = caixinha.layer.convertTime(CACurrentMediaTime(), from: nil) + 0.65
		poe(balanca, em: caixinha.layer, "balanca")
	}

	// O iPhone abre mostrando só o logo no meio (300 pontos): ele sobe para o lugar enquanto a cena aparece.
	private func chega() {
		guard !calmo else { return }
		let meio = UIScreen.main.bounds.height / 2 - (window?.frame.minY ?? 0)
		let sobe = CABasicAnimation(keyPath: "transform")
		sobe.fromValue = CATransform3DScale(CATransform3DMakeTranslation(0, meio - logo.center.y, 0), 300 / logo.bounds.width, 300 / logo.bounds.width, 1)
		sobe.toValue = CATransform3DIdentity
		sobe.duration = 0.55
		sobe.timingFunction = CAMediaTimingFunction(controlPoints: 0.4, 0, 0.2, 1)
		logo.layer.add(sobe, forKey: "chega")
		for camada in [palco.layer, base.layer] {
			let surge = CABasicAnimation(keyPath: "opacity")
			surge.fromValue = 0
			surge.toValue = 1
			surge.duration = 0.35
			camada.add(surge, forKey: "chega")
		}
	}

	private func espera() {
		let pasta = open(Self.caixa.path, O_EVTONLY)
		if pasta >= 0 {
			let novo = DispatchSource.makeFileSystemObjectSource(fileDescriptor: pasta, eventMask: .write, queue: .main)
			novo.setEventHandler { [weak self] in
				guard FileManager.default.fileExists(atPath: Self.caixa.appendingPathComponent("pronto").path) else { return }
				self?.sai(avisado: true)
			}
			novo.setCancelHandler { close(pasta) }
			novo.resume()
			vigia = novo
		}
		DispatchQueue.main.asyncAfter(deadline: .now() + (pasta >= 0 ? Self.desistencia : 8)) { [weak self] in self?.sai(avisado: false) }
	}

	private func sai(avisado: Bool) {
		guard !saindo else { return }
		saindo = true
		vigia?.cancel()
		let levou = CACurrentMediaTime() - inicio
		NSLog("Abertura: %@ em %.1f s", avisado ? "pronta" : "sem aviso", levou)
		if avisado { UserDefaults.standard.set(levou, forKey: "abertura_segundos") }
		isUserInteractionEnabled = false // o toque já passa para o jogo enquanto a tela sai
		guard !calmo else { return some() }
		let fim = CABasicAnimation(keyPath: "transform.scale.x")
		fim.fromValue = recorte.presentation()?.value(forKeyPath: "transform.scale.x") ?? 0.93
		fim.toValue = 1
		fim.duration = 0.18
		poe(fim, em: recorte, "enche")
		// A barra termina de encher antes de tudo sair. Marca a saída inteira já: os primeiros quadros do jogo são
		// pesados e um relógio do app atrasaria.
		despede(CACurrentMediaTime() + 0.2)
		CATransaction.flush()
		NSLog("Abertura: saída marcada")
	}

	private func despede(_ hora: CFTimeInterval) {
		let (u, h, extra) = medida
		let entra = CAMediaTimingFunction(name: .easeIn)
		let desce = CABasicAnimation(keyPath: "transform.translation.y")
		desce.toValue = 60 * u
		let apaga = CABasicAnimation(keyPath: "opacity")
		apaga.toValue = 0
		for passo in [desce, apaga] {
			passo.beginTime = base.layer.convertTime(hora, from: nil)
			passo.duration = 0.32
			passo.timingFunction = entra
			poe(passo, em: base.layer, passo.keyPath!)
		}
		let voa = CAKeyframeAnimation(keyPath: "transform")
		voa.values = [CATransform3DIdentity, CATransform3DScale(CATransform3DMakeTranslation(0, 14 * u, 0), 1.03, 1.03, 1), CATransform3DMakeTranslation(0, -210 * u, 0)]
		voa.keyTimes = [0, 0.3, 1]
		voa.timingFunction = entra
		voa.beginTime = logo.layer.convertTime(hora, from: nil)
		voa.duration = 0.52
		poe(voa, em: logo.layer, "voa")
		if quarto {
			caixinha.layer.removeAnimation(forKey: "balanca")
			let clareia = CABasicAnimation(keyPath: "opacity")
			clareia.toValue = 0.79
			clareia.beginTime = escuro.convertTime(hora, from: nil)
			clareia.duration = 0.42
			poe(clareia, em: escuro, "clareia")
			let solta = CABasicAnimation(keyPath: "opacity")
			solta.toValue = 0
			solta.beginTime = layer.convertTime(hora, from: nil) + 0.52
			solta.duration = 0.2
			poe(solta, em: layer, "solta")
			return some(em: 0.94)
		}
		// A ilustração aproxima o rostinho até a cabeça do Tiro na home e se desfaz por cima do jogo.
		backgroundColor = .clear
		let z = cena.bounds.width / (cena.image?.size.width ?? 941)
		let canto = cena.layer.position
		let alvo = CGPoint(x: palco.bounds.midX, y: (h - 364 - extra) * u)
		func perto(_ s: CGFloat) -> CATransform3D {
			CATransform3DScale(CATransform3DMakeTranslation(alvo.x - canto.x - rosto.x * z * s, alvo.y - canto.y - rosto.y * z * s, 0), s, s, 1)
		}
		let curva = CAMediaTimingFunction(controlPoints: 0.5, 0, 0.3, 1)
		let chega = CAKeyframeAnimation(keyPath: "transform")
		chega.values = [CATransform3DIdentity, perto(1.85), perto(1.85 * 1.06)]
		let some = CAKeyframeAnimation(keyPath: "opacity")
		some.values = [1, 1, 0]
		for passo in [chega, some] {
			passo.keyTimes = [0, 0.72, 1]
			passo.timingFunction = curva
			passo.beginTime = cena.layer.convertTime(hora, from: nil) + 0.26
			passo.duration = 0.9
			poe(passo, em: cena.layer, passo.keyPath!)
		}
		self.some(em: 1.38)
	}

	private func some(em segundos: Double = 0) {
		DispatchQueue.main.asyncAfter(deadline: .now() + segundos) { [self] in
			removeFromSuperview()
			Self.atual = nil
			NSLog("Abertura: saiu")
		}
	}
}

@_cdecl("tiro_abertura")
public func tiroAbertura() {
	AberturaDoTiro.liga()
}
