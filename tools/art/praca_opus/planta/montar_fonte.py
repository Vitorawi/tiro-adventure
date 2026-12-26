#!/usr/bin/env python3
"""Leva a primeira prévia (previa/) para dentro da planta, sem refazer nada.

A cena é a mesma, linha por linha. Só mudam os nomes que brigariam com os da planta
(os ids e as duas variáveis globais), e entram três portinhas: continuar, noite e tamanho.
Grava pagina/fonte_perto.js e pagina/arte_perto.js. Rode de novo se a prévia mudar.
"""
from pathlib import Path

AQUI = Path(__file__).resolve().parent
PREVIA, PAGINA = AQUI.parent / "previa", AQUI / "pagina"

TROCAS = [
    ("getElementById('cena')", "getElementById('perto-cena')"),
    ("getElementById('dica')", "getElementById('perto-dica')"),
    ("getElementById('espera')", "getElementById('perto-espera')"),
    # parada, a cena não gasta nada; ao voltar, o relógio recomeça de agora
    ("parar() { manual = true; },",
     "parar() { manual = true; }, continuar() { if (!manual) return; manual = false; requestAnimationFrame((t) => { antes = t; requestAnimationFrame(roda); }); },\n"
     "  noite(v) { if (v !== undefined) noite = noiteAlvo = v ? 1 : 0; return !!noiteAlvo; }, passo, desenha, fonte: () => ({ x: (FONTE.x - cam) * S, y: fy(560) * S, u: S, W, meio: FONTE.x - VW / 2 }),\n "),
]


def main() -> None:
    cena = (PREVIA / "cena.js").read_text(encoding="utf-8")
    for de, para in TROCAS:
        if cena.count(de) != 1:
            raise SystemExit(f"a prévia mudou: não achei uma vez só {de!r}")
        cena = cena.replace(de, para)
    cena = cena.replace("window.PRACA", "window.FONTINHA").replace("ARTE", "ARTE_PERTO")
    (PAGINA / "fonte_perto.js").write_text("// Gerado por montar_fonte.py a partir de previa/cena.js. Não edite aqui.\n" + cena, encoding="utf-8")
    arte = (PREVIA / "arte.js").read_text(encoding="utf-8")
    (PAGINA / "arte_perto.js").write_text(arte.replace("window.ARTE", "window.ARTE_PERTO", 1), encoding="utf-8")


if __name__ == "__main__":
    main()
