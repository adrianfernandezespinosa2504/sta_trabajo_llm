#!/bin/bash
# parar_gpt4all.sh - versión 1 (07/12/26)
# Parada de GPT4All (aplicación y API HTTP)
# Uso (como root): ./parar_gpt4all.sh

GPT4ALL_BIN="/root/gpt4all/build-cpu/bin/chat"
ESPERA_MAX=15     # segundos de espera antes de forzar la parada

if [ "$(id -u)" -ne 0 ]; then
    echo "ERROR: hay que ejecutar el script como root (su -)"
elif ! pgrep -f "^$GPT4ALL_BIN" > /dev/null; then
    echo "GPT4All no está en ejecución"
else
    echo "Parando GPT4All (PID: $(pgrep -f "^$GPT4ALL_BIN" | tr '\n' ' '))"
    pkill -f "^$GPT4ALL_BIN"         # SIGTERM: cierre ordenado

    segundos=0
    while pgrep -f "^$GPT4ALL_BIN" > /dev/null && [ "$segundos" -lt "$ESPERA_MAX" ]; do
        sleep 1
        segundos=$((segundos + 1))
    done

    if ! pgrep -f "^$GPT4ALL_BIN" > /dev/null; then
        echo "GPT4All parado tras $segundos s"
    else
        echo "No se ha detenido en $ESPERA_MAX s: forzando la parada (SIGKILL)"
        pkill -9 -f "^$GPT4ALL_BIN"
        sleep 1
        if pgrep -f "^$GPT4ALL_BIN" > /dev/null; then
            echo "ERROR: GPT4All sigue en ejecución"
        else
            echo "GPT4All parado (forzado)"
        fi
    fi
fi
