#!/bin/bash
# configurar_gpt4all.sh - versión 2 (07/12/26)
# Genera el fichero de configuración de GPT4All (GPT4All.ini) para que arranque
# con el servidor HTTP activo, sin el asistente del primer arranque y sin enviar datos.
# No necesita que GPT4All se haya abierto antes.
# Uso (como root, con GPT4All cerrado): ./configurar_gpt4all.sh

# Variables
CONFIG_DIR="/root/.config/nomic.ai"
CONFIG_FILE="$CONFIG_DIR/GPT4All.ini"
MODEL_DIR="/root/defensa-Fernandez_Espinosa_Adrian/Modelos"
GPT4ALL_BIN="/root/gpt4all/build-cpu/bin/chat"
PUERTO=4891
HILOS=4                 # hilos de CPU para la inferencia
VERSION_APP="3.10.0"    # versión de la aplicación (evita el asistente del primer arranque)

if [ "$(id -u)" -ne 0 ]; then
    echo "ERROR: hay que ejecutar el script como root (su -)"
elif [ ! -d "$MODEL_DIR" ]; then
    echo "ERROR: no existe el directorio de modelos $MODEL_DIR"
elif pgrep -f "^$GPT4ALL_BIN" > /dev/null; then
    # GPT4All reescribe el fichero al cerrarse: hay que configurarlo con la aplicación cerrada
    echo "ERROR: GPT4All está en ejecución. Páralo antes con ./parar_gpt4all.sh"
else
    mkdir -p "$CONFIG_DIR"

    # Copia de seguridad de la configuración anterior, si existe
    if [ -f "$CONFIG_FILE" ]; then
        cp "$CONFIG_FILE" "$CONFIG_FILE.bak"
        echo "Copia de la configuración anterior: $CONFIG_FILE.bak"
    fi

    # Parámetros:
    #   serverChat=true             activa la API HTTP (con false el puerto se abre pero responde 401)
    #   networkPort                 puerto de la API (solo escucha en 127.0.0.1)
    #   modelPath                   directorio de modelos compartido con llama.cpp
    #   threadCount                 hilos de CPU para la inferencia
    #   download/lastVersionStarted versión ya iniciada: no muestra el asistente del primer arranque
    #   network/isActive            false: no comparte conversaciones (Datalake)
    #   network/usageStatsActive    false: no envía estadísticas de uso
    cat > "$CONFIG_FILE" << FIN
[General]
serverChat=true
networkPort=$PUERTO
modelPath=$MODEL_DIR/
threadCount=$HILOS

[download]
lastVersionStarted=$VERSION_APP

[network]
isActive=false
usageStatsActive=false
FIN

    echo "Configuración escrita en $CONFIG_FILE:"
    cat "$CONFIG_FILE"
fi
