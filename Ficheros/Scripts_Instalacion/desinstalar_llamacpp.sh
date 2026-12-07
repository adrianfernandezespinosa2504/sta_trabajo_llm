#!/bin/bash
# desinstalar_llamacpp.sh - versión 3 (07/12/26)
# Deshace lo que hace instalar_llamacpp.sh para la versión indicada (CPU o CUDA)
# Uso (como root):
#   ./desinstalar_llamacpp.sh                   borra la versión CPU instalada en /usr/local
#   BACKEND=cuda ./desinstalar_llamacpp.sh      borra la versión CUDA de /opt/llama.cpp-cuda
#   Opciones (combinables):
#     --dependencias   además, desinstala con dnf los paquetes que instaló instalar_llamacpp.sh
#                      para esa versión
#     --compilacion    además, borra la carpeta de compilación de esa versión (build-cpu o build-cuda)
#     --codigo         además, borra todo el código fuente (/root/llama.cpp), con las dos compilaciones

# Variables
BACKEND="${BACKEND:-cpu}"
LLAMA_DIR="/root/llama.cpp"
DIR_ESTADO="/var/lib/sta_trabajo"
FICH_PAQUETES="$DIR_ESTADO/llamacpp_${BACKEND}_paquetes.txt"

if [ "$BACKEND" = "cpu" ]; then
    BUILD_DIR="$LLAMA_DIR/build-cpu"
    PREFIJO="/usr/local"
elif [ "$BACKEND" = "cuda" ]; then
    BUILD_DIR="$LLAMA_DIR/build-cuda"
    PREFIJO="/opt/llama.cpp-cuda"
fi
LLAMA_BIN="$PREFIJO/bin/llama-server"
MANIFIESTO="$BUILD_DIR/install_manifest.txt"

# Lectura de opciones
BORRAR_DEPENDENCIAS=0
BORRAR_COMPILACION=0
BORRAR_CODIGO=0
OPCION_MALA=""
for opcion in "$@"; do
    case "$opcion" in
        --dependencias) BORRAR_DEPENDENCIAS=1 ;;
        --compilacion)  BORRAR_COMPILACION=1 ;;
        --codigo)       BORRAR_CODIGO=1 ;;
        *)              OPCION_MALA="$opcion" ;;
    esac
done

if [ "$(id -u)" -ne 0 ]; then
    echo "ERROR: hay que ejecutar el script como root (su -)"
elif [ "$BACKEND" != "cpu" ] && [ "$BACKEND" != "cuda" ]; then
    echo "ERROR: BACKEND debe ser cpu o cuda (valor actual: $BACKEND)"
elif [ -n "$OPCION_MALA" ]; then
    echo "ERROR: opción no válida: $OPCION_MALA (válidas: --dependencias --compilacion --codigo)"
elif pgrep -f "^$LLAMA_BIN" > /dev/null; then
    echo "ERROR: llama-server ($BACKEND) está en ejecución. Páralo antes con ./parar_llamacpp.sh"
elif [ "$BORRAR_CODIGO" -eq 1 ] && pgrep -f "^/usr/local/bin/llama-server|^/opt/llama.cpp-cuda/bin/llama-server" > /dev/null; then
    echo "ERROR: --codigo borra las dos compilaciones y hay un llama-server en ejecución"
else

    # 1. Ficheros instalados por cmake --install (lista en install_manifest.txt)
    borrados=0
    if [ -f "$MANIFIESTO" ]; then
        echo "Usando $MANIFIESTO"
        while read -r fichero; do
            if [ -e "$fichero" ] || [ -L "$fichero" ]; then
                rm -f "$fichero"
                borrados=$((borrados + 1))
            fi
        done < "$MANIFIESTO"
    else
        echo "No existe $MANIFIESTO (¿estaba instalada la versión $BACKEND?)"
    fi
    echo "Ficheros borrados: $borrados"

    # Carpetas que quedan vacías
    if [ "$BACKEND" = "cpu" ]; then
        for carpeta in /usr/local/lib64/cmake/llama /usr/local/lib64/cmake/ggml; do
            if [ -d "$carpeta" ]; then
                rmdir --ignore-fail-on-non-empty "$carpeta"
            fi
        done
    elif [ -d "$PREFIJO" ]; then
        # /opt/llama.cpp-cuda es propia de esta instalación: se borran todas sus carpetas vacías
        find "$PREFIJO" -depth -type d -empty -delete
    fi

    # 2. Configuración del enlazador dinámico (solo la versión CPU la usa)
    if [ "$BACKEND" = "cpu" ] && [ -f /etc/ld.so.conf.d/llama.conf ]; then
        rm -f /etc/ld.so.conf.d/llama.conf
        ldconfig
        echo "Eliminado /etc/ld.so.conf.d/llama.conf"
    fi

    # 3. (Opcional) Dependencias instaladas por paquetes para esta versión
    if [ "$BORRAR_DEPENDENCIAS" -eq 1 ]; then
        if [ -s "$FICH_PAQUETES" ]; then
            paquetes=$(tr '\n' ' ' < "$FICH_PAQUETES")
            echo "Desinstalando paquetes instalados por instalar_llamacpp.sh ($BACKEND): $paquetes"
            if dnf remove -y $paquetes; then
                rm -f "$FICH_PAQUETES"
            fi
        else
            echo "No hay paquetes registrados para desinstalar (ya estaban en el sistema)"
        fi
    fi

    # 4. (Opcional) Carpeta de compilación de esta versión
    if [ "$BORRAR_COMPILACION" -eq 1 ] && [ -d "$BUILD_DIR" ]; then
        rm -rf "$BUILD_DIR"
        echo "Eliminada la carpeta de compilación $BUILD_DIR"
    fi

    # 5. (Opcional) Todo el código fuente
    if [ "$BORRAR_CODIGO" -eq 1 ] && [ -d "$LLAMA_DIR" ]; then
        rm -rf "$LLAMA_DIR"
        echo "Eliminado el código fuente $LLAMA_DIR"
    fi

    # Comprobación final
    if [ -e "$LLAMA_BIN" ]; then
        echo "AVISO: todavía existe $LLAMA_BIN"
    else
        echo "llama.cpp ($BACKEND) desinstalado correctamente"
    fi
fi
