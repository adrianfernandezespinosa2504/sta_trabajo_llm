#!/bin/bash
# parar_llamacpp.sh - versión 1 (07/12/26)
# Parada de llama-server (proceso router y procesos hijo de cada modelo cargado)
# Uso (como root): ./parar_llamacpp.sh

ESPERA_MAX=15     # segundos de espera antes de forzar la parada

if [ "$(id -u)" -ne 0 ]; then
    echo "ERROR: hay que ejecutar el script como root (su -)"
elif ! pgrep -x llama-server > /dev/null; then
    echo "llama-server no está en ejecución"
else
    echo "Parando llama-server (PID: $(pgrep -x llama-server | tr '\n' ' '))"
    pkill -x llama-server           # SIGTERM: parada ordenada

    # Espera a que terminen todos los procesos o a que se agote el tiempo
    segundos=0
    while pgrep -x llama-server > /dev/null && [ "$segundos" -lt "$ESPERA_MAX" ]; do
        sleep 1
        segundos=$((segundos + 1))
    done

    if ! pgrep -x llama-server > /dev/null; then
        echo "llama-server parado tras $segundos s"
    else
        # Si sigue vivo, parada forzada
        echo "No se ha detenido en $ESPERA_MAX s: forzando la parada (SIGKILL)"
        pkill -9 -x llama-server
        sleep 1
        if pgrep -x llama-server > /dev/null; then
            echo "ERROR: llama-server sigue en ejecución"
        else
            echo "llama-server parado (forzado)"
        fi
    fi
fi
