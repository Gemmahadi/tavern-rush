#!/usr/bin/env python3
"""Local forwarder: lets gnokey (which dials TCP directly and ignores the
egress proxy) reach the Gno.land Onyx testnet RPC through this VM's proxy.

  python3 rpc-proxy.py [listen_port] [upstream]
  # defaults: 127.0.0.1:26657 -> https://rpc.latest.testnets.gno.land:443

Point gnokey at it with: -remote http://127.0.0.1:26657
It forwards GET/POST path+query+body verbatim and returns the upstream
status, content-type and body. No TLS is involved locally (plain HTTP on
loopback); the upstream leg is HTTPS via the proxy env (urllib honors
http_proxy/https_proxy).
"""
import json
import os
import sys
import urllib.parse
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

LISTEN_PORT = int(sys.argv[1]) if len(sys.argv) > 1 else 26657
UPSTREAM = (sys.argv[2] if len(sys.argv) > 2
            else "https://rpc.latest.testnets.gno.land:443")
# POST_MODE=1: forward JSON-RPC POSTs to /<method> unchanged (for RPC
# hosts that answer POSTs). Default (0): translate everything to GET,
# because the rpc.latest gateway hangs on POSTs.
POST_MODE = len(sys.argv) > 3 and sys.argv[3] == "post"


def jsonrpc_to_uri_path(body):
    """Translate a Tendermint JSON-RPC request body to a URI-style path.

    The Gno RPC answers GET /<method>?<json-encoded params> but hangs on
    JSON-RPC POSTs to `/` (gnokey's client only speaks the latter), so the
    proxy rewrites POST / into GET /<method>?k="v"&... . Returns None when
    the body is not a JSON-RPC object.
    """
    try:
        req = json.loads(body)
    except (ValueError, TypeError):
        return None
    if not isinstance(req, dict) or "method" not in req:
        return None
    params = req.get("params") or {}
    if isinstance(params, dict):
        query = urllib.parse.urlencode(
            {k: json.dumps(v) for k, v in params.items()})
    elif isinstance(params, list):
        query = ""
    else:
        return None
    path = "/" + req["method"]
    if query:
        path += "?" + query
    return path


class Handler(BaseHTTPRequestHandler):
    def _forward(self):
        length = int(self.headers.get("Content-Length") or 0)
        body = self.rfile.read(length) if length else None
        path = self.path
        method = self.command
        # gnokey posts JSON-RPC to `/`; the upstream only answers URI style.
        # The gateway hangs on JSON-RPC POSTs (both `/` and `/<method>`),
        # so everything translates to GET /<method>?params — including
        # broadcast_tx_commit, whose ~20KB base64 tx rides in the URL.
        req_id = None
        if method == "POST" and path == "/" and body:
            try:
                req = json.loads(body)
                req_id = req.get("id")
            except (ValueError, TypeError):
                req = {}
            if POST_MODE:
                path = "/" + str(req.get("method", ""))
                sys.stderr.write("rpc-proxy: JSON-RPC %s -> POST %s\n"
                                 % (req.get("method"), path))
                # keep method POST + original JSON-RPC body
            else:
                translated = jsonrpc_to_uri_path(body)
                if translated is not None:
                    sys.stderr.write("rpc-proxy: JSON-RPC %s -> GET %s (len %d)\n"
                                     % (req.get("method"),
                                        translated[:100], len(translated)))
                    path, method, body = translated, "GET", None
        url = UPSTREAM + path
        req = urllib.request.Request(url, data=body, method=method)
        ctype = self.headers.get("Content-Type")
        if ctype and body:
            req.add_header("Content-Type", ctype)
        try:
            with urllib.request.urlopen(req, timeout=60) as resp:
                data = resp.read()
                # URI-style answers carry id "" — gnokey rejects the reply
                # unless the id matches its request, so rewrite it.
                if req_id is not None:
                    try:
                        payload = json.loads(data)
                        if isinstance(payload, dict):
                            payload["id"] = req_id
                            data = json.dumps(payload).encode()
                    except (ValueError, TypeError):
                        pass
                self.send_response(resp.status)
                self.send_header("Content-Type",
                                 resp.headers.get("Content-Type",
                                                  "application/json"))
                self.send_header("Content-Length", str(len(data)))
                self.end_headers()
                self.wfile.write(data)
        except urllib.error.HTTPError as e:
            data = e.read()
            sys.stderr.write("rpc-proxy: upstream HTTP %s for %s %s: %s\n"
                             % (e.code, method, path[:100], data[:200]))
            self.send_response(e.code)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)
        except Exception as e:  # noqa: BLE001 - report as 502
            sys.stderr.write("rpc-proxy: proxy error for %s %s: %r\n"
                             % (method, path[:100], e))
            msg = ("proxy error: %s" % e).encode()
            self.send_response(502)
            self.send_header("Content-Type", "text/plain")
            self.send_header("Content-Length", str(len(msg)))
            self.end_headers()
            try:
                self.wfile.write(msg)
            except BrokenPipeError:
                pass

    def do_GET(self):
        self._forward()

    def do_POST(self):
        self._forward()

    def log_message(self, fmt, *args):
        sys.stderr.write("rpc-proxy: %s\n" % (fmt % args))


if __name__ == "__main__":
    with open("/tmp/rpc-proxy.pid", "w") as f:
        f.write(str(os.getpid()))
    srv = ThreadingHTTPServer(("127.0.0.1", LISTEN_PORT), Handler)
    sys.stderr.write("rpc-proxy: listening 127.0.0.1:%d -> %s\n"
                     % (LISTEN_PORT, UPSTREAM))
    srv.serve_forever()
