#!/usr/bin/env bash
# openclaw-setup-status: una línea con los pasos manuales pendientes. La usa
# el "metadata" del agente de Coder (estado en la página del workspace) y la
# app "Completar configuración".
pending=()
# Solo Joplin Server tiene paso manual (la contraseña); la carpeta de Syncthing no.
if [ "${JOPLIN_ENABLED:-false}" = "true" ] && [ "${JOPLIN_SYNC_MODE:-server}" = "server" ] \
  && [ ! -f "$HOME/.local/state/openclaw/joplin-setup.ok" ]; then
  pending+=("Joplin")
fi
if [ ${#pending[@]} -eq 0 ]; then
  echo "✅ Completa"
else
  echo "⏳ Pendiente: ${pending[*]} (app 'Completar configuración')"
fi
