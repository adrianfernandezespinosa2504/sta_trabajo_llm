#!/bin/bash
# desinstalar_gpt4all.sh - versión 3 (07/12/26)
# Deshace lo que hacen instalar_gpt4all.sh y configurar_gpt4all.sh
# Uso (como root, con GPT4All parado):
#   ./desinstalar_gpt4all.sh                   borra los ficheros compilados (build*)
#   ./desinstalar_gpt4all.sh --codigo          además, borra el código fuente (/root/gpt4all)
#   ./desinstalar_gpt4all.sh --configuracion   además, borra GPT4All.ini
#   ./desinstalar_gpt4all.sh --dependencias    además, desinstala con dnf los paquetes
#                                              que instaló instalar_gpt4all.sh
#   (las opciones se pueden combinar; los modelos nunca se borran)

# Variables
GPT4ALL_DIR="/root/gpt4all"
GPT4ALL_BIN="$GPT4ALL_DIR/build-cpu/bin/chat"
CONFIG_FILE="/root/.config/nomic.ai/GPT4All.ini"
DIR_ESTADO="/var/lib/sta_trabajo"
FICH_PAQUETES="$DIR_ESTADO/gpt4all_paquetes.txt"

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
elif [ -n "$OPCION_MALA" ]; then
    echo "ERROR: opción no válida: $OPCION_MALA (válidas: --codigo --configuracion --dependencias)"
elif pgrep -f "^$GPT4ALL_DIR/build" > /dev/null; then
    echo "ERROR: GPT4All está en ejecución. Páralo antes con ./parar_gpt4all.sh"
else

    # 1. Ficheros compilados (todas las carpetas build*: build, build-cpu, build-cuda...)
    if ls -d "$GPT4ALL_DIR"/build* > /dev/null 2>&1; then
        for carpeta in "$GPT4ALL_DIR"/build*; do
            rm -rf "$carpeta"
            echo "Eliminado $carpeta"
        done
    else
        echo "No hay carpetas de compilación en $GPT4ALL_DIR"
    fi

    # 2. (Opcional) Código fuente
    if [ "$BORRAR_CODIGO" -eq 1 ] && [ -d "$GPT4ALL_DIR" ]; then
        rm -rf "$GPT4ALL_DIR"
        echo "Eliminado el código fuente $GPT4ALL_DIR"
    fi

    # 3. (Opcional) Configuración
    if [ "$BORRAR_CONFIG" -eq 1 ]; then
        rm -f "$CONFIG_FILE" "$CONFIG_FILE.bak"
        echo "Eliminada la configuración $CONFIG_FILE"
    fi

    # 4. (Opcional) Dependencias instaladas por paquetes
    if [ "$BORRAR_DEPENDENCIAS" -eq 1 ]; then
        if [ -s "$FICH_PAQUETES" ]; then
            paquetes=$(tr '\n' ' ' < "$FICH_PAQUETES")
            echo "Desinstalando paquetes instalados por instalar_gpt4all.sh: $paquetes"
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
    if [ -e "$GPT4ALL_BIN" ]; then
        echo "AVISO: todavía existe $GPT4ALL_BIN"
    else
        echo "GPT4All desinstalado correctamente"
    fi
fi
