#!/usr/bin/env bash
# =============================================================================
#  Robótica Cooperativa — diagnóstico de un TurtleBot3 desde el PC (no cambia nada)
#  Ejecutar en la distro WSL (NO en el contenedor):
#
#     robot/robot_check.sh IP [usuario]
#     robot/robot_check.sh 192.168.0.198
#     robot/robot_check.sh 192.168.0.198 > tb3_0.txt     # para guardarlo o enviarlo
#
#  Entra por SSH y ejecuta diagnose_robot.sh en el robot. Al final dice, con OK / FALTA,
#  qué le falta al robot para usarlo con robot_up.sh.
# =============================================================================
set -euo pipefail
[ $# -lt 1 ] && { sed -n '3,11p' "$0"; exit 1; }
DIR=$(dirname "$(readlink -f "$0")")
ssh "${2:-ubuntu}@$1" 'bash -s' < "$DIR/diagnose_robot.sh"
