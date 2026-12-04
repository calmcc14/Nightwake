"""Nightwake public lobby directory. Run with Python 3.9 or newer."""

import argparse
import json
import re
import secrets
import ssl
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlsplit


class LobbyDirectory(ThreadingHTTPServer):
    daemon_threads = True
    TTL = 24
    MAX_LOBBIES = 1000
    MAX_PER_IP = 16

    def __init__(self, address):
        super().__init__(address, LobbyHandler)
        self.lobbies = {}
        self.lock = threading.Lock()

    def prune(self, now):
        expired = [endpoint for endpoint, lobby in self.lobbies.items() if lobby["expires"] <= now]
        for endpoint in expired:
            del self.lobbies[endpoint]

    def publish(self, address, payload):
        if not isinstance(payload, dict):
            return 400
        port = payload.get("port")
        protocol = payload.get("protocol")
        pilots = payload.get("pilots")
        name = payload.get("name")
        key = payload.get("key")
        opened = payload.get("open")
        if (
            type(port) is not int or not 1024 <= port <= 65535
            or type(pilots) is not int or not 0 <= pilots <= 4
            or not isinstance(protocol, str) or not re.fullmatch(r"NW[0-9]{1,6}", protocol)
            or not isinstance(key, str) or not re.fullmatch(r"[a-f0-9]{32}", key)
            or not isinstance(name, str) or len(name) > 24
            or type(opened) is not bool
        ):
            return 400
        endpoint = (address, port)
        with self.lock:
            now = time.monotonic()
            self.prune(now)
            prior = self.lobbies.get(endpoint)
            if prior and not secrets.compare_digest(prior["key"], key):
                return 409
            if not opened or pilots not in range(1, 4):
                self.lobbies.pop(endpoint, None)
                return 204
            if prior is None and (
                len(self.lobbies) >= self.MAX_LOBBIES
                or sum(ip == address for ip, _ in self.lobbies) >= self.MAX_PER_IP
            ):
                return 429
            self.lobbies[endpoint] = {
                "expires": now + self.TTL, "key": key, "protocol": protocol,
                "address": address, "port": port, "pilots": pilots,
                "name": " ".join(name.split()) or "Pilot",
            }
        return 204

    def find(self, protocol):
        with self.lock:
            self.prune(time.monotonic())
            matches = [lobby for lobby in self.lobbies.values() if lobby["protocol"] == protocol]
            if len(matches) > 20:
                matches = secrets.SystemRandom().sample(matches, 20)
            matches.sort(key=lambda lobby: (lobby["name"].casefold(), lobby["address"], lobby["port"]))
            return [
                {field: lobby[field] for field in ("name", "address", "port", "pilots")}
                for lobby in matches
            ]


class LobbyHandler(BaseHTTPRequestHandler):
    def setup(self):
        self.request.settimeout(5)
        super().setup()

    def reply(self, status, data=None):
        body = b"" if data is None else json.dumps(data).encode()
        self.send_response(status)
        self.send_header("Cache-Control", "no-store")
        if data is not None:
            self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        if body:
            self.wfile.write(body)

    def do_GET(self):
        route = urlsplit(self.path)
        if route.path != "/lobbies":
            self.reply(404)
            return
        protocol = parse_qs(route.query).get("protocol", [""])[0]
        self.reply(200, self.server.find(protocol))

    def do_POST(self):
        if self.path != "/lobbies":
            self.reply(404)
            return
        length = self.headers.get("Content-Length", "")
        if not length.isascii() or not length.isdigit() or len(length) > 4 or not 0 < int(length) <= 1024:
            self.reply(400)
            return
        try:
            payload = json.loads(self.rfile.read(int(length)))
        except (ValueError, RecursionError, TimeoutError):
            self.reply(400)
            return
        self.reply(self.server.publish(self.client_address[0], payload))

    def log_request(self, code="-", size="-"):
        if str(code) not in {"200", "204"}:
            super().log_request(code, size)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bind", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=8080)
    parser.add_argument("--cert", help="PEM certificate for HTTPS")
    parser.add_argument("--key", help="PEM private key for HTTPS")
    args = parser.parse_args()
    if bool(args.cert) != bool(args.key):
        parser.error("--cert and --key must be provided together")
    with LobbyDirectory((args.bind, args.port)) as directory:
        if args.cert:
            context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
            context.load_cert_chain(args.cert, args.key)
            # Bound the handshake time before a client can occupy the accept loop.
            directory.socket = context.wrap_socket(directory.socket, server_side=True, do_handshake_on_connect=False)
        print(f"Nightwake directory listening on {args.bind}:{directory.server_port}", flush=True)
        directory.serve_forever()


if __name__ == "__main__":
    main()
