"""Network details and VPN controls for the Quickshell network module.

Usage:
    network_status.py status                   prints the current state as JSON
    network_status.py tailscale up|down        starts or stops Tailscale
    network_status.py tailscale exit-node [IP] routes through a peer (no IP: stop using one)
    network_status.py warp connect|disconnect  connects or disconnects Cloudflare WARP
    network_status.py vpn up|down <uuid>       starts or stops a NetworkManager VPN/WireGuard profile

Actions print {"ok": true} or {"ok": false, "error": "..."} as JSON.
Wi-Fi and wired link state come from Quickshell.Networking; this only fills in
what it does not expose: addresses, routes, DNS and VPNs.
"""

import json
import re
import shutil
import subprocess
import sys

VPN_TYPES = ("vpn", "wireguard")
UUID = re.compile(r"^[0-9a-fA-F-]{36}$")
TAILSCALE_IP = re.compile(r"^(100\.\d{1,3}\.\d{1,3}\.\d{1,3}|fd7a:115c:a1e0:[0-9a-f:]+)$")


def run(command, timeout=5):
    return subprocess.run(command, capture_output=True, text=True, timeout=timeout)


def split_terse(line):
    """Split one `nmcli -t` line: ':' separates fields, '\\:' and '\\\\' are escapes."""
    fields, current, escaped = [], "", False
    for char in line:
        if escaped:
            current += char
            escaped = False
        elif char == "\\":
            escaped = True
        elif char == ":":
            fields.append(current)
            current = ""
        else:
            current += char
    fields.append(current)
    return fields


def default_device(routes):
    """The interface the main routing table sends internet traffic through."""
    usable = [r for r in routes if r.get("dst") == "default" and "linkdown" not in r.get("flags", [])]
    usable.sort(key=lambda r: r.get("metric", 0))
    return usable[0]["dev"] if usable else None


def first_connected(devices_output):
    """Fallback when there is no default route: the first connected physical device."""
    for line in devices_output.splitlines():
        fields = split_terse(line)
        if len(fields) >= 3 and fields[1] in ("ethernet", "wifi") and fields[2] == "connected":
            return fields[0]
    return None


def parse_device(output):
    """Turn `nmcli -t device show <dev>` into the details shown in the menu."""
    info = {"type": "", "connection": "", "ipv4": "", "gateway": "", "ipv6": [], "dns": []}
    for line in output.splitlines():
        key, _, value = line.partition(":")
        if not value or value == "--":
            continue
        field = key.split("[")[0]
        if field == "GENERAL.TYPE":
            info["type"] = value
        elif field == "GENERAL.CONNECTION":
            info["connection"] = value
        elif field == "IP4.ADDRESS" and not info["ipv4"]:
            info["ipv4"] = value
        elif field == "IP4.GATEWAY":
            info["gateway"] = value
        elif field == "IP6.ADDRESS" and not value.lower().startswith("fe80:"):
            info["ipv6"].append(value)
        elif field in ("IP4.DNS", "IP6.DNS"):
            info["dns"].append(value)
    return info


def primary_status():
    routes = run(["ip", "-j", "route", "show", "default"])
    device = default_device(json.loads(routes.stdout or "[]")) if routes.returncode == 0 else None
    if device is None:
        devices = run(["nmcli", "-t", "-f", "DEVICE,TYPE,STATE", "device"])
        device = first_connected(devices.stdout) if devices.returncode == 0 else None
    if device is None:
        return None
    shown = run(["nmcli", "-t", "-f", "GENERAL.TYPE,GENERAL.CONNECTION,IP4.ADDRESS,IP4.GATEWAY,"
                 "IP4.DNS,IP6.ADDRESS,IP6.DNS", "device", "show", device])
    info = parse_device(shown.stdout) if shown.returncode == 0 else parse_device("")
    return {"device": device, **info}


def parse_vpns(output):
    vpns = []
    for line in output.splitlines():
        fields = split_terse(line)
        if len(fields) >= 4 and fields[2] in VPN_TYPES:
            vpns.append({"name": fields[0], "uuid": fields[1], "type": fields[2],
                         "active": fields[3] == "yes"})
    return sorted(vpns, key=lambda v: (not v["active"], v["name"].lower()))


def vpn_status():
    result = run(["nmcli", "-t", "-f", "NAME,UUID,TYPE,ACTIVE", "connection", "show"])
    return parse_vpns(result.stdout) if result.returncode == 0 else []


def ipv4_first(ips):
    return next((ip for ip in ips if "." in ip), ips[0] if ips else "")


def parse_tailscale(data):
    peers, exit_nodes, current_exit = [], [], None
    for peer in (data.get("Peer") or {}).values():
        ip = ipv4_first(peer.get("TailscaleIPs") or [])
        name = peer.get("HostName") or peer.get("DNSName", "").split(".")[0] or ip
        entry = {"name": name, "ip": ip, "online": bool(peer.get("Online")), "os": peer.get("OS", "")}
        peers.append(entry)
        if peer.get("ExitNodeOption"):
            exit_nodes.append(entry)
        if peer.get("ExitNode"):
            current_exit = entry
    order = lambda p: (not p["online"], p["name"].lower())
    return {
        "state": data.get("BackendState", "NoState"),
        "ip": ipv4_first(data.get("TailscaleIPs") or []),
        "authUrl": data.get("AuthURL", ""),
        "exitNode": current_exit,
        "exitNodes": sorted(exit_nodes, key=order),
        "peers": sorted(peers, key=order),
    }


def tailscale_status():
    if not shutil.which("tailscale"):
        return None
    result = run(["tailscale", "status", "--json"])
    try:
        return parse_tailscale(json.loads(result.stdout))
    except ValueError:
        # The daemon is not running: the CLI exists but cannot answer.
        return {"state": "Unavailable", "ip": "", "authUrl": "", "exitNode": None,
                "exitNodes": [], "peers": []}


def parse_warp(output):
    match = re.search(r"Status update:\s*(\w+)", output)
    return match.group(1) if match else "Unavailable"


def warp_status():
    if not shutil.which("warp-cli"):
        return None
    result = run(["warp-cli", "--accept-tos", "status"])
    return {"status": parse_warp(result.stdout) if result.returncode == 0 else "Unavailable"}


def status():
    return {"primary": primary_status(), "vpns": vpn_status(),
            "tailscale": tailscale_status(), "warp": warp_status()}


def action_command(argv):
    """Map an action to the command it runs; raises ValueError for anything else."""
    if argv[:1] == ["tailscale"]:
        if argv[1:] == ["up"]:
            return ["tailscale", "up"]
        if argv[1:] == ["down"]:
            return ["tailscale", "down"]
        if argv[1:2] == ["exit-node"] and len(argv) <= 3:
            ip = argv[2] if len(argv) == 3 else ""
            if ip and not TAILSCALE_IP.match(ip):
                raise ValueError("endereço de exit node inválido")
            return ["tailscale", "set", "--exit-node=" + ip]
    elif argv[:1] == ["warp"] and argv[1:] in (["connect"], ["disconnect"]):
        return ["warp-cli", "--accept-tos", argv[1]]
    elif argv[:1] == ["vpn"] and len(argv) == 3 and argv[1] in ("up", "down"):
        if not UUID.match(argv[2]):
            raise ValueError("perfil de VPN inválido")
        return ["nmcli", "connection", argv[1], "uuid", argv[2]]
    raise ValueError("ação desconhecida")


def act(argv):
    command = action_command(argv)
    result = run(command, timeout=30)
    if result.returncode != 0:
        message = (result.stderr or result.stdout).strip().splitlines()
        return {"ok": False, "error": message[-1] if message else "o comando falhou"}
    return {"ok": True}


def main(argv):
    if len(argv) == 2 and argv[1] == "status":
        try:
            print(json.dumps(status()))
        except (OSError, ValueError, subprocess.SubprocessError) as error:
            print("network_status: " + str(error), file=sys.stderr)
            return 1
        return 0
    if len(argv) < 3:
        print(__doc__.strip(), file=sys.stderr)
        return 2
    try:
        print(json.dumps(act(argv[1:])))
    except ValueError as error:
        print(json.dumps({"ok": False, "error": str(error)}))
        return 2
    except (OSError, subprocess.SubprocessError) as error:
        print(json.dumps({"ok": False, "error": str(error)}))
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
