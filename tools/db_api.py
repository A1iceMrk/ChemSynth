import asyncio
import json
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

from db_store import ChemSynthStore

HOST = "127.0.0.1"
PORT = 8765

loop = asyncio.new_event_loop()
store = ChemSynthStore()
ready_event = threading.Event()


def run_async(coro):
    """Запускает корутину в фоновом event loop и ждёт результат."""
    return asyncio.run_coroutine_threadsafe(coro, loop).result()


class ChemSynthHandler(BaseHTTPRequestHandler):
    def _send_json(self, payload, status: int = 200) -> None:
        body = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self) -> None:
        if self.path == "/elements":
            self._send_json(run_async(store.get_elements()))
        elif self.path == "/recipes":
            self._send_json(run_async(store.get_recipes()))
        elif self.path == "/progress":
            self._send_json(run_async(store.get_progress()))
        else:
            self._send_json({"error": "Not found"}, status=404)

    def do_POST(self) -> None:
        if self.path == "/progress":
            length = int(self.headers.get("Content-Length", "0"))
            raw = self.rfile.read(length).decode("utf-8")
            data = json.loads(raw) if raw else []
            if not isinstance(data, list):
                self._send_json({"error": "Expected JSON list of element_ids"}, status=400)
                return
            run_async(store.save_progress([str(x) for x in data]))
            self._send_json({"status": "ok", "count": len(data)})
        else:
            self._send_json({"error": "Not found"}, status=404)

    def log_message(self, format: str, *args) -> None:
        print("[db_api]", format % args)


def _run_loop() -> None:
    asyncio.set_event_loop(loop)
    loop.run_until_complete(store.connect())
    ready_event.set()
    loop.run_forever()


def main() -> None:
    worker = threading.Thread(target=_run_loop, daemon=True)
    worker.start()
    ready_event.wait()

    server = ThreadingHTTPServer((HOST, PORT), ChemSynthHandler)
    print(f"HTTP-мост базы запущен: http://{HOST}:{PORT}")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nОстановка...")
    finally:
        server.server_close()
        run_async(store.close())
        loop.call_soon_threadsafe(loop.stop)


if __name__ == "__main__":
    main()
