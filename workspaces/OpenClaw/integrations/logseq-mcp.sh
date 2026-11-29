#!/usr/bin/env bash
set -euo pipefail

# MCP "logseq": obsidian-mcp sobre los grafos de Logseq (en Markdown) del
# parámetro "Grafos de Logseq", detrás de proxy.mjs, que presenta las
# herramientas como logseq_*. config_patch.py deja las rutas en
# ~/.local/state/openclaw/logseq-dirs ("auto" = los grafos de ~/Sync).
# Se lee al conectar: un grafo que llega después por Syncthing entra solo.
conf="$HOME/.local/state/openclaw/logseq-dirs"
bin="$HOME/.local/share/obsidian-mcp/node_modules/.bin/obsidian-mcp"
proxy="$(cd "$(dirname "$0")" && pwd)/proxy.mjs"

[ -x "$bin" ] || { echo "obsidian-mcp aún no está instalado (se instala al arrancar el workspace)." >&2; exit 1; }
[ -s "$conf" ] || { echo "Logseq no está activado en los parámetros del workspace." >&2; exit 1; }

# Grafo: carpeta con logseq/config.edn.
is_graph() {
  [ -f "$1/logseq/config.edn" ]
}

# Lista de grafos, una ruta por línea y sin repetidos.
graphs=$(
  while IFS= read -r line; do
    if [ "$line" = "auto" ]; then
      for d in "$HOME"/Sync/*/; do
        d="${d%/}"
        if [ ! -L "$d" ] && is_graph "$d"; then echo "$d"; fi
      done
    elif [ -n "$line" ]; then
      echo "$line"
    fi
  done < "$conf" | awk '!seen[$0]++'
)

set --
while IFS= read -r dir; do
  [ -n "$dir" ] || continue
  if [ ! -d "$dir" ]; then
    echo "WARN: $dir no existe todavía (¿falta sincronizarlo?); se omite." >&2
    continue
  fi
  # obsidian-mcp exige una carpeta .obsidian: se crea vacía. Ni ella ni la
  # papelera/transacciones del MCP se sincronizan (.stignore es local).
  [ -d "$dir/.obsidian" ] || mkdir "$dir/.obsidian"
  for ignore in '/.obsidian' '/.obsidian-mcp'; do
    grep -qxF "$ignore" "$dir/.stignore" 2>/dev/null || printf '%s\n' "$ignore" >> "$dir/.stignore"
  done
  # Id del grafo: nombre de la carpeta en minúsculas, más un número si se repite.
  id=$(basename "$dir" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9_-]/-/g; s/^[^a-z]*//' | cut -c1-40)
  id="${id:-grafo}"
  case " $* " in *" $id="*) id="$id-$#" ;; esac
  set -- "$@" --vault "$id=$dir"
done <<EOF
$graphs
EOF

[ "$#" -gt 0 ] || { echo "Ningún grafo de Logseq disponible: compártelo con Syncthing (va a ~/Sync)." >&2; exit 1; }
exec node "$proxy" "$bin" serve "$@"
