"""Run the GearForge local companion on loopback only."""
import argparse
import json
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit

from .gear import compare
from simulator.candidates import preflight
from .snapshots import discover, read_all

HTML = Path(__file__).with_name("index.html")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    source = parser.add_mutually_exclusive_group(required=True)
    source.add_argument("--wow-dir", type=Path, help="Forever client directory containing WTF and Interface")
    source.add_argument("--snapshot", type=Path, help="Manual JSON or SavedVariables file for testing")
    parser.add_argument("--port", type=int, default=3210)
    args = parser.parse_args()
    if args.wow_dir and not (args.wow_dir / "WTF").is_dir():
        parser.error("--wow-dir must point to the client directory containing WTF")
    if args.snapshot and not args.snapshot.is_file():
        parser.error("Snapshot file not found")
    if not 1 <= args.port <= 65535:
        parser.error("Invalid port")

    class Handler(BaseHTTPRequestHandler):
        def respond(self, status, body, content_type):
            self.send_response(status)
            self.send_header("Content-Type", content_type)
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Cache-Control", "no-store")
            self.send_header("X-Content-Type-Options", "nosniff")
            self.send_header("Content-Security-Policy", "default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; connect-src 'self'; frame-ancestors 'none'")
            self.end_headers()
            self.wfile.write(body)

        def do_GET(self):
            if self.headers.get("Host") not in (f"127.0.0.1:{args.port}", f"localhost:{args.port}"):
                return self.respond(403, b"Local host only", "text/plain")
            path = urlsplit(self.path).path
            if path == "/":
                return self.respond(200, HTML.read_bytes(), "text/html; charset=utf-8")
            if path == "/health":
                return self.respond(200, b'{"status":"ok"}', "application/json")
            if path == "/api/snapshots":
                paths = [args.snapshot] if args.snapshot else discover(args.wow_dir)
                records, errors = read_all(paths)
                for record in records:
                    record["comparison"] = compare(record["snapshot"])
                    record["gearPreflight"] = preflight(record["snapshot"])
                payload = json.dumps({"characters": records, "errors": errors, "mode": "manual" if args.snapshot else "savedvariables"}, ensure_ascii=False, allow_nan=False)
                return self.respond(200, payload.encode("utf-8"), "application/json; charset=utf-8")
            return self.respond(404, b"Not found", "text/plain")

        def log_message(self, fmt, *values):
            pass

    server = ThreadingHTTPServer(("127.0.0.1", args.port), Handler)
    print(f"GearForge: http://127.0.0.1:{args.port}", flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()


if __name__ == "__main__":
    main()
