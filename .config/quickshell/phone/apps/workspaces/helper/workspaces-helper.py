#!/usr/bin/env python3
"""Workspaces do Hyprland para o Quickshell Phone.

Comandos:
  workspaces-helper.py list
      -> WS {"workspaces": [...], "ativo": 1, "monitores": 1}   ou   ERROR msg
  workspaces-helper.py move --to ALVO --windows 0xaaa,0xbbb [--follow]
      ALVO: número (3), "empty" (primeiro vazio), "special:nome"
      -> MOVED <n> <alvo-resolvido>   ou   ERROR msg

Lê o estado com `hyprctl -j` (JSON). Move com a API Lua do Hyprland >= 0.55:
  hyprctl dispatch 'hl.dsp.window.move({ workspace = "3", follow = false, window = "address:0x.." })'
e, se isso falhar, tenta os dispatchers antigos (movetoworkspacesilent).
"""

from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys
import zlib
from typing import Any

TIMEOUT = 5
RE_ADDR = re.compile(r"^0x[0-9a-fA-F]+$")
RE_TARGET = re.compile(r"^(\d{1,4}|empty|special:[A-Za-z0-9_-]{1,32})$")


def run(args: list[str]) -> tuple[int, str]:
    try:
        r = subprocess.run(args, capture_output=True, text=True, timeout=TIMEOUT)
    except FileNotFoundError:
        raise RuntimeError("hyprctl não encontrado no PATH.")
    except subprocess.TimeoutExpired:
        raise RuntimeError("hyprctl demorou demais para responder.")
    return r.returncode, (r.stdout + r.stderr).strip()


def hypr_json(*args: str) -> Any:
    code, out = run(["hyprctl", "-j", *args])
    if code != 0:
        raise RuntimeError(f"hyprctl {' '.join(args)} falhou: {out[:120]}")
    try:
        return json.loads(out)
    except json.JSONDecodeError:
        raise RuntimeError(f"Resposta inválida de hyprctl {' '.join(args)}.")


# ------------------------------------------------------------------ list
def monitor_rect(m: dict) -> dict[str, float]:
    scale = float(m.get("scale") or 1) or 1.0
    w, h = float(m.get("width", 0)), float(m.get("height", 0))
    if int(m.get("transform", 0)) % 2 == 1:  # girado 90/270
        w, h = h, w
    return {"x": float(m.get("x", 0)), "y": float(m.get("y", 0)), "w": w / scale, "h": h / scale}


def build_list() -> dict[str, Any]:
    monitors = hypr_json("monitors")
    if not monitors:
        raise RuntimeError("Nenhum monitor retornado pelo Hyprland.")
    by_id = {m.get("id"): monitor_rect(m) for m in monitors}
    first = monitor_rect(monitors[0])

    workspaces = hypr_json("workspaces")
    clients = [c for c in hypr_json("clients") if c.get("mapped", True)]
    try:
        active = int(hypr_json("activeworkspace").get("id", 0))
    except (RuntimeError, AttributeError, ValueError):
        active = 0

    out = []
    for ws in workspaces:
        wid = int(ws.get("id", 0))
        name = str(ws.get("name", wid))
        special = wid < 0 or name.startswith("special:")
        rect = by_id.get(ws.get("monitorID"), first)

        wins = []
        for c in clients:
            if int(c.get("workspace", {}).get("id", 9999)) != wid:
                continue
            at, size = c.get("at", [0, 0]), c.get("size", [0, 0])
            cls = str(c.get("class") or c.get("initialClass") or "")
            wins.append({
                "addr": str(c.get("address", "")),
                "title": str(c.get("title") or cls or "(sem título)"),
                "class": cls,
                "x": at[0] - rect["x"], "y": at[1] - rect["y"],
                "w": size[0], "h": size[1],
                "floating": bool(c.get("floating")),
                "fullscreen": int(c.get("fullscreen") or 0) > 0,
                "hue": (zlib.crc32(cls.lower().encode()) % 360) / 360.0,
            })
        # tiled primeiro (de baixo), flutuantes por cima; ordem esquerda -> direita
        wins.sort(key=lambda w: (w["floating"], round(w["x"] / 40), w["y"]))

        # caixa de visão: monitor + qualquer janela fora da tela (layout scrolling)
        vx0 = min([0.0] + [w["x"] for w in wins])
        vy0 = min([0.0] + [w["y"] for w in wins])
        vx1 = max([rect["w"]] + [w["x"] + w["w"] for w in wins])
        vy1 = max([rect["h"]] + [w["y"] + w["h"] for w in wins])

        if special:
            rot = "★ " + (name.split(":", 1)[1] if ":" in name else name)
        else:
            rot = name
        out.append({
            "id": wid, "name": name, "rotulo": rot, "special": special,
            "monitor": str(ws.get("monitor", "")), "ativo": wid == active,
            "mw": rect["w"], "mh": rect["h"],
            "vx": vx0, "vy": vy0, "vw": vx1 - vx0, "vh": vy1 - vy0,
            "windows": wins,
        })
    out.sort(key=lambda w: (w["special"], w["id"] if not w["special"] else 0, w["name"]))
    return {"workspaces": out, "ativo": active, "monitores": len(monitors)}


def cmd_list(_: argparse.Namespace) -> int:
    try:
        print("WS " + json.dumps(build_list(), ensure_ascii=False))
    except RuntimeError as e:
        print(f"ERROR {e}")
    return 0


# ------------------------------------------------------------------ move
def ok(out: str) -> bool:
    low = out.lower()
    return "error" not in low and "invalid" not in low and "unknown" not in low and "fail" not in low


def dispatch(arg: str) -> tuple[bool, str]:
    code, out = run(["hyprctl", "dispatch", arg])
    return code == 0 and ok(out), out


def first_free_id() -> int:
    used = {int(w.get("id", 0)) for w in hypr_json("workspaces")}
    n = 1
    while n in used:
        n += 1
    return n


def move_one(addr: str, target: str, follow: bool) -> tuple[bool, str]:
    # 1) API Lua (Hyprland >= 0.55)
    lua = ('hl.dsp.window.move({ workspace = "%s", follow = false, window = "address:%s" })'
           % (target, addr))
    good, out = dispatch(lua)
    if good:
        return True, ""
    # 2) dispatchers antigos
    good2, out2 = dispatch(f"movetoworkspacesilent {target},address:{addr}")
    if good2:
        return True, ""
    return False, (out or out2)[:160]


def cmd_move(args: argparse.Namespace) -> int:
    target = args.to.strip()
    addrs = [a.strip() for a in args.windows.split(",") if a.strip()]
    if not RE_TARGET.match(target):
        print("ERROR Destino inválido.")
        return 0
    if not addrs or not all(RE_ADDR.match(a) for a in addrs):
        print("ERROR Endereço de janela inválido.")
        return 0
    try:
        if target == "empty":
            target = str(first_free_id())  # resolve uma vez só, para todas irem juntas
        moved, erro = 0, ""
        for a in addrs:
            good, err = move_one(a, target, args.follow)
            if good:
                moved += 1
            elif not erro:
                erro = err
        if moved == 0:
            print(f"ERROR Nenhuma janela foi movida. {erro}".strip())
            return 0
        if args.follow:
            if target.startswith("special:"):
                dispatch('hl.dsp.workspace.toggle_special("%s")' % target.split(":", 1)[1])
            else:
                dispatch('hl.dsp.focus({ workspace = "%s" })' % target)
        extra = f" ({len(addrs) - moved} falharam)" if moved < len(addrs) else ""
        print(f"MOVED {moved} {target}{extra}")
    except RuntimeError as e:
        print(f"ERROR {e}")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest="cmd", required=True)
    sub.add_parser("list").set_defaults(fn=cmd_list)
    m = sub.add_parser("move")
    m.add_argument("--to", required=True)
    m.add_argument("--windows", required=True)
    m.add_argument("--follow", action="store_true")
    m.set_defaults(fn=cmd_move)
    a = ap.parse_args()
    return a.fn(a)


if __name__ == "__main__":
    sys.exit(main())
