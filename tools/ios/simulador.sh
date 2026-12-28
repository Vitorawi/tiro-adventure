#!/bin/bash
# Abre o jogo num iPhone simulado e tira fotos (build/ios-fotos). Só roda num Mac Intel:
# o motor do Godot para o simulador é x86_64.
set -euo pipefail
cd "$(dirname "$0")/../.."
FOTOS="$PWD/build/ios-fotos"; mkdir -p "$FOTOS"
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
bons = [d for d in ios if 'Pro' in d['name']] or ios
print(bons[0]['udid'])")"
xcrun simctl bootstatus "$ID" -b
xcrun simctl install "$ID" "$APP"
xcrun simctl launch --stdout="$FOTOS/jogo.log" --stderr="$FOTOS/jogo-erros.log" "$ID" com.vitorawi.tiroadventure
for i in 1 2 3 4; do sleep 20; xcrun simctl io "$ID" screenshot "$FOTOS/foto$i.png"; done
# A fonte de perto (tools/ios/FonteDePerto.swift): faz o pedido no lugar do jogo, espera a cena e fecha.
DOCS="$(xcrun simctl get_app_container "$ID" com.vitorawi.tiroadventure data)/Documents"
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
