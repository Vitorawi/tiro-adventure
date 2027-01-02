#!/bin/bash
# Assina o app já montado e envia ao TestFlight. Só roda no Mac do GitHub, com os quatro segredos do repositório.
# A assinatura fica guardada na Apple (chave com acesso de Admin): nenhum certificado passa por aqui.
set -euo pipefail
: "${APPLE_TEAM_ID:?}" "${ASC_KEY_ID:?}" "${ASC_ISSUER_ID:?}" "${ASC_KEY_P8:?}"
ARQUIVO="$1"
# O canal vem do próprio jogo montado: dev só pode ir ao teste interno (a Apple barra no externo); prod pode ir ao externo.
CANAL="$(python3 -c 'import json; print(json.load(open("game/data/version.json"))["channel"])')"
case "$CANAL" in dev) SO_INTERNO=true ;; prod) SO_INTERNO=false ;; *) echo "Canal desconhecido: $CANAL"; exit 1 ;; esac
echo "Canal $CANAL, só teste interno: $SO_INTERNO"
PASTA="$(mktemp -d)"
trap 'rm -rf "$PASTA"' EXIT
umask 077
printf '%s\n' "$ASC_KEY_P8" > "$PASTA/chave.p8"
grep -q "BEGIN PRIVATE KEY" "$PASTA/chave.p8" || { echo "O segredo ASC_KEY_P8 precisa ter o arquivo .p8 inteiro, com as linhas BEGIN e END."; exit 1; }
cat > "$PASTA/opcoes.plist" <<XML
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>method</key><string>app-store-connect</string>
	<key>destination</key><string>upload</string>
	<key>signingStyle</key><string>automatic</string>
	<key>teamID</key><string>${APPLE_TEAM_ID}</string>
	<key>manageAppVersionAndBuildNumber</key><false/>
	<key>testFlightInternalTestingOnly</key><${SO_INTERNO}/>
	<key>uploadSymbols</key><true/>
</dict>
</plist>
XML
xcodebuild -exportArchive -archivePath "$ARQUIVO" -exportPath "$PASTA/saida" -exportOptionsPlist "$PASTA/opcoes.plist" \
	-allowProvisioningUpdates -authenticationKeyPath "$PASTA/chave.p8" -authenticationKeyID "$ASC_KEY_ID" -authenticationKeyIssuerID "$ASC_ISSUER_ID"
