#!/bin/bash
# instalar_nvidia.sh - versión 1 (07/12/26)
# Sustituye el controlador libre "nouveau" por el controlador NVIDIA 470 (último que admite la
# GT 730, arquitectura Kepler) SIN REINICIAR, para poder usar CUDA.
# El módulo del kernel se compila para el kernel en uso (5.14.0-lt) con /lib/modules/$(uname -r)/build.
#
# IMPORTANTE: ejecutar desde una CONSOLA DE TEXTO (Ctrl+Alt+F3, entrar como root), NO desde una
# terminal del escritorio: el script para el entorno gráfico y una terminal del escritorio se cerraría.
# Uso (como root, en consola de texto): ./instalar_nvidia.sh

# Variables
VERSION_NV="470.256.02"
INSTALADOR="NVIDIA-Linux-x86_64-$VERSION_NV.run"
URL="https://us.download.nvidia.com/XFree86/Linux-x86_64/$VERSION_NV/$INSTALADOR"
DIR_DESCARGA="/root/defensa-Fernandez_Espinosa_Adrian/Otros"   # aquí también puede venir del USB
DIR_LOG="/var/log/sta_trabajo"
DEPENDENCIAS="gcc make elfutils-libelf-devel"   # para compilar el módulo del kernel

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
        sleep 3

        # 3. La consola de texto también usa nouveau (fbcon): se desvincula para poder descargarlo
        echo "== 3/6 Descargando el controlador nouveau"
        for consola in /sys/class/vtconsole/vtcon*/bind; do
            echo 0 > "$consola"
        done

        if ! modprobe -r nouveau; then
            echo "ERROR: no se puede descargar nouveau (algún proceso lo sigue usando: lsmod | grep nouveau)"
            echo "Se vuelve a arrancar el entorno gráfico"
            for consola in /sys/class/vtconsole/vtcon*/bind; do
                echo 1 > "$consola"
            done
            systemctl isolate graphical.target
        else
            # 4. Instalación del controlador: compila el módulo para el kernel en uso e instala
            #    libcuda.so.1, nvidia-smi y el controlador de Xorg. -s: sin preguntas.
            echo "== 4/6 Instalando el controlador NVIDIA $VERSION_NV (registro: /var/log/nvidia-installer.log)"
            if sh "$DIR_DESCARGA/$INSTALADOR" -s; then

                # 5. Carga del módulo y comprobación
                echo "== 5/6 Cargando el módulo nvidia"
                if modprobe nvidia && nvidia-smi; then
                    echo "Controlador NVIDIA $VERSION_NV cargado correctamente"
                else
                    echo "ERROR: el módulo nvidia no se carga (ver: dmesg | grep -i nvrm)"
                fi
            else
                echo "ERROR: fallo en el instalador de NVIDIA (ver /var/log/nvidia-installer.log)"
            fi

            # 6. Vuelta al entorno gráfico (con nvidia si se cargó; si no, el escritorio puede no arrancar:
            #    en ese caso, ./desinstalar_nvidia.sh desde esta consola recupera nouveau)
            echo "== 6/6 Arrancando de nuevo el entorno gráfico"
            for consola in /sys/class/vtconsole/vtcon*/bind; do
                echo 1 > "$consola"
            done
            systemctl isolate graphical.target
            echo "Comprobación: lsmod | grep -E 'nvidia|nouveau'"
            lsmod | grep -E "nvidia|nouveau"
        fi
    fi
fi
