#!/bin/bash
# arrancar_gpt4all.sh - versión 5 (07/12/26)
# Arranque de GPT4All (compilado desde código fuente) y de su API HTTP.
# GPT4All es una aplicación gráfica: necesita una sesión gráfica (variable DISPLAY).
# Uso (como root): ./arrancar_gpt4all.sh

# Variables
GPT4ALL_BIN="/root/gpt4all/build-cpu/bin/chat"
CONFIG_FILE="/root/.config/nomic.ai/GPT4All.ini"
DIR_LOG="/var/log/sta_trabajo"
LOG="$DIR_LOG/gpt4all.log"
PUERTO=4891
ESPERA_MAX=90                   # segundos máximos de espera al arranque

if [ "$(id -u)" -ne 0 ]; then
    echo "ERROR: hay que ejecutar el script como root (su -)"
elif [ ! -x "$GPT4ALL_BIN" ]; then
    echo "ERROR: no existe el ejecutable $GPT4ALL_BIN (¿está compilado?)"
elif ! grep -q "^serverChat=true" "$CONFIG_FILE" 2> /dev/null; then
    echo "ERROR: la API no está activada en $CONFIG_FILE. Ejecuta antes ./configurar_gpt4all.sh"
elif [ -z "$DISPLAY" ]; then
    echo "ERROR: no hay sesión gráfica (DISPLAY vacía). Ejemplo: export DISPLAY=:0"
elif pgrep -f "^$GPT4ALL_BIN" > /dev/null; then
    echo "GPT4All ya está en ejecución (PID: $(pgrep -f "^$GPT4ALL_BIN" | tr '\n' ' '))"
elif ! mkdir -p "$DIR_LOG"; then
    echo "ERROR: no se puede crear $DIR_LOG"
else
    # Arranque en segundo plano
    # QT_PLUGIN_PATH: plugins de Qt 6.10 instalados por dnf
    # nohup: la aplicación sigue funcionando aunque se cierre la terminal
    QT_PLUGIN_PATH="/usr/lib64/qt6/plugins" nohup "$GPT4ALL_BIN" > "$LOG" 2>&1 &
    PID=$!

    # Espera hasta que la API responda, el proceso termine o se agote el tiempo
    estado="esperando"
    segundos=0
    while [ "$estado" = "esperando" ]; do
        sleep 1
        segundos=$((segundos + 1))
        if ! kill -0 "$PID" 2> /dev/null; then
            estado="caido"
        elif curl -fsS "http://127.0.0.1:$PUERTO/v1/models" > /dev/null 2>&1; then
            estado="listo"
        elif [ "$segundos" -ge "$ESPERA_MAX" ]; then
            estado="sin_respuesta"
        fi
    done

    if [ "$estado" = "listo" ]; then
        echo "GPT4All arrancado (PID $PID). API en http://127.0.0.1:$PUERTO tras $segundos s"
        echo "Registro: $LOG"
    elif [ "$estado" = "caido" ]; then
        echo "ERROR: GPT4All ha terminado durante el arranque. Últimas líneas del registro:"
        tail -n 15 "$LOG"
    else
        echo "ERROR: la API no responde en http://127.0.0.1:$PUERTO tras $ESPERA_MAX s (ver $LOG)"
        echo "(si la ventana muestra un cuadro de diálogo, ciérralo y comprueba de nuevo)"
    fi
fi
