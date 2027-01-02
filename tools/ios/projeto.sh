#!/bin/bash
# Gera o projeto do Xcode do jogo em build/ios (funciona no Mac e no Linux; o app em si só sai no Mac).
# Uso: CANAL=dev NUMERO=12 GODOT_BIN=godot bash tools/ios/projeto.sh
# Muda version.json, export_presets.cfg, project.godot e .import da pasta: use numa cópia limpa (é o que o GitHub faz).
set -euo pipefail
cd "$(dirname "$0")/../.."
CANAL="${CANAL:-dev}"; NUMERO="${NUMERO:-1}"; GODOT_BIN="${GODOT_BIN:-godot}"; SAIDA="$PWD/build/ios"

# Mesma compressão da versão Web; no app, a arte dos minijogos e do álbum vai toda dentro do pacote.
python3 tools/web_lossy_imports.py
python3 - "$CANAL" "$NUMERO" "$(git rev-parse --short HEAD)" "$(TZ=America/Sao_Paulo date '+%d/%m %H:%M')" <<'PY'
import json, pathlib, re, sys
canal, numero, commit, data = sys.argv[1:]
assert canal in ("dev", "prod") and re.fullmatch(r"[0-9.]+", numero)
pathlib.Path("game/data/version.json").write_text(json.dumps({"version": commit, "date": data, "channel": canal}) + "\n")
preset = pathlib.Path("game/export_presets.cfg")
texto, trocas = re.subn(r'^application/version="[^"]*"', f'application/version="{numero}"', preset.read_text("utf-8"), flags=re.M)
assert trocas == 1
preset.write_text(texto, "utf-8")
# O Godot exige esta opção para iPhone; fica fora do projeto para não mexer na versão Web.
projeto = pathlib.Path("game/project.godot")
projeto.write_text(projeto.read_text("utf-8").replace("[rendering]\n", "[rendering]\n\ntextures/vram_compression/import_etc2_astc=true\n", 1), "utf-8")
PY

"$GODOT_BIN" --headless --path game --import
rm -rf "$SAIDA"; mkdir -p "$SAIDA"
"$GODOT_BIN" --headless --path game --export-release "iOS" "$SAIDA/TiroAdventure.xcodeproj"
test -s "$SAIDA/TiroAdventure.pck"

python3 tools/ios/fonte.py "$SAIDA"
cat tools/ios/AreaSegura.swift tools/ios/Abertura.swift tools/ios/FonteDePerto.swift >> "$SAIDA/TiroAdventure/dummy.swift"
cat >> "$SAIDA/TiroAdventure/dummy.cpp" <<'CPP'

extern "C" void tiro_area_segura();
extern "C" void tiro_abertura();
extern "C" void tiro_fonte_de_perto();
__attribute__((constructor)) static void tiro_ao_abrir() { tiro_area_segura(); tiro_abertura(); tiro_fonte_de_perto(); }
CPP
ls -la "$SAIDA"
