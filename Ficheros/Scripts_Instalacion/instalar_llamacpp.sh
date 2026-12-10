#!/bin/bash
# instalar_llamacpp.sh - versión 12 (10/12/26)
# v12: añadido cuda-nvml-devel-11-8 (cabecera nvml.h, necesaria para compilar ggml-cuda.cu)
# Instalación de llama.cpp desde código fuente, con backend CPU o CUDA.
# Las dependencias de compilación se instalan mediante paquetes (dnf).
# Las dos versiones pueden estar instaladas a la vez:
#   CPU  -> /usr/local            (compilación en /root/llama.cpp/build-cpu)
#   CUDA -> /opt/llama.cpp-cuda   (compilación en /root/llama.cpp/build-cuda)
# Uso (como root):
#   ./instalar_llamacpp.sh                 versión CPU
#   BACKEND=cuda ./instalar_llamacpp.sh    versión CUDA (requiere CUDA 11.8, ver más abajo)

# Variables comunes
BACKEND="${BACKEND:-cpu}"
LLAMA_DIR="/root/llama.cpp"                 # código fuente (compartido por las dos versiones)
VERSION="v1.1.0"                            # etiqueta compilada y probada
DIR_ESTADO="/var/lib/sta_trabajo"
HILOS=$(nproc)                              # nº de hilos de compilación = nº de CPUs del equipo
DEPENDENCIAS="git cmake gcc-c++ ninja-build"

# Variables de CUDA (solo para BACKEND=cuda)
# La GT 730 (GK208B, arquitectura Kepler) tiene "compute capability" 3.5: solo la admiten
# las versiones de CUDA anteriores a la 12, por eso se usa CUDA 11.8.
CUDA_DIR="/usr/local/cuda-11.8"
CUDA_ARQ="35"
CUDA_REPO="https://developer.download.nvidia.com/compute/cuda/repos/rhel9/x86_64/cuda-rhel9.repo"
DEPENDENCIAS_CUDA="cuda-nvcc-11-8 cuda-cudart-devel-11-8 libcublas-devel-11-8 cuda-driver-devel-11-8 cuda-nvml-devel-11-8"

# Valores que dependen del backend
if [ "$BACKEND" = "cpu" ]; then
    BUILD_DIR="$LLAMA_DIR/build-cpu"
    PREFIJO="/usr/local"
    OPCIONES_BACKEND="-DGGML_CUDA=OFF -DGGML_VULKAN=OFF"
elif [ "$BACKEND" = "cuda" ]; then
    BUILD_DIR="$LLAMA_DIR/build-cuda"
    PREFIJO="/opt/llama.cpp-cuda"
    # CMAKE_CUDA_HOST_COMPILER: CUDA 11.8 solo admite GCC <= 11 (el del sistema es el 11.5)
    # CMAKE_INSTALL_RPATH: el ejecutable busca primero sus bibliotecas en su propia carpeta
    #   y en la de CUDA, para no usar por error las de la versión CPU de /usr/local
    # GGML_CUDA_NO_VMM=ON: no enlaza directamente con libcuda.so (biblioteca del controlador);
    #   así se puede compilar y comprobar aunque el controlador NVIDIA aún no esté instalado
    OPCIONES_BACKEND="-DGGML_CUDA=ON -DGGML_VULKAN=OFF -DGGML_CUDA_NO_VMM=ON
                      -DCMAKE_CUDA_COMPILER=$CUDA_DIR/bin/nvcc
                      -DCMAKE_CUDA_HOST_COMPILER=/usr/bin/g++
                      -DCMAKE_CUDA_ARCHITECTURES=$CUDA_ARQ
                      -DCMAKE_INSTALL_RPATH=$PREFIJO/lib64;$CUDA_DIR/lib64"
fi
LLAMA_BIN="$PREFIJO/bin/llama-server"
FICH_PAQUETES="$DIR_ESTADO/llamacpp_${BACKEND}_paquetes.txt"   # paquetes que instala este script

SECONDS=0

if [ "$(id -u)" -ne 0 ]; then
    echo "ERROR: hay que ejecutar el script como root (su -)"
elif [ "$BACKEND" != "cpu" ] && [ "$BACKEND" != "cuda" ]; then
    echo "ERROR: BACKEND debe ser cpu o cuda (valor actual: $BACKEND)"
else
    mkdir -p "$DIR_ESTADO"

    # Repositorio de NVIDIA (solo CUDA): necesario para los paquetes de CUDA 11.8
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

    echo "== 1/5 Instalando dependencias ($BACKEND): $DEPENDENCIAS"
    if [ "$repo_ok" -eq 1 ] && dnf install -y $DEPENDENCIAS; then

        if [ "$BACKEND" = "cuda" ] && [ ! -x "$CUDA_DIR/bin/nvcc" ]; then
            echo "ERROR: no se encuentra el compilador de CUDA $CUDA_DIR/bin/nvcc"
        else
            # 2. Código fuente
            echo "== 2/5 Obteniendo el código fuente ($VERSION)"
            if [ ! -d "$LLAMA_DIR" ]; then
                git clone https://github.com/ggml-org/llama.cpp "$LLAMA_DIR"
            fi

            if [ -d "$LLAMA_DIR/.git" ] && cd "$LLAMA_DIR"; then

                if git fetch --tags origin &&
                   git checkout --detach "refs/tags/$VERSION" &&
                   git submodule update --init --recursive; then

                    # 3. Configuración
                    #    Compilador fijado al GCC del sistema (/usr/bin), para que el resultado no
                    #    dependa de si en la terminal se activó otro (p. ej. GCC Toolset 15).
                    #    Tests y ejemplos desactivados: no hacen falta para el servidor.
                    # La configuración guardada de una compilación anterior (CMakeCache.txt) se borra:
                    # si cambia el compilador, CMake la rehace ignorando las opciones de la línea de
                    # comandos (p. ej. volvería a activar los tests). El código ya compilado se reutiliza.
                    rm -f "$BUILD_DIR/CMakeCache.txt"
                    echo "== 3/5 Configurando (CMake + Ninja, backend $BACKEND)"
                    if cmake -S "$LLAMA_DIR" -B "$BUILD_DIR" -G Ninja \
                             -DCMAKE_BUILD_TYPE=Release \
                             -DCMAKE_INSTALL_PREFIX="$PREFIJO" \
                             -DCMAKE_C_COMPILER=/usr/bin/gcc \
                             -DCMAKE_CXX_COMPILER=/usr/bin/g++ \
                             -DLLAMA_BUILD_TESTS=OFF \
                             -DLLAMA_BUILD_EXAMPLES=OFF \
                             $OPCIONES_BACKEND; then

                        # 4. Compilación e instalación
                        echo "== 4/5 Compilando con $HILOS hilos"
                        if cmake --build "$BUILD_DIR" -j "$HILOS" &&
                           cmake --install "$BUILD_DIR"; then

                            # 5. Bibliotecas
                            #    CPU: Linux no busca por defecto en /usr/local/lib64 -> ld.so.conf
                            #    CUDA: no hace falta, se usa el RPATH indicado al configurar
                            echo "== 5/5 Configurando bibliotecas y comprobando"
                            if [ "$BACKEND" = "cpu" ]; then
                                echo "/usr/local/lib64" > /etc/ld.so.conf.d/llama.conf
                            fi

                            if ldconfig; then
                                if [ ! -x "$LLAMA_BIN" ]; then
                                    echo "ERROR: no se encuentra $LLAMA_BIN"
                                elif ldd "$LLAMA_BIN" | grep -q "not found"; then
                                    ldd "$LLAMA_BIN" | grep "not found"
                                    echo "ERROR: faltan bibliotecas para $LLAMA_BIN"
                                elif "$LLAMA_BIN" --version; then
                                    echo
                                    echo "llama.cpp $VERSION ($BACKEND) instalado correctamente en $LLAMA_BIN"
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
        fi
    else
        echo "ERROR: fallo al instalar las dependencias (o al añadir el repositorio de CUDA)"
    fi

    echo "Tiempo total: $((SECONDS / 60)) min $((SECONDS % 60)) s"
fi
