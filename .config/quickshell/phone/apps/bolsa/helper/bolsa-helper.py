#!/usr/bin/env python3
"""Cotações para o Quickshell Phone (AwesomeAPI, sem chave).

Comandos:
  bolsa-helper.py init [--recriar]
  bolsa-helper.py fetch [--max-age 60] [--force]

Saída de fetch (uma linha):
  BOLSA {"itens": [...], "erros": [...], "geradoEm": 0, "doCache": false, "aviso": ""}
ou
  ERROR mensagem

Config em ~/.config/quickshell-phone/bolsa.json:
  {"pares": ["USD-BRL", ...], "token": ""}
O token é opcional (sem ele a API guarda cache de 1 minuto).
Pares que a API não tiver são calculados por cruzamento via BRL (origem "calc").
Variável BOLSA_API_URL troca o endereço da API (útil para testes).
"""

from __future__ import annotations

import argparse
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path
from typing import Any

APP_DIR = Path.home() / ".config" / "quickshell-phone"
CONFIG_FILE = APP_DIR / "bolsa.json"
CACHE_FILE = APP_DIR / "bolsa-cache.json"
API_URL = os.environ.get("BOLSA_API_URL", "https://economia.awesomeapi.com.br/json/last/")
USER_AGENT = "QuickshellPhone-Bolsa/1.0"
TIMEOUT = 10

DEFAULT_CONFIG = {
    "pares": ["USD-BRL", "EUR-BRL", "USD-EUR", "JPY-BRL", "USD-JPY", "BTC-BRL", "BTC-USD"],
    "token": "",
}

NOMES = {
    "USD": "Dólar", "EUR": "Euro", "JPY": "Iene", "BTC": "Bitcoin", "BRL": "Real",
    "GBP": "Libra", "ARS": "Peso arg.", "CAD": "Dólar can.", "CHF": "Franco suíço",
    "CNY": "Yuan", "ETH": "Ethereum", "AUD": "Dólar aus.",
}


def load_config() -> dict[str, Any]:
    if not CONFIG_FILE.exists():
        write_config(DEFAULT_CONFIG)
        return dict(DEFAULT_CONFIG)
    with CONFIG_FILE.open("r", encoding="utf-8") as f:
        data = json.load(f)
    pares = data.get("pares")
    if not isinstance(pares, list) or not pares:
        raise ValueError("O campo 'pares' de bolsa.json precisa ser uma lista não vazia.")
    clean = []
    for p in pares:
        p = str(p).strip().upper().replace("/", "-")
        if len(p.split("-")) == 2 and all(p.split("-")) and p not in clean:
            clean.append(p)
    if not clean:
        raise ValueError("Nenhum par válido em bolsa.json (formato USD-BRL).")
    return {"pares": clean, "token": str(data.get("token") or "").strip()}


def write_config(cfg: dict[str, Any]) -> None:
    APP_DIR.mkdir(parents=True, exist_ok=True)
    with CONFIG_FILE.open("w", encoding="utf-8") as f:
        json.dump(cfg, f, ensure_ascii=False, indent=2)
        f.write("\n")


def http_json(pairs: list[str], token: str) -> dict[str, Any]:
    url = API_URL.rstrip("/") + "/" + ",".join(pairs)
    if token:
        url += "?" + urllib.parse.urlencode({"token": token})
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT, "Accept": "application/json"})
    with urllib.request.urlopen(req, timeout=TIMEOUT) as resp:
        data = json.loads(resp.read().decode("utf-8"))
    if not isinstance(data, dict) or "status" in data and "code" in data and "bid" not in data:
        raise ValueError(str(data.get("message", "resposta inesperada")) if isinstance(data, dict) else "resposta inesperada")
    return data


def parse_item(obj: dict[str, Any]) -> dict[str, float | int | None]:
    def num(key: str) -> float | None:
        try:
            return float(obj[key])
        except (KeyError, TypeError, ValueError):
            return None

    bid = num("bid")
    if bid is None:
        raise ValueError("sem campo bid")
    try:
        ts = int(obj.get("timestamp") or 0)
    except (TypeError, ValueError):
        ts = 0
    return {"bid": bid, "ask": num("ask"), "high": num("high"), "low": num("low"),
            "pct": num("pctChange") or 0.0, "ts": ts}


def get_pairs(pairs: list[str], token: str) -> tuple[dict[str, dict], list[dict[str, str]]]:
    """Tenta numa chamada só; se falhar, par a par. Devolve (ok, erros)."""
    ok: dict[str, dict] = {}
    erros: list[dict[str, str]] = []
    try:
        data = http_json(pairs, token)
        for p in pairs:
            raw = data.get(p.replace("-", ""))
            if isinstance(raw, dict):
                try:
                    ok[p] = parse_item(raw)
                except ValueError as e:
                    erros.append({"par": p, "erro": str(e)})
            else:
                erros.append({"par": p, "erro": "ausente na resposta"})
        return ok, erros
    except (urllib.error.URLError, TimeoutError, ValueError, json.JSONDecodeError) as first:
        if isinstance(first, urllib.error.URLError) and not isinstance(first, urllib.error.HTTPError):
            raise  # sem rede: não adianta tentar par a par
    ok, erros = {}, []
    for p in pairs:
        try:
            raw = http_json([p], token).get(p.replace("-", ""))
            if isinstance(raw, dict):
                ok[p] = parse_item(raw)
            else:
                erros.append({"par": p, "erro": "ausente na resposta"})
        except urllib.error.HTTPError as e:
            erros.append({"par": p, "erro": f"HTTP {e.code}"})
        except (urllib.error.URLError, TimeoutError, ValueError, json.JSONDecodeError) as e:
            erros.append({"par": p, "erro": str(getattr(e, "reason", e))[:60]})
    return ok, erros


def cross(a: str, b: str, legs: dict[str, dict]) -> dict | None:
    """A-B = (A-BRL) / (B-BRL)."""
    def leg(c: str) -> dict | None:
        if c == "BRL":
            return {"bid": 1.0, "pct": 0.0, "ts": 0}
        return legs.get(f"{c}-BRL")

    la, lb = leg(a), leg(b)
    if not la or not lb or not lb["bid"]:
        return None
    pct = ((1 + la["pct"] / 100) / (1 + lb["pct"] / 100) - 1) * 100
    tss = [t for t in (la["ts"], lb["ts"]) if t]
    return {"bid": la["bid"] / lb["bid"], "ask": None, "high": None, "low": None,
            "pct": pct, "ts": min(tss) if tss else 0}


def fmt(x: float | None, force_dec: int | None = None) -> str:
    if x is None:
        return "—"
    if force_dec is not None:
        dec = force_dec
    elif abs(x) >= 100:
        dec = 2
    elif abs(x) >= 1:
        dec = 4
    else:
        dec = 5
    s = f"{x:,.{dec}f}"
    return s.replace(",", "X").replace(".", ",").replace("X", ".")


def build_item(par: str, d: dict, origem: str) -> dict[str, Any]:
    a, b = par.split("-")
    dec = None
    pct = float(d["pct"])
    return {
        "par": par,
        "rotulo": f"{a}/{b}",
        "nome": f"{NOMES.get(a, a)} / {NOMES.get(b, b)}",
        "valor": d["bid"],
        "texto": fmt(d["bid"], dec),
        "compra": fmt(d["bid"], dec),
        "venda": fmt(d["ask"], dec),
        "max": fmt(d["high"], dec),
        "min": fmt(d["low"], dec),
        "pct": pct,
        "pctTexto": ("+" if pct > 0 else "") + fmt(pct, 2) + "%",
        "ts": d["ts"],
        "origem": origem,
    }


def collect(cfg: dict[str, Any]) -> dict[str, Any]:
    pares: list[str] = cfg["pares"]
    ok, erros = get_pairs(pares, cfg["token"])
    itens: dict[str, dict] = {p: build_item(p, d, "api") for p, d in ok.items()}

    # pares que a API não entregou: calcula por cruzamento via BRL
    faltando = [e["par"] for e in erros]
    if faltando:
        legs = dict(ok)
        precisa = set()
        for p in faltando:
            for c in p.split("-"):
                if c != "BRL" and f"{c}-BRL" not in legs:
                    precisa.add(f"{c}-BRL")
        if precisa:
            try:
                extra, _ = get_pairs(sorted(precisa), cfg["token"])
                legs.update(extra)
            except (urllib.error.URLError, TimeoutError):
                pass
        restantes = []
        for e in erros:
            a, b = e["par"].split("-")
            d = cross(a, b, legs)
            if d:
                itens[e["par"]] = build_item(e["par"], d, "calc")
            else:
                restantes.append(e)
        erros = restantes

    ordenados = [itens[p] for p in pares if p in itens]
    return {"itens": ordenados, "erros": erros, "geradoEm": int(time.time()), "doCache": False, "aviso": ""}


def read_cache() -> dict[str, Any] | None:
    try:
        with CACHE_FILE.open("r", encoding="utf-8") as f:
            data = json.load(f)
        return data if isinstance(data, dict) and data.get("itens") else None
    except (OSError, ValueError):
        return None


def write_cache(data: dict[str, Any], pares: list[str]) -> None:
    try:
        APP_DIR.mkdir(parents=True, exist_ok=True)
        with CACHE_FILE.open("w", encoding="utf-8") as f:
            json.dump({**data, "pares": pares}, f, ensure_ascii=False)
    except OSError:
        pass


def cmd_fetch(args: argparse.Namespace) -> int:
    try:
        cfg = load_config()
    except (OSError, ValueError, json.JSONDecodeError) as e:
        print(f"ERROR Config inválida ({CONFIG_FILE}): {e}")
        return 0

    cache = read_cache()
    if cache and cache.get("pares") != cfg["pares"]:
        cache = None

    if cache and not args.force and time.time() - cache.get("geradoEm", 0) < args.max_age:
        cache.pop("pares", None)
        print("BOLSA " + json.dumps(cache, ensure_ascii=False))
        return 0

    try:
        data = collect(cfg)
    except urllib.error.HTTPError as e:
        data, falha = None, f"A API respondeu HTTP {e.code}."
    except (urllib.error.URLError, TimeoutError) as e:
        data, falha = None, "Sem conexão com a internet."
    except (ValueError, json.JSONDecodeError) as e:
        data, falha = None, f"Resposta inesperada da API: {e}"

    if data is not None and data["itens"]:
        if data["erros"]:
            data["aviso"] = f"{len(data['erros'])} par(es) indisponível(is)."
        write_cache(data, cfg["pares"])
        print("BOLSA " + json.dumps(data, ensure_ascii=False))
        return 0

    if data is not None:
        falha = "A API não devolveu nenhum par."
    if cache:
        cache.pop("pares", None)
        cache["doCache"] = True
        cache["aviso"] = falha + " Mostrando o último salvo."
        print("BOLSA " + json.dumps(cache, ensure_ascii=False))
    else:
        print("ERROR " + falha)
    return 0


def cmd_init(args: argparse.Namespace) -> int:
    if CONFIG_FILE.exists() and not args.recriar:
        print(f"Já existe: {CONFIG_FILE} (use --recriar para sobrescrever)")
        return 0
    write_config(DEFAULT_CONFIG)
    print(f"Criado: {CONFIG_FILE}")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description="Cotações do Quickshell Phone")
    sub = ap.add_subparsers(dest="cmd", required=True)
    f = sub.add_parser("fetch")
    f.add_argument("--max-age", type=int, default=60)
    f.add_argument("--force", action="store_true")
    f.set_defaults(fn=cmd_fetch)
    i = sub.add_parser("init")
    i.add_argument("--recriar", action="store_true")
    i.set_defaults(fn=cmd_init)
    args = ap.parse_args()
    return args.fn(args)


if __name__ == "__main__":
    sys.exit(main())
