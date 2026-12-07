#!/bin/bash
# desinstalar_llamacpp.sh - versión 2 (07/12/26)
# Deshace lo que hace instalar_llamacpp.sh
# Uso (como root):
#   ./desinstalar_llamacpp.sh                   borra los ficheros instalados en /usr/local
#   ./desinstalar_llamacpp.sh --dependencias    además, desinstala con dnf los paquetes
#                                               que instaló instalar_llamacpp.sh
#   ./desinstalar_llamacpp.sh --codigo          además, borra el código fuente (/root/llama.cpp)
#   (las opciones se pueden combinar)

# Variables
LLAMA_DIR="/root/llama.cpp"
FICH_PAQUETES="/var/lib/sta_trabajo/llamacpp_paquetes.txt"

# Lectura de opciones
BORRAR_DEPENDENCIAS=0
BORRAR_CODIGO=0
OPCION_MALA=""
for opcion in "$@"; do
    case "$opcion" in
        --dependencias) BORRAR_DEPENDENCIAS=1 ;;
        --codigo)       BORRAR_CODIGO=1 ;;
        *)              OPCION_MALA="$opcion" ;;
    esac
done

if [ "$(id -u)" -ne 0 ]; then
    echo "ERROR: hay que ejecutar el script como root (su -)"
elif [ -n "$OPCION_MALA" ]; then
    echo "ERROR: opción no válida: $OPCION_MALA (válidas: --dependencias --codigo)"
elif pgrep -x llama-server > /dev/null; then
    echo "ERROR: llama-server está en ejecución. Páralo antes con ./parar_llamacpp.sh"
else

    # 1. Ficheros instalados por cmake --install
    #    Cada carpeta de compilación (build, build-cpu, build-cuda...) guarda en
    #    install_manifest.txt la lista de ficheros que instaló. Se recorren todas.
    borrados=0
    manifiestos=$(ls "$LLAMA_DIR"/build*/install_manifest.txt 2> /dev/null)
    if [ -z "$manifiestos" ]; then
        echo "No se ha encontrado ningún install_manifest.txt en $LLAMA_DIR/build*/"
    else
        for manifiesto in $manifiestos; do
            echo "Usando $manifiesto"
            while read -r fichero; do
                # Solo se borra si existe (fichero o enlace simbólico)
                if [ -e "$fichero" ] || [ -L "$fichero" ]; then
                    rm -f "$fichero"
                    borrados=$((borrados + 1))
                fi
            done < "$manifiesto"
        done
    fi
    echo "Ficheros borrados: $borrados"

    # Carpetas de CMake que quedan vacías (rmdir solo borra carpetas vacías)
    for carpeta in /usr/local/lib64/cmake/llama /usr/local/lib64/cmake/ggml; do
        if [ -d "$carpeta" ]; then
            rmdir --ignore-fail-on-non-empty "$carpeta"
        fi
    done

    # 2. Configuración del enlazador dinámico
    if [ -f /etc/ld.so.conf.d/llama.conf ]; then
        rm -f /etc/ld.so.conf.d/llama.conf
        ldconfig
        echo "Eliminado /etc/ld.so.conf.d/llama.conf"
    fi

    # 3. (Opcional) Dependencias instaladas por paquetes
    if [ "$BORRAR_DEPENDENCIAS" -eq 1 ]; then
        if [ -s "$FICH_PAQUETES" ]; then
            paquetes=$(tr '\n' ' ' < "$FICH_PAQUETES")
            echo "Desinstalando paquetes instalados por instalar_llamacpp.sh: $paquetes"
            if dnf remove -y $paquetes; then
                rm -f "$FICH_PAQUETES"
            fi
        else
            echo "No hay paquetes registrados para desinstalar (ya estaban en el sistema)"
        fi
    fi

    # 4. (Opcional) Código fuente y compilaciones
    if [ "$BORRAR_CODIGO" -eq 1 ] && [ -d "$LLAMA_DIR" ]; then
        rm -rf "$LLAMA_DIR"
        echo "Eliminado el código fuente $LLAMA_DIR"
    fi

    # Comprobación final
    if command -v llama-server > /dev/null 2>&1; then
        echo "AVISO: todavía hay un llama-server accesible: $(command -v llama-server)"
    else
        echo "llama.cpp desinstalado correctamente"
    fi
fi
