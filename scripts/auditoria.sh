#!/usr/bin/env bash
set -uo pipefail

cd "$(dirname "$0")/.."

total=0
fallas=0

reportar() {
  total=$((total + 1))
  if [ "$1" -eq 0 ]; then
    echo "OK    $2"
  else
    echo "FALLA $2"
    fallas=$((fallas + 1))
  fi
}

usuario_no_root() {
  local usuario
  usuario=$(grep -E '^[[:space:]]*USER[[:space:]]+' Dockerfile | tail -1 | awk '{print $2}')
  [ -n "$usuario" ] || return 1
  case "$usuario" in
    root | 0) return 1 ;;
  esac
  return 0
}

# Valores de ejemplo que la plantilla .env.example versiona a proposito, para que
# "cp .env.example .env" deje el stack local funcionando. Se comparan como
# "archivo:VARIABLE=valor" exacto (sin espacios): cualquier otro valor literal en
# ese mismo archivo si se reporta.
credenciales_permitidas() {
  cat <<'FIN'
.env.example:DB_PASSWORD=postgres
.env.example:GRAFANA_PASSWORD=admin
FIN
}

# -H obliga a grep a imprimir el nombre del archivo tambien cuando xargs le pasa
# un solo archivo en el ultimo lote; sin esa opcion el filtrado posterior,
# que separa archivo y contenido por los dos puntos, se rompe.
buscar_credenciales() {
  local permitidas
  permitidas=$(credenciales_permitidas)

  git ls-files -z |
    xargs -0 grep -H -I -nEi '(password|secret|api_key)[[:space:]]*=[[:space:]]*[A-Za-z0-9]' 2>/dev/null |
    grep -v '\${' |
    grep -v 'secrets\.' |
    grep -v '^scripts/auditoria\.sh:' |
    while IFS= read -r hallazgo; do
      local archivo resto contenido clave
      archivo=${hallazgo%%:*}
      resto=${hallazgo#*:}
      contenido=${resto#*:}
      clave="$archivo:$(printf '%s' "$contenido" | tr -d '[:space:]')"
      if printf '%s\n' "$permitidas" | grep -qxF -- "$clave"; then
        continue
      fi
      printf '%s\n' "$hallazgo"
    done
}

usuario_no_root
reportar $? "Dockerfile ejecuta con un usuario distinto de root"

credenciales=$(buscar_credenciales)
[ -z "$credenciales" ]
reportar $? "Sin credenciales en claro en archivos versionados"
if [ -n "$credenciales" ]; then
  echo "$credenciales" | sed 's/^/      /'
fi

grep -q -- '-Dsonar.qualitygate.wait=true' .github/workflows/ci.yml
reportar $? "Quality gate de SonarCloud bloqueante en ci.yml"

grep -q -- '--severity-threshold=high' .github/workflows/ci.yml
reportar $? "Umbral de severidad alta de Snyk en ci.yml"

[ -f .github/dependabot.yml ]
reportar $? "Dependabot configurado"

grep -q 'jacoco-maven-plugin' pom.xml
reportar $? "JaCoCo declarado en pom.xml"

grep -q '<minimum>' pom.xml
reportar $? "Umbral minimo de cobertura fijado en pom.xml"

grep -q 'logging.structured.format' src/main/resources/application.properties
reportar $? "La aplicacion emite logs estructurados"

echo
echo "Verificaciones: $total   Fallas: $fallas"

if [ "$fallas" -gt 0 ]; then
  exit 1
fi
