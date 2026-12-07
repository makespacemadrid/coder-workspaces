#!/usr/bin/env python3
"""Servidor del Flasher web.

Sirve la SPA (index.html) y una API de solo lectura para navegar y leer
ficheros bajo $HOME, de modo que el firmware compilado en el workspace se
pueda elegir y flashear desde el navegador LOCAL del miembro por Web Serial.

- GET /                      -> index.html
- GET /api/ls?path=<rel>     -> JSON del directorio (confinado a $HOME)
- GET /api/file?path=<rel>   -> bytes del fichero (confinado a $HOME)

Escucha solo en loopback; Coder lo publica como app HTTPS autenticada. Sin
dependencias externas (stdlib). Uso: flasher-server.py <puerto>
"""
import json
import os
import posixpath
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse, parse_qs, unquote

HOME = os.path.realpath(os.environ.get("HOME", os.path.expanduser("~")))
HERE = os.path.dirname(os.path.realpath(__file__))
FW_EXTS = {".bin", ".hex", ".elf", ".uf2", ".img"}


def safe_join(p):
    """Resuelve p y verifica que queda dentro de HOME.

    Acepta tanto rutas relativas a HOME como absolutas bajo HOME o con '~'
    (para que un deep-link pueda pasar la ruta del firmware tal cual la
    conoce el agente). Devuelve la ruta absoluta o None si se escapa.
    """
    p = unquote(p or "")
    if p.startswith("~"):
        p = HOME + p[1:]
    if os.path.isabs(p):
        target = os.path.realpath(p)
    else:
        target = os.path.realpath(os.path.join(HOME, p))
    if target == HOME or target.startswith(HOME + os.sep):
        return target
    return None


class Handler(BaseHTTPRequestHandler):
    server_version = "MakerFlasher/1.0"

    def _send(self, code, body, ctype="application/json; charset=utf-8", extra=None):
        if isinstance(body, str):
            body = body.encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        for k, v in (extra or {}).items():
            self.send_header(k, v)
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(body)

    def _err(self, code, msg):
        self._send(code, json.dumps({"error": msg}))

    def do_GET(self):  # noqa: N802
        u = urlparse(self.path)
        path = u.path
        if path in ("/", "/index.html"):
            return self._serve_index()
        if path == "/api/ls":
            return self._api_ls(parse_qs(u.query))
        if path == "/api/file":
            return self._api_file(parse_qs(u.query))
        if path == "/api/stat":
            return self._api_stat(parse_qs(u.query))
        self._err(404, "no encontrado")

    do_HEAD = do_GET

    def _serve_index(self):
        try:
            with open(os.path.join(HERE, "index.html"), "rb") as f:
                body = f.read()
        except OSError:
            return self._err(500, "index.html no disponible")
        self._send(200, body, ctype="text/html; charset=utf-8")

    def _api_ls(self, q):
        rel = (q.get("path") or [""])[0]
        d = safe_join(rel)
        if d is None or not os.path.isdir(d):
            return self._err(400, "ruta invalida")
        entries = []
        try:
            for name in sorted(os.listdir(d), key=str.lower):
                if name.startswith("."):
                    continue  # ocultar dotfiles/dotdirs
                full = os.path.join(d, name)
                try:
                    is_dir = os.path.isdir(full)
                    size = 0 if is_dir else os.path.getsize(full)
                except OSError:
                    continue
                ext = posixpath.splitext(name)[1].lower()
                entries.append({
                    "name": name,
                    "dir": is_dir,
                    "size": size,
                    "fw": (not is_dir) and ext in FW_EXTS,
                })
        except OSError as e:
            return self._err(500, str(e))
        rel_out = os.path.relpath(d, HOME)
        rel_out = "" if rel_out == "." else rel_out
        entries.sort(key=lambda e: (not e["dir"], e["name"].lower()))
        self._send(200, json.dumps({"path": rel_out, "entries": entries}))

    def _api_stat(self, q):
        rel = (q.get("path") or [""])[0]
        f = safe_join(rel)
        if f is None or not os.path.exists(f):
            return self._err(404, "no encontrado")
        is_dir = os.path.isdir(f)
        rel_out = os.path.relpath(f, HOME)
        rel_out = "" if rel_out == "." else rel_out
        parent = os.path.relpath(os.path.dirname(f), HOME)
        parent = "" if parent == "." else parent
        self._send(200, json.dumps({
            "name": os.path.basename(f),
            "path": rel_out,
            "parent": parent,
            "dir": is_dir,
            "size": 0 if is_dir else os.path.getsize(f),
        }))

    def _api_file(self, q):
        rel = (q.get("path") or [""])[0]
        f = safe_join(rel)
        if f is None or not os.path.isfile(f):
            return self._err(400, "fichero invalido")
        try:
            with open(f, "rb") as fh:
                body = fh.read()
        except OSError as e:
            return self._err(500, str(e))
        name = os.path.basename(f)
        self._send(200, body, ctype="application/octet-stream",
                   extra={"Content-Disposition": f'attachment; filename="{name}"'})

    def log_message(self, *a):  # silenciar logs ruidosos
        pass


def main():
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 17890
    httpd = ThreadingHTTPServer(("127.0.0.1", port), Handler)
    print(f"flasher-server en 127.0.0.1:{port} (HOME={HOME})", flush=True)
    httpd.serve_forever()


if __name__ == "__main__":
    main()
