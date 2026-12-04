#!/bin/bash
# instalar_gpt4all.sh - versión 6 (04/12/26) 
# Instalación de GPT4All mediante código fuente

# Variables
GPT4ALL_DIR="/root/gpt4all"
BUILD_DIR="$GPT4ALL_DIR/build-cuda"
GPT4ALL_BIN="/usr/local/bin/chat"
CUDA_DIR="/usr/local/cuda-13.5"
QT_PRIVATE="/tmp/qt-private.cmake"
VERSION="v3.10.0"

# Activación del compilador
if source /opt/rh/gcc-toolset-15/enable; then

    # Comprobación del compilador CUDA
    if [ -x "$CUDA_DIR/bin/nvcc" ]; then
        export CUDA_HOME="$CUDA_DIR"
        export PATH="$CUDA_DIR/bin:$PATH"
        export LD_LIBRARY_PATH="$CUDA_DIR/lib64:${LD_LIBRARY_PATH}"
	
	# Comprobación de la versión de CUDA
        if nvcc --version; then
	    
	    # Obtención del código fuente
	    if [ ! -d "$GPT4ALL_DIR/.git" ]; then
		if git clone --recurse-submodules https://github.com/nomic-ai/gpt4all.git "$GPT4ALL_DIR"; then
		    echo "Repositorio de GPT4All descargado correctamente"
		else
		    echo "Error al descargar el repositorio de GPT4All"
		fi
	    fi
	    
	    # Acceso al repositorio
	    if [ -d "$GPT4ALL_DIR/.git" ]; then
		if cd "$GPT4ALL_DIR"; then
		    
		    # Selección de la versión utilizada
		    if git fetch --tags origin &&
			    git checkout "$VERSION" &&
			    git submodule update --init --recursive; then
			
			# Configuración de la dependencia Qt6::GuiPrivate
			if echo 'find_package(Qt6GuiPrivate CONFIG REQUIRED)' > "$QT_PRIVATE"; then

			    # Configuración del proyecto
			    if cmake -S "/GPT4ALL_DIR/gpt4all-chat" -B "$BUILD_DIR" \
				     -DCMAKE_BUILD_TYPE=Release \
				     -DCMAKE_INSTALL_PREFIX=/usr/local \
				     -DCMAKE_CUDA_COMPILER="$CUDA_DIR/bin/nvcc" \
				     -DLLMODEL_CUDA=ON \
				     -DLLMODEL_KOMPUTE=OFF \
				     -DCMAKE_PROJECT_QXlsx_INCLUDE="$QT_PRIVATE"; then
				
				# Compilación
				if cmake --build "$BUILD_DIR" --parallel 4; then

				    # Instalación
				    if cmake --install "$BUILD_DIR"; then

					# Configuración de las bibliotecas
					echo -e "/usr/local/lib" > /etc/ld.so.conf.d/gpt4all.conf
					echo -e "/usr/local/lib64" >> /etc/ld.so.conf.d/gpt4all.conf
					echo -e "$CUDA_DIR/lib64" >> /etc/ld.so.conf.d/gpt4all.conf
					if ldconfig; then
					    
					    # Comprobación de la instalación
					    if [ -x "$GPT4ALL_BIN" ]; then
						echo "GPT4All instalado correctamente"
					    else
						echo "Error: no se encuentra el ejecutable chat"
					    fi
					else
					    echo "Error al configurar las bibliotecas"
                                        fi
                                    else
                                        echo "Error durante la instalación de GPT4All"
                                    fi
                                else
				    echo "Error durante la compilación de GPT4All"
				fi
			    else
				echo "Error durante la configuración de GPT4All"
			    fi
			else
			    echo "Error al crear el fichero auxiliar de CMake"
			fi
		    else
			echo "Error al seleccionar la versión de GPT4All"
		    fi
		else
		    echo "Error al acceder al repositorio de GPT4All"
		fi
	    else
		echo "Error al comprobar el compilador CUDA"
	    fi
	else
	    echo "Error: no se encuentra el compilador CUDA nvcc en $CUDA_DIR"
	fi
    else
	echo "No existe un repositorio válido de GPT4All"
    fi
else
    echo "Error al activar GCC Toolset 15"
fi
