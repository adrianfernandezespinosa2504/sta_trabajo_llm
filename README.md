# 🎓🖥️ Despliegue y evaluación de servidores LLM locales en Linux
### Servicios Telemáticos · Universidad de Sevilla · Curso 2026/2027

![Linux](https://img.shields.io/badge/Linux-AlmaLinux_9.8-1793D1?logo=linux&logoColor=white)
![CMake](https://img.shields.io/badge/CMake-Build_System-064F8C?logo=cmake&logoColor=white)
![CUDA](https://img.shields.io/badge/CUDA-11.8-76B900?logo=nvidia&logoColor=white)
![GPT4All](https://img.shields.io/badge/GPT4All-3.10.0-00A98F)
![llama.cpp](https://img.shields.io/badge/llama.cpp-1.1.0-8A2BE2)

## 1. Descripción

Instalación, administración y comparación de dos servidores de modelos de lenguaje (LLM) locales en los equipos del laboratorio, con AlmaLinux 9.8:

- **llama.cpp (v1.1.0):** motor de inferencia en C/C++ con un servidor HTTP (`llama-server`) compatible con la API de OpenAI. Se usa en modo router: sirve varios modelos de una carpeta y los carga bajo demanda.
- **GPT4All (v3.10.0):** aplicación de escritorio con un servidor API local compatible con OpenAI.

Ambos se compilan desde su código fuente en dos versiones: **solo CPU** y **con aceleración CUDA** para la GPU NVIDIA GeForce GT 730. Todo el ciclo de vida está automatizado con scripts.

La memoria completa está en `Servicios_Trabajo-Fernandez_Espinosa_Adrian.pdf`.

## 2. Entorno

| Elemento | Detalle |
| --- | --- |
| Sistema operativo | AlmaLinux 9.8 (kernel 5.14.0-lt) |
| CPU | Intel Core i3-4130 (2 núcleos, 4 hilos, AVX2) |
| RAM | 15 GiB |
| GPU | NVIDIA GeForce GT 730 (Kepler, 2 GB, *compute capability* 3.5) |
| CUDA / controlador | CUDA 11.8 / NVIDIA 470.256.02 |
| Modelos (GGUF, Q4_0) | Llama 3.2 1B Instruct, Phi-3 Mini, Mistral 7B Instruct v0.1 |

## 3. Organización del repositorio

```text
defensa-Fernandez_Espinosa_Adrian/
├── Servicios_Trabajo-Fernandez_Espinosa_Adrian.pdf   Memoria (PDF)
├── Servicios_Trabajo-Fernandez_Espinosa_Adrian.doc   Memoria (original)
├── README.txt                                        Instrucciones de uso de los scripts
└── Ficheros/
    ├── Scripts_Instalacion/    Instalación, configuración, arranque, peticiones,
    │                           parada y desinstalación de ambos servicios
    ├── Otros/resultados/       Resultados de las pruebas (CSV) y salidas guardadas
    └── minutas.txt             Seguimiento cronológico del trabajo
```

## 4. Uso rápido

Todos los scripts se ejecutan como root desde `Ficheros/Scripts_Instalacion`. La versión se elige con `BACKEND=cpu` (por defecto) o `BACKEND=cuda`. Las instrucciones completas están en `README.txt`.

```bash
./instalar_nvidia.sh                  # controlador NVIDIA (solo CUDA; desde consola o SSH)
./descargar_modelos.sh                # modelos GGUF
BACKEND=cuda ./instalar_llamacpp.sh   # compila e instala llama.cpp con CUDA
BACKEND=cuda ./arrancar_llamacpp.sh   # llama-server en el puerto 9932 (CPU: 9931)
BACKEND=cuda ./peticiones_llamacpp.sh # cliente: lista modelos y envía peticiones
```

## 5. Resultados principales

Velocidad medida por el cliente (tokens/s, petición "Cuenta del 1 al 10", temperatura 0):

| Modelo | llama.cpp CPU | llama.cpp CUDA | GPT4All CPU | GPT4All CUDA |
| --- | --- | --- | --- | --- |
| Llama 3.2 1B | 23,0 | 11,9 | 12,6 | 9,8 |
| Phi-3 Mini | 8,4 | 5,7 | 5,2 | 5,2 |
| Mistral 7B | 4,7 | 3,4 | — | — |

- **La GPU del laboratorio no acelera la inferencia:** la versión CUDA es más lenta que la CPU con todos los modelos. La GT 730 no admite parte de las operaciones optimizadas del cálculo de atención y sus 2 GB no permiten cargar enteros Phi-3 ni Mistral.
- **llama.cpp es más rápido que GPT4All** y más adecuado como servidor: admite acceso remoto, clave de acceso, HTTPS y devuelve métricas de rendimiento en cada respuesta.
- **GPT4All** está orientado al uso personal: su API solo escucha en 127.0.0.1 y necesita una sesión gráfica abierta.

## 6. Escenarios de defensa

1. **Acceso remoto a llama.cpp:** lt04 (servidor, versiones CPU y CUDA a la vez) y lt03 (cliente) unidos por cable en la red 192.168.100.0/24, sin conexión a Internet.
2. **GPT4All en local:** cliente y servidor en lt03, a través de la interfaz de bucle local.

## 7. Bibliografía principal

La lista completa de referencias (30) está en el apartado 1.3 de la memoria.

- ggml-org, repositorio de llama.cpp: https://github.com/ggml-org/llama.cpp
- ggml-org, «llama.cpp HTTP Server» (README del servidor, v1.1.0): https://github.com/ggml-org/llama.cpp/blob/v1.1.0/tools/server/README.md
- ggml-org, «Build llama.cpp locally» (v1.1.0): https://github.com/ggml-org/llama.cpp/blob/v1.1.0/docs/build.md
- Nomic AI, repositorio de GPT4All: https://github.com/nomic-ai/gpt4all
- Nomic AI, «GPT4All API Server» (v3.10.0): https://github.com/nomic-ai/gpt4all/blob/v3.10.0/gpt4all-bindings/python/docs/gpt4all_api_server/home.md
- Nomic AI, «System Requirements» (v3.10.0): https://github.com/nomic-ai/gpt4all/blob/v3.10.0/gpt4all-chat/system_requirements.md
- OpenAI, «API Reference – Chat Completions»: https://platform.openai.com/docs/api-reference/chat
- Hugging Face, «GGUF»: https://huggingface.co/docs/hub/gguf
- ggml, especificación del formato GGUF: https://github.com/ggerganov/ggml/blob/master/docs/gguf.md
- IETF, RFC 9110 «HTTP Semantics»: https://www.rfc-editor.org/rfc/rfc9110
- IETF, RFC 8259 «The JavaScript Object Notation (JSON) Data Interchange Format»: https://www.rfc-editor.org/rfc/rfc8259
- NVIDIA, controlador 470.256.02 para Linux: https://us.download.nvidia.com/XFree86/Linux-x86_64/470.256.02/NVIDIA-Linux-x86_64-470.256.02.run
- NVIDIA, repositorio de CUDA para RHEL 9: https://developer.download.nvidia.com/compute/cuda/repos/rhel9/x86_64/cuda-rhel9.repo
