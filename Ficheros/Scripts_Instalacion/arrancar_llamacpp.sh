#!/bin/bash
# arrancar_llamacpp.sh - versión 8 (04/12/26)
# Uso: ./arrancar_llamacpp.sh <id_modelo> 

# Variables
LLAMA_BIN="/usr/local/bin/llama-server"     # ejecutable instalado desde código fuente
DIR_MODELOS="/root/defensa-Fernandez_Espinosa_Adrian/Modelos"
DIR_LOG="/var/log/sta_trabajo"
LOG="$DIR_LOG/llamacpp.log"

HOST="127.0.0.1"
PUERTO="9931"

# Arranque
# Comprobación de argumentos
if [ "$#" -eq 0 ]; then

    # Comprobación del ejecutable
    if [ -x "$LLAMA_BIN" ]; then

        # Comprobación del directorio de modelos
        if [ -d "$DIR_MODELOS" ]; then

            # Comprobación de que existe al menos un modelo GGUF
            if ls -la "$DIR_MODELOS"/*.gguf; then

                # Preparación del fichero de registro
                if mkdir -p "$DIR_LOG" && touch "$LOG"; then

                    # Comprobación de si el servidor ya está en ejecución
                    if ps -ax | grep -v grep | grep -q "$LLAMA_BIN"; then
                        echo "Llama.cpp ya está en ejecución"
                    else

                        # Arranque del servidor en modo router
                        "$LLAMA_BIN" \
                            --models-dir "$DIR_MODELOS" \
                            --models-max 1 \
                            --reasoning off \
                            --host "$HOST" \
                            --port "$PUERTO" > "$LOG" 2>&1 &

                        echo "Servidor llama.cpp iniciado en modo router. Registro: $LOG"
                    fi
                else
                    echo "Error al preparar el directorio o fichero de registro"
                fi
            else
                echo "No se encuentran modelos GGUF en $DIR_MODELOS"
            fi
        else
            echo "No existe el directorio de modelos $DIR_MODELOS"
        fi
    else
        echo "No existe el ejecutable $LLAMA_BIN (revisar permisos de ejecución)"
    fi
else
    echo "Uso: ./arrancar_llamacpp.sh  (arranque del servidor en modo router)"
fi
