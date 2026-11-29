"""Autoteste do perf_report.py com uma gravação sintética (sem Godot).

  py -X utf8 -I tools\\perf_report_selftest.py
"""
import json
import os
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import perf_report  # noqa: E402


def make_data():
    buckets = []
    for t in range(40):
        slow = t in (10, 11, 25)
        buckets.append({
            "t": t, "frames": 20 if slow else 58, "avg": 50.0 if slow else 17.2, "max": 400.0 if t == 25 else (120.0 if slow else 24.0),
            "o33": 3 if slow else 0, "o50": 2 if slow else 0, "o100": 1 if slow else 0, "o250": 1 if t == 25 else 0,
            "proc_avg": 8.0, "proc_max": 90.0 if slow else 12.0, "fps": 58,
            "objects": 20000 + t * 300, "nodes": 2000 + t * 40, "orphans": 0 if t < 20 else 60,
            "draw_calls": 120, "render_objects": 300, "primitives": 4000,
            "video_mem": 30 * 1048576 + t * 1048576, "texture_mem": 20 * 1048576, "buffer_mem": 1048576, "mem_static": 0,
            "state_changed": 4 if slow else 1, "saves": 2 if slow else 0, "save_bytes": 600000 if slow else 0, "save_ms": 120.0 if slow else 0.0,
            "motion": 5, "tab": "map", "world": "farm" if t >= 10 else "house", "sheet": t == 25, "tray": "", "modal": False,
            "sections": {"save": [2, 120.0, 70.0], "save.write": [2, 30.0, 18.0], "save.to_dict": [2, 60.0, 35.0], "save.stringify": [2, 30.0, 17.0]} if slow else {"room.process": [58, 5.0, 0.3]},
        })
    slow_frames = [
        {"t": 10.5, "ms": 120.0, "proc": 100.0, "tab": "map", "world": "farm", "sheet": False, "tray": "", "modal": False, "secs": [["save", 70.0], ["save.write", 18.0]]},
        {"t": 25.2, "ms": 400.0, "proc": 20.0, "tab": "map", "world": "farm", "sheet": True, "tray": "", "modal": False, "secs": [["sheet.open", 15.0]]},
    ]
    events = [
        {"t": 0.0, "k": "app", "n": "start"},
        {"t": 10.2, "k": "press", "n": "", "d": [100, 200]},
        {"t": 25.0, "k": "signal", "n": "sheet_requested", "d": "Horta"},
        {"t": 25.5, "k": "user_mark", "n": "travou", "d": {"tab": "map", "world": "farm", "sheet": True, "tray": "", "modal": False}},
    ]
    return {
        "schema": 1,
        "header": {"version": "test", "channel": "dev", "os": "iOS", "model": "iPhone", "godot": "4.7.2", "duration": 40.0, "stopped_by": "user",
                   "state": {"upgrades": 12, "plots": 6, "animals": 2, "save_bytes": 600000}, "dropped": {"events": 0, "slow": 0}},
        "buckets": buckets, "slow": slow_frames, "events": events,
        "web": {"device": {"user_agent": "UA", "standalone": True, "dpr": 3}, "raf": {"buckets": {"0": {"n": 50, "sum": 900, "max": 30, "o33": 0, "o50": 0, "o100": 0, "o250": 0}},
                                                                                   "long": [[10500, 118], [25200, 420], [30000, 200]], "events": []}},
        "summary": {},
    }


def main():
    failures = 0

    def check(ok, message):
        nonlocal failures
        if not ok:
            failures += 1
            print("FALHA:", message)

    data = make_data()
    report = perf_report.build_report(data, "sintetico")
    check("iPhone" in report and "app instalado: True" in report, "cabeçalho com aparelho e navegador")
    check("FPS e travadas" in report and "3/40" in report, "3 segundos travados em 40")
    check("map / farm" in report, "contexto de mundo")
    check("sheet.open" in report and "20 piores quadros" in report, "piores quadros")
    check("sim (118 ms)" in report, "navegador viu o quadro lento")
    check("Marcações do jogador" in report and "25.5 s" in report, "marcações")
    check("save.write" in report and "Onde o save gasta" in report, "saves")
    check("possível vazamento" in report and "nós órfãos" in report, "vazamento detectado")
    check("vistos só pelo navegador: **1** de 3" in report, "quadro só do navegador")
    check("Processo Godot" in report, "coluna do processo Godot")
    # Arquivo de ponta a ponta
    with tempfile.TemporaryDirectory() as tmp:
        src = os.path.join(tmp, "perf_teste.json")
        out = os.path.join(tmp, "saida", "perf_teste.md")
        with open(src, "w", encoding="utf-8") as f:
            json.dump(data, f)
        code = perf_report.main([src, "--out", out])
        check(code == 0 and os.path.getsize(out) > 500, "grava o markdown")
    # Gravação vazia não quebra
    empty = {"schema": 1, "header": {}, "buckets": [], "slow": [], "events": [], "web": {}}
    try:
        perf_report.build_report(empty, "vazio")
    except Exception as e:  # noqa: BLE001
        check(False, f"gravação vazia quebrou: {e!r}")
    print("PERF REPORT SELFTEST:", "PASS" if failures == 0 else f"FAIL ({failures})")
    return 0 if failures == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
