#!/bin/bash
# configurar_red.sh - versión 1 (07/12/26)
# Red privada entre dos equipos por eth1 (cable directo PC a PC), para acceder a llama-server
# desde otro equipo. La configuración NO se guarda: desaparece al reiniciar (o con "quitar").
#   Servidor (lt03): 192.168.100.1/24 y puerto 9931/tcp abierto en el cortafuegos
#   Cliente  (lt04): 192.168.100.2/24
# Uso (como root):
#   ./configurar_red.sh servidor          ./configurar_red.sh cliente
#   ./configurar_red.sh servidor quitar   ./configurar_red.sh cliente quitar

# Variables
INTERFAZ="${INTERFAZ:-eth1}"
IP_SERVIDOR="192.168.100.1"
IP_CLIENTE="192.168.100.2"
PREFIJO="24"
PUERTO="9931"
ROL="$1"
ACCION="${2:-poner}"

if [ "$ROL" = "servidor" ]; then
    IP_PROPIA="$IP_SERVIDOR"
    IP_OTRO="$IP_CLIENTE"
else
    IP_PROPIA="$IP_CLIENTE"
    IP_OTRO="$IP_SERVIDOR"
fi

if [ "$(id -u)" -ne 0 ]; then
    echo "ERROR: hay que ejecutar el script como root (su -)"
elif [ "$ROL" != "servidor" ] && [ "$ROL" != "cliente" ]; then
    echo "ERROR: indica el papel del equipo: servidor o cliente"
elif [ "$ACCION" != "poner" ] && [ "$ACCION" != "quitar" ]; then
    echo "ERROR: acción no válida: $ACCION (válida: quitar)"
elif ! ip link show "$INTERFAZ" > /dev/null 2>&1; then
    echo "ERROR: no existe la interfaz $INTERFAZ (ver: ip -br link)"
elif [ "$ACCION" = "poner" ]; then

    # 1. Dirección IP y activación de la interfaz
    ip link set "$INTERFAZ" up
    if ip -4 addr show dev "$INTERFAZ" | grep -q "$IP_PROPIA/"; then
        echo "$INTERFAZ ya tiene la dirección $IP_PROPIA/$PREFIJO"
    else
        ip addr add "$IP_PROPIA/$PREFIJO" dev "$INTERFAZ"
        echo "Asignada $IP_PROPIA/$PREFIJO a $INTERFAZ"
    fi

    # 2. Cortafuegos (solo el servidor): abre el puerto de llama-server hasta el próximo reinicio
    if [ "$ROL" = "servidor" ]; then
        if firewall-cmd --state > /dev/null 2>&1; then
            firewall-cmd --add-port="$PUERTO/tcp" > /dev/null
            echo "Cortafuegos: puerto $PUERTO/tcp abierto (puertos abiertos: $(firewall-cmd --list-ports))"
        else
            echo "Cortafuegos (firewalld) no activo: no hace falta abrir el puerto"
        fi
    fi

    # 3. Comprobaciones
    ip -br addr show dev "$INTERFAZ"
    if ip link show "$INTERFAZ" | grep -q "LOWER_UP"; then
        echo "Enlace físico: conectado"
    else
        echo "AVISO: $INTERFAZ sin enlace físico (¿cable conectado? ¿interfaz del otro equipo activada?)"
    fi
    echo "Prueba de conectividad con el otro equipo ($IP_OTRO):"
    if ping -c 2 -W 1 "$IP_OTRO" > /dev/null 2>&1; then
        echo "  ping a $IP_OTRO: correcto"
    else
        echo "  ping a $IP_OTRO: sin respuesta (normal si el otro equipo aún no está configurado)"
    fi

else
    # Quitar la configuración
    if ip -4 addr show dev "$INTERFAZ" | grep -q "$IP_PROPIA/"; then
        ip addr del "$IP_PROPIA/$PREFIJO" dev "$INTERFAZ"
        echo "Eliminada $IP_PROPIA/$PREFIJO de $INTERFAZ"
    fi
    ip link set "$INTERFAZ" down
    if [ "$ROL" = "servidor" ] && firewall-cmd --state > /dev/null 2>&1; then
        firewall-cmd --remove-port="$PUERTO/tcp" > /dev/null
        echo "Cortafuegos: puerto $PUERTO/tcp cerrado"
    fi
    ip -br addr show dev "$INTERFAZ"
fi
