#!/bin/bash
# descargar_modelos.sh - versión 1 (05/12/26) 
# Descarga de modelos .gguf


# Directorio de modelos
DIR_MODELOS="/root/defensa-Fernandez_Espinosa_Adrian/Modelos"
URL_LLAMA32_1B="https://huggingface.co/bartowski/Llama-3.2-1B-Instruct-GGUF/resolve/main/Llama-3.2-1B-Instruct-Q4_0.gguf"
URL_PHI3_MINI="https://huggingface.co/QuantFactory/Phi-3-mini-4k-instruct-GGUF/resolve/main/Phi-3-mini-4k-instruct.Q4_0.gguf"
URL_MISTRAL_7B="https://huggingface.co/TheBloke/Mistral-7B-Instruct-v0.1-GGUF/resolve/main/mistral-7b-instruct-v0.1.Q4_0.gguf"


#!/bin/bash
# descargar_modelos.sh - versión 2 (05/12/26)
# Descarga de modelos .gguf

# Directorio de modelos
DIR_MODELOS="/root/defensa-Fernandez_Espinosa_Adrian/Modelos"

# URL de los modelos
URL_LLAMA32_1B="https://huggingface.co/bartowski/Llama-3.2-1B-Instruct-GGUF/resolve/main/Llama-3.2-1B-Instruct-Q4_0.gguf"
URL_PHI3_MINI="https://huggingface.co/QuantFactory/Phi-3-mini-4k-instruct-GGUF/resolve/main/Phi-3-mini-4k-instruct.Q4_0.gguf"
URL_MISTRAL_7B="https://huggingface.co/TheBloke/Mistral-7B-Instruct-v0.1-GGUF/resolve/main/mistral-7b-instruct-v0.1.Q4_0.gguf"


# Creación del directorio de modelos
mkdir -p "$DIR_MODELOS"

# Descarga de Llama 3.2 1B Instruct Q4_0
if [ ! -f "$DIR_MODELOS/Llama-3.2-1B-Instruct-Q4_0.gguf" ]; then
    curl -L -o "$DIR_MODELOS/Llama-3.2-1B-Instruct-Q4_0.gguf" "$URL_LLAMA32_1B"
else
    echo "Llama 3.2 1B ya existe. Se omite la descarga."
fi

# Descarga de Phi-3 Mini 4K Instruct Q4_0
if [ ! -f "$DIR_MODELOS/Phi-3-mini-4k-instruct.Q4_0.gguf" ]; then
    curl -L -o "$DIR_MODELOS/Phi-3-mini-4k-instruct.Q4_0.gguf" "$URL_PHI3_MINI"
else
    echo "Phi-3 Mini ya existe."
fi

# Descarga de Mistral 7B Instruct v0.1 Q4_0
if [ ! -f "$DIR_MODELOS/mistral-7b-instruct-v0.1.Q4_0.gguf" ]; then
    curl -L -o "$DIR_MODELOS/mistral-7b-instruct-v0.1.Q4_0.gguf" "$URL_MISTRAL_7B"
else
    echo "Mistral 7B ya existe."
fi
