#!/bin/bash
# descargar_modelos.sh - versión 3 (07/12/26)
# Descarga de los modelos GGUF compartidos por llama.cpp y GPT4All
# Uso: ./descargar_modelos.sh

# Variables
DIR_MODELOS="/root/defensa-Fernandez_Espinosa_Adrian/Modelos"

# Lista de modelos: "nombre_de_fichero|URL"
MODELOS=(
    "Llama-3.2-1B-Instruct-Q4_0.gguf|https://huggingface.co/bartowski/Llama-3.2-1B-Instruct-GGUF/resolve/main/Llama-3.2-1B-Instruct-Q4_0.gguf"
    "Phi-3-mini-4k-instruct.Q4_0.gguf|https://huggingface.co/QuantFactory/Phi-3-mini-4k-instruct-GGUF/resolve/main/Phi-3-mini-4k-instruct.Q4_0.gguf"
    "mistral-7b-instruct-v0.1.Q4_0.gguf|https://huggingface.co/TheBloke/Mistral-7B-Instruct-v0.1-GGUF/resolve/main/mistral-7b-instruct-v0.1.Q4_0.gguf"
)

errores=0

if mkdir -p "$DIR_MODELOS"; then

    for entrada in "${MODELOS[@]}"; do
        fichero="${entrada%%|*}"            # parte anterior a "|"
        url="${entrada#*|}"                 # parte posterior a "|"
        destino="$DIR_MODELOS/$fichero"

        # Todo fichero GGUF válido empieza por los 4 bytes "GGUF"
        if [ -s "$destino" ] && [ "$(head -c 4 "$destino")" = "GGUF" ]; then
            echo "[OK] $fichero ya existe y es un GGUF válido. Se omite la descarga."
        else
            # Un fichero existente pero no válido (p. ej. una página de error guardada) se elimina
            if [ -e "$destino" ]; then
                echo "[AVISO] $fichero existe pero no es un GGUF válido: se elimina y se descarga de nuevo"
                rm -f "$destino"
            fi

            echo "[..] Descargando $fichero"
            # -f: falla ante errores HTTP (404, 500...) en lugar de guardar la página de error
            # --retry 3: reintenta si la conexión se corta
            # Se descarga a un fichero temporal y solo se renombra si es un GGUF válido
            if curl -fL --retry 3 -o "$destino.parcial" "$url" &&
               [ "$(head -c 4 "$destino.parcial")" = "GGUF" ]; then
                mv "$destino.parcial" "$destino"
                echo "[OK] $fichero descargado ($(du -h "$destino" | cut -f1))"
            else
                rm -f "$destino.parcial"
                echo "[ERROR] Fallo al descargar $fichero"
                errores=$((errores + 1))
            fi
        fi
    done

    echo
    ls -lh "$DIR_MODELOS"/*.gguf 2>/dev/null
    if [ "$errores" -eq 0 ]; then
        echo "Todos los modelos están disponibles en $DIR_MODELOS"
    else
        echo "Terminado con $errores error(es)"
    fi
else
    echo "ERROR: no se puede crear $DIR_MODELOS"
fi
