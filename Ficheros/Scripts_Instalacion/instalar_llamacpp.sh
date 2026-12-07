#!/bin/bash
# instalar_llamacpp.sh - versión 9 (07/12/26)
# Instalación de llama.cpp (backend CPU) desde código fuente.
# Las dependencias de compilación se instalan mediante paquetes (dnf).
# Uso (como root): ./instalar_llamacpp.sh

# Variables
LLAMA_DIR="/root/llama.cpp"                 # código fuente
VERSION="v1.1.0"                            # etiqueta compilada y probada
BUILD_DIR="$LLAMA_DIR/build-cpu"            # carpeta de compilación propia del backend CPU
LLAMA_BIN="/usr/local/bin/llama-server"     # ejecutable instalado por cmake --install
DEPENDENCIAS="git cmake gcc-c++ ninja-build"
DIR_ESTADO="/var/lib/sta_trabajo"
FICH_PAQUETES="$DIR_ESTADO/llamacpp_paquetes.txt"   # paquetes que instala este script (para desinstalarlos)
HILOS=$(nproc)                              # nº de hilos de compilación = nº de CPUs del equipo

SECONDS=0                                   # contador de tiempo de bash

if [ "$(id -u)" -eq 0 ]; then

    # 1. Dependencias (instalación mediante paquetes)
    #    Se anotan solo los paquetes que NO estaban instalados antes, para que la
    #    desinstalación no elimine paquetes que ya traía el sistema (p. ej. git, gcc-c++).
    mkdir -p "$DIR_ESTADO"
    for paquete in $DEPENDENCIAS; do
        if ! rpm -q "$paquete" > /dev/null 2>&1; then
            echo "$paquete" >> "$FICH_PAQUETES"
        fi
    done
    if [ -f "$FICH_PAQUETES" ]; then
        sort -u -o "$FICH_PAQUETES" "$FICH_PAQUETES"     # sin repetidos
    fi

    echo "== 1/5 Instalando dependencias: $DEPENDENCIAS"
    if dnf install -y $DEPENDENCIAS; then

        # 2. Código fuente
        echo "== 2/5 Obteniendo el código fuente ($VERSION)"
        if [ ! -d "$LLAMA_DIR" ]; then
            git clone https://github.com/ggml-org/llama.cpp "$LLAMA_DIR"
        fi

        if [ -d "$LLAMA_DIR/.git" ] && cd "$LLAMA_DIR"; then

            if git fetch --tags origin &&
               git checkout --detach "refs/tags/$VERSION" &&
               git submodule update --init --recursive; then

                # 3. Configuración de la compilación
                #    GGML_CUDA/GGML_VULKAN=OFF de forma explícita: si la carpeta ya tuviera una
                #    configuración anterior con GPU, CMake la reutilizaría sin avisar.
                #    Tests y ejemplos desactivados: no hacen falta para el servidor y alargan la compilación.
                echo "== 3/5 Configurando (CMake + Ninja, backend CPU)"
                if cmake -S "$LLAMA_DIR" -B "$BUILD_DIR" -G Ninja \
                         -DCMAKE_BUILD_TYPE=Release \
                         -DCMAKE_INSTALL_PREFIX=/usr/local \
                         -DGGML_CUDA=OFF \
                         -DGGML_VULKAN=OFF \
                         -DLLAMA_BUILD_TESTS=OFF \
                         -DLLAMA_BUILD_EXAMPLES=OFF; then

                    # 4. Compilación e instalación
                    echo "== 4/5 Compilando con $HILOS hilos"
                    if cmake --build "$BUILD_DIR" -j "$HILOS" &&
                       cmake --install "$BUILD_DIR"; then

                        # 5. Bibliotecas: Linux no busca por defecto en /usr/local/lib64
                        echo "== 5/5 Configurando el enlazador dinámico y comprobando"
                        echo "/usr/local/lib64" > /etc/ld.so.conf.d/llama.conf

                        if ldconfig; then

                            # Comprobaciones finales
                            if [ ! -x "$LLAMA_BIN" ]; then
                                echo "ERROR: no se encuentra $LLAMA_BIN"
                            elif ldd "$LLAMA_BIN" | grep -q "not found"; then
                                ldd "$LLAMA_BIN" | grep "not found"
                                echo "ERROR: faltan bibliotecas para $LLAMA_BIN"
                            elif "$LLAMA_BIN" --version; then
                                echo
                                echo "llama.cpp $VERSION (CPU) instalado correctamente en $LLAMA_BIN"
                                echo "Ficheros instalados: $(wc -l < "$BUILD_DIR/install_manifest.txt") (lista en $BUILD_DIR/install_manifest.txt)"
                            else
                                echo "ERROR: $LLAMA_BIN no se ejecuta correctamente"
                            fi
                        else
                            echo "ERROR: fallo en ldconfig"
                        fi
                    else
                        echo "ERROR: fallo en la compilación o en cmake --install"
                    fi
                else
                    echo "ERROR: fallo en la configuración de CMake"
                fi
            else
                echo "ERROR: fallo al seleccionar la versión $VERSION"
            fi
        else
            echo "ERROR: no existe un repositorio válido en $LLAMA_DIR"
        fi
    else
        echo "ERROR: fallo al instalar las dependencias"
    fi

    echo "Tiempo total: $((SECONDS / 60)) min $((SECONDS % 60)) s"
else
    echo "ERROR: hay que ejecutar el script como root (su -)"
fi
