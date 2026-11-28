#!/usr/bin/env bash
set -euo pipefail

# MCP "notas": obsidian-mcp sobre las carpetas de notas (Obsidian o Logseq en
# Markdown) del parámetro "Carpetas de notas". Las carpetas se leen al conectar,
# así que una carpeta que Syncthing termina de crear entra en la siguiente
# conexión sin reiniciar el gateway.
conf="$HOME/.local/state/openclaw/notes-dirs"
bin="$HOME/.local/share/notes-mcp/node_modules/.bin/obsidian-mcp"

if [ ! -x "$bin" ]; then
  echo "obsidian-mcp aún no está instalado (lo instala el script de herramientas al arrancar)." >&2
  exit 1
fi

# Carpetas a usar: las del fichero y, con "auto", los vaults de Obsidian y
# grafos de Logseq de ~/Sync (misma regla que config_patch.py; la carpeta de
# sincronización de Joplin no son notas legibles y se excluye).
is_notes_dir() {
  [ -f "$1/info.json" ] && [ -d "$1/.resource" ] && return 1
  [ -d "$1/.obsidian" ] || [ -f "$1/logseq/config.edn" ]
}
dirs=""
add_dir() {
  case "
$dirs
" in *"
$1
"*) return 0 ;; esac
  dirs="$dirs
$1"
}
while IFS= read -r line; do
  [ -n "$line" ] || continue
  if [ "$line" = "auto" ]; then
    for d in "$HOME"/Sync/*/; do
      d="${d%/}"
      [ -d "$d" ] && [ ! -L "$d" ] && is_notes_dir "$d" && add_dir "$d"
    done
  else
    add_dir "$line"
  fi
done < "$conf"

set --
ids=" "
while IFS= read -r dir; do
  [ -n "$dir" ] || continue
  if [ ! -d "$dir" ]; then
    echo "WARN: $dir no existe todavía (¿falta sincronizarla?); se omite." >&2
    continue
  fi
  # Exclusiones de Syncthing (.stignore es local, no se sincroniza):
  # - .obsidian-mcp: papelera y transacciones de obsidian-mcp, solo de aquí.
  # - .obsidian: obsidian-mcp la exige; en Logseq (o si Syncthing no sincroniza
  #   la configuración de Obsidian) no la hay y se crea vacía, solo para aquí.
  ignore_line() {
    grep -qxF "$1" "$dir/.stignore" 2>/dev/null || printf '%s\n' "$1" >> "$dir/.stignore"
  }
  ignore_line '/.obsidian-mcp'
  if [ ! -d "$dir/.obsidian" ]; then
    mkdir "$dir/.obsidian"
    ignore_line '/.obsidian'
  fi
  # Id del vault: nombre de la carpeta en minúsculas (letras, dígitos, _ y -,
  # empezando por letra), único.
  id=$(basename "$dir" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9_-]/-/g; s/^[^a-z]*//' | cut -c1-40)
  [ -n "$id" ] || id="notas"
  base="$id"; n=2
  while [ "$ids" != "${ids#* "$id" }" ]; do id="$base-$n"; n=$((n + 1)); done
  ids="$ids$id "
  set -- "$@" --vault "$id=$dir"
done <<DIRS
$dirs
DIRS

if [ "$#" -eq 0 ]; then
  echo "Ninguna carpeta de notas disponible: comparte tu vault o grafo con Syncthing (va a ~/Sync) o revisa 'Carpetas de notas'." >&2
  exit 1
fi

exec "$bin" serve "$@"
