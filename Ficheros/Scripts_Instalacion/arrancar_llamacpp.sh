#!/bin/bash
# arrancar_llamacpp.sh - versión 9 (07/12/26)
# Arranque de llama-server en modo router (carga bajo demanda los modelos de DIR_MODELOS)
# Uso (como root): ./arrancar_llamacpp.sh
#   Dirección y puerto modificables sin editar el script:
#   HOST=0.0.0.0 PUERTO=9931 ./arrancar_llamacpp.sh

# Variables
LLAMA_BIN="/usr/local/bin/llama-server"     # ejecutable instalado desde código fuente
DIR_MODELOS="/root/defensa-Fernandez_Espinosa_Adrian/Modelos"
DIR_LOG="/var/log/sta_trabajo"
LOG="$DIR_LOG/llamacpp.log"
HOST="${HOST:-127.0.0.1}"                   # valor por defecto si no se indica al lanzarlo
PUERTO="${PUERTO:-9931}"
ESPERA_MAX=60                               # segundos máximos de espera al arranque

# Si HOST es 0.0.0.0 (todas las interfaces), la comprobación se hace por 127.0.0.1
if [ "$HOST" = "0.0.0.0" ]; then
    HOST_PRUEBA="127.0.0.1"
else
    HOST_PRUEBA="$HOST"
fi

if [ "$(id -u)" -ne 0 ]; then
    echo "ERROR: hay que ejecutar el script como root (su -)"
elif [ ! -x "$LLAMA_BIN" ]; then
    echo "ERROR: no existe el ejecutable $LLAMA_BIN (¿está instalado?)"
elif [ ! -d "$DIR_MODELOS" ]; then
    echo "ERROR: no existe el directorio de modelos $DIR_MODELOS"
elif ! ls "$DIR_MODELOS"/*.gguf > /dev/null 2>&1; then
    echo "ERROR: no hay modelos .gguf en $DIR_MODELOS"
elif pgrep -x llama-server > /dev/null; then
    # pgrep -x compara el nombre exacto del proceso
    echo "llama-server ya está en ejecución (PID: $(pgrep -x llama-server | tr '\n' ' '))"
elif ! mkdir -p "$DIR_LOG"; then
    echo "ERROR: no se puede crear $DIR_LOG"
else
    echo "Modelos disponibles en $DIR_MODELOS:"
    ls -1 "$DIR_MODELOS"/*.gguf

    # Arranque en segundo plano
    # nohup: el servidor sigue funcionando aunque se cierre la terminal
    nohup "$LLAMA_BIN" \
        --models-dir "$DIR_MODELOS" \
        --models-max 1 \
        --reasoning off \
        --host "$HOST" \
        --port "$PUERTO" > "$LOG" 2>&1 &
    PID=$!

    # Espera hasta que /health responda (servidor listo), el proceso termine o se agote el tiempo
    estado="esperando"
    segundos=0
    while [ "$estado" = "esperando" ]; do
        sleep 1
        segundos=$((segundos + 1))
        if ! kill -0 "$PID" 2> /dev/null; then
            estado="caido"                  # el proceso ya no existe
        elif curl -fsS "http://$HOST_PRUEBA:$PUERTO/health" > /dev/null 2>&1; then
            estado="listo"
        elif [ "$segundos" -ge "$ESPERA_MAX" ]; then
            estado="sin_respuesta"
        fi
    done

    if [ "$estado" = "listo" ]; then
        echo "llama-server arrancado (PID $PID) en http://$HOST:$PUERTO tras $segundos s"
        echo "Registro: $LOG"
    elif [ "$estado" = "caido" ]; then
        echo "ERROR: llama-server ha terminado durante el arranque. Últimas líneas del registro:"
        tail -n 15 "$LOG"
    else
        echo "ERROR: llama-server no responde en http://$HOST_PRUEBA:$PUERTO/health tras $ESPERA_MAX s (ver $LOG)"
    fi
fi
