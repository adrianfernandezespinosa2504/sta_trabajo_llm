#!/bin/bash
# instalar_llamacpp.sh - versión 8 (05/12/26)
# Instalación de llama.cpp mediante codigo fuente
# Instalación de dependencias mediante paquetes
# Compilación con CUDA 13.5

# Variables
LLAMA_DIR_COMP="/root/llama.cpp"               # código fuente y compilación
BUILD_DIR="$LLAMA_DIR_COMP/build-cuda"
LLAMA_BIN="/usr/local/bin/llama-server"
VERSION="v1.1.0"                               # versión compilada y probada
CUDA_DIR="/usr/local/cuda-13.5"

# Instalación
# Instalación de dependencias desde paquetes
if dnf install -y git cmake gcc-c++ ninja-build  nvidia-driver-cuda nvidia-driver-libs nvidia-driver-cuda-libs nvidia-persistenced; then 
    echo "Controlador y bibliotecas instaladas correctamente"

    # Comprobar CUDA
    if dnf config-manager --add-repo https://developer.download.nvidia.com/compute/cuda/repos/rhel9/x86_64/cuda-rhel9.repo &&
	    dnf clean all &&
	    dnf -y install cuda-toolkit-13-5; then

	NVCC="$CUDA_DIR/bin/nvcc"
	export PATH="$CUDA_DIR/bin:$PATH"                             # Añadir el directorio de ejecutables CUDA a PATH
	export LD_LIBRARY_PATH="$CUDA_DIR/lib64:${LD_LIBRARY_PATH}"   # Añadir el directorio de bibliotecas CUDA a LD_LIBRARY_PATH
	
	if [ -x "$NVCC" ]; then
            echo "Compilador CUDA encontrado: $NVCC"
	    
	    # Descarga del código fuente
	    if [ ! -d "$LLAMA_DIR_COMP"/.git ]; then
		git clone --recurse-submodules https://github.com/ggml-org/llama.cpp "$LLAMA_DIR_COMP"   # Submódulos incluidos
		echo "Repositorio de llama.cpp descargado con éxito"
	    fi
	    
	    if [ -d "$LLAMA_DIR_COMP/.git" ]; then
		cd "$LLAMA_DIR_COMP"
		
		# Selección de la versión
		if git fetch --tags origin &&
			git checkout --detach "refs/tags/$VERSION" &&       # Nos posicionamos en la versión
			git submodule update --init --recursive; then       # Y los submodulos de esa versión
		    
		    # Compilación
		    if cmake -S "$LLAMA_DIR_COMP" -B "$BUILD_DIR" -G Ninja \
			     -DCMAKE_BUILD_TYPE=Release \
			     -DCMAKE_INSTALL_PREFIX=/usr/local \
			     -DGGML_CUDA=ON \
			     -DCMAKE_CUDA_COMPILER="$NVCC" &&       # instalación incoprorando backend CUDA
			    cmake --build "$BUILD_DIR" --parallel 4 &&           # cambiar según los procesadores de los ltXX
			    cmake --install "$BUILD_DIR"; then                   # instalación desde codigo fuente
			
			# Configuración de las librerías (para que el sistema encuentre las librerías de /usr/local/lib64)
			echo -e "/usr/local/lib" > /etc/ld.so.conf.d/llama.conf
			echo -e "/usr/local/lib64" >> /etc/ld.so.conf.d/llama.conf
			echo -e "$CUDA_DIR/lib64" >> /etc/ld.so.conf.d/llama.conf
			echo "/usr/local/cuda/targets/x86_64-linux/lib" >> /etc/ld.so.conf.d/llama.conf
			if ldconfig; then
			    
			    # Comprobamos la instalación
			    if [ -x "$LLAMA_BIN" ]; then
				echo "llama.cpp $VERSION instalado correctamente"
			    else
				echo "Error: no se encuentra el ejecutable llama-server (comprobar permisos de ejecución)"
			    fi
			else
			    echo "Error al configurar las librerías"
			fi
		    else
			echo "Error durante la compilación o instalación de llama.cpp"
		    fi
		else
		    echo "Error al seleccionar la versión $VERSION de llama.cpp"
		fi
	    else
            echo "Error al acceder al repositorio de llama.cpp"
	    fi
	else
	    echo "Error: no se encuentra el compilador CUDA nvcc"
	fi
    else
	echo "Error al instalar CUDA Toolkit 13.5"
    fi
else	
    echo "Error al instalar las dependencias"
fi

