#!/bin/bash
# parar_llamacpp.sh - versión 2 (07/12/26)
# Parada de llama-server (proceso router y procesos hijo de cada modelo cargado)
# Uso (como root):
#   ./parar_llamacpp.sh                 para la versión CPU
#   BACKEND=cuda ./parar_llamacpp.sh    para la versión CUDA

BACKEND="${BACKEND:-cpu}"
ESPERA_MAX=15     # segundos de espera antes de forzar la parada

if [ "$BACKEND" = "cpu" ]; then
    LLAMA_BIN="/usr/local/bin/llama-server"
elif [ "$BACKEND" = "cuda" ]; then
    LLAMA_BIN="/opt/llama.cpp-cuda/bin/llama-server"
fi

# Los procesos se buscan por la ruta del ejecutable (^ = la línea de comandos empieza por ella),
# así solo se para la versión indicada. Los procesos hijo usan la misma ruta.
if [ "$(id -u)" -ne 0 ]; then
    echo "ERROR: hay que ejecutar el script como root (su -)"
elif [ "$BACKEND" != "cpu" ] && [ "$BACKEND" != "cuda" ]; then
    echo "ERROR: BACKEND debe ser cpu o cuda (valor actual: $BACKEND)"
elif ! pgrep -f "^$LLAMA_BIN" > /dev/null; then
    echo "llama-server ($BACKEND) no está en ejecución"
else
    echo "Parando llama-server ($BACKEND) (PID: $(pgrep -f "^$LLAMA_BIN" | tr '\n' ' '))"
    pkill -f "^$LLAMA_BIN"          # SIGTERM: parada ordenada

    segundos=0
    while pgrep -f "^$LLAMA_BIN" > /dev/null && [ "$segundos" -lt "$ESPERA_MAX" ]; do
        sleep 1
        segundos=$((segundos + 1))
    done

    if ! pgrep -f "^$LLAMA_BIN" > /dev/null; then
        echo "llama-server ($BACKEND) parado tras $segundos s"
    else
        echo "No se ha detenido en $ESPERA_MAX s: forzando la parada (SIGKILL)"
        pkill -9 -f "^$LLAMA_BIN"
        sleep 1
        if pgrep -f "^$LLAMA_BIN" > /dev/null; then
            echo "ERROR: llama-server ($BACKEND) sigue en ejecución"
        else
            echo "llama-server ($BACKEND) parado (forzado)"
        fi
    fi
fi
