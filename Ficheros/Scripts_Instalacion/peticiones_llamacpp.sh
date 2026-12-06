
#!/bin/bash
# peticiones.sh - versión 3 (06/12/26)
# Peticiones a llama-server

SERVIDOR="http://127.0.0.1:9931"

salir=0

while [ "$salir" -eq 0 ]
do
    echo
    echo "Peticiones a llama-server:"
    echo "  1.- Consultar modelos disponibles"
    echo "  2.- Enviar petición al servidor"
    echo "  3.- Salir"

    read -p "Selecciona una opción: " opcion

    case "$opcion" in
        1)
            echo "Modelos disponibles:"
            curl -s "$SERVIDOR/v1/models" |
                grep -o '"id":"[^"]*"' |
                sed 's/"id":"//;s/"//g'
            ;;

        2)
            respuesta=$(curl -fsS "$SERVIDOR/v1/models")

            if [ $? -eq 0 ]; then
                modelos=($(echo "$respuesta" |
                    grep -o '"id":"[^"]*"' |
                    sed 's/"id":"//;s/"//g'))

                if [ ${#modelos[@]} -gt 0 ]; then
                    echo
                    echo "Selecciona el modelo:"

                    for i in "${!modelos[@]}"
                    do
                        echo "  $((i+1)).- ${modelos[$i]}"
                    done

                    read -p "Modelo: " seleccion

                    if [[ "$seleccion" =~ ^[0-9]+$ ]] &&
                       [ "$seleccion" -ge 1 ] &&
                       [ "$seleccion" -le "${#modelos[@]}" ]; then

                        modelo="${modelos[$((seleccion-1))]}"

                        echo
                        read -p "Introduce tu pregunta: " pregunta
                        read -p "Número máximo de tokens (150 por defecto): " tokens

                        if [ -z "$tokens" ]; then
                            tokens=150
                        fi

                        if [[ "$tokens" =~ ^[0-9]+$ ]] && [ "$tokens" -gt 0 ]; then
                            echo
                            echo "Modelo seleccionado: $modelo"
                            echo "Enviando petición..."

                            curl -s -X POST "$SERVIDOR/v1/chat/completions" \
                                -H "Content-Type: application/json" \
                                -d "{\"model\":\"$modelo\",\"messages\":[{\"role\":\"user\",\"content\":\"$pregunta\"}],\"max_tokens\":$tokens,\"stream\":false}"

                            echo
                        else
                            echo "Número de tokens no válido."
                        fi
                    else
                        echo "Selección no válida."
                    fi
                else
                    echo "No se han encontrado modelos."
                fi
            else
                echo "Error: no se puede conectar con llama-server."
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
