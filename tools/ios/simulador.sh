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
ID="$(xcrun simctl list devices available -j | python3 -c "
import json, sys
ios = [d for nome, lista in json.load(sys.stdin)['devices'].items() if 'iOS' in nome for d in lista if 'iPhone' in d['name']]
bons = [d for d in ios if 'Pro' in d['name']] or ios
print(bons[0]['udid'])")"
xcrun simctl bootstatus "$ID" -b
xcrun simctl install "$ID" "$APP"
xcrun simctl launch --stdout="$FOTOS/jogo.log" --stderr="$FOTOS/jogo-erros.log" "$ID" com.vitorawi.tiroadventure
for i in 1 2 3 4; do sleep 20; xcrun simctl io "$ID" screenshot "$FOTOS/foto$i.png"; done
# Fotos pequenas também no registro da rodada, para quem não consegue baixar o arquivo.
for i in 1 2 4; do
	sips -Z 1000 -s format jpeg -s formatOptions 60 "$FOTOS/foto$i.png" --out "$FOTOS/foto$i.jpg" >/dev/null
	echo "FOTO$i $(base64 -i "$FOTOS/foto$i.jpg" | tr -d '\n')"
done
xcrun simctl listapps "$ID" >/dev/null
tail -40 "$FOTOS/jogo.log" "$FOTOS/jogo-erros.log" || true
xcrun simctl terminate "$ID" com.vitorawi.tiroadventure || { echo "O jogo fechou sozinho."; exit 1; }
