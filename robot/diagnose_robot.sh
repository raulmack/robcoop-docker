#!/usr/bin/env bash
# =============================================================================
#  Robótica Cooperativa — diagnóstico de un TurtleBot3 (ejecutar EN LA RASPBERRY)
#  Solo lee información; no cambia nada.
#     bash diagnose_robot.sh            (o:  bash diagnose_robot.sh > informe.txt)
# =============================================================================
sec() { echo; echo "=== $* ==="; }

sec "Sistema"
echo "hostname: $(hostname)"
grep PRETTY_NAME /etc/os-release
echo "kernel:   $(uname -r)   arch: $(uname -m)"
echo "usuario:  $USER"
uptime -p 2>/dev/null

sec "Red"
ip -4 -o addr show | awk '{print $2, $4}'
ip route | grep default
command -v iwgetid >/dev/null && echo "SSID: $(iwgetid -r)"
grep -rh "ssid\|access-points" /etc/netplan/ 2>/dev/null | head -5

sec "Hora (sincronización)"
timedatectl 2>/dev/null | grep -E "Local time|synchronized|NTP service"
for s in chrony systemd-timesyncd ntp; do
    systemctl is-active --quiet "$s" 2>/dev/null && echo "servicio activo: $s"
done

sec "Variables de entorno de ROS en ~/.bashrc"
grep -nE "ROS_DOMAIN_ID|ROS_LOCALHOST_ONLY|RMW_IMPLEMENTATION|TURTLEBOT3_MODEL|LDS_MODEL|ROS_NAMESPACE|setup.bash|FASTRTPS|CYCLONEDDS" ~/.bashrc

sec "Instalación de ROS 2"
ls /opt/ros/ 2>/dev/null
for ws in ~/turtlebot3_ws ~/ros2_ws ~/colcon_ws; do
    [ -d "$ws/src" ] && { echo "workspace: $ws"; ls "$ws/src"; }
done

sec "Versiones de los paquetes del robot (git)"
for d in ~/turtlebot3_ws/src/*/ ; do
    [ -d "$d/.git" ] && echo "$(basename "$d"): rama $(git -C "$d" rev-parse --abbrev-ref HEAD) · $(git -C "$d" log -1 --format='%h %cs')"
done

sec "Soporte de namespace en el bringup"
RL=$(find ~/turtlebot3_ws/src -path "*turtlebot3_bringup/launch/robot.launch.py" 2>/dev/null | head -1)
if [ -n "$RL" ]; then
    grep -q "namespace" "$RL" && echo "robot.launch.py: acepta namespace" || echo "robot.launch.py: SIN namespace"
    grep -n "frame_id" "$RL"
fi
grep -rln "name_space_" ~/turtlebot3_ws/src/turtlebot3/turtlebot3_node/src 2>/dev/null | sed 's/^/prefijo de frames en: /'

sec "Driver del LiDAR LDS-02 (ld08_driver)"
LD=$(find ~/turtlebot3_ws/src -maxdepth 2 -type d -name "ld08_driver*" 2>/dev/null | head -1)
if [ -n "$LD" ]; then
    echo "ruta: $LD"
    find "$LD" -name "*.launch.py" -exec echo "--- {}" \; -exec cat {} \;
    echo "--- parámetros y frame_id en el código:"
    grep -rn "declare_parameter\|frame_id\|base_scan" "$LD/src" 2>/dev/null | head -20
else
    echo "ld08_driver no encontrado en el workspace"
    ls /opt/ros/*/share 2>/dev/null | grep -i ld08
fi

sec "Dispositivos"
ls -l /dev/ttyACM* /dev/ttyUSB* 2>/dev/null

sec "Servicios propios que arranquen ROS"
systemctl list-unit-files 2>/dev/null | grep -iE "turtle|ros|bringup"

sec "Lo que necesita robcoop (OK / FALTA)"
source /opt/ros/humble/setup.bash 2>/dev/null
[ -f ~/turtlebot3_ws/install/setup.bash ] && source ~/turtlebot3_ws/install/setup.bash 2>/dev/null
chk() {   # chk "qué" "comprobación" "cómo arreglarlo"
    if eval "$2" >/dev/null 2>&1; then echo "  OK     $1"; else echo "  FALTA  $1   ->  $3"; fi
}
chk "ROS 2 Humble" "[ -f /opt/ros/humble/setup.bash ]" "instalar ROS 2 Humble (ros-base)"
for p in turtlebot3_node turtlebot3_bringup turtlebot3_description; do
    chk "paquete $p" "ros2 pkg prefix $p" "compilar turtlebot3 (rama humble) en ~/turtlebot3_ws"
done
chk "paquete hls_lfcd_lds_driver (LiDAR LDS-01)" "ros2 pkg prefix hls_lfcd_lds_driver" \
    "sudo apt install ros-humble-hls-lfcd-lds-driver"
chk "paquete robot_state_publisher" "ros2 pkg prefix robot_state_publisher" \
    "sudo apt install ros-humble-robot-state-publisher"
chk "xacro" "python3 -c 'import xacro'" "sudo apt install ros-humble-xacro"
chk "python3-yaml" "python3 -c 'import yaml'" "sudo apt install python3-yaml"
chk "OpenCR conectada (/dev/ttyACM0)" "[ -e /dev/ttyACM0 ]" \
    "cable USB OpenCR-Raspberry e interruptor de la OpenCR encendido"
chk "permiso sobre /dev/ttyACM0" "[ -r /dev/ttyACM0 ] && [ -w /dev/ttyACM0 ]" \
    "reglas udev de turtlebot3_bringup (99-turtlebot3-cdc.rules) o: sudo usermod -aG dialout $(id -un)"
chk "LiDAR conectado (/dev/ttyUSB0)" "[ -e /dev/ttyUSB0 ]" "cable USB del LiDAR (placa USB2LDS)"
chk "permiso sobre /dev/ttyUSB0" "[ -r /dev/ttyUSB0 ] && [ -w /dev/ttyUSB0 ]" \
    "sudo usermod -aG dialout $(id -un)  (y volver a entrar)"
chk "reloj sincronizado por Internet" "timedatectl show -p NTPSynchronized --value | grep -q yes" \
    "sin Internet es normal: usar robot_up.sh ... --set-time"
chk "ningún bringup ya en marcha" "! pgrep -f 'turtlebot3_ros|hlds_laser_publisher'" \
    "hay otro bringup usando la OpenCR o el LiDAR: paradlo antes de robot_up.sh"
B=$(ros2 pkg prefix turtlebot3_bringup 2>/dev/null)
if [ -n "$B" ]; then
    echo "  turtlebot3_bringup: versión $(grep -m1 -o '<version>[^<]*' "$B/share/turtlebot3_bringup/package.xml" | cut -d'>' -f2)"
    Y="$B/share/turtlebot3_bringup/param/humble/burger.yaml"; [ -f "$Y" ] || Y="$B/share/turtlebot3_bringup/param/burger.yaml"
    grep -q '^/\*\*' "$Y" 2>/dev/null && echo "  parámetros: formato actual (/**)" || echo "  parámetros: formato antiguo (un bloque por nodo)"
fi
echo "  disco libre en /: $(df -h / | awk 'NR==2{print $4}')    memoria libre: $(free -h | awk '/^Mem/{print $7}')"

echo; echo "=== Fin. Copia toda la salida y pásasela a Claude ==="
