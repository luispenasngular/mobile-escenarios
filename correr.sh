#!/usr/bin/env bash
# Corre tests de Maestro (staging) en un teléfono Android y guarda el reporte.
# La app sale de la carpeta del test: tests/pos/ = POS Mobile, tests/ba/ = Botella Abierta.
# Uso:
#   ./correr.sh tests/pos/humo.yaml                          → un test de POS Mobile
#   ./correr.sh tests/pos/01-login                           → todos los de un módulo (con sus subcarpetas)
#   ./correr.sh tests/pos/01-login/datos-incorrectos         → solo una funcionalidad del módulo
#   ./correr.sh tests/ba/humo.yaml                           → Botella Abierta con el perfil empresario
#   ./correr.sh tests/ba/01-login --perfil restaurantero     → Botella Abierta con otro perfil
#   ./correr.sh tests/pos/01-login --dispositivo emulator-5554 → en otro teléfono o en el emulador (no toca el .env)
# Accesos:
#   POS Mobile      → .env.pos: SAP_CODE, USERNAME, PASSWORD y, opcional, DISPOSITIVO
#                     .env.pos-<perfil> (opcional): otro usuario para tests que lo necesiten
#                     (.env.pos-temporal → TEMPORAL_SAP_CODE, TEMPORAL_USERNAME, TEMPORAL_PASSWORD, TEMPORAL_CURP)
#   Botella Abierta → .env.ba-<perfil>: USERNAME, PASSWORD y, opcional, DISPOSITIVO
# Los valores se leen con grep (no con source): así no chocan con variables del shell, como USERNAME en zsh.

set -euo pipefail
cd "$(dirname "$0")"

OBJETIVO=${1:?"Falta qué correr. Ejemplo: ./correr.sh tests/pos/01-login"}
shift
PERFIL=""
DISPOSITIVO_ARG=""
while [[ $# -gt 0 ]]; do
  case $1 in
    --perfil) PERFIL=${2:?"Falta el nombre del perfil después de --perfil"}; shift 2 ;;
    --dispositivo) DISPOSITIVO_ARG=${2:?"Falta el teléfono después de --dispositivo (lo ves con: adb devices)"}; shift 2 ;;
    *) echo "❌ No entiendo '$1'. Solo se acepta --perfil <nombre> y --dispositivo <id>." >&2; exit 1 ;;
  esac
done

case $OBJETIVO in
  tests/ba*|./tests/ba*)
    APP=com.modelorama.openbottle.pre
    PERFIL=${PERFIL:-empresario}
    E=.env.ba-$PERFIL
    VARIABLES=(USERNAME PASSWORD)
    ;;
  tests/pos*|./tests/pos*)
    if [[ -n $PERFIL ]]; then
      echo "❌ POS Mobile no usa perfiles: sus accesos están en .env.pos." >&2
      exit 1
    fi
    APP=com.modelorama.POS.pre
    E=.env.pos
    VARIABLES=(SAP_CODE USERNAME PASSWORD)
    ;;
  *)
    echo "❌ El test debe estar en tests/pos/ o en tests/ba/." >&2
    exit 1
    ;;
esac

if [[ ! -f $E ]]; then
  echo "❌ Falta $E. Cópialo del .example que le toca y llena tus accesos de staging." >&2
  exit 1
fi
v() { grep "^$1=" "$E" | cut -d= -f2- | tr -d '"\r' || true; }

# Teléfono: el de --dispositivo; si no, el del .env; si está vacío, el único conectado por adb
DISPOSITIVO=${DISPOSITIVO_ARG:-$(v DISPOSITIVO)}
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

# Versión de la app instalada (va en la matriz) y, en Botella Abierta, el perfil con que se corrió
adb -s "$DISPOSITIVO" shell dumpsys package "$APP" \
  | grep -m2 -E "versionName|versionCode" | tr -s ' ' > "$CORRIDA/version.txt" || true
if [[ -n $PERFIL ]]; then echo "perfil=$PERFIL" >> "$CORRIDA/version.txt"; fi

ARGS=()
for n in "${VARIABLES[@]}"; do ARGS+=(-e "$n=$(v "$n")"); done

# POS Mobile: además, los usuarios de .env.pos-<perfil>, para los tests que usan otro usuario
# (.env.pos-temporal → TEMPORAL_SAP_CODE, TEMPORAL_USERNAME, TEMPORAL_PASSWORD y TEMPORAL_CURP; vacío si no existe)
if [[ $APP == com.modelorama.POS.pre ]]; then
  for f in .env.pos-*; do
    [[ -f $f ]] || continue
    P=$(printf '%s' "${f#.env.pos-}" | tr '[:lower:]-' '[:upper:]_')
    for n in SAP_CODE USERNAME PASSWORD CURP; do
      ARGS+=(-e "${P}_$n=$(grep "^$n=" "$f" | cut -d= -f2- | tr -d '"\r' || true)")
    done
  done
fi

# Botella Abierta: además, los accesos de todos los perfiles, para los tests que usan otro perfil
# (.env.ba-restaurantero-2 → RESTAURANTERO_2_USERNAME y RESTAURANTERO_2_PASSWORD)
if [[ $APP == com.modelorama.openbottle.pre ]]; then
  for f in .env.ba-*; do
    [[ -f $f ]] || continue
    P=$(printf '%s' "${f#.env.ba-}" | tr '[:lower:]-' '[:upper:]_')
    for n in USERNAME PASSWORD; do
      ARGS+=(-e "${P}_$n=$(grep "^$n=" "$f" | cut -d= -f2- | tr -d '"\r' || true)")
    done
  done
fi

# Qué correr: un yaml, o todos los yaml de una carpeta y sus subcarpetas
# (Maestro solo lee el primer nivel de una carpeta; los módulos se separan por funcionalidad)
if [[ -d $OBJETIVO ]]; then
  FLUJOS=()
  while IFS= read -r f; do FLUJOS+=("$f"); done < <(find "$OBJETIVO" -name '*.yaml' ! -name 'config.yaml' | sort)
  if [[ ${#FLUJOS[@]} -eq 0 ]]; then
    echo "❌ No hay tests (.yaml) en $OBJETIVO." >&2
    exit 1
  fi
else
  FLUJOS=("$OBJETIVO")
fi

maestro --device "$DISPOSITIVO" test \
  "${ARGS[@]}" \
  --format junit --output "$CORRIDA/reporte.xml" \
  --test-output-dir "$CORRIDA" \
  "${FLUJOS[@]}"
