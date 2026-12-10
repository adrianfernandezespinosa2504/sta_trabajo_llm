#!/bin/bash
# desinstalar_nvidia.sh - versión 1 (07/12/26)
# Deshace instalar_nvidia.sh: descarga el controlador NVIDIA, lo desinstala y vuelve a cargar nouveau,
# SIN REINICIAR. Sirve también para recuperar el escritorio si no arranca con el controlador NVIDIA.
#
# IMPORTANTE: ejecutar desde una CONSOLA DE TEXTO (Ctrl+Alt+F3, entrar como root).
# Antes hay que parar los servicios que usan la GPU (llama-server CUDA, GPT4All CUDA).
# Uso (como root, en consola de texto): ./desinstalar_nvidia.sh

if [ "$(id -u)" -ne 0 ]; then
    echo "ERROR: hay que ejecutar el script como root"
elif [ -n "$DISPLAY" ] || [ -n "$WAYLAND_DISPLAY" ]; then
    echo "ERROR: ejecuta el script desde una consola de texto (Ctrl+Alt+F3), no desde el escritorio"
elif pgrep -f "^/opt/llama.cpp-cuda/bin/llama-server|^/root/gpt4all/build-cuda" > /dev/null; then
    echo "ERROR: hay servicios CUDA en ejecución. Páralos antes (parar_llamacpp.sh, parar_gpt4all.sh)"
else
    # 1. Parada del entorno gráfico
    echo "== 1/4 Parando el entorno gráfico"
    systemctl isolate multi-user.target
    sleep 3

    # 2. Descarga de los módulos NVIDIA (en orden: primero los que dependen de "nvidia")
    echo "== 2/4 Descargando los módulos nvidia"
    for modulo in nvidia_drm nvidia_modeset nvidia_uvm nvidia; do
        if lsmod | grep -q "^$modulo "; then
            modprobe -r "$modulo"
        fi
    done

    # 3. Desinstalación con la herramienta del propio controlador
    echo "== 3/4 Desinstalando el controlador NVIDIA"
    if command -v nvidia-installer > /dev/null; then
        nvidia-installer --uninstall -s
    else
        echo "No se encuentra nvidia-installer (¿ya estaba desinstalado?)"
    fi

    # 4. Vuelta a nouveau y al entorno gráfico
    echo "== 4/4 Cargando nouveau y arrancando el entorno gráfico"
    modprobe nouveau
    for consola in /sys/class/vtconsole/vtcon*/bind; do
        echo 1 > "$consola"
    done
    systemctl isolate graphical.target
    lsmod | grep -E "nvidia|nouveau"
fi
