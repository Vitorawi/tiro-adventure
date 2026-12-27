
// Tiro Adventure: a tela do jogo começa abaixo do recorte da câmera (como no app da tela inicial do Safari), com a
// faixa de cima preta. Entra no projeto do Xcode por tools/ios/projeto.sh.
import UIKit

private var alturaDoRecorte: CGFloat = 0

private func encaixarJanela() {
	for cena in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) {
		guard let janela = cena.windows.first(where: { $0.windowLevel == .normal && $0.rootViewController != nil }) else { continue }
		// Depois de encaixada, a janela já não encosta no recorte e o valor volta a zero: vale o maior visto.
		alturaDoRecorte = max(alturaDoRecorte, janela.safeAreaInsets.top)
		let tela = cena.screen.bounds
		let alvo = CGRect(x: 0, y: alturaDoRecorte, width: tela.width, height: tela.height - alturaDoRecorte)
		if janela.frame != alvo { janela.frame = alvo }
	}
}

@_cdecl("tiro_area_segura")
public func tiroAreaSegura() {
	for aviso in [UIWindow.didBecomeVisibleNotification, UIWindow.didBecomeKeyNotification, UIApplication.didBecomeActiveNotification] {
		NotificationCenter.default.addObserver(forName: aviso, object: nil, queue: .main) { _ in
			encaixarJanela()
			// A área segura só fica pronta depois da primeira montagem da tela.
			DispatchQueue.main.async { encaixarJanela() }
		}
	}
}
