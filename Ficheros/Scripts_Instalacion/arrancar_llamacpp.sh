#!/bin/bash
# arrancar_llamacpp.sh - versión 13 (11/12/26)
# v13: en la versión CUDA, CAPAS_GPU vale "auto" por defecto (antes 99): llama.cpp lleva a la GPU
#      todas las capas que caben (Llama 3.2 entero; Phi-3 y Mistral solo una parte). Con 99 fallaban
#      Phi-3 y Mistral por falta de memoria en la GT 730 (2 GB)
# v12: CAPAS_GPU=auto deja que llama.cpp calcule cuántas capas caben en la memoria libre de la GPU
#      (si se fija un número, el ajuste automático se desactiva); LOTE fija --ubatch-size (opcional)
# Arranque de llama-server en modo router (carga bajo demanda los modelos de DIR_MODELOS)
# Uso (como root):
#   ./arrancar_llamacpp.sh                 versión CPU  (puerto 9931)
#   BACKEND=cuda ./arrancar_llamacpp.sh    versión CUDA (puerto 9932, capas en la GPU que quepan)
#   Otras variables modificables al lanzarlo: HOST, PUERTO, HILOS, CONTEXTO, CAPAS_GPU (número o auto), LOTE
#   Ejemplo: HOST=0.0.0.0 HILOS=4 ./arrancar_llamacpp.sh

# Variables
BACKEND="${BACKEND:-cpu}"
DIR_MODELOS="/root/defensa-Fernandez_Espinosa_Adrian/Modelos"
DIR_LOG="/var/log/sta_trabajo"
HOST="${HOST:-127.0.0.1}"
HILOS="${HILOS:-4}"                         # hilos de CPU (mismo valor que en GPT4All para comparar)
CONTEXTO="${CONTEXTO:-2048}"                # tokens de contexto (por defecto en GPT4All: 2048). Sin esta
                                            # opción se reserva el máximo del modelo (128K en Llama 3.2):
                                            # varios GB de memoria, que no caben en los 2 GB de la GT 730
ESPERA_MAX=60                               # segundos máximos de espera al arranque

# Valores que dependen del backend
if [ "$BACKEND" = "cpu" ]; then
    LLAMA_BIN="/usr/local/bin/llama-server"
    PUERTO="${PUERTO:-9931}"
    CAPAS_GPU="0"                           # ninguna capa en la GPU
elif [ "$BACKEND" = "cuda" ]; then
    LLAMA_BIN="/opt/llama.cpp-cuda/bin/llama-server"
    PUERTO="${PUERTO:-9932}"
    CAPAS_GPU="${CAPAS_GPU:-auto}"          # auto = llama.cpp calcula cuántas capas caben en la GPU
fi
LOG="$DIR_LOG/llamacpp-$BACKEND.log"

# Opción de capas en GPU: con "auto" no se pasa --n-gpu-layers y llama.cpp ajusta las capas
# a la memoria libre de la GPU; con un número, se usa ese número
if [ "$CAPAS_GPU" = "auto" ]; then
    OPCION_CAPAS=""
else
    OPCION_CAPAS="--n-gpu-layers $CAPAS_GPU"
fi

# Opción de lote físico (--ubatch-size, 512 por defecto): un valor menor reduce la memoria
# temporal que usa la GPU al procesar el prompt (útil en la GT 730, de 2 GB)
LOTE="${LOTE:-}"
if [ -n "$LOTE" ]; then
    OPCION_LOTE="--ubatch-size $LOTE"
else
    OPCION_LOTE=""
fi

# Si HOST es 0.0.0.0 (todas las interfaces), la comprobación se hace por 127.0.0.1
if [ "$HOST" = "0.0.0.0" ]; then
    HOST_PRUEBA="127.0.0.1"
else
    HOST_PRUEBA="$HOST"
fi

if [ "$(id -u)" -ne 0 ]; then
    echo "ERROR: hay que ejecutar el script como root (su -)"
elif [ "$BACKEND" != "cpu" ] && [ "$BACKEND" != "cuda" ]; then
    echo "ERROR: BACKEND debe ser cpu o cuda (valor actual: $BACKEND)"
elif [ ! -x "$LLAMA_BIN" ]; then
    echo "ERROR: no existe el ejecutable $LLAMA_BIN (¿está instalada la versión $BACKEND?)"
elif [ ! -d "$DIR_MODELOS" ]; then
    echo "ERROR: no existe el directorio de modelos $DIR_MODELOS"
elif ! ls "$DIR_MODELOS"/*.gguf > /dev/null 2>&1; then
    echo "ERROR: no hay modelos .gguf en $DIR_MODELOS"
elif pgrep -f "^$LLAMA_BIN" > /dev/null; then
    # Se busca por la ruta del ejecutable: así se distinguen la versión CPU y la CUDA
    echo "llama-server ($BACKEND) ya está en ejecución (PID: $(pgrep -f "^$LLAMA_BIN" | tr '\n' ' '))"
elif ! mkdir -p "$DIR_LOG"; then
    echo "ERROR: no se puede crear $DIR_LOG"
else
    echo "Modelos disponibles en $DIR_MODELOS:"
    ls -1 "$DIR_MODELOS"/*.gguf

    # Arranque en segundo plano (nohup: sigue funcionando aunque se cierre la terminal)
    # --threads: hilos de CPU   --ctx-size: tamaño del contexto
    # --n-gpu-layers: capas del modelo que se llevan a la GPU
    nohup "$LLAMA_BIN" \
        --models-dir "$DIR_MODELOS" \
        --models-max 1 \
        --reasoning off \
        --threads "$HILOS" \
        --ctx-size "$CONTEXTO" \
        $OPCION_CAPAS $OPCION_LOTE \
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
            estado="caido"
        elif curl -fsS "http://$HOST_PRUEBA:$PUERTO/health" > /dev/null 2>&1; then
            estado="listo"
        elif [ "$segundos" -ge "$ESPERA_MAX" ]; then
            estado="sin_respuesta"
        fi
    done

    if [ "$estado" = "listo" ]; then
        echo "llama-server ($BACKEND) arrancado (PID $PID) en http://$HOST:$PUERTO tras $segundos s"
        echo "Hilos: $HILOS   Contexto: $CONTEXTO   Capas en GPU: $CAPAS_GPU   Lote: ${LOTE:-512}   Registro: $LOG"
    elif [ "$estado" = "caido" ]; then
        echo "ERROR: llama-server ha terminado durante el arranque. Últimas líneas del registro:"
        tail -n 15 "$LOG"
    else
        echo "ERROR: llama-server no responde en http://$HOST_PRUEBA:$PUERTO/health tras $ESPERA_MAX s (ver $LOG)"
    fi
fi
