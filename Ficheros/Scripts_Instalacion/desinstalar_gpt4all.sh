#!/bin/bash
# desinstalar_gpt4all.sh - versión 4 (07/12/26)
# Deshace lo que hacen instalar_gpt4all.sh y configurar_gpt4all.sh para la versión indicada
# Uso (como root, con GPT4All parado):
#   ./desinstalar_gpt4all.sh                 borra la compilación CPU  (build-cpu)
#   BACKEND=cuda ./desinstalar_gpt4all.sh    borra la compilación CUDA (build-cuda)
#   Opciones (combinables; los modelos nunca se borran):
#     --codigo          además, borra todo el código fuente (/root/gpt4all), con las dos compilaciones
#     --configuracion   además, borra GPT4All.ini
#     --dependencias    además, desinstala con dnf los paquetes que instaló
#                       instalar_gpt4all.sh para esa versión

# Variables
BACKEND="${BACKEND:-cpu}"
GPT4ALL_DIR="/root/gpt4all"
BUILD_DIR="$GPT4ALL_DIR/build-$BACKEND"
CONFIG_FILE="/root/.config/nomic.ai/GPT4All.ini"
DIR_ESTADO="/var/lib/sta_trabajo"
FICH_PAQUETES="$DIR_ESTADO/gpt4all_${BACKEND}_paquetes.txt"

# Lectura de opciones
BORRAR_CODIGO=0
BORRAR_CONFIG=0
BORRAR_DEPENDENCIAS=0
OPCION_MALA=""
for opcion in "$@"; do
    case "$opcion" in
        --codigo)        BORRAR_CODIGO=1 ;;
        --configuracion) BORRAR_CONFIG=1 ;;
        --dependencias)  BORRAR_DEPENDENCIAS=1 ;;
        *)               OPCION_MALA="$opcion" ;;
    esac
done

if [ "$(id -u)" -ne 0 ]; then
    echo "ERROR: hay que ejecutar el script como root (su -)"
elif [ "$BACKEND" != "cpu" ] && [ "$BACKEND" != "cuda" ]; then
    echo "ERROR: BACKEND debe ser cpu o cuda (valor actual: $BACKEND)"
elif [ -n "$OPCION_MALA" ]; then
    echo "ERROR: opción no válida: $OPCION_MALA (válidas: --codigo --configuracion --dependencias)"
elif pgrep -f "^/root/gpt4all/build" > /dev/null; then
    echo "ERROR: GPT4All está en ejecución. Páralo antes con ./parar_gpt4all.sh"
else

    # 1. Compilación de esta versión
    if [ -d "$BUILD_DIR" ]; then
        rm -rf "$BUILD_DIR"
        echo "Eliminada la compilación $BUILD_DIR"
    else
        echo "No existe $BUILD_DIR (¿estaba compilada la versión $BACKEND?)"
    fi

    # 2. (Opcional) Todo el código fuente
    if [ "$BORRAR_CODIGO" -eq 1 ] && [ -d "$GPT4ALL_DIR" ]; then
        rm -rf "$GPT4ALL_DIR"
        echo "Eliminado el código fuente $GPT4ALL_DIR"
    fi

    # 3. (Opcional) Configuración
    if [ "$BORRAR_CONFIG" -eq 1 ]; then
        rm -f "$CONFIG_FILE" "$CONFIG_FILE.bak"
        echo "Eliminada la configuración $CONFIG_FILE"
    fi

    # 4. (Opcional) Dependencias instaladas por paquetes para esta versión
    if [ "$BORRAR_DEPENDENCIAS" -eq 1 ]; then
        if [ -s "$FICH_PAQUETES" ]; then
            paquetes=$(tr '\n' ' ' < "$FICH_PAQUETES")
            echo "Desinstalando paquetes instalados por instalar_gpt4all.sh ($BACKEND): $paquetes"
            if dnf remove -y $paquetes; then
                rm -f "$FICH_PAQUETES"
            fi
        else
            echo "No hay paquetes registrados para desinstalar (ya estaban en el sistema)"
        fi
        if [ -f "$DIR_ESTADO/gpt4all_veyon_eliminado.txt" ]; then
            echo "AVISO: la instalación eliminó Veyon; para recuperarlo: dnf install veyon"
        fi
    fi

    # Comprobación final
    if [ -e "$BUILD_DIR/bin/chat" ]; then
        echo "AVISO: todavía existe $BUILD_DIR/bin/chat"
    else
        echo "GPT4All ($BACKEND) desinstalado correctamente"
    fi
fi
