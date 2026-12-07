#!/bin/bash
# instalar_gpt4all.sh - versión 6 (07/12/26)
# Instalación de GPT4All (backend CPU) desde código fuente.
# Las dependencias (compilador, Qt6...) se instalan mediante paquetes (dnf).
# Uso (como root): ./instalar_gpt4all.sh

# Variables
GPT4ALL_DIR="/root/gpt4all"                 # código fuente
VERSION="v3.10.0"                           # etiqueta compilada y probada
BUILD_DIR="$GPT4ALL_DIR/build-cpu"          # carpeta de compilación propia del backend CPU
GPT4ALL_BIN="$BUILD_DIR/bin/chat"           # ejecutable generado
DIR_ESTADO="/var/lib/sta_trabajo"
FICH_PAQUETES="$DIR_ESTADO/gpt4all_paquetes.txt"    # paquetes que instala este script
QT_PRIVATE="$DIR_ESTADO/qt-private.cmake"           # fichero auxiliar de CMake (ver paso 3)
HILOS=$(nproc)

# git, cmake, ninja: herramientas de compilación
# gcc-toolset-15: GCC 15 (el GCC 11 del sistema no soporta todo el C++23 que usa GPT4All)
# qt6-*: Qt 6.10 de EPEL (GPT4All exige Qt >= 6.8)
DEPENDENCIAS="git cmake gcc-c++ ninja-build gcc-toolset-15 gcc-toolset-15-gcc-c++
              qt6-qtbase-devel qt6-qtbase-private-devel qt6-qtdeclarative-devel
              qt6-qthttpserver-devel qt6-qtwebsockets-devel qt6-qtsvg-devel
              qt6-qttools-devel qt6-qtpdf-devel qt6-qt5compat qt6-qtshadertools qt6-linguist"

SECONDS=0

if [ "$(id -u)" -eq 0 ]; then

    mkdir -p "$DIR_ESTADO"

    # 0. Veyon (software del laboratorio) depende de Qt 6.6 e impide actualizar Qt a 6.10
    if rpm -q veyon > /dev/null 2>&1; then
        echo "AVISO: se desinstala Veyon porque impide instalar Qt 6.10 (conflicto de versiones de Qt)"
        dnf remove -y veyon
        echo "veyon" > "$DIR_ESTADO/gpt4all_veyon_eliminado.txt"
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

    echo "== 1/5 Instalando dependencias"
    if dnf install -y $DEPENDENCIAS; then

        # Activación de GCC 15 solo para este script (no cambia el compilador del sistema)
        if source /opt/rh/gcc-toolset-15/enable; then
            echo "Compilador: $(g++ --version | head -n 1)"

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
                    #    CUDA y Kompute desactivados: compilación solo para CPU.
                    echo 'find_package(Qt6GuiPrivate CONFIG REQUIRED)' > "$QT_PRIVATE"
                    echo "== 3/5 Configurando (CMake + Ninja, backend CPU)"
                    if cmake -S gpt4all-chat -B "$BUILD_DIR" -G Ninja \
                             -DCMAKE_BUILD_TYPE=Release \
                             -DLLMODEL_CUDA=OFF \
                             -DLLMODEL_KOMPUTE=OFF \
                             -DGPT4ALL_TEST=OFF \
                             -DCMAKE_PROJECT_QXlsx_INCLUDE="$QT_PRIVATE"; then

                        # 4. Compilación
                        echo "== 4/5 Compilando con $HILOS hilos"
                        if cmake --build "$BUILD_DIR" -j "$HILOS"; then

                            # 5. Comprobaciones
                            echo "== 5/5 Comprobando"
                            if [ ! -x "$GPT4ALL_BIN" ]; then
                                echo "ERROR: no se encuentra el ejecutable $GPT4ALL_BIN"
                            elif ldd "$GPT4ALL_BIN" | grep -q "not found"; then
                                ldd "$GPT4ALL_BIN" | grep "not found"
                                echo "ERROR: faltan bibliotecas para $GPT4ALL_BIN"
                            else
                                echo
                                echo "GPT4All $VERSION (CPU) compilado correctamente: $GPT4ALL_BIN"
                                echo "Commit: $(git rev-parse --short HEAD)"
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
        else
            echo "ERROR: no se puede activar GCC Toolset 15"
        fi
    else
        echo "ERROR: fallo al instalar las dependencias"
    fi

    echo "Tiempo total: $((SECONDS / 60)) min $((SECONDS % 60)) s"
else
    echo "ERROR: hay que ejecutar el script como root (su -)"
fi
