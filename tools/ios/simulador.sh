#!/bin/bash
# Abre o jogo num iPhone simulado e tira fotos (build/ios-fotos). Só roda no Mac.
set -euo pipefail
cd "$(dirname "$0")/../.."
FOTOS="$PWD/build/ios-fotos"; mkdir -p "$FOTOS"
xcodebuild build -project build/ios/TiroAdventure.xcodeproj -scheme TiroAdventure -configuration Release \
	-sdk iphonesimulator -destination "generic/platform=iOS Simulator" -derivedDataPath build/ios-sim \
	ARCHS=arm64 CODE_SIGNING_ALLOWED=NO > "$FOTOS/montagem.log" 2>&1 || { tail -60 "$FOTOS/montagem.log"; exit 1; }
APP="$(find build/ios-sim/Build/Products -name TiroAdventure.app -type d | head -1)"
ID="$(xcrun simctl list devices available -j | python3 -c "
import json, sys
ios = [d for nome, lista in json.load(sys.stdin)['devices'].items() if 'iOS' in nome for d in lista if 'iPhone' in d['name']]
bons = [d for d in ios if 'Pro' in d['name']] or ios
print(bons[0]['udid'])")"
xcrun simctl bootstatus "$ID" -b
xcrun simctl install "$ID" "$APP"
xcrun simctl launch --stdout="$FOTOS/jogo.log" --stderr="$FOTOS/jogo-erros.log" "$ID" com.vitorawi.tiroadventure
for i in 1 2 3 4; do sleep 15; xcrun simctl io "$ID" screenshot "$FOTOS/foto$i.png"; done
xcrun simctl listapps "$ID" >/dev/null
tail -40 "$FOTOS/jogo.log" "$FOTOS/jogo-erros.log" || true
xcrun simctl terminate "$ID" com.vitorawi.tiroadventure || { echo "O jogo fechou sozinho."; exit 1; }
