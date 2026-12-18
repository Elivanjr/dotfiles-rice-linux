#!/usr/bin/env python3
"""Create/update and activate an 802.1X NetworkManager Wi-Fi profile."""
import json
import os
import re
import subprocess
import sys
import tempfile


def run(args, **kw):
    return subprocess.run(["nmcli", *args], text=True, capture_output=True, **kw)


def message_for(text):
    value = text.lower()
    if any(s in value for s in ("secrets were required", "password", "authentication failed", "failed to authenticate", "supplicant")):
        return "Identidade ou senha recusada. Confira os dados e tente novamente."
    if "timeout" in value or "timed out" in value:
        return "A conexão expirou. Tente novamente."
    if "not found" in value or "no network" in value or "unavailable" in value:
        return "Rede fora de alcance. Aproxime-se do ponto de acesso e tente novamente."
    return "Não foi possível conectar. Confira os dados da rede e tente novamente."


def main():
    try:
        data = json.load(sys.stdin)
        ssid = data["ssid"]
        identity = data["identity"]
        password = data["password"]
        if not ssid or any(ord(c) < 32 for c in ssid + identity + password):
            raise ValueError("SSID, identidade ou senha inválidos")
        if not identity.strip() or not password:
            raise ValueError("Informe identidade e senha")
        eap = data.get("eap", "peap").lower()
        phase2 = data.get("phase2", "mschapv2").lower()
        if eap not in ("peap", "ttls"):
            raise ValueError("Método EAP inválido")
        allowed = {"peap": ("mschapv2", "gtc"), "ttls": ("mschapv2", "gtc", "pap")}
        if phase2 not in allowed[eap]:
            raise ValueError("Autenticação da fase 2 incompatível com o EAP")

        # nmcli -g NAME,TYPE,802-11-wireless.ssid uses escaped terse output;
        # compare UUID-backed profiles without placing credentials in argv.
        found = run(["-t", "-f", "NAME,TYPE,802-11-wireless.ssid", "connection", "show"])
        if found.returncode:
            raise RuntimeError(found.stderr or found.stdout)
        profile = None
        for row in found.stdout.splitlines():
            cols = row.split(":")
            if len(cols) >= 3 and cols[1] == "802-11-wireless" and cols[-1].replace("\\:", ":") == ssid:
                profile = cols[0].replace("\\:", ":")
                break
        if profile is None:
            profile = ssid
            add = run(["connection", "add", "type", "wifi", "ifname", "*", "con-name", profile,
                       "ssid", ssid, "wifi-sec.key-mgmt", "wpa-eap", "connection.autoconnect",
                       "yes" if data.get("autoconnect", True) else "no"])
            if add.returncode:
                raise RuntimeError(add.stderr or add.stdout)

        args = ["connection", "modify", "id", profile,
                "connection.autoconnect", "yes" if data.get("autoconnect", True) else "no",
                "wifi.ssid", ssid, "wifi-sec.key-mgmt", "wpa-eap",
                "802-1x.eap", eap, "802-1x.phase2-auth", phase2,
                "802-1x.identity", identity,
                "802-1x.anonymous-identity", data.get("anonymous", ""),
                "802-1x.password-flags", "0"]
        ca_mode = data.get("caMode", "system")
        if ca_mode == "system":
            args += ["802-1x.system-ca-certs", "yes", "802-1x.ca-cert", ""]
        elif ca_mode == "file":
            cert = data.get("caCert", "")
            if not cert.startswith("/") or "\n" in cert or "\x00" in cert:
                raise ValueError("Informe o caminho absoluto do certificado")
            args += ["802-1x.system-ca-certs", "no", "802-1x.ca-cert", cert]
        elif ca_mode == "none":
            args += ["802-1x.system-ca-certs", "no", "802-1x.ca-cert", ""]
        else:
            raise ValueError("Modo de certificado inválido")
        domain = data.get("domain", "").strip()
        if domain:
            if not re.fullmatch(r"[A-Za-z0-9*](?:[A-Za-z0-9.*-]*[A-Za-z0-9])?", domain):
                raise ValueError("Domínio do servidor inválido")
            args += ["802-1x.domain-suffix-match", domain]
        else:
            args += ["802-1x.domain-suffix-match", ""]
        mod = run(args)
        if mod.returncode:
            raise RuntimeError(mod.stderr or mod.stdout)

        # `--passwd-file` is documented by nmcli(1); no secret enters argv.
        fd, secret_path = tempfile.mkstemp(prefix="phone-wifi-", text=True)
        try:
            os.fchmod(fd, 0o600)
            with os.fdopen(fd, "w", encoding="utf-8") as stream:
                stream.write("802-1x.password:" + password.replace("\\", "\\\\").replace("\n", "\\n") + "\n")
            up = run(["--passwd-file", secret_path, "connection", "up", "id", profile])
        finally:
            try:
                os.unlink(secret_path)
            except FileNotFoundError:
                pass
        if up.returncode:
            raise RuntimeError(up.stderr or up.stdout)
        print(json.dumps({"ok": True, "message": "Conectado à rede " + ssid}))
    except (KeyError, ValueError) as exc:
        print(json.dumps({"ok": False, "message": str(exc)}))
        return 2
    except Exception as exc:
        print(json.dumps({"ok": False, "message": message_for(str(exc))}))
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
