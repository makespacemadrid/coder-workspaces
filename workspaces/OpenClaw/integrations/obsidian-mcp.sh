#!/usr/bin/env bash
set -euo pipefail

# MCP "obsidian": obsidian-mcp sobre los vaults de Obsidian del parámetro
# "Vaults de Obsidian". config_patch.py deja las rutas en
# ~/.local/state/openclaw/obsidian-dirs ("auto" = los vaults de ~/Sync).
# Se lee al conectar: un vault que llega después por Syncthing entra solo.
conf="$HOME/.local/state/openclaw/obsidian-dirs"
bin="$HOME/.local/share/obsidian-mcp/node_modules/.bin/obsidian-mcp"

[ -x "$bin" ] || { echo "obsidian-mcp aún no está instalado (se instala al arrancar el workspace)." >&2; exit 1; }
[ -s "$conf" ] || { echo "Obsidian no está activado en los parámetros del workspace." >&2; exit 1; }

# Vault: carpeta con .obsidian que no es un grafo de Logseq ni la carpeta de
# sincronización de Joplin.
is_vault() {
  [ -d "$1/.obsidian" ] && [ ! -f "$1/logseq/config.edn" ] && [ ! -f "$1/info.json" ]
}

# Lista de vaults, una ruta por línea y sin repetidos.
vaults=$(
  while IFS= read -r line; do
    if [ "$line" = "auto" ]; then
      for d in "$HOME"/Sync/*/; do
        d="${d%/}"
        if [ ! -L "$d" ] && is_vault "$d"; then echo "$d"; fi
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
  # La papelera y las transacciones de obsidian-mcp no se sincronizan
  # (.stignore es local de Syncthing).
  grep -qxF '/.obsidian-mcp' "$dir/.stignore" 2>/dev/null || printf '/.obsidian-mcp\n' >> "$dir/.stignore"
  # Id del vault: nombre de la carpeta en minúsculas, más un número si se repite.
  id=$(basename "$dir" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9_-]/-/g; s/^[^a-z]*//' | cut -c1-40)
  id="${id:-vault}"
  case " $* " in *" $id="*) id="$id-$#" ;; esac
  set -- "$@" --vault "$id=$dir"
done <<EOF
$vaults
EOF

[ "$#" -gt 0 ] || { echo "Ningún vault de Obsidian disponible: compártelo con Syncthing (va a ~/Sync)." >&2; exit 1; }
exec "$bin" serve "$@"
