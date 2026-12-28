#!/usr/bin/env bash
# =============================================================================
# verificar_entrega.sh — Verificación automática de la EPL-UII
#
# Uso:
#   ./tool/verificar_entrega.sh              # analyze + test + comprobaciones
#   ./tool/verificar_entrega.sh --coverage   # además mide cobertura
#   ./tool/verificar_entrega.sh --skip-tests # solo comprobaciones estáticas
#
# Sale con código 0 solo si no hay fallos. Los avisos no bloquean.
# =============================================================================
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 1

SKIP_TESTS=0
COVERAGE=0
for arg in "$@"; do
  case "$arg" in
    --skip-tests) SKIP_TESTS=1 ;;
    --coverage) COVERAGE=1 ;;
    -h|--help)
      grep '^#' "$0" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *)
      echo "Opción desconocida: $arg" >&2
      exit 2
      ;;
  esac
done

FAILED=0
WARNINGS=0

section() { printf '\n\033[1m== %s ==\033[0m\n' "$1"; }
ok()      { printf '  [OK]   %s\n' "$1"; }
fail()    { printf '  [FALLA] %s\n' "$1"; FAILED=$((FAILED + 1)); }
warn()    { printf '  [AVISO] %s\n' "$1"; WARNINGS=$((WARNINGS + 1)); }

# Comprueba que un archivo exista y contenga una cadena (ignorando mayúsculas).
require_file() {
  local file="$1" description="$2"
  if [ -f "$file" ]; then
    ok "$description ($file)"
  else
    fail "Falta $file: $description"
  fi
}

require_contains() {
  local file="$1" pattern="$2" description="$3"
  if [ ! -f "$file" ]; then
    fail "No se puede comprobar «$description»: falta $file"
  elif grep -qiE "$pattern" "$file"; then
    ok "$description"
  else
    fail "$description (no se encontró el patrón esperado en $file)"
  fi
}

if ! command -v flutter >/dev/null 2>&1; then
  echo "No se encontró Flutter en el PATH. Activa el SDK y vuelve a intentarlo." >&2
  exit 1
fi

section "Entorno"
printf '  Flutter: %s\n' "$(flutter --version 2>/dev/null | head -n 1 || echo 'no disponible')"
printf '  Proyecto: %s\n' "$ROOT"

if [ "$SKIP_TESTS" -eq 0 ]; then
  section "Análisis estático"
  if flutter analyze; then
    ok "flutter analyze sin observaciones"
  else
    fail "flutter analyze reportó observaciones"
  fi

  section "Pruebas"
  if [ "$COVERAGE" -eq 1 ]; then
    if flutter test --coverage; then
      ok "Suite completa en verde (con cobertura)"
    else
      fail "La suite de pruebas falló"
    fi
  else
    if flutter test; then
      ok "Suite completa en verde"
    else
      fail "La suite de pruebas falló"
    fi
  fi

  if [ "$COVERAGE" -eq 1 ]; then
    section "Cobertura"
    if [ -f coverage/lcov.info ]; then
      LF=$(awk -F: '/^LF:/{sum+=$2} END{print sum+0}' coverage/lcov.info)
      LH=$(awk -F: '/^LH:/{sum+=$2} END{print sum+0}' coverage/lcov.info)
      if [ "$LF" -gt 0 ]; then
        PCT=$(awk -v lh="$LH" -v lf="$LF" 'BEGIN{printf "%.1f", lh*100/lf}')
        printf '  Líneas cubiertas: %s de %s (%s %%)\n' "$LH" "$LF" "$PCT"
        if awk -v p="$PCT" 'BEGIN{exit !(p >= 70)}'; then
          ok "Cobertura de líneas ≥ 70 %"
        else
          fail "Cobertura de líneas menor a 70 % ($PCT %)"
        fi
      else
        fail "coverage/lcov.info no contiene datos de líneas"
      fi
      if command -v lcov >/dev/null 2>&1; then
        lcov --summary coverage/lcov.info 2>/dev/null | sed 's/^/  /' || true
      else
        warn "lcov no está instalado; se usó el cálculo con awk sobre lcov.info"
      fi
    else
      fail "No se generó coverage/lcov.info"
    fi
  fi
fi

section "Reglas de Firestore"
RULES="firestore.rules"
if [ -f "$RULES" ]; then
  # Elimina comentarios de línea para no confundir la documentación con código.
  RULES_CLEAN="$(sed 's://.*$::' "$RULES" | tr '\n' ' ' | tr -s ' ' | tr '[:upper:]' '[:lower:]')"
  if printf '%s' "$RULES_CLEAN" | grep -q 'request.auth.uid == uid'; then
    ok "Las reglas comparan request.auth.uid con el uid de la ruta"
  else
    fail "Las reglas no exigen request.auth.uid == uid"
  fi
  if printf '%s' "$RULES_CLEAN" | grep -q 'request.auth != null'; then
    ok "Las reglas exigen request.auth != null"
  else
    fail "Las reglas no exigen request.auth != null"
  fi
  if printf '%s' "$RULES_CLEAN" | grep -q 'if true'; then
    fail "Las reglas contienen una condición «if true»"
  else
    ok "Las reglas no contienen condiciones «if true»"
  fi
  if printf '%s' "$RULES_CLEAN" | grep -q 'match /{document=\*\*}'; then
    fail "Las reglas conservan un comodín global match /{document=**}"
  else
    ok "Las reglas no usan un comodín global"
  fi
else
  fail "Falta firestore.rules"
fi

section "Android, firma y secretos"
MANIFEST="android/app/src/main/AndroidManifest.xml"
require_contains "$MANIFEST" 'android.permission.INTERNET' \
  "Permiso INTERNET en el manifiesto principal"
require_file "android/key.properties.example" \
  "Plantilla de credenciales de firma"
require_contains "android/app/build.gradle.kts" 'key\.properties' \
  "Lectura de key.properties en Gradle"
require_contains "android/app/build.gradle.kts" 'signingConfigs' \
  "Bloque signingConfigs en Gradle"
require_contains ".gitignore" 'key\.properties' \
  "key.properties excluido en .gitignore"
if grep -qE '\*\.(jks|keystore)|keystore/' .gitignore 2>/dev/null; then
  ok "Almacenes de claves excluidos en .gitignore"
else
  fail "Falta excluir *.jks / *.keystore en .gitignore"
fi

# Patrones de secretos evidentes en código y configuración versionable.
SECRET_HITS="$(grep -RIlE 'AIza[0-9A-Za-z_-]{25,}|BEGIN (RSA |EC )?PRIVATE KEY|"private_key"' \
  lib android docs README.md firestore.rules 2>/dev/null || true)"
if [ -n "$SECRET_HITS" ]; then
  fail "Posibles secretos en archivos versionables: $(echo "$SECRET_HITS" | tr '\n' ' ')"
else
  ok "No se detectaron patrones evidentes de credenciales"
fi

section "Documentación y release"
require_file "docs/checklist_publicacion.md" "Checklist de publicación"
require_file "docs/seguridad.md" "Revisión de seguridad"
require_file "docs/rendimiento.md" "Informe de rendimiento"
require_contains "README.md" 'flutter test' "README con comandos de verificación"
if [ -f "android/key.properties" ] || [ -f "android/keystore" ]; then
  warn "Hay archivos locales de firma; verifica que no estén versionados"
fi
if [ -f "build/app/outputs/bundle/release/app-release.aab" ]; then
  ok "AAB de release encontrado"
else
  warn "No hay AAB en build/app/outputs/bundle/release/; documéntalo en el informe"
fi

section "Resumen"
printf '  Fallos: %s · Avisos: %s\n' "$FAILED" "$WARNINGS"
if [ "$FAILED" -gt 0 ]; then
  printf '\n\033[1;31mEntrega aún no lista. Revisa los fallos anteriores.\033[0m\n'
  exit 1
fi
printf '\n\033[1;32mVerificación completada sin fallos.\033[0m\n'
