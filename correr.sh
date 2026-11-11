#!/usr/bin/env bash
# Corre tests de Maestro de POS Mobile (staging) en un teléfono Android y guarda el reporte.
# Uso:
#   ./correr.sh tests/pos/humo.yaml          → un test
#   ./correr.sh tests/pos/01-login           → todos los de un módulo
# Lee de .env.pos: SAP_CODE, USERNAME, PASSWORD y, opcional, DISPOSITIVO.
# Los valores se leen con grep (no con source): así no chocan con variables del shell, como USERNAME en zsh.

set -euo pipefail
cd "$(dirname "$0")"

OBJETIVO=${1:?"Falta qué correr. Ejemplo: ./correr.sh tests/pos/01-login"}
E=.env.pos

if [[ ! -f $E ]]; then
  echo "❌ Falta $E. Cópialo de .env.pos.example y llena tus accesos de staging." >&2
  exit 1
fi
v() { grep "^$1=" "$E" | cut -d= -f2- | tr -d '"\r' || true; }

# Teléfono: el de .env.pos; si está vacío, el único conectado por adb
DISPOSITIVO=$(v DISPOSITIVO)
CONECTADOS=$(adb devices | awk 'NR>1 && $2=="device" {print $1}')
if [[ -z $DISPOSITIVO ]]; then
  if [[ $(printf '%s\n' "$CONECTADOS" | grep -c .) -ne 1 ]]; then
    echo "❌ Hay cero o varios teléfonos conectados. Pon el tuyo en DISPOSITIVO de $E (lo ves con: adb devices)." >&2
    exit 1
  fi
  DISPOSITIVO=$CONECTADOS
elif ! printf '%s\n' "$CONECTADOS" | grep -qx "$DISPOSITIVO"; then
  echo "❌ El teléfono $DISPOSITIVO no está conectado por adb." >&2
  exit 1
fi

CORRIDA=reportes/$(date +%Y-%m-%d_%H%M%S)
mkdir -p "$CORRIDA"

# Versión de la app instalada (va en la matriz)
adb -s "$DISPOSITIVO" shell dumpsys package com.modelorama.POS.pre \
  | grep -m2 -E "versionName|versionCode" | tr -s ' ' > "$CORRIDA/version.txt" || true

maestro --device "$DISPOSITIVO" test \
  -e SAP_CODE="$(v SAP_CODE)" -e USERNAME="$(v USERNAME)" -e PASSWORD="$(v PASSWORD)" \
  --format junit --output "$CORRIDA/reporte.xml" \
  --test-output-dir "$CORRIDA" \
  "$OBJETIVO"
