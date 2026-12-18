#!/usr/bin/env python3
"""
pure-egress zero-dependency configuration & secret manager (Python 3 stdlib only).

Design invariants:
- Zero external pip dependencies (runs cleanly on macOS, Linux, Windows).
- Zero-secret stdout: NEVER prints private_key, uuid, or hy2_password to stdout/stderr.
- Atomic 0600 file writes on POSIX.
- Enforces security assertion: client configs MUST NOT contain private_key or unreplaced tokens.
"""

from __future__ import annotations

import argparse
import copy
import http.server
import ipaddress
import json
import os
import re
import secrets
import socket
import stat
import sys
import tempfile
import threading
import time
import uuid
from pathlib import Path
from typing import Any

PLACEHOLDER_RE = re.compile(r"__[A-Z0-9_]+__")

MAC_DIRECT_PROCESSES = [
    "qBittorrent",
    "Transmission",
    "aria2c",
    "Motrix",
    "Thunder",
    "BaiduNetdisk_mac",
    "aDrive",
    "WeChat",
    "Feishu",
    "Lark",
    "DingTalk",
    "Bilibili",
    "NeteaseMusic",
    "QQMusic",
]

WINDOWS_DIRECT_PROCESSES = [
    "qBittorrent.exe",
    "aria2c.exe",
    "Thunder.exe",
    "BaiduNetdisk.exe",
    "aDrive.exe",
    "WeChat.exe",
    "Weixin.exe",
    "Feishu.exe",
    "DingTalk.exe",
    "bilibili.exe",
    "cloudmusic.exe",
    "QQMusic.exe",
]


def ensure_private_dir(path: Path) -> None:
    path.mkdir(parents=True, exist_ok=True)
    if os.name == "posix":
        os.chmod(path, 0o700)


def atomic_write_text(path: Path, content: str, mode: int = 0o600) -> None:
    ensure_private_dir(path.parent)
    fd, tmp_name = tempfile.mkstemp(prefix=".tmp-", dir=str(path.parent))
    tmp_path = Path(tmp_name)
    try:
        if os.name == "posix":
            os.fchmod(fd, mode)
        with os.fdopen(fd, "w", encoding="utf-8", newline="\n") as handle:
            handle.write(content)
        os.replace(tmp_path, path)
        if os.name == "posix":
            os.chmod(path, mode)
    except Exception:
        try:
            tmp_path.unlink(missing_ok=True)
        except OSError:
            pass
        raise


def load_secrets(path: Path) -> dict[str, Any]:
    if not path.exists():
        raise SystemExit(f"ERROR: secrets file not found: {path}. Run 'init' first.")
    return json.loads(path.read_text(encoding="utf-8"))


def validate_host(host: str) -> str:
    host = host.strip()
    if not host:
        raise SystemExit("ERROR: --host cannot be empty.")
    try:
        ipaddress.ip_address(host)
        return host
    except ValueError:
        if re.fullmatch(r"[A-Za-z0-9.-]+", host):
            return host
        raise SystemExit(f"ERROR: invalid --host value: {host!r}")


def cmd_init(args: argparse.Namespace) -> None:
    secrets_path = Path(args.secrets).expanduser()
    host = validate_host(args.host)

    data: dict[str, Any] = {}
    if secrets_path.exists() and not args.force:
        data = json.loads(secrets_path.read_text(encoding="utf-8"))

    data["host"] = host
    data["provider"] = args.provider
    data["reality_sni"] = args.reality_sni or data.get("reality_sni") or "www.apple.com"
    data["hy2_sni"] = args.hy2_sni or data.get("hy2_sni") or "www.bing.com"
    data.setdefault("uuid", str(uuid.uuid4()))
    data.setdefault("short_id", secrets.token_hex(4))
    data.setdefault("hy2_password", secrets.token_hex(24))

    atomic_write_text(secrets_path, json.dumps(data, indent=2) + "\n", mode=0o600)

    print(
        json.dumps(
            {
                "ok": True,
                "action": "init",
                "secrets_file": str(secrets_path),
                "host": data["host"],
                "provider": data["provider"],
                "has_reality_keypair": bool(
                    data.get("reality_private_key") and data.get("reality_public_key")
                ),
            },
            ensure_ascii=False,
        )
    )


def parse_reality_keypair(raw: str) -> tuple[str, str]:
    priv_match = re.search(r"PrivateKey\s*:\s*([A-Za-z0-9_-]+)", raw)
    pub_match = re.search(r"PublicKey\s*:\s*([A-Za-z0-9_-]+)", raw)
    if not priv_match or not pub_match:
        raise SystemExit(
            "ERROR: Could not parse PrivateKey/PublicKey from stdin. "
            "Pipe 'sing-box generate reality-keypair' output directly into this command."
        )
    return priv_match.group(1), pub_match.group(1)


def cmd_set_reality(args: argparse.Namespace) -> None:
    secrets_path = Path(args.secrets).expanduser()
    data = load_secrets(secrets_path)
    raw = sys.stdin.read()
    priv_key, pub_key = parse_reality_keypair(raw)

    data["reality_private_key"] = priv_key
    data["reality_public_key"] = pub_key
    atomic_write_text(secrets_path, json.dumps(data, indent=2) + "\n", mode=0o600)

    print(
        json.dumps(
            {
                "ok": True,
                "action": "set-reality",
                "secrets_file": str(secrets_path),
                "public_key_prefix": pub_key[:8] + "...",
            },
            ensure_ascii=False,
        )
    )


def assert_no_placeholders(content: str, label: str) -> None:
    leftover = sorted(set(PLACEHOLDER_RE.findall(content)))
    if leftover:
        raise SystemExit(f"ERROR: Unreplaced placeholders in {label}: {leftover}")


def assert_no_private_key_leak(content: str, priv_key: str, label: str) -> None:
    if priv_key and priv_key in content:
        raise SystemExit(f"FATAL SECURITY ERROR: reality private_key leaked into {label}!")


def render_server_json(
    template_path: Path, data: dict[str, Any], extra_reject: list[str]
) -> str:
    cfg = json.loads(template_path.read_text(encoding="utf-8"))
    provider = data.get("provider", "vps")

    # DNS servers: GCP uses metadata DNS (needed for Private Google Access); generic VPS uses public DNS
    if provider == "gcp":
        cfg["dns"]["servers"] = [
            {
                "type": "udp",
                "tag": "upstream-dns",
                "server": "169.254.169.254",
            }
        ]
    else:
        cfg["dns"]["servers"] = [
            {
                "type": "udp",
                "tag": "upstream-dns",
                "server": "1.1.1.1",
            },
            {
                "type": "udp",
                "tag": "backup-dns",
                "server": "8.8.8.8",
            },
        ]

    # Populate inbounds
    for inbound in cfg["inbounds"]:
        if inbound["type"] == "vless":
            inbound["users"][0]["uuid"] = data["uuid"]
            inbound["tls"]["server_name"] = data["reality_sni"]
            inbound["tls"]["reality"]["handshake"]["server"] = data["reality_sni"]
            inbound["tls"]["reality"]["private_key"] = data["reality_private_key"]
            inbound["tls"]["reality"]["short_id"] = [data["short_id"]]
        elif inbound["type"] == "hysteria2":
            inbound["users"][0]["password"] = data["hy2_password"]
            inbound["masquerade"]["url"] = f"https://{data['hy2_sni']}"
            inbound["tls"]["server_name"] = data["hy2_sni"]

    # Optional extra reject domains
    if extra_reject:
        for rule in cfg["route"]["rules"]:
            if rule.get("action") == "reject" and "domain" in rule:
                for d in extra_reject:
                    if d not in rule["domain"]:
                        rule["domain"].append(d)
                break

    # GCP Private Google Access rewrite (only valid on GCP VPC!)
    if provider == "gcp":
        cfg["route"]["rules"].extend(
            [
                {
                    "domain_suffix": [".rep.googleapis.com"],
                    "action": "route",
                    "outbound": "direct",
                },
                {
                    "network": ["tcp"],
                    "domain_suffix": [
                        ".googleapis.com",
                        ".gstatic.com",
                        ".gcr.io",
                        ".pkg.dev",
                        ".pki.goog",
                    ],
                    "domain": [
                        "gstatic.com",
                        "dl.google.com",
                        "gcr.io",
                        "pkg.dev",
                        "pki.goog",
                    ],
                    "action": "route-options",
                    "override_address": "private.googleapis.com",
                },
            ]
        )

    rendered = json.dumps(cfg, indent=2) + "\n"
    assert_no_placeholders(rendered, "server-singbox.json")
    return rendered


def render_desktop_yaml(
    template_path: Path,
    data: dict[str, Any],
    target_os: str,
    with_tailscale: bool,
    extra_reject: list[str],
) -> str:
    text = template_path.read_text(encoding="utf-8")
    os_label = "macOS" if target_os == "mac" else "Windows"
    procs = MAC_DIRECT_PROCESSES if target_os == "mac" else WINDOWS_DIRECT_PROCESSES
    proc_lines = "".join(f"  - PROCESS-NAME,{p},DIRECT\n" for p in procs)

    if with_tailscale:
        ts_route_exclude = '    - 100.64.0.0/10\n    - "fd7a:115c:a1e0::/48"\n'
        sniffer_skip_domains = '"+.local", "+.ts.net"'
        sniffer_skip_dst = (
            '100.64.0.0/10, "fd7a:115c:a1e0::/48", 10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16'
        )
        ts_fake_ip = (
            '    - "+.ts.net"\n'
            '    - "+.tailscale.com"\n'
            '    - "+.tailscale.io"\n'
        )
        ts_rules = (
            "  - DOMAIN-SUFFIX,ts.net,DIRECT\n"
            "  - DOMAIN-SUFFIX,tailscale.com,DIRECT\n"
            "  - DOMAIN-SUFFIX,tailscale.io,DIRECT\n"
            "  - IP-CIDR,100.64.0.0/10,DIRECT,no-resolve\n"
            "  - IP-CIDR6,fd7a:115c:a1e0::/48,DIRECT,no-resolve\n"
        )
    else:
        ts_route_exclude = ""
        sniffer_skip_domains = '"+.local"'
        sniffer_skip_dst = "10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16"
        ts_fake_ip = ""
        ts_rules = ""

    extra_reject_lines = "".join(f"  - DOMAIN,{d},REJECT\n" for d in extra_reject)

    replacements = {
        "__OS_LABEL__": os_label,
        "__SERVER_HOST__": data["host"],
        "__REALITY_UUID__": data["uuid"],
        "__REALITY_PUBLIC_KEY__": data["reality_public_key"],
        "__REALITY_SHORT_ID__": data["short_id"],
        "__REALITY_SNI__": data["reality_sni"],
        "__HY2_PASSWORD__": data["hy2_password"],
        "__HY2_SNI__": data["hy2_sni"],
        "__TAILSCALE_ROUTE_EXCLUDE__": ts_route_exclude,
        "__SNIFFER_SKIP_DOMAINS__": sniffer_skip_domains,
        "__SNIFFER_SKIP_DST__": sniffer_skip_dst,
        "__TAILSCALE_FAKE_IP__": ts_fake_ip,
        "__TAILSCALE_RULES__": ts_rules,
        "__EXTRA_REJECT_RULES__": extra_reject_lines,
        "__OS_DIRECT_PROCESSES__": proc_lines,
    }
    for k, v in replacements.items():
        text = text.replace(k, v)

    assert_no_placeholders(text, f"{target_os}-mihomo.yaml")
    assert_no_private_key_leak(
        text, data.get("reality_private_key", ""), f"{target_os}-mihomo.yaml"
    )
    return text


def render_mobile_json(
    template_path: Path,
    data: dict[str, Any],
    target_mobile: str,
    with_tailscale: bool,
    extra_reject: list[str],
) -> str:
    cfg = copy.deepcopy(json.loads(template_path.read_text(encoding="utf-8")))

    # Optional Tailscale bypass
    if with_tailscale:
        tun_excl = cfg["inbounds"][0]["route_exclude_address"]
        for cidr in ("100.64.0.0/10", "fd7a:115c:a1e0::/48"):
            if cidr not in tun_excl:
                tun_excl.append(cidr)

    # Populate outbounds (client uses public_key ONLY)
    for out in cfg["outbounds"]:
        if out["type"] == "vless":
            out["server"] = data["host"]
            out["uuid"] = data["uuid"]
            out["tls"]["server_name"] = data["reality_sni"]
            out["tls"]["reality"]["public_key"] = data["reality_public_key"]
            out["tls"]["reality"]["short_id"] = data["short_id"]
        elif out["type"] == "hysteria2":
            out["server"] = data["host"]
            out["password"] = data["hy2_password"]
            out["tls"]["server_name"] = data["hy2_sni"]

    # Patch route rules
    for rule in cfg["route"]["rules"]:
        if "ip_cidr" in rule:
            rule["ip_cidr"] = [
                c.replace("__SERVER_HOST__", data["host"]) for c in rule["ip_cidr"]
            ]
            if with_tailscale:
                for cidr in ("100.64.0.0/10", "fd7a:115c:a1e0::/48"):
                    if cidr not in rule["ip_cidr"]:
                        rule["ip_cidr"].append(cidr)
        elif rule.get("outbound") == "direct" and "domain_suffix" in rule:
            if with_tailscale:
                for dom in ("ts.net", "tailscale.com", "tailscale.io"):
                    if dom not in rule["domain_suffix"]:
                        rule["domain_suffix"].append(dom)
        elif rule.get("action") == "reject" and "domain" in rule:
            # Critical platform invariant: block play.googleapis.com on iOS, NEVER on Android!
            if target_mobile == "ios":
                if "play.googleapis.com" not in rule["domain"]:
                    rule["domain"].insert(0, "play.googleapis.com")
            else:
                rule["domain"] = [d for d in rule["domain"] if d != "play.googleapis.com"]
            for d in extra_reject:
                if d not in rule["domain"]:
                    rule["domain"].append(d)

    # On Android, ensure Google Play Store domain explicitly routes via Auto-Proxy (covered by googleapis.com,
    # and explicitly listed in DNS & Auto-Proxy clarity).
    rendered = json.dumps(cfg, indent=2) + "\n"
    assert_no_placeholders(rendered, f"{target_mobile}-singbox.json")
    assert_no_private_key_leak(
        rendered, data.get("reality_private_key", ""), f"{target_mobile}-singbox.json"
    )
    return rendered


def cmd_render(args: argparse.Namespace) -> None:
    secrets_path = Path(args.secrets).expanduser()
    templates_dir = Path(args.templates).expanduser()
    out_dir = Path(args.out).expanduser()
    data = load_secrets(secrets_path)

    required_keys = ["host", "uuid", "short_id", "hy2_password", "reality_public_key"]
    if args.server:
        required_keys.append("reality_private_key")
    missing = [k for k in required_keys if not data.get(k)]
    if missing:
        raise SystemExit(
            f"ERROR: secrets.json missing required fields: {missing}. "
            "Run 'init' and pipe reality-keypair into 'set-reality' first."
        )

    ensure_private_dir(out_dir)
    written: list[str] = []
    extra_reject = [d.strip() for d in (args.extra_reject_domain or []) if d.strip()]

    if args.server:
        out_path = out_dir / "server-singbox.json"
        content = render_server_json(
            templates_dir / "server-singbox.json", data, extra_reject
        )
        atomic_write_text(out_path, content, mode=0o600)
        written.append(str(out_path))

    desktop_targets: list[str] = []
    if args.desktop == "all":
        desktop_targets = ["mac", "windows"]
    elif args.desktop:
        desktop_targets = [args.desktop]

    for dt in desktop_targets:
        out_path = out_dir / f"{dt}-mihomo.yaml"
        content = render_desktop_yaml(
            templates_dir / "desktop-mihomo.yaml",
            data,
            dt,
            args.with_tailscale,
            extra_reject,
        )
        atomic_write_text(out_path, content, mode=0o600)
        written.append(str(out_path))

    mobile_targets: list[str] = []
    if args.mobile == "all":
        mobile_targets = ["ios", "android"]
    elif args.mobile:
        mobile_targets = [args.mobile]

    for mt in mobile_targets:
        out_path = out_dir / f"{mt}-singbox.json"
        content = render_mobile_json(
            templates_dir / "mobile-singbox.json",
            data,
            mt,
            args.with_tailscale,
            extra_reject,
        )
        atomic_write_text(out_path, content, mode=0o600)
        written.append(str(out_path))

    if not written:
        raise SystemExit(
            "ERROR: Nothing requested to render. Pass --server, --desktop, and/or --mobile."
        )

    print(
        json.dumps(
            {
                "ok": True,
                "action": "render",
                "provider": data.get("provider", "vps"),
                "with_tailscale": args.with_tailscale,
                "private_key_leak_check": "passed",
                "files": written,
            },
            ensure_ascii=False,
        )
    )


def detect_lan_ip() -> str:
    for probe in ("223.5.5.5", "8.8.8.8"):
        sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        try:
            sock.connect((probe, 80))
            ip = sock.getsockname()[0]
            if ip and not ip.startswith("127."):
                return ip
        except OSError:
            pass
        finally:
            sock.close()
    return "127.0.0.1"


def cmd_serve_once(args: argparse.Namespace) -> None:
    file_path = Path(args.file).expanduser().resolve()
    if not file_path.is_file():
        raise SystemExit(f"ERROR: file not found: {file_path}")
    payload = file_path.read_bytes()
    if file_path.name == "secrets.json" or b"reality_private_key" in payload or b'"private_key"' in payload:
        raise SystemExit("FATAL SECURITY ERROR: Refusing to serve a file containing private keys.")

    lan_ip = args.bind_ip or detect_lan_ip()
    listen_host = args.bind_ip or "0.0.0.0"
    token = secrets.token_hex(12)
    filename = file_path.name
    expected_path = f"/{token}/{filename}"
    content_type = "application/json; charset=utf-8" if filename.endswith(".json") else "application/octet-stream"
    served_event = threading.Event()

    class OneShotHandler(http.server.BaseHTTPRequestHandler):
        def log_message(self, format: str, *log_args: Any) -> None:  # noqa: A002
            return

        def do_HEAD(self) -> None:
            if self.path != expected_path:
                self.send_error(404)
                return
            self.send_response(200)
            self.send_header("Content-Type", content_type)
            self.send_header("Content-Length", str(len(payload)))
            self.send_header("Cache-Control", "no-store")
            self.end_headers()

        def do_GET(self) -> None:
            if self.path != expected_path:
                self.send_error(404)
                return
            self.send_response(200)
            self.send_header("Content-Type", content_type)
            self.send_header("Content-Length", str(len(payload)))
            self.send_header("Cache-Control", "no-store")
            self.end_headers()
            self.wfile.write(payload)
            self.wfile.flush()
            served_event.set()

    server = http.server.ThreadingHTTPServer((listen_host, args.port), OneShotHandler)
    actual_port = server.server_address[1]
    url = f"http://{lan_ip}:{actual_port}{expected_path}"

    print(
        json.dumps(
            {
                "ok": True,
                "action": "serve-once",
                "url": url,
                "expires_in_seconds": args.timeout,
                "max_downloads": 1,
            },
            ensure_ascii=False,
        ),
        flush=True,
    )

    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    try:
        completed = served_event.wait(timeout=args.timeout)
        if completed:
            time.sleep(0.2)
    finally:
        server.shutdown()
        server.server_close()

    print(
        json.dumps(
            {
                "ok": True,
                "action": "serve-once-closed",
                "downloaded": served_event.is_set(),
            },
            ensure_ascii=False,
        ),
        flush=True,
    )


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        prog="render_configs.py",
        description="pure-egress zero-secret config generator (Python stdlib only).",
    )
    sub = parser.add_subparsers(dest="command", required=True)

    p_init = sub.add_parser("init", help="Initialize or update local 0600 secrets.json")
    p_init.add_argument("--secrets", required=True, help="Path to secrets.json")
    p_init.add_argument("--host", required=True, help="Server public IPv4 or hostname")
    p_init.add_argument(
        "--provider",
        choices=["gcp", "vps"],
        default="vps",
        help="gcp enables Metadata DNS + Private Google Access; vps uses public DNS",
    )
    p_init.add_argument("--reality-sni", default="www.apple.com")
    p_init.add_argument("--hy2-sni", default="www.bing.com")
    p_init.add_argument("--force", action="store_true", help="Regenerate all secrets")
    p_init.set_defaults(func=cmd_init)

    p_rel = sub.add_parser(
        "set-reality",
        help="Read 'sing-box generate reality-keypair' from stdin into secrets.json",
    )
    p_rel.add_argument("--secrets", required=True, help="Path to secrets.json")
    p_rel.set_defaults(func=cmd_set_reality)

    p_ren = sub.add_parser("render", help="Render server/desktop/mobile configs")
    p_ren.add_argument("--secrets", required=True, help="Path to secrets.json")
    p_ren.add_argument("--templates", required=True, help="Path to templates directory")
    p_ren.add_argument("--out", required=True, help="Output directory for rendered configs")
    p_ren.add_argument("--server", action="store_true", help="Render server-singbox.json")
    p_ren.add_argument(
        "--desktop", choices=["mac", "windows", "all"], help="Render desktop Mihomo YAML"
    )
    p_ren.add_argument(
        "--mobile", choices=["ios", "android", "all"], help="Render mobile sing-box JSON"
    )
    p_ren.add_argument(
        "--with-tailscale",
        action="store_true",
        help="Include Tailscale bypass rules (enable only if Tailscale is detected)",
    )
    p_ren.add_argument(
        "--extra-reject-domain",
        action="append",
        default=[],
        help="Additional exact domain to REJECT (repeatable)",
    )
    p_ren.set_defaults(func=cmd_render)

    p_srv = sub.add_parser(
        "serve-once",
        help="Serve a client config file once over LAN HTTP with auto-expiry",
    )
    p_srv.add_argument("--file", required=True, help="Client config file to serve")
    p_srv.add_argument("--timeout", type=int, default=180, help="Auto-close timeout in seconds")
    p_srv.add_argument("--port", type=int, default=0, help="TCP port (0 = ephemeral)")
    p_srv.add_argument("--bind-ip", default="", help="Override LAN IP advertised in URL")
    p_srv.set_defaults(func=cmd_serve_once)

    return parser


def main() -> None:
    parser = build_parser()
    args = parser.parse_args()
    args.func(args)


if __name__ == "__main__":
    main()
