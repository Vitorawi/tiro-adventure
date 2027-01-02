#!/bin/bash
# Abre o jogo num iPhone simulado e tira fotos (build/ios-fotos). Só roda num Mac Intel:
# o motor do Godot para o simulador é x86_64.
set -euo pipefail
cd "$(dirname "$0")/../.."
FOTOS="$PWD/build/ios-fotos"; mkdir -p "$FOTOS"
# Simulado, o jogo leva minutos para abrir: só aqui a tela de carregamento espera o aviso sem desistir.
sed -i '' 's/desistencia = 120.0/desistencia = 900.0/' build/ios/TiroAdventure/dummy.swift
grep -q "desistencia = 900.0" build/ios/TiroAdventure/dummy.swift
xcodebuild build -project build/ios/TiroAdventure.xcodeproj -scheme TiroAdventure -configuration Release \
	-sdk iphonesimulator -destination "generic/platform=iOS Simulator" -derivedDataPath build/ios-sim \
	ARCHS=x86_64 CODE_SIGNING_ALLOWED=NO > "$FOTOS/montagem.log" 2>&1 || { grep -v "ld: warning" "$FOTOS/montagem.log" | tail -60; exit 1; }
APP="$(find build/ios-sim/Build/Products -name TiroAdventure.app -type d | head -1)"
# Aqui a cena é desenhada sem placa de vídeo e passa dos 15 s de espera; só nesta cópia do app ela espera mais.
sed -i '' 's/const ESPERA = 15000;/const ESPERA = 230000;/' "$APP/fonte/fonte.js"
grep -q "ESPERA = 230000" "$APP/fonte/fonte.js"
ID="$(xcrun simctl list devices available -j | python3 -c "
import json, sys
ios = [d for nome, lista in json.load(sys.stdin)['devices'].items() if 'iOS' in nome for d in lista if 'iPhone' in d['name']]
bons = [d for d in ios if d['name'].endswith('e')] or ios  # tela menor: desenha mais rápido
print(bons[0]['name'], file=sys.stderr)
print(bons[0]['udid'])")"
xcrun simctl bootstatus "$ID" -b
xcrun simctl install "$ID" "$APP"
DOCS="$(xcrun simctl get_app_container "$ID" com.vitorawi.tiroadventure data)/Documents"
plutil -p "$APP/Info.plist" | grep -i -A3 launch || true; ls "$APP"; find "$APP" -name "*.storyboardc" -exec ls -la {} \;
cat "build/ios/TiroAdventure/Launch Screen.storyboard" || true
# A tela de carregamento (tools/ios/Abertura.swift), filmada desde o toque no ícone: primeiro a da caixinha, depois uma de
# quem já joga. O vídeo sai também no registro, em pedaços (ABERTURA<n> <pedaço> <base64>).
filma() {
	xcrun simctl io "$ID" recordVideo --codec=h264 --force "$FOTOS/abertura$1.mp4" & local CAMERA=$!
	sleep 4
	rm -f "$FOTOS/jogo-erros.log"
	xcrun simctl launch --stdout="$FOTOS/jogo.log" --stderr="$FOTOS/jogo-erros.log" "$ID" com.vitorawi.tiroadventure
	for i in $(seq 300); do grep -qs "Abertura: saiu" "$FOTOS/jogo-erros.log" && break; sleep 1; done
	sleep 4; kill -INT $CAMERA; wait $CAMERA || true
	grep "Abertura:" "$FOTOS/jogo-erros.log" || true
	avconvert --preset Preset960x540 --replace --source "$FOTOS/abertura$1.mp4" --output "$FOTOS/abertura$1-p.mp4" >/dev/null || cp "$FOTOS/abertura$1.mp4" "$FOTOS/abertura$1-p.mp4"
	ls -la "$FOTOS"/abertura$1*
	base64 -i "$FOTOS/abertura$1-p.mp4" | tr -d '\n' | fold -w 30000 | awk -v n="$1" '{ print "ABERTURA" n " " NR " " $0 }'
	echo
}
filma 1
grep -q "Abertura: pronta" "$FOTOS/jogo-erros.log" || { echo "A tela de carregamento não recebeu o aviso do jogo."; exit 1; }
xcrun simctl terminate "$ID" com.vitorawi.tiroadventure; sleep 2
cat "$DOCS/abertura/fase"; echo; echo -n "teething" > "$DOCS/abertura/fase"
filma 2
grep -q "Abertura: pronta" "$FOTOS/jogo-erros.log" || echo "A segunda abertura não recebeu o aviso a tempo."
for i in 1 2 3 4; do sleep 20; xcrun simctl io "$ID" screenshot "$FOTOS/foto$i.png"; done
# A fonte de perto (tools/ios/FonteDePerto.swift): faz o pedido no lugar do jogo, espera a cena e fecha.
ls -la "$DOCS" "$DOCS/fonte" || true
pede() { echo "$1" > "$DOCS/fonte/pedido.novo" && mv "$DOCS/fonte/pedido.novo" "$DOCS/fonte/pedido"; }
FONTE=nada
if [ -f "$DOCS/fonte/app" ]; then
	# Como no jogo: a página é preparada ao entrar na Praça e aberta depois. O Mac simulando é muito lento.
	pede "9000000 prepara"; sleep 60
	pede "9000001 abre false true 1100"
	for i in $(seq 240); do
		[ -f "$DOCS/fonte/resposta" ] && { FONTE="$(cat "$DOCS/fonte/resposta")"; break; }
		sleep 1
	done
	ls -la "$DOCS/fonte"; grep "Fonte de perto" "$FOTOS/jogo-erros.log" || true
	sleep 3; xcrun simctl io "$ID" screenshot "$FOTOS/foto5.png"
	pede "9000002 fecha"; sleep 3; xcrun simctl io "$ID" screenshot "$FOTOS/foto6.png"
fi
echo "FONTE DE PERTO: $FONTE"
# Fotos pequenas também no registro da rodada, para quem não consegue baixar o arquivo.
for i in 4 5 6; do
	[ -f "$FOTOS/foto$i.png" ] || continue
	sips -Z 1000 -s format jpeg -s formatOptions 60 "$FOTOS/foto$i.png" --out "$FOTOS/foto$i.jpg" >/dev/null
	echo "FOTO$i $(base64 -i "$FOTOS/foto$i.jpg" | tr -d '\n')"
done
xcrun simctl listapps "$ID" >/dev/null
tail -40 "$FOTOS/jogo.log" "$FOTOS/jogo-erros.log" || true
xcrun simctl terminate "$ID" com.vitorawi.tiroadventure || { echo "O jogo fechou sozinho."; exit 1; }
[ "$FONTE" = "9000001 pronta" ] || { echo "A fonte de perto não abriu no app."; exit 1; }
