
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from threading import Lock
from datetime import datetime
import json
import os

CARPETA = Path(r"C:\EscanerIntegraRemoto")
PENDIENTE = CARPETA / "lote_pendiente.tsv"
PROCESANDO = CARPETA / "lote_procesando.tsv"
ESTADO = CARPETA / "estado.txt"
REGISTRO_LOTES = CARPETA / "lotes_aceptados.json"

HOST = "0.0.0.0"
PUERTO = 8766
TOKEN = "30568608"
IP_CONFIGURADA = "172.16.14.153"

CARPETA.mkdir(parents=True, exist_ok=True)

# Evita que dos peticiones simultáneas acepten lotes diferentes.
bloqueo = Lock()


def leer_registro():
    try:
        datos = json.loads(REGISTRO_LOTES.read_text(encoding="utf-8"))
        return datos if isinstance(datos, dict) else {}
    except (OSError, ValueError):
        return {}


def guardar_registro(registro):
    # Conserva los 300 identificadores más recientes.
    while len(registro) > 300:
        registro.pop(next(iter(registro)))

    temporal = REGISTRO_LOTES.with_suffix(".tmp")
    temporal.write_text(
        json.dumps(registro, ensure_ascii=False),
        encoding="utf-8"
    )
    os.replace(temporal, REGISTRO_LOTES)


class Handler(BaseHTTPRequestHandler):

    def _json(self, codigo, datos):
        cuerpo = json.dumps(
            datos, ensure_ascii=False
        ).encode("utf-8")

        self.send_response(codigo)
        self.send_header(
            "Content-Type", "application/json; charset=utf-8"
        )
        self.send_header("Content-Length", str(len(cuerpo)))
        self.send_header("Access-Control-Allow-Origin", "*")
        self.end_headers()
        self.wfile.write(cuerpo)

    def do_GET(self):
        if self.path != "/estado":
            self._json(404, {"error": "Ruta no encontrada"})
            return

        if PROCESANDO.exists():
            estado = "Ocupado: procesando un lote"
        elif PENDIENTE.exists():
            estado = "Ocupado: lote esperando AutoHotkey"
        else:
            try:
                estado = ESTADO.read_text(
                    encoding="utf-8"
                ).strip() if ESTADO.exists() else "Disponible"
            except OSError:
                estado = "Disponible"

        self._json(200, {"estado": estado})

    def do_POST(self):
        if self.path != "/procesar":
            self._json(404, {"error": "Ruta no encontrada"})
            return

        if self.headers.get("X-Token", "") != TOKEN:
            self._json(401, {"error": "Token incorrecto"})
            return

        lote_id = self.headers.get("X-Lote-ID", "").strip()

        if not lote_id or len(lote_id) > 100:
            self._json(400, {"error": "Identificador de lote inválido"})
            return

        try:
            longitud = int(self.headers.get("Content-Length", "0"))

            if longitud <= 0 or longitud > 100_000:
                self._json(400, {"error": "Tamaño de solicitud inválido"})
                return

            datos = json.loads(
                self.rfile.read(longitud).decode("utf-8")
            )
            productos = datos.get("productos")

            if not isinstance(productos, list) or not 1 <= len(productos) <= 10:
                self._json(400, {
                    "error": "El lote debe tener entre 1 y 10 productos"
                })
                return

            filas = []

            for i, item in enumerate(productos, start=1):
                if not isinstance(item, dict):
                    self._json(400, {"error": f"Fila {i} inválida"})
                    return

                producto = str(item.get("producto", "")).strip()
                pantalla = str(item.get("pantalla", "")).strip()
                core = item.get("core", False)
                display = item.get("display", False)

                if not producto or not pantalla:
                    self._json(400, {
                        "error": f"Fila {i}: falta producto o pantalla"
                    })
                    return

                if any(c in producto + pantalla for c in "\t\r\n"):
                    self._json(400, {
                        "error": f"Fila {i}: código no válido"
                    })
                    return

                if not isinstance(core, bool):
                    self._json(400, {
                        "error": f"Fila {i}: CORE debe ser verdadero o falso"
                    })
                    return

                if not isinstance(display, bool):
                    self._json(400, {
                        "error": f"Fila {i}: DISPLAY debe ser verdadero o falso"
                    })
                    return

                filas.append(
                    f"{producto}\t{pantalla}\t{1 if core else 0}\t{1 if display else 0}"
                )

            with bloqueo:
                registro = leer_registro()

                # Si se perdió la respuesta anterior, el mismo lote
                # no se vuelve a depositar ni a procesar.
                if lote_id in registro:
                    self._json(202, {
                        "mensaje": "Este lote ya fue aceptado",
                        "cantidad": registro[lote_id]["cantidad"],
                        "repetido": True
                    })
                    return

                # No se guarda el lote rechazado: el teléfono reintentará.
                if PENDIENTE.exists() or PROCESANDO.exists():
                    self._json(409, {
                        "error": "Suite.exe está ocupado",
                        "reintentar": True
                    })
                    return

                temporal = CARPETA / "lote_pendiente.tmp"
                temporal.write_text(
                    "\r\n".join(filas) + "\r\n",
                    encoding="utf-8"
                )
                os.replace(temporal, PENDIENTE)

                registro[lote_id] = {
                    "cantidad": len(filas),
                    "aceptado": datetime.now().isoformat(timespec="seconds")
                }
                guardar_registro(registro)

            self._json(202, {
                "mensaje": "Lote recibido",
                "cantidad": len(filas),
                "repetido": False
            })

        except (ValueError, UnicodeDecodeError, json.JSONDecodeError) as exc:
            self._json(400, {"error": f"Solicitud inválida: {exc}"})
        except Exception as exc:
            self._json(500, {"error": f"Error interno: {exc}"})

    def log_message(self, fmt, *args):
        print(f"[{self.log_date_time_string()}] {fmt % args}")


if __name__ == "__main__":
    servidor = ThreadingHTTPServer((HOST, PUERTO), Handler)
    print(f"Escáner Integra escuchando en http://{HOST}:{PUERTO}")
    print(f"IP para los teléfonos: http://{IP_CONFIGURADA}:{PUERTO}")
    print("Mantén esta ventana abierta. Ctrl+C para detener.")

    try:
        servidor.serve_forever()
    except KeyboardInterrupt:
        print("\nServidor detenido.")
    finally:
        servidor.server_close()
