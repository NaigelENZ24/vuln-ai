import hashlib
import pickle
import sqlite3
import subprocess

from flask import Flask, request

app = Flask(__name__)
ADMIN_PASSWORD = "admin123"  # contraseña escrita en el código


@app.route("/usuario")
def buscar_usuario():
    nombre = request.args.get("nombre")
    conexion = sqlite3.connect("datos.db")
    # Inyección SQL: el texto del usuario se pega en la consulta
    consulta = "SELECT * FROM usuarios WHERE nombre = '%s'" % nombre
    return str(conexion.execute(consulta).fetchall())


@app.route("/calcular")
def calcular():
    # Ejecuta lo que escriba el usuario
    return str(eval(request.args.get("expresion")))


@app.route("/ping")
def ping():
    host = request.args.get("host")
    # Inyección de comandos del sistema operativo
    return subprocess.check_output("ping -c 1 " + host, shell=True)


@app.route("/sesion", methods=["POST"])
def cargar_sesion():
    # Deserializa datos que llegan del cliente
    return str(pickle.loads(request.data))


def guardar_clave(clave):
    # MD5 no sirve para contraseñas
    return hashlib.md5(clave.encode()).hexdigest()


if __name__ == "__main__":
    app.run(debug=True)  # modo depuración en producción
