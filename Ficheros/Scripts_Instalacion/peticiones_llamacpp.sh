#!/bin/bash
# peticiones_llamacpp.sh - versión 6 (07/12/26)
# Cliente interactivo de la API (compatible con OpenAI) de llama-server.
# Muestra la respuesta y las métricas de rendimiento, y las guarda en un CSV
# para comparar después CPU/GPU y llama.cpp/GPT4All.
# Uso: ./peticiones_llamacpp.sh
#   BACKEND=cuda ./peticiones_llamacpp.sh   (versión CUDA, puerto 9932)

# pipefail: una tubería (curl | python3) falla si falla cualquiera de sus comandos
set -o pipefail

BACKEND="${BACKEND:-cpu}"                       # cpu (puerto 9931) o cuda (puerto 9932)
if [ "$BACKEND" = "cuda" ]; then
    SERVIDOR="${SERVIDOR:-http://127.0.0.1:9932}"
else
    SERVIDOR="${SERVIDOR:-http://127.0.0.1:9931}"
fi
CSV="${CSV:-/var/log/sta_trabajo/resultados.csv}"
TEMPERATURA="${TEMPERATURA:-0}"                 # 0 = respuesta determinista (siempre el token más probable).
                                                # Se envía siempre: si no, cada servicio usa la suya por defecto
                                                # (llama.cpp 0.8, API de GPT4All 1.0) y no son comparables

# Programa python que extrae los identificadores de GET /v1/models (uno por línea)
PY_MODELOS='
import json, sys
try:
    datos = json.load(sys.stdin)
except ValueError:
    datos = {}
for m in datos.get("data", []):
    print(m["id"])'

# Programa python que genera el cuerpo JSON de la petición.
# Se usa python para que comillas, barras o saltos de línea de la pregunta no rompan el JSON.
PY_CUERPO='
import json, sys
print(json.dumps({"model": sys.argv[1],
                  "messages": [{"role": "user", "content": sys.argv[2]}],
                  "max_tokens": int(sys.argv[3]),
                  "temperature": float(sys.argv[4]),
                  "stream": False}))'

# Programa python que muestra la respuesta y las métricas y las añade al CSV
PY_RESULTADO='
import json, sys, os, datetime
texto, tiempo, modelo, backend, csv = sys.argv[1], float(sys.argv[2]), sys.argv[3], sys.argv[4], sys.argv[5]
try:
    r = json.loads(texto)
except ValueError:
    r = {"error": "respuesta no JSON: " + texto}

if "error" in r:
    print("Error del servidor:", json.dumps(r["error"], ensure_ascii=False))
else:
    eleccion = r["choices"][0]
    contenido = eleccion["message"].get("content", "")
    fin = eleccion.get("finish_reason", "")
    uso = r.get("usage", {})
    tok_prompt = uso.get("prompt_tokens", "")
    tok_gen = uso.get("completion_tokens", 0)
    t = r.get("timings", {})          # campo propio de llama.cpp (no existe en GPT4All)
    srv_prompt = ""
    srv_gen = ""
    if t:
        srv_prompt = "%.2f" % t.get("prompt_per_second", 0)
        srv_gen = "%.2f" % t.get("predicted_per_second", 0)

    print("\n--- Respuesta ---")
    print(contenido)
    print("--- Métricas ---")
    print("finish_reason          :", fin)
    print("tokens prompt / gen.   :", tok_prompt, "/", tok_gen)
    print("tiempo total (cliente) : %.2f s" % tiempo)
    if t:
        print("servidor: prompt       :", srv_prompt, "tokens/s")
        print("servidor: generación   :", srv_gen, "tokens/s")
    if tiempo > 0:
        print("cliente : generación   : %.2f tokens/s (incluye prompt y red)" % (tok_gen / tiempo))

    os.makedirs(os.path.dirname(csv), exist_ok=True)
    nuevo = not os.path.exists(csv)
    with open(csv, "a") as f:
        if nuevo:
            f.write("fecha,servicio,backend,modelo,tokens_prompt,tokens_gen,tiempo_cliente_s,"
                    "srv_prompt_tok_s,srv_gen_tok_s,finish_reason\n")
        fecha = datetime.datetime.now().isoformat(timespec="seconds")
        campos = [fecha, "llamacpp", backend, modelo, tok_prompt, tok_gen,
                  "%.3f" % tiempo, srv_prompt, srv_gen, fin]
        f.write(",".join(str(c) for c in campos) + "\n")
    print("(guardado en " + csv + ")")'

if command -v python3 > /dev/null; then
    salir=0
else
    echo "ERROR: se necesita python3"
    salir=1
fi

while [ "$salir" -eq 0 ]; do
    echo
    echo "Peticiones a llama-server ($SERVIDOR, backend: $BACKEND, temperatura: $TEMPERATURA):"
    echo "  1.- Consultar modelos disponibles"
    echo "  2.- Enviar petición al servidor"
    echo "  3.- Salir"
    read -r -p "Selecciona una opción: " opcion

    case "$opcion" in
        1)
            echo "Modelos disponibles:"
            if ! curl -fsS "$SERVIDOR/v1/models" | python3 -c "$PY_MODELOS"; then
                echo "ERROR: no se puede conectar con $SERVIDOR"
            fi
            ;;

        2)
            # Lista de modelos en un array (una posición por línea)
            mapfile -t modelos < <(curl -fsS "$SERVIDOR/v1/models" | python3 -c "$PY_MODELOS")

            if [ "${#modelos[@]}" -eq 0 ]; then
                echo "ERROR: no hay modelos o no se puede conectar con $SERVIDOR"
            else
                echo "Selecciona el modelo:"
                for i in "${!modelos[@]}"; do
                    echo "  $((i + 1)).- ${modelos[$i]}"
                done
                read -r -p "Modelo: " seleccion

                if [[ "$seleccion" =~ ^[0-9]+$ ]] && [ "$seleccion" -ge 1 ] && [ "$seleccion" -le "${#modelos[@]}" ]; then
                    modelo="${modelos[$((seleccion - 1))]}"
                    read -r -p "Introduce tu pregunta: " pregunta
                    read -r -p "Número máximo de tokens (150 por defecto): " tokens
                    tokens="${tokens:-150}"

                    if [[ "$tokens" =~ ^[0-9]+$ ]] && [ "$tokens" -gt 0 ]; then
                        echo "Enviando petición a $modelo..."
                        cuerpo=$(python3 -c "$PY_CUERPO" "$modelo" "$pregunta" "$tokens" "$TEMPERATURA")

                        # -w añade al final el tiempo total medido por el cliente
                        # (incluye la carga del modelo si es la primera petición a ese modelo)
                        if salida=$(curl -sS -w '\n%{time_total}' -X POST "$SERVIDOR/v1/chat/completions" \
                                         -H "Content-Type: application/json" -d "$cuerpo"); then
                            tiempo="${salida##*$'\n'}"     # última línea: tiempo
                            json="${salida%$'\n'*}"        # resto: respuesta JSON
                            python3 -c "$PY_RESULTADO" "$json" "$tiempo" "$modelo" "$BACKEND" "$CSV"
                        else
                            echo "ERROR: no se puede conectar con $SERVIDOR"
                        fi
                    else
                        echo "Número de tokens no válido."
                    fi
                else
                    echo "Selección no válida."
                fi
            fi
            ;;

        3)
            echo "Saliendo..."
            salir=1
            ;;

        *)
            echo "Opción no válida."
            ;;
    esac
done
