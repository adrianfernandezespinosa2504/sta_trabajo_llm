#!/bin/bash
# parar_gpt4all.sh - versión 2 (07/12/26)
# Parada de GPT4All (aplicación y API HTTP), sea cual sea la versión abierta (CPU o CUDA).
# Uso (como root): ./parar_gpt4all.sh

PATRON="^/root/gpt4all/build"   # ejecutables de cualquier versión (build-cpu, build-cuda)
ESPERA_MAX=15                   # segundos de espera antes de forzar la parada

if [ "$(id -u)" -ne 0 ]; then
    echo "ERROR: hay que ejecutar el script como root (su -)"
elif ! pgrep -f "$PATRON" > /dev/null; then
    echo "GPT4All no está en ejecución"
else
    echo "Parando GPT4All: $(pgrep -af "$PATRON" | cut -d' ' -f1,2)"
    pkill -f "$PATRON"              # SIGTERM: cierre ordenado

    segundos=0
    while pgrep -f "$PATRON" > /dev/null && [ "$segundos" -lt "$ESPERA_MAX" ]; do
        sleep 1
        segundos=$((segundos + 1))
    done

    if ! pgrep -f "$PATRON" > /dev/null; then
        echo "GPT4All parado tras $segundos s"
    else
        echo "No se ha detenido en $ESPERA_MAX s: forzando la parada (SIGKILL)"
        pkill -9 -f "$PATRON"
        sleep 1
        if pgrep -f "$PATRON" > /dev/null; then
            echo "ERROR: GPT4All sigue en ejecución"
        else
            echo "GPT4All parado (forzado)"
        fi
    fi
fi
