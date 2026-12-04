"""Nightwake lobby directory and invite lookup. Run with Python 3.9 or newer."""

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
    INVITE_LOOKUPS_PER_MINUTE = 30
    MAX_LOOKUP_ADDRESSES = 8192

    def __init__(self, address):
        super().__init__(address, LobbyHandler)
        self.lobbies = {}
        self.invites = {}
        self.lookup_counts = {}
        self.lookup_minute = -1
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

    @staticmethod
    def invite_id(payload):
        if not isinstance(payload, dict):
            return None
        protocol = payload.get("protocol")
        code = payload.get("code")
        if (
            isinstance(protocol, str) and re.fullmatch(r"NW[0-9]{1,6}", protocol)
            and isinstance(code, str) and re.fullmatch(r"[A-HJ-NP-Z2-9]{6}", code)
        ):
            return protocol, code
        return None

    def prune_invites(self, now):
        for invite_id in [code for code, invite in self.invites.items() if invite["expires"] <= now]:
            del self.invites[invite_id]

    def publish_invite(self, address, payload):
        invite_id = self.invite_id(payload)
        if invite_id is None:
            return 400
        port, opened = payload.get("port"), payload.get("open")
        owner, host, key = (payload.get(field) for field in ("owner", "host", "key"))
        if (
            type(port) is not int or not 1024 <= port <= 65535 or type(opened) is not bool
            or not all(isinstance(value, str) and re.fullmatch(r"[a-fA-F0-9]{32}", value) for value in (owner, host, key))
        ):
            return 400
        with self.lock:
            now = time.monotonic()
            self.prune_invites(now)
            prior = self.invites.get(invite_id)
            if prior and (prior["address"] != address or prior["port"] != port or not secrets.compare_digest(prior["owner"], owner)):
                return 409
            if not opened:
                self.invites.pop(invite_id, None)
                return 204
            if prior is None and (
                len(self.invites) >= self.MAX_LOBBIES
                or sum(invite["address"] == address for invite in self.invites.values()) >= self.MAX_PER_IP
            ):
                return 429
            self.invites[invite_id] = {"expires": now + self.TTL, "owner": owner,
                                      "address": address, "port": port, "host": host, "key": key}
        return 204

    def resolve_invite(self, address, payload):
        invite_id = self.invite_id(payload)
        if invite_id is None:
            return 400, None
        with self.lock:
            now = time.monotonic()
            minute = int(now // 60)
            if minute != self.lookup_minute:
                self.lookup_minute = minute
                self.lookup_counts.clear()
            count = self.lookup_counts.get(address, 0)
            if count >= self.INVITE_LOOKUPS_PER_MINUTE or (
                count == 0 and len(self.lookup_counts) >= self.MAX_LOOKUP_ADDRESSES
            ):
                return 429, None
            self.lookup_counts[address] = count + 1
            invite = self.invites.get(invite_id)
            if invite is None:
                return 404, None
            if invite["expires"] <= now:
                del self.invites[invite_id]
                return 404, None
            return 200, {field: invite[field] for field in ("address", "port", "host", "key")}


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
        if self.path not in {"/lobbies", "/invites", "/invites/lookup"}:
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
        address = self.client_address[0]
        if self.path == "/invites":
            self.reply(self.server.publish_invite(address, payload))
        elif self.path == "/invites/lookup":
            self.reply(*self.server.resolve_invite(address, payload))
        else:
            self.reply(self.server.publish(address, payload))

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
