"""Ouvrir le jeu sur une adresse locale stable pour retrouver les sauvegardes Web."""
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import sys
import threading
from urllib.request import urlopen
import webbrowser


PORT = 47130
GAME = b"tower-descent-campagne-nacre-3"
URL = f"http://127.0.0.1:{PORT}"


class Handler(SimpleHTTPRequestHandler):
    def do_GET(self):
        if self.path == "/.tower-game":
            self.send_response(200)
            self.send_header("Content-Type", "text/plain")
            self.send_header("Content-Length", str(len(GAME)))
            self.end_headers()
            self.wfile.write(GAME)
        else:
            super().do_GET()


def main():
    folder = Path(__file__).resolve().parent
    handler = partial(Handler, directory=str(folder))
    try:
        server = ThreadingHTTPServer(("127.0.0.1", PORT), handler)
    except OSError:
        try:
            with urlopen(URL + "/.tower-game", timeout=2) as response:
                already_running = response.read(100) == GAME
        except OSError:
            already_running = False
        if already_running:
            webbrowser.open(URL + "/index.html")
            return 0
        print(f"Le port local {PORT} est occupé. Fermez le programme qui l’utilise puis relancez le jeu.")
        return 1
    with server:
        print("Le jeu est ouvert sur", URL, flush=True)
        print("Fermez cette fenêtre ou appuyez sur Ctrl+C pour arrêter le serveur.")
        threading.Timer(0.4, lambda: webbrowser.open(URL + "/index.html")).start()
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass
    return 0


if __name__ == "__main__":
    sys.exit(main())
