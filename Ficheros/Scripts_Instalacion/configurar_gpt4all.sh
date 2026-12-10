#!/bin/bash
# configurar_gpt4all.sh - versión 3 (07/12/26)
# Genera el fichero de configuración de GPT4All (GPT4All.ini) para que arranque
# con el servidor HTTP activo, sin el asistente del primer arranque y sin enviar datos.
# El fichero es común a las versiones CPU y CUDA: lo que cambia es el dispositivo de cálculo.
# No necesita que GPT4All se haya abierto antes.
# Uso (como root, con GPT4All cerrado):
#   ./configurar_gpt4all.sh                 dispositivo "CPU"
#   BACKEND=cuda ./configurar_gpt4all.sh    dispositivo "Auto" (usa la GPU si está disponible)
#   DISPOSITIVO="<nombre>" ./configurar_gpt4all.sh   dispositivo concreto (nombre tal como
#                                                    aparece en Settings > Device de GPT4All)

# Variables
BACKEND="${BACKEND:-cpu}"
CONFIG_DIR="/root/.config/nomic.ai"
CONFIG_FILE="$CONFIG_DIR/GPT4All.ini"
MODEL_DIR="/root/defensa-Fernandez_Espinosa_Adrian/Modelos"
PUERTO=4891
HILOS=4                 # hilos de CPU (mismo valor que en llama.cpp para comparar)
VERSION_APP="3.10.0"    # versión de la aplicación (evita el asistente del primer arranque)

if [ "$BACKEND" = "cuda" ]; then
    DISPOSITIVO="${DISPOSITIVO:-Auto}"
else
    DISPOSITIVO="${DISPOSITIVO:-CPU}"
fi

if [ "$(id -u)" -ne 0 ]; then
    echo "ERROR: hay que ejecutar el script como root (su -)"
elif [ "$BACKEND" != "cpu" ] && [ "$BACKEND" != "cuda" ]; then
    echo "ERROR: BACKEND debe ser cpu o cuda (valor actual: $BACKEND)"
elif [ ! -d "$MODEL_DIR" ]; then
    echo "ERROR: no existe el directorio de modelos $MODEL_DIR"
elif pgrep -f "^/root/gpt4all/build" > /dev/null; then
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
    #   device                      dispositivo de cálculo: CPU, Auto o el nombre de una GPU
    #   download/lastVersionStarted versión ya iniciada: no muestra el asistente del primer arranque
    #   network/isActive            false: no comparte conversaciones (Datalake)
    #   network/usageStatsActive    false: no envía estadísticas de uso
    cat > "$CONFIG_FILE" << FIN
[General]
serverChat=true
networkPort=$PUERTO
modelPath=$MODEL_DIR/
threadCount=$HILOS
device=$DISPOSITIVO

[download]
lastVersionStarted=$VERSION_APP

[network]
isActive=false
usageStatsActive=false
FIN

    echo "Configuración ($BACKEND) escrita en $CONFIG_FILE:"
    cat "$CONFIG_FILE"
fi
