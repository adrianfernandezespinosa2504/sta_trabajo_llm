Servidor LLM local: GPT4All y llama.cpp
Adrian Fernandez Espinosa - Servicios Telematicos 2026/2027

CONTENIDO
  Servicios_Trabajo-Fernandez_Espinosa_Adrian.pdf / .doc   Memoria
  Ficheros/Scripts_Instalacion/   Scripts de instalacion, configuracion, uso y desinstalacion
  Ficheros/Otros/                 Resultados de las pruebas (CSV) y salidas guardadas

REQUISITOS
  AlmaLinux 9 con acceso a Internet durante la instalacion. Todo se ejecuta como root
  desde Ficheros/Scripts_Instalacion. La version de cada script se elige con la
  variable BACKEND=cpu (por defecto) o BACKEND=cuda.

1. PREPARACION (en cada equipo)
  ./instalar_nvidia.sh        Controlador NVIDIA 470 (solo version CUDA). Ejecutar desde
                              una consola de texto o por SSH: detiene el escritorio.
  ./descargar_modelos.sh      Descarga los modelos GGUF a la carpeta Modelos.

2. INSTALACION (compilacion desde codigo fuente)
  ./instalar_llamacpp.sh                 llama.cpp, version CPU   (~8 min)
  BACKEND=cuda ./instalar_llamacpp.sh    llama.cpp, version CUDA  (~23 min)
  ./instalar_gpt4all.sh                  GPT4All, version CPU     (~7 min)
  BACKEND=cuda ./instalar_gpt4all.sh     GPT4All, version CUDA    (~18 min)

3. USO DE LLAMA.CPP
  ./arrancar_llamacpp.sh                 Arranca la version CPU (puerto 9931)
  BACKEND=cuda ./arrancar_llamacpp.sh    Arranca la version CUDA (puerto 9932)
  ./peticiones_llamacpp.sh               Cliente: lista modelos y envia peticiones
  ./parar_llamacpp.sh                    Para el servidor (BACKEND=cuda para la CUDA)

4. USO DE GPT4ALL (requiere sesion grafica; una version cada vez, puerto 4891)
  ./configurar_gpt4all.sh                Escribe GPT4All.ini (con la aplicacion cerrada)
  ./arrancar_gpt4all.sh                  Arranca GPT4All
  ./peticiones_gpt4all.sh                Cliente
  ./parar_gpt4all.sh                     Para GPT4All
  Para la version CUDA, anteponer BACKEND=cuda a los tres primeros.

5. ESCENARIO 1: llama.cpp en lt04 (servidor) usado desde lt03 (cliente) por eth1
  lt04: ./configurar_red.sh servidor
        HOST=192.168.100.1 ./arrancar_llamacpp.sh
        BACKEND=cuda HOST=192.168.100.1 ./arrancar_llamacpp.sh
  lt03: ./configurar_red.sh cliente
        SERVIDOR=http://192.168.100.1:9931 ./peticiones_llamacpp.sh
        BACKEND=cuda SERVIDOR=http://192.168.100.1:9932 ./peticiones_llamacpp.sh
  Al terminar: ./configurar_red.sh servidor quitar  /  ./configurar_red.sh cliente quitar

6. ESCENARIO 2: GPT4All y cliente en el mismo equipo (lt03): apartado 4.

7. DESINSTALACION
  ./desinstalar_llamacpp.sh [--compilacion] [--codigo] [--dependencias]
  ./desinstalar_gpt4all.sh  [--codigo] [--configuracion] [--dependencias]
  ./desinstalar_nvidia.sh   (desde consola de texto o SSH)

Registros: /var/log/sta_trabajo/   Resultados: /var/log/sta_trabajo/resultados.csv
Detalle de cada paso: memoria, apartados 5 a 7 y Anexos A y B.
