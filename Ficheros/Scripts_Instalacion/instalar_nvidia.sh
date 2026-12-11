#!/bin/bash
# instalar_nvidia.sh - versión 5 (11/12/26)
# v5: carga también nvidia_drm (y nvidia_modeset): crea /dev/dri/card0, sin el que Xorg no usa
#     el controlador nvidia y el escritorio no arranca
# v4: carga también nvidia-uvm y crea /dev/nvidia-uvm (sin ellos CUDA no detecta la GPU)
# v3: si el controlador NVIDIA no queda cargado, vuelve a cargar nouveau antes de arrancar el escritorio
#     (probado en lt04 el 09/12/26: 470.256.02 compila y carga con el kernel 5.14.0-lt)
# v2: espera a que el entorno gráfico suelte nouveau (contador del módulo) en vez de 3 s fijos,
#     y desvincula/revincula solo las consolas "frame buffer" (las que usan nouveau)
# Sustituye el controlador libre "nouveau" por el controlador NVIDIA 470 (último que admite la
# GT 730, arquitectura Kepler) SIN REINICIAR, para poder usar CUDA.
# El módulo del kernel se compila para el kernel en uso (5.14.0-lt) con /lib/modules/$(uname -r)/build.
#
# IMPORTANTE: ejecutar desde una CONSOLA DE TEXTO (Ctrl+Alt+F3) o por SSH desde otro equipo, NO desde
# una terminal del escritorio: el script para el entorno gráfico y esa terminal se cerraría.
# Uso (como root): ./instalar_nvidia.sh 2>&1 | tee /root/instalar_nvidia_salida.txt

# Variables
VERSION_NV="470.256.02"
INSTALADOR="NVIDIA-Linux-x86_64-$VERSION_NV.run"
URL="https://us.download.nvidia.com/XFree86/Linux-x86_64/$VERSION_NV/$INSTALADOR"
DIR_DESCARGA="/root/defensa-Fernandez_Espinosa_Adrian/Otros"   # aquí también puede venir del USB
DIR_LOG="/var/log/sta_trabajo"
DEPENDENCIAS="gcc make elfutils-libelf-devel"   # para compilar el módulo del kernel
REFCNT="/sys/module/nouveau/refcnt"            # nº de componentes que usan nouveau
ESPERA_MAX=60                                  # segundos máximos de espera a que se pare el escritorio

if [ "$(id -u)" -ne 0 ]; then
    echo "ERROR: hay que ejecutar el script como root"
elif [ -n "$DISPLAY" ] || [ -n "$WAYLAND_DISPLAY" ]; then
    echo "ERROR: ejecuta el script desde una consola de texto (Ctrl+Alt+F3), no desde el escritorio"
elif [ ! -e "/lib/modules/$(uname -r)/build" ]; then
    echo "ERROR: no existe el código fuente del kernel en /lib/modules/$(uname -r)/build"
elif ! dnf install -y $DEPENDENCIAS; then
    echo "ERROR: fallo al instalar las dependencias ($DEPENDENCIAS)"
else
    mkdir -p "$DIR_DESCARGA" "$DIR_LOG"

    # 1. Instalador oficial de NVIDIA (se descarga solo si no está ya, p. ej. copiado del USB)
    descarga_ok=1
    if [ ! -f "$DIR_DESCARGA/$INSTALADOR" ]; then
        echo "== 1/6 Descargando $INSTALADOR"
        if ! curl -fL --retry 3 -o "$DIR_DESCARGA/$INSTALADOR" "$URL"; then
            rm -f "$DIR_DESCARGA/$INSTALADOR"
            descarga_ok=0
        fi
    else
        echo "== 1/6 Instalador ya disponible en $DIR_DESCARGA"
    fi

    if [ "$descarga_ok" -eq 0 ]; then
        echo "ERROR: no se ha podido descargar $URL"
    else
        # 2. Parada del entorno gráfico (el escritorio usa la GPU a través de nouveau)
        echo "== 2/6 Parando el entorno gráfico"
        systemctl isolate multi-user.target

        # Espera hasta que a nouveau solo le quede la consola gráfica (contador <= 1)
        segundos=0
        usos=0
        esperando=1
        while [ "$esperando" -eq 1 ]; do
            if [ ! -e "$REFCNT" ]; then
                esperando=0                     # nouveau no está cargado
            else
                usos=$(cat "$REFCNT")
                if [ "$usos" -le 1 ]; then
                    esperando=0
                elif [ "$segundos" -ge "$ESPERA_MAX" ]; then
                    esperando=0
                else
                    sleep 1
                    segundos=$((segundos + 1))
                fi
            fi
        done
        echo "Tras $segundos s, nouveau lo usan $usos componente(s)"

        # 3. La consola de texto también usa nouveau (fbcon): se desvinculan solo las consolas
        #    "frame buffer" que estén vinculadas, y se apuntan para revincularlas después
        echo "== 3/6 Descargando el controlador nouveau"
        consolas_fb=""
        for consola in /sys/class/vtconsole/vtcon*; do
            if grep -q "frame buffer" "$consola/name" && [ "$(cat "$consola/bind")" = "1" ]; then
                echo 0 > "$consola/bind"
                consolas_fb="$consolas_fb $consola"
            fi
        done

        nouveau_fuera=1
        if lsmod | grep -q "^nouveau "; then
            if ! modprobe -r nouveau; then
                nouveau_fuera=0
            fi
        fi

        if [ "$nouveau_fuera" -eq 0 ]; then
            echo "ERROR: no se puede descargar nouveau (contador: $(cat "$REFCNT"); ver lsmod | grep nouveau)"
            echo "Se vuelve a arrancar el entorno gráfico"
            for consola in $consolas_fb; do
                echo 1 > "$consola/bind"
            done
            systemctl isolate graphical.target
        else
            # 4. Instalación del controlador: compila el módulo para el kernel en uso e instala
            #    libcuda.so.1, nvidia-smi y el controlador de Xorg. -s: sin preguntas.
            echo "== 4/6 Instalando el controlador NVIDIA $VERSION_NV (registro: /var/log/nvidia-installer.log)"
            if sh "$DIR_DESCARGA/$INSTALADOR" -s; then

                # 5. Carga del módulo y comprobación
                echo "== 5/6 Cargando los módulos nvidia, nvidia-uvm (CUDA) y nvidia_drm (escritorio)"
                if modprobe nvidia && modprobe nvidia-uvm && modprobe nvidia_drm && nvidia-modprobe -u -c=0 && nvidia-smi; then
                    echo "Controlador NVIDIA $VERSION_NV cargado correctamente"
                    ls -l /dev/nvidia* /dev/dri/
                else
                    echo "ERROR: el módulo nvidia no se carga (ver: dmesg | grep -i nvrm)"
                fi
            else
                echo "ERROR: fallo en el instalador de NVIDIA (ver /var/log/nvidia-installer.log)"
            fi

            # 6. Vuelta al entorno gráfico (con nvidia si se cargó; si no, el escritorio puede no arrancar:
            #    en ese caso, ./desinstalar_nvidia.sh desde esta consola recupera nouveau)
            echo "== 6/6 Arrancando de nuevo el entorno gráfico"
            if ! lsmod | grep -q "^nvidia "; then
                echo "El controlador NVIDIA no está cargado: se vuelve a cargar nouveau"
                modprobe nouveau
            fi
            for consola in $consolas_fb; do
                if [ -e "$consola/bind" ]; then
                    echo 1 > "$consola/bind"
                fi
            done
            systemctl isolate graphical.target
            echo "Comprobación: lsmod | grep -E 'nvidia|nouveau'"
            lsmod | grep -E "nvidia|nouveau"
        fi
    fi
fi
