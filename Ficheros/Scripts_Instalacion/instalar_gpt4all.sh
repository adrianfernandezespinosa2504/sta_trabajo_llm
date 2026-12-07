#!/bin/bash
# instalar_gpt4all.sh - versión 8 (07/12/26)
# Instalación de GPT4All desde código fuente, con backend CPU o CUDA.
# Las dependencias (compilador, Qt6, CUDA...) se instalan mediante paquetes (dnf).
# Cada versión se compila en su propia carpeta y se ejecuta desde ella:
#   CPU  -> /root/gpt4all/build-cpu/bin/chat
#   CUDA -> /root/gpt4all/build-cuda/bin/chat
# Uso (como root):
#   ./instalar_gpt4all.sh                 versión CPU
#   BACKEND=cuda ./instalar_gpt4all.sh    versión CUDA (CUDA 11.8, GPU GT 730)

# Variables comunes
BACKEND="${BACKEND:-cpu}"
GPT4ALL_DIR="/root/gpt4all"                 # código fuente (compartido por las dos versiones)
VERSION="v3.10.0"                           # etiqueta compilada y probada
BUILD_DIR="$GPT4ALL_DIR/build-$BACKEND"
GPT4ALL_BIN="$BUILD_DIR/bin/chat"
DIR_ESTADO="/var/lib/sta_trabajo"
FICH_PAQUETES="$DIR_ESTADO/gpt4all_${BACKEND}_paquetes.txt"   # paquetes que instala este script
QT_PRIVATE="$DIR_ESTADO/qt-private.cmake"                      # fichero auxiliar de CMake (paso 3)
HILOS=$(nproc)

# git, cmake, ninja: herramientas de compilación
# gcc-toolset-15: GCC 15 (el GCC 11 del sistema no soporta todo el C++23 que usa GPT4All)
# qt6-*: Qt 6.10 de EPEL (GPT4All exige Qt >= 6.8)
DEPENDENCIAS="git cmake gcc-c++ ninja-build gcc-toolset-15 gcc-toolset-15-gcc-c++
              qt6-qtbase-devel qt6-qtbase-private-devel qt6-qtdeclarative-devel
              qt6-qthttpserver-devel qt6-qtwebsockets-devel qt6-qtsvg-devel
              qt6-qttools-devel qt6-qtpdf-devel qt6-qt5compat qt6-qtshadertools qt6-linguist"

# Variables de CUDA (solo para BACKEND=cuda)
# La GT 730 tiene "compute capability" 3.5: solo la admiten las versiones de CUDA anteriores a la 12
CUDA_DIR="/usr/local/cuda-11.8"
CUDA_ARQ="35"
CUDA_REPO="https://developer.download.nvidia.com/compute/cuda/repos/rhel9/x86_64/cuda-rhel9.repo"
DEPENDENCIAS_CUDA="cuda-nvcc-11-8 cuda-cudart-devel-11-8 libcublas-devel-11-8 cuda-driver-devel-11-8"

# Opciones de CMake que dependen del backend
if [ "$BACKEND" = "cpu" ]; then
    OPCIONES_BACKEND="-DLLMODEL_CUDA=OFF -DLLMODEL_KOMPUTE=OFF"
elif [ "$BACKEND" = "cuda" ]; then
    # El código C++ de GPT4All se compila con GCC 15, pero el código CUDA (nvcc) usa el
    # GCC 11 del sistema (CMAKE_CUDA_HOST_COMPILER), porque CUDA 11.8 no admite GCC > 11
    OPCIONES_BACKEND="-DLLMODEL_CUDA=ON -DLLMODEL_KOMPUTE=OFF
                      -DCMAKE_CUDA_COMPILER=$CUDA_DIR/bin/nvcc
                      -DCMAKE_CUDA_HOST_COMPILER=/usr/bin/g++
                      -DCMAKE_CUDA_ARCHITECTURES=$CUDA_ARQ"
fi

SECONDS=0

if [ "$(id -u)" -ne 0 ]; then
    echo "ERROR: hay que ejecutar el script como root (su -)"
elif [ "$BACKEND" != "cpu" ] && [ "$BACKEND" != "cuda" ]; then
    echo "ERROR: BACKEND debe ser cpu o cuda (valor actual: $BACKEND)"
else
    mkdir -p "$DIR_ESTADO"

    # 0. Veyon (software del laboratorio) depende de Qt 6.6 e impide actualizar Qt a 6.10
    if rpm -q veyon > /dev/null 2>&1; then
        echo "AVISO: se desinstala Veyon porque impide instalar Qt 6.10 (conflicto de versiones de Qt)"
        dnf remove -y veyon
        echo "veyon" > "$DIR_ESTADO/gpt4all_veyon_eliminado.txt"
    fi

    # Repositorio de NVIDIA (solo CUDA)
    repo_ok=1
    if [ "$BACKEND" = "cuda" ]; then
        DEPENDENCIAS="$DEPENDENCIAS $DEPENDENCIAS_CUDA"
        if ! dnf repolist | grep -qi cuda; then
            echo "Añadiendo el repositorio de CUDA de NVIDIA"
            if ! dnf config-manager --add-repo "$CUDA_REPO"; then
                repo_ok=0
            fi
        fi
    fi

    # 1. Dependencias: se anotan solo los paquetes que NO estaban instalados antes
    for paquete in $DEPENDENCIAS; do
        if ! rpm -q "$paquete" > /dev/null 2>&1; then
            echo "$paquete" >> "$FICH_PAQUETES"
        fi
    done
    if [ -f "$FICH_PAQUETES" ]; then
        sort -u -o "$FICH_PAQUETES" "$FICH_PAQUETES"
    fi

    echo "== 1/5 Instalando dependencias ($BACKEND)"
    if [ "$repo_ok" -eq 1 ] && dnf install -y $DEPENDENCIAS; then

        if [ "$BACKEND" = "cuda" ] && [ ! -x "$CUDA_DIR/bin/nvcc" ]; then
            echo "ERROR: no se encuentra el compilador de CUDA $CUDA_DIR/bin/nvcc"
        elif ! source /opt/rh/gcc-toolset-15/enable; then
            # Activación de GCC 15 solo para este script (no cambia el compilador del sistema)
            echo "ERROR: no se puede activar GCC Toolset 15"
        else
            echo "Compilador C++: $(g++ --version | head -n 1)"

            # 2. Código fuente (con submódulos: incluye su propia copia de llama.cpp)
            echo "== 2/5 Obteniendo el código fuente ($VERSION)"
            if [ ! -d "$GPT4ALL_DIR" ]; then
                git clone https://github.com/nomic-ai/gpt4all.git "$GPT4ALL_DIR"
            fi

            if [ -d "$GPT4ALL_DIR/.git" ] && cd "$GPT4ALL_DIR"; then

                if git fetch --tags origin &&
                   git checkout --detach "refs/tags/$VERSION" &&
                   git submodule update --init --recursive; then

                    # 3. Configuración
                    #    La dependencia QXlsx usa Qt6::GuiPrivate sin cargarlo: se carga con un
                    #    fichero auxiliar (CMAKE_PROJECT_QXlsx_INCLUDE) sin modificar el código original.
                    echo 'find_package(Qt6GuiPrivate CONFIG REQUIRED)' > "$QT_PRIVATE"
                    # La configuración guardada de una compilación anterior (CMakeCache.txt) se borra:
                    # si cambia el compilador, CMake la rehace ignorando las opciones de la línea de
                    # comandos (p. ej. volvería a activar los tests). El código ya compilado se reutiliza.
                    rm -f "$BUILD_DIR/CMakeCache.txt"
                    echo "== 3/5 Configurando (CMake + Ninja, backend $BACKEND)"
                    if cmake -S gpt4all-chat -B "$BUILD_DIR" -G Ninja \
                             -DCMAKE_BUILD_TYPE=Release \
                             -DGPT4ALL_TEST=OFF \
                             -DCMAKE_PROJECT_QXlsx_INCLUDE="$QT_PRIVATE" \
                             $OPCIONES_BACKEND; then

                        # 4. Compilación
                        echo "== 4/5 Compilando con $HILOS hilos"
                        if cmake --build "$BUILD_DIR" -j "$HILOS"; then

                            # 5. Comprobaciones
                            #    (la biblioteca CUDA se carga solo al usarla, por eso no se comprueba con ldd)
                            echo "== 5/5 Comprobando"
                            if [ ! -x "$GPT4ALL_BIN" ]; then
                                echo "ERROR: no se encuentra el ejecutable $GPT4ALL_BIN"
                            elif ldd "$GPT4ALL_BIN" | grep -q "not found"; then
                                ldd "$GPT4ALL_BIN" | grep "not found"
                                echo "ERROR: faltan bibliotecas para $GPT4ALL_BIN"
                            else
                                echo
                                echo "GPT4All $VERSION ($BACKEND) compilado correctamente: $GPT4ALL_BIN"
                                echo "Commit: $(git rev-parse --short HEAD)"
                                echo "Bibliotecas de modelos generadas:"
                                ls -1 "$BUILD_DIR"/bin/libllamamodel-mainline-*.so
                            fi
                        else
                            echo "ERROR: fallo en la compilación"
                        fi
                    else
                        echo "ERROR: fallo en la configuración de CMake"
                    fi
                else
                    echo "ERROR: fallo al seleccionar la versión $VERSION"
                fi
            else
                echo "ERROR: no existe un repositorio válido en $GPT4ALL_DIR"
            fi
        fi
    else
        echo "ERROR: fallo al instalar las dependencias (o al añadir el repositorio de CUDA)"
    fi

    echo "Tiempo total: $((SECONDS / 60)) min $((SECONDS % 60)) s"
fi
