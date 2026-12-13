#!/usr/bin/env python3
"""API local de progreso del curso. Solo biblioteca estandar (http.server + sqlite3).

Escucha en 127.0.0.1:8765. Guarda progreso, intentos y preferencias en progreso.db.
Uso: python app\\api\\server.py
"""
import json
import os
import sqlite3
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

RAIZ = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
MANIFIESTO = os.path.join(RAIZ, "course", "course.json")
UI = os.path.join(RAIZ, "app", "index.html")
DB = os.path.join(os.path.dirname(os.path.abspath(__file__)), "progreso.db")
HOST, PUERTO = "127.0.0.1", 8765
ESTADOS = ("no-iniciado", "en-progreso", "pendiente-revision", "aprobado", "reprobado", "limitado")
MAX_CUERPO = 64 * 1024


def conectar():
    con = sqlite3.connect(DB)
    con.row_factory = sqlite3.Row
    con.executescript(
        """
        CREATE TABLE IF NOT EXISTS progreso (
            lab_id TEXT PRIMARY KEY,
            estado TEXT NOT NULL,
            nota INTEGER,
            actualizado TEXT NOT NULL
        );
        CREATE TABLE IF NOT EXISTS intentos (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            lab_id TEXT NOT NULL,
            estado TEXT NOT NULL,
            nota INTEGER,
            evidencia TEXT,
            fecha TEXT NOT NULL
        );
        CREATE TABLE IF NOT EXISTS preferencias (
            clave TEXT PRIMARY KEY,
            valor TEXT NOT NULL
        );
        """
    )
    return con


def cargar_manifiesto():
    with open(MANIFIESTO, encoding="utf-8") as f:
        return json.load(f)


def ahora():
    return datetime.now(timezone.utc).isoformat(timespec="seconds")


class Manejador(BaseHTTPRequestHandler):
    server_version = "NimbusProgreso/1.0"

    def _json(self, datos, codigo=200):
        cuerpo = json.dumps(datos, ensure_ascii=False).encode("utf-8")
        self.send_response(codigo)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(cuerpo)))
        self.end_headers()
        self.wfile.write(cuerpo)

    def _html(self):
        with open(UI, "rb") as f:
            cuerpo = f.read()
        self.send_response(200)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(cuerpo)))
        self.end_headers()
        self.wfile.write(cuerpo)

    def _error(self, codigo, mensaje):
        self._json({"error": mensaje}, codigo)

    def _leer_cuerpo(self):
        tipo = (self.headers.get("Content-Type") or "").split(";")[0].strip().lower()
        if tipo != "application/json":
            return None
        try:
            largo = int(self.headers.get("Content-Length") or 0)
        except ValueError:
            return None
        if largo <= 0 or largo > MAX_CUERPO:
            return None
        try:
            return json.loads(self.rfile.read(largo).decode("utf-8"))
        except (ValueError, UnicodeDecodeError):
            return None

    def do_GET(self):
        ruta = self.path.split("?")[0]
        if ruta in ("/", "/index.html"):
            return self._html()
        if ruta == "/api/course":
            return self._json(cargar_manifiesto())
        if ruta == "/api/progress":
            con = conectar()
            try:
                filas = con.execute("SELECT lab_id, estado, nota, actualizado FROM progreso ORDER BY lab_id").fetchall()
            finally:
                con.close()
            return self._json([dict(f) for f in filas])
        if ruta == "/api/history":
            con = conectar()
            try:
                filas = con.execute("SELECT lab_id, estado, nota, evidencia, fecha FROM intentos ORDER BY id DESC LIMIT 100").fetchall()
            finally:
                con.close()
            return self._json([dict(f) for f in filas])
        if ruta == "/api/export":
            con = conectar()
            try:
                progreso = [dict(f) for f in con.execute("SELECT * FROM progreso")]
                intentos = [dict(f) for f in con.execute("SELECT * FROM intentos")]
            finally:
                con.close()
            return self._json({"version": 1, "exportado": ahora(), "progreso": progreso, "intentos": intentos})
        if ruta == "/api/prefs":
            con = conectar()
            try:
                filas = con.execute("SELECT clave, valor FROM preferencias").fetchall()
            finally:
                con.close()
            return self._json({f["clave"]: f["valor"] for f in filas})
        return self._error(404, "ruta no encontrada")

    def do_POST(self):
        ruta = self.path.split("?")[0]
        datos = self._leer_cuerpo()
        if not isinstance(datos, dict):
            return self._error(400, "cuerpo JSON invalido o demasiado grande")
        if ruta == "/api/progress":
            lab_id = datos.get("lab_id")
            estado = datos.get("estado")
            nota = datos.get("nota")
            evidencia = datos.get("evidencia")
            labs = {lab["id"] for lab in cargar_manifiesto()["labs"]}
            if lab_id not in labs:
                return self._error(400, "lab_id desconocido")
            if estado not in ESTADOS:
                return self._error(400, "estado invalido")
            if nota is not None and (not isinstance(nota, int) or not 0 <= nota <= 100):
                return self._error(400, "nota debe ser entero 0-100")
            if evidencia is not None and (not isinstance(evidencia, str) or len(evidencia) > 4000):
                return self._error(400, "evidencia debe ser texto de hasta 4000 caracteres")
            con = conectar()
            try:
                con.execute(
                    "INSERT INTO progreso (lab_id, estado, nota, actualizado) VALUES (?, ?, ?, ?) "
                    "ON CONFLICT(lab_id) DO UPDATE SET estado=excluded.estado, nota=excluded.nota, actualizado=excluded.actualizado",
                    (lab_id, estado, nota, ahora()),
                )
                con.execute(
                    "INSERT INTO intentos (lab_id, estado, nota, evidencia, fecha) VALUES (?, ?, ?, ?, ?)",
                    (lab_id, estado, nota, evidencia, ahora()),
                )
                con.commit()
            finally:
                con.close()
            return self._json({"ok": True}, 201)
        if ruta == "/api/prefs":
            clave = datos.get("clave")
            valor = datos.get("valor")
            if not isinstance(clave, str) or not isinstance(valor, str) or len(clave) > 40 or len(valor) > 200:
                return self._error(400, "preferencia invalida")
            con = conectar()
            try:
                con.execute(
                    "INSERT INTO preferencias (clave, valor) VALUES (?, ?) "
                    "ON CONFLICT(clave) DO UPDATE SET valor=excluded.valor",
                    (clave, valor),
                )
                con.commit()
            finally:
                con.close()
            return self._json({"ok": True}, 201)
        return self._error(404, "ruta no encontrada")

    def log_message(self, formato, *args):
        print("%s %s" % (self.address_string(), formato % args))


def main():
    servidor = ThreadingHTTPServer((HOST, PUERTO), Manejador)
    print("API de progreso en http://%s:%d (Ctrl+C para parar)" % (HOST, PUERTO))
    servidor.serve_forever()


if __name__ == "__main__":
    main()
