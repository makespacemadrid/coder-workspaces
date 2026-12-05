terraform {
  required_providers {
    coder = {
      source  = "coder/coder"
      version = "~> 2.18.0"
    }
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 4.6.0"
    }
    null = {
      source  = "hashicorp/null"
      version = "~> 3.3.0"
    }
  }
}

variable "docker_socket" {
  default     = "unix:///var/run/docker.sock"
  description = "(Optional) Docker socket URI (use unix:// prefix)"
  type        = string
}

variable "users_storage" {
  default     = ""
  description = "Ruta base para storage de usuarios (ej. $TF_VAR_users_storage)."
  type        = string
}

variable "ocabra_endpoint_base_url" {
  default     = ""
  description = "Base URL OpenAI-compatible por defecto (si no se define en parámetros)."
  type        = string
}

variable "ocabra_key" {
  default     = ""
  description = "Endpoint para solicitar keys Ocabra (autoprovision)."
  type        = string
}


# ================================
#   Parámetros visibles en Coder
# ================================

data "coder_parameter" "p01_graphics_acceleration" {
  # Sin nivel DRI intermedio: confirmado en vivo que no da aceleración NVIDIA
  # real sin --gpus all (Mesa cae a LLVMpipe/software igualmente).
  name         = "01_graphics_acceleration"
  display_name = "Aceleración gráfica"
  description  = "*GPU NVIDIA* pasa la GPU completa al contenedor (CUDA/NVENC). *Software*: todo por CPU."
  icon         = "/emojis/1f5a5.png"
  type         = "string"
  form_type    = "radio"
  default      = "software"
  order        = 10
  mutable      = true
  option {
    name  = "Software (CPU)"
    value = "software"
  }
  option {
    name  = "GPU NVIDIA (NVENC/CUDA)"
    value = "gpu"
  }
}

data "coder_parameter" "p02_expose_ports" {
  name         = "30_expose_ports"
  display_name = "Exponer puertos del host"
  description  = "Publica un rango de puertos del host hacia el workspace. Elige un rango alto y poco común."
  icon         = "/emojis/1f50c.png"
  type         = "bool"
  form_type    = "switch"
  default      = false
  order        = 30
  mutable      = true
}

data "coder_parameter" "p02_port_range_start" {
  count        = data.coder_parameter.p02_expose_ports.value ? 1 : 0
  name         = "31_port_range_start"
  display_name = "Puerto inicial"
  description  = "Primer puerto del rango."
  type         = "number"
  default      = 15000
  order        = 31
  mutable      = true
}

data "coder_parameter" "p02_port_range_end" {
  count        = data.coder_parameter.p02_expose_ports.value ? 1 : 0
  name         = "32_port_range_end"
  display_name = "Puerto final"
  description  = "Último puerto del rango (incluido)."
  type         = "number"
  default      = 15050
  order        = 32
  mutable      = true
}

data "coder_parameter" "storage_mode" {
  name         = "20_storage_mode"
  display_name = "Dónde guardar tus ficheros"
  description  = "*Volumen Docker*: dentro del workspace. *Home completo* o *Solo ~/Projects*: en el disco del host (sobrevive a limpiezas de Docker)."
  icon         = "/emojis/1f4be.png"
  type         = "string"
  form_type    = "radio"
  default      = "none"
  order        = 20
  mutable      = true
  option {
    name  = "Ninguna (volumen Docker)"
    value = "none"
  }
  option {
    name  = "Home completo en el host"
    value = "home"
  }
  option {
    name  = "Solo ~/Projects en el host"
    value = "projects_only"
  }
}

data "coder_parameter" "p03_docker_auto_prune" {
  name         = "90_docker_auto_prune"
  display_name = "Limpieza automática de Docker"
  description  = "Cada semana borra caché de compilación sin uso y las imágenes sin contenedores de más de 30 días. No toca volúmenes ni contenedores."
  icon         = "/emojis/1f9f9.png"
  type         = "bool"
  form_type    = "switch"
  default      = true
  order        = 90
  mutable      = true
}

data "coder_parameter" "ocabra_key_mode" {
  name         = "60_ocabra_key_mode"
  display_name = "Clave de Ocabra"
  description  = "Por defecto se genera una clave nueva (30 días) en cada arranque."
  icon         = "/emojis/1f511.png"
  type         = "string"
  form_type    = "radio"
  default      = "auto"
  order        = 60
  mutable      = true
  option {
    name  = "Generar automáticamente"
    value = "auto"
  }
  option {
    name  = "Usar mi propia clave"
    value = "manual"
  }
}

data "coder_parameter" "ocabra_key_value" {
  count        = data.coder_parameter.ocabra_key_mode.value == "manual" ? 1 : 0
  name         = "61_ocabra_key_value"
  display_name = "Tu clave de Ocabra"
  type         = "string"
  default      = ""
  order        = 61
  mutable      = true
  styling      = jsonencode({ mask_input = true, placeholder = "sk-..." })
}

data "coder_parameter" "opencode_default_model" {
  # opencode/big-pickle: modelo gratuito del catálogo de OpenCode Zen
  # (confirmado con "opencode models").
  name         = "63_opencode_default_model"
  display_name = "Modelo por defecto de OpenCode"
  description  = "`auto` usa el mejor modelo de Ocabra (`recomendado-sota`). También admite `proveedor/modelo`."
  icon         = "/emojis/1f916.png"
  type         = "string"
  default      = "opencode/big-pickle"
  order        = 63
  mutable      = true
  styling      = jsonencode({ placeholder = "auto" })
}

data "coder_parameter" "enable_opencode_free_models" {
  name         = "69_enable_opencode_free_models"
  display_name = "Modelos gratuitos de OpenCode (Zen)"
  description  = "Muestra en OpenCode sus modelos gratuitos integrados."
  icon         = "/emojis/1f193.png"
  type         = "bool"
  form_type    = "switch"
  default      = true
  order        = 69
  mutable      = true
}

data "coder_parameter" "ollama_api_key" {
  name         = "70_ollama_api_key"
  display_name = "Clave de Ollama Cloud (opcional)"
  description  = "Añade los modelos de ollama.com a OpenCode."
  icon         = "/emojis/1f310.png"
  type         = "string"
  default      = ""
  order        = 70
  mutable      = true
  styling      = jsonencode({ mask_input = true })
}

data "coder_parameter" "nvidia_api_key" {
  name         = "71_nvidia_api_key"
  display_name = "Clave de NVIDIA build (opcional)"
  description  = "Añade los modelos de build.nvidia.com a OpenCode."
  icon         = "/emojis/1f310.png"
  type         = "string"
  default      = ""
  order        = 71
  mutable      = true
  styling      = jsonencode({ mask_input = true })
}

locals {
  username                   = data.coder_workspace_owner.me.name
  workspace_image            = "ghcr.io/makespacemadrid/coder-mks-developer-re:latest"
  port_range                 = data.coder_parameter.p02_expose_ports.value ? range(try(data.coder_parameter.p02_port_range_start[0].value, "15000"), try(data.coder_parameter.p02_port_range_end[0].value, "15050") + 1) : []
  graphics_acceleration      = data.coder_parameter.p01_graphics_acceleration.value
  enable_gpu                 = local.graphics_acceleration == "gpu"
  enable_dri                 = local.graphics_acceleration == "gpu"
  storage_mode               = data.coder_parameter.storage_mode.value
  persist_home_storage       = local.storage_mode == "home"
  persist_projects_storage   = local.storage_mode == "projects_only"
  host_mount_path            = ""
  host_mount_uid             = "1000"
  workspace_storage_root     = trimspace(var.users_storage)
  workspace_storage_home     = local.workspace_storage_root != "" ? "${local.workspace_storage_root}/${local.username}/${lower(data.coder_workspace.me.name)}" : ""
  workspace_storage_projects = local.workspace_storage_root != "" ? "${local.workspace_storage_root}/${local.username}/${lower(data.coder_workspace.me.name)}/Projects" : ""
  home_mount_host_path       = local.persist_home_storage && local.workspace_storage_root != "" ? local.workspace_storage_home : ""
  projects_mount_host_path   = local.persist_projects_storage && local.workspace_storage_root != "" ? local.workspace_storage_projects : ""
  wallpaper_path             = local.workspace_storage_root != "" ? "${local.workspace_storage_root}/_provisioning/desktop/wallpapers" : ""
  ocabra_endpoint_base_url   = trimspace(var.ocabra_endpoint_base_url)
  ocabra_key                 = trimspace(var.ocabra_key)
  home_volume_resolved       = "coder-${data.coder_workspace.me.id}-home"
  docker_data_volume_name    = "coder-${data.coder_workspace.me.id}-docker-data"
  default_repo_path          = "/home/coder/Projects"
  openai_base_url            = ""
  ocabra_key_mode            = data.coder_parameter.ocabra_key_mode.value
  ocabra_key_value           = trimspace(try(data.coder_parameter.ocabra_key_value[0].value, ""))
  openai_api_key             = local.ocabra_key_mode == "manual" ? local.ocabra_key_value : ""
  auto_provision_ocabra_key  = local.ocabra_key_mode == "auto"
  opencode_default_model     = trimspace(data.coder_parameter.opencode_default_model.value)
  enable_opencode_free_models = data.coder_parameter.enable_opencode_free_models.value
  ollama_api_key             = trimspace(data.coder_parameter.ollama_api_key.value)
  nvidia_api_key             = trimspace(data.coder_parameter.nvidia_api_key.value)
  kwallet_empty_password     = data.coder_parameter.kwallet_empty_password.value
  install_claude             = false
  continue_default_config    = file("${path.module}/continue-config.yaml")
  llm_model_sync_script      = file("${path.module}/sync_llm_models.py")
}

provider "docker" {
  host = var.docker_socket != "" ? var.docker_socket : null
}

data "coder_provisioner" "me" {}
data "coder_workspace" "me" {}
data "coder_workspace_owner" "me" {}

resource "coder_agent" "main" {
  arch = data.coder_provisioner.me.arch
  os   = "linux"

  startup_script = <<-EOT
    set -e

    # Levantar dbus (necesario para apps Electron)
    if ! pgrep -x dbus-daemon >/dev/null 2>&1; then
      sudo mkdir -p /run/dbus
      sudo dbus-daemon --system --fork || true
    fi

    # Configurar PulseAudio para soporte de audio en KasmVNC
    sudo usermod -aG audio "$USER" || true
    mkdir -p ~/.config/pulse
    if [ ! -f ~/.config/pulse/client.conf ]; then
      cat > ~/.config/pulse/client.conf <<'PULSECFG'
autospawn = yes
daemon-binary = /usr/bin/pulseaudio
enable-shm = false
PULSECFG
    fi
    # Iniciar PulseAudio si no está corriendo
    if ! pgrep -u "$USER" pulseaudio >/dev/null 2>&1; then
      pulseaudio --start --exit-idle-time=-1 || true
    fi
    # Cargar null-sink virtual para que KasmVNC pueda capturar audio
    # (en contenedores Docker no hay hardware de audio; el null-sink actua como sink por defecto)
    for _pa_try in 1 2 3; do
      if pactl load-module module-null-sink sink_name=vcable sink_properties=device.description="VirtualCable" 2>/dev/null; then
        pactl set-default-sink vcable 2>/dev/null || true
        break
      fi
      sleep 1
    done
    unset _pa_try

    # Configurar Claude Desktop cowork VM para usar HostBackend en Docker
    # COWORK_VM_BACKEND=host evita que Claude Desktop use bwrap (que falla en contenedores)
    # El contenedor Docker ya provee el aislamiento necesario
    COWORK_TAG="# managed-by-developer-template: cowork-vm-backend"
    for cowork_file in "$HOME/.xsessionrc" "$HOME/.profile"; do
      if ! grep -qF "$COWORK_TAG" "$cowork_file" 2>/dev/null; then
        printf '%s\nexport COWORK_VM_BACKEND=host\n' "$COWORK_TAG" >> "$cowork_file"
      fi
    done
    mkdir -p "$HOME/.config/environment.d"
    cat > "$HOME/.config/environment.d/claude-cowork.conf" <<EOF
$${COWORK_TAG}
COWORK_VM_BACKEND=host
EOF
    # Wallet vacío solo si se activa 85_kwallet_empty_password.
    if [ "${local.kwallet_empty_password}" = "true" ]; then
      # KWallet sin contraseña para Claude Desktop y Unity Hub. En un escritorio
      # remoto no se puede responder el dialogo de creacion de wallet: si no hay
      # wallet abierto, Electron cae a texto plano y keytar/Unity falla con
      # "no puede acceder al almacen de credenciales del sistema". Estos archivos
      # se generaron con libkwalletbackend5 (blowfish, clave vacia); mismo
      # compromiso de seguridad que --password-store=basic.
      KWALLET_DIR="$HOME/.local/share/kwalletd"
      if [ ! -f "$KWALLET_DIR/kdewallet.kwl" ]; then
        mkdir -p "$KWALLET_DIR"
        printf '%s' 'S1dBTExFVAoNAA0KAAEDAgAAAAFpU07TTGIXxDWM8Y1N8H9TAAAAAnjaYucgIYT4nkmnDZ1g2z8IH8voY4dSWAyLcDjMBG5tnI2yOEV1cYeOlB+AgcZLqbeEtMlV4T8xtDzdqwy8wLnC0/jU0hc1BNDimIhiEq0JJyGc2QLiU96VAl/u3nkGpdWaCpOAxlqb/jHhGpVYmVnCS1Lvphkz39S4gwKi9R6WG68F36DjB7Eqf1UXLzV2dfLxUgYEqy5jQaKZpwKicwYpxW0sIgkGTz4pRJ7fkjegdd6dO9XugHx944jYdyJZxyyjQoi+jOqFYBPDKQRuoviINMw2MHpE3eVL6FYO9P1CxUvwGTWGQmgScf3CEuCz3PY1HaSEeeOTtm5Kp8ZUvb+6ksvxzlQLiRhbbVpfTn1eyNsHLagcYAl3e7ccvPtXvGMR65YoLLd9CNL7Enu+46z27bPHSGgF9w==' | base64 -d > "$KWALLET_DIR/kdewallet.kwl"
        printf '%s' 'Vuo3sYHDJJnffS7E2AnFjMods9ilfea4aC4Ly3jkP1Y3F76c955ijmoRRtYCHdIwINLgvxyQ9Cg=' | base64 -d > "$KWALLET_DIR/kdewallet.salt"
        chmod 0600 "$KWALLET_DIR/kdewallet.kwl" "$KWALLET_DIR/kdewallet.salt"
      fi
    fi

    # El bus de sesion no pasa DISPLAY a los servicios activados por D-Bus.
    # El helper busca la sesion Selkies para mostrar los dialogos de KWallet y
    # solo cae a offscreen si no hay GUI: asi un wallet con contraseña puede
    # pedirla al usuario y gnome-keyring no roba Secret Service.
    KWALLET_HELPER="/usr/local/bin/kwalletd5-offscreen"
    if [ ! -x "$KWALLET_HELPER" ]; then
      sudo tee "$KWALLET_HELPER" >/dev/null <<'KWHELPER'
#!/bin/sh
# Activar kwalletd5 desde D-Bus. El bus de sesion no pasa DISPLAY, asi que
# buscamos la sesion Selkies viva para poder mostrar los dialogos de KWallet.
# Si no hay GUI, caemos a offscreen para que el servicio no muera al arrancar.
if [ -z "$${DISPLAY:-}" ]; then
  for _xauth in /tmp/selkies-session-*/Xauthority; do
    [ -r "$_xauth" ] || continue
    _dir=$${_xauth%/Xauthority}
    if command -v xset >/dev/null 2>&1 && ! DISPLAY=:0 XAUTHORITY="$_xauth" xset q >/dev/null 2>&1; then
      continue
    fi
    DISPLAY=:0
    XAUTHORITY="$_xauth"
    XDG_RUNTIME_DIR="$_dir"
    export DISPLAY XAUTHORITY XDG_RUNTIME_DIR
    break
  done
  unset _dir _xauth
fi
if [ -z "$${DISPLAY:-}" ]; then
  export QT_QPA_PLATFORM=offscreen
fi
exec /usr/bin/kwalletd5 "$@"
KWHELPER
      sudo chmod 0755 "$KWALLET_HELPER"
    fi
    for _kwallet_svc in /usr/share/dbus-1/services/org.freedesktop.secrets.service /usr/share/dbus-1/services/org.kde.kwalletd5.service; do
      if [ -f "$_kwallet_svc" ] && ! grep -qF "$KWALLET_HELPER" "$_kwallet_svc"; then
        sudo sed -i "s|^Exec=.*|Exec=$KWALLET_HELPER|" "$_kwallet_svc"
      fi
    done
    unset _kwallet_svc

    CLAUDE_WRAP_TAG="# managed-by-developer-template: claude-desktop-wrapper"
    # claude-desktop: /usr/bin/claude-desktop es un symlink al binario Electron en
    # /usr/lib. Escribir el wrapper con 'tee' sobre el symlink machacaria el binario
    # real (RPATH=$ORIGIN), dejando un self-exec en bucle. Por eso: (1) solo actuar si
    # el binario real esta intacto, (2) borrar el symlink antes de escribir, (3) crear
    # un fichero regular que ejecuta el binario real con flags de render por software
    # (KasmVNC no tiene GPU).
    if [ -x /usr/lib/claude-desktop/claude-desktop ] && [ "$(stat -c%s /usr/lib/claude-desktop/claude-desktop 2>/dev/null || echo 0)" -gt 1000000 ]; then
      sudo rm -f /usr/bin/claude-desktop /usr/bin/claude-desktop.real
      sudo tee /usr/bin/claude-desktop >/dev/null <<'CLAUDEWRAP'
#!/bin/sh
exec env ELECTRON_DISABLE_SANDBOX=1 ELECTRON_OZONE_PLATFORM_HINT=auto COWORK_VM_BACKEND=host \
  /usr/lib/claude-desktop/claude-desktop \
  --no-sandbox --disable-gpu-sandbox --use-gl=angle --use-angle=swiftshader \
  --enable-unsafe-swiftshader --ignore-gpu-blocklist --disable-dev-shm-usage --password-store=gnome-libsecret "$@"
CLAUDEWRAP
      sudo chmod 0755 /usr/bin/claude-desktop
    fi

    # Asegurar /home/coder como HOME efectivo incluso si se ejecuta como root
    sudo mkdir -p /home/coder
    sudo chown "$USER:$USER" /home/coder || true

    if [ "${tostring(local.enable_dri)}" = "true" ]; then
      # Alinear grupos para /dev/dri (rendering GPU) sin tocar permisos del host
      for dev in /dev/dri/renderD128 /dev/dri/card0; do
        if [ -e "$dev" ]; then
          dev_gid=$(stat -c '%g' "$dev" 2>/dev/null || echo "")
          if [ -n "$dev_gid" ]; then
            dev_group=$(getent group "$dev_gid" | cut -d: -f1)
            if [ -z "$dev_group" ]; then
              dev_group="hostgpu_$dev_gid"
              if ! getent group "$dev_group" >/dev/null; then
                sudo groupadd -g "$dev_gid" "$dev_group" || true
              fi
            fi
            sudo usermod -aG "$dev_group" "$USER" || true
          fi
          if command -v setfacl >/dev/null 2>&1; then
            sudo setfacl -m "u:$USER:rw" "$dev" 2>/dev/null || true
          fi
        fi
      done

    fi

    # Revertir config gestionada de hw3d/zink en workspaces existentes (de
    # cuando este template usaba KasmVNC; con Selkies no se usa ninguna de
    # las dos).
    KASM_USER_CFG="$HOME/.vnc/kasmvnc.yaml"
    KASM_MANAGED_TAG="# managed-by-developer-template: kasmvnc-hw3d"
    if [ -f "$KASM_USER_CFG" ] && grep -qF "$KASM_MANAGED_TAG" "$KASM_USER_CFG"; then
      rm -f "$KASM_USER_CFG"
    fi
    python3 - <<'PY'
import os

path = os.path.expanduser("~/.xsessionrc")
tag = "# managed-by-developer-template: zink-nvidia"
try:
    with open(path, encoding="utf-8") as f:
        lines = f.readlines()
except FileNotFoundError:
    lines = []

if lines:
    cleaned = []
    skip = 0
    for line in lines:
        if skip:
            skip -= 1
            continue
        if line.rstrip("\n") == tag:
            skip = 2
            continue
        cleaned.append(line)
    if cleaned != lines:
        with open(path, "w", encoding="utf-8") as f:
            f.writelines(cleaned)
PY

    # Asegurar permisos de pipx para el usuario actual
    sudo mkdir -p /opt/pipx /opt/pipx/bin
    sudo chown -R "$USER:$USER" /opt/pipx || true

    # Configurar PATH para .local/bin (siempre útil)
    mkdir -p /home/coder/.local/bin
    if [ ! -f /home/coder/.profile ]; then
      echo '# ~/.profile: executed by the command interpreter for login shells.' > /home/coder/.profile
      echo 'if [ -n "$BASH_VERSION" ]; then' >> /home/coder/.profile
      echo '    if [ -f "$HOME/.bashrc" ]; then' >> /home/coder/.profile
      echo '        . "$HOME/.bashrc"' >> /home/coder/.profile
      echo '    fi' >> /home/coder/.profile
      echo 'fi' >> /home/coder/.profile
    fi

    # Solo configurar OpenCode si NO se está usando Claude Code
    if [ "${tostring(local.install_claude)}" = "false" ]; then
      # Symlink de opencode cuando se instale bajo /root
      if [ -d /root/.opencode ] && [ ! -e /home/coder/.opencode ]; then
        sudo ln -s /root/.opencode /home/coder/.opencode || true
      fi
      # Añadir OpenCode CLI al PATH
      if ! grep -q "/.opencode/bin" /home/coder/.profile 2>/dev/null; then
        echo 'export PATH="$HOME/.opencode/bin:$HOME/.local/bin:$PATH"' >> /home/coder/.profile
      fi
    else
      # Si usamos Claude Code, solo añadir .local/bin al PATH
      if ! grep -q "/.local/bin" /home/coder/.profile 2>/dev/null; then
        echo 'export PATH="$HOME/.local/bin:$PATH"' >> /home/coder/.profile
      fi
    fi

    # Alinear binarios instalados como root (ej. jupyter)
    sudo mkdir -p /home/coder/.local/bin
    # Fuerza enlace al path de pipx aunque aún no exista; se arregla cuando pipx instale jupyterlab
    sudo ln -sf /opt/pipx/bin/jupyter-lab /home/coder/.local/bin/jupyter-lab || true
    for path in /root/.local/bin/jupyter-lab /usr/local/bin/jupyter-lab; do
      if [ -x "$path" ]; then
        sudo ln -sf "$path" /home/coder/.local/bin/jupyter-lab || true
      fi
    done
    sudo chown -R "$USER:$USER" /home/coder/.local || true

    mkdir -p ~/Projects
    if [ -n "$${DEFAULT_REPO_PATH:-}" ]; then
      mkdir -p "$DEFAULT_REPO_PATH"
    fi
    python3 - <<'PY'
import json
import os

paths = [
    os.path.expanduser("~/Projects/.vscode/settings.json"),
    os.path.expanduser("~/.vscode-server/data/Machine/settings.json"),
]
for path in paths:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    data = {}
    if os.path.exists(path):
        try:
            with open(path) as f:
                data = json.load(f)
        except Exception:
            data = {}
    data["terminal.integrated.cwd"] = "/home/coder/Projects"
    with open(path, "w") as f:
        json.dump(data, f, indent=2)
PY
    mkdir -p "$HOME/.codex"
    touch "$HOME/.codex/config.toml"
    codex_config="$HOME/.codex/config.toml"
    codex_config_previous="$HOME/.codex/config.toml.template-prev"
    cp -p "$codex_config" "$codex_config_previous" 2>/dev/null || true

    # Reparar el residuo exacto dejado por la migracion antigua de chrome-devtools:
    # un array ["-lc", "...chrome-devtools-mcp..."] sin clave ni cabecera TOML.
    python3 - "$codex_config" <<'PY' || echo "WARN: fallo la reparacion preventiva de config.toml; se conserva el archivo anterior" >&2
import os
import stat
import sys
import tempfile
import tomllib

path = sys.argv[1]
with open(path, encoding="utf-8") as f:
    content = f.read()
lines = content.splitlines()
out = []
i = 0
repaired = False
while i < len(lines):
    if lines[i].strip() == "[":
        j = i + 1
        while j < len(lines) and lines[j].strip() != "]":
            j += 1
        if j < len(lines):
            fragment = "\n".join(lines[i:j + 1])
            if '"-lc"' in fragment and "chrome-devtools-mcp" in fragment:
                end = j + 1
                if end < len(lines) and lines[end].strip() in ("enabled = true", "enabled = false"):
                    end += 1
                if end < len(lines) and not lines[end].strip():
                    end += 1
                repaired = True
                i = end
                continue
    out.append(lines[i])
    i += 1

if repaired:
    candidate = "\n".join(out).rstrip("\n")
    candidate = (candidate + "\n") if candidate else ""
    try:
        tomllib.loads(candidate)
    except tomllib.TOMLDecodeError as exc:
        print(f"WARN: no se pudo reparar config.toml de Codex de forma segura: {exc}", file=sys.stderr)
    else:
        mode = stat.S_IMODE(os.stat(path).st_mode)
        fd, tmp = tempfile.mkstemp(prefix=".config.toml.", dir=os.path.dirname(path), text=True)
        try:
            with os.fdopen(fd, "w", encoding="utf-8") as f:
                f.write(candidate)
            os.chmod(tmp, mode)
            os.replace(tmp, path)
            print("Reparado config.toml de Codex dañado por la migracion antigua")
        finally:
            if os.path.exists(tmp):
                os.unlink(tmp)
PY

    if python3 -c 'import sys,tomllib; tomllib.load(open(sys.argv[1], "rb"))' "$codex_config" 2>/dev/null; then
    # Migrar config antigua de chrome-devtools (formato bash -lc) si existe
    python3 - <<'PY'
import os
path = os.path.expanduser("~/.codex/config.toml")
try:
    with open(path, encoding="utf-8") as f:
        content = f.read()
except FileNotFoundError:
    content = ""
if "[mcp_servers.chrome-devtools]" in content and '"bash"' in content:
    lines = content.splitlines()
    cleaned = []
    i = 0
    removed = False
    while i < len(lines):
        if lines[i].strip() == "[mcp_servers.chrome-devtools]":
            j = i + 1
            block = [lines[i]]
            while j < len(lines) and not lines[j].lstrip().startswith("["):
                block.append(lines[j])
                j += 1
            if '"bash"' in "\n".join(block):
                removed = True
                i = j
                continue
        cleaned.append(lines[i])
        i += 1
    if removed:
        content = "\n".join(cleaned).rstrip("\n")
        with open(path, "w", encoding="utf-8") as f:
            f.write((content + "\n") if content else "")
PY
    if ! grep -q '^\[mcp_servers\.chrome-devtools\]' "$HOME/.codex/config.toml" 2>/dev/null; then
      cat >> "$HOME/.codex/config.toml" <<'CODEXCFG'

[mcp_servers.chrome-devtools]
command = "npx"
args = [
  "-y",
  "chrome-devtools-mcp@latest",
  "--chrome-arg=--use-gl=angle",
  "--chrome-arg=--use-angle=swiftshader",
  "--chrome-arg=--enable-unsafe-swiftshader",
  "--chrome-arg=--no-sandbox",
  "--chrome-arg=--disable-gpu-sandbox",
  "--chrome-arg=--disable-setuid-sandbox",
  "--chrome-arg=--disable-dev-shm-usage",
]
env = { DISPLAY=":1", XAUTHORITY="/home/coder/.Xauthority" }
enabled = true
CODEXCFG
    fi
    # MCP docker retirado: si quedó de una versión anterior, se elimina del config.toml
    if grep -q '^\[mcp_servers\.docker\]' "$HOME/.codex/config.toml" 2>/dev/null; then
      python3 - <<'PY'
import os
path = os.path.expanduser("~/.codex/config.toml")
try:
    with open(path, encoding="utf-8") as f:
        lines = f.read().splitlines()
except FileNotFoundError:
    lines = []
out, i, removed = [], 0, False
while i < len(lines):
    if lines[i].strip() == "[mcp_servers.docker]":
        i += 1
        while i < len(lines) and not lines[i].lstrip().startswith("["):
            i += 1
        removed = True
        continue
    out.append(lines[i]); i += 1
if removed:
    content = "\n".join(out).rstrip("\n")
    with open(path, "w", encoding="utf-8") as f:
        f.write((content + "\n") if content else "")
PY
    fi
    else
      echo "WARN: $codex_config contiene TOML invalido; se omiten cambios automaticos de MCP" >&2
    fi

    # Nunca dejar un config.toml peor que el que habia al iniciar el script.
    if ! python3 -c 'import sys,tomllib; tomllib.load(open(sys.argv[1], "rb"))' "$codex_config" 2>/dev/null; then
      cp -p "$codex_config_previous" "$codex_config" 2>/dev/null || true
      echo "WARN: cambios de MCP revertidos porque config.toml no supero la validacion TOML" >&2
    fi
    mkdir -p ~/.opencode ~/.config/opencode
    if [ ! -f ~/.config/opencode/opencode.json ]; then
      if [ -f ~/.opencode/opencode.json ]; then
        cp ~/.opencode/opencode.json ~/.config/opencode/opencode.json
      else
        cat > ~/.config/opencode/opencode.json <<'JSONCFG'
{}
JSONCFG
      fi
    fi
    ln -sf ~/.config/opencode/opencode.json ~/.opencode/opencode.json || true
    ln -sf ~/.config/opencode/opencode.json ~/.opencode/config.json || true

    # chunkTimeout=false + timeout largo: evita que OpenCode corte respuestas
    # largas de los modelos locales/lentos. No pisa si el usuario ya lo cambió.
    python3 - <<'PY'
import json, os
path = os.path.expanduser("~/.config/opencode/opencode.json")
data = {}
if os.path.exists(path):
    try:
        with open(path) as f:
            data = json.load(f)
    except Exception:
        data = {}
settings = data.setdefault("settings", {})
settings.setdefault("chunkTimeout", False)
settings.setdefault("timeout", 2100000)
with open(path, "w") as f:
    json.dump(data, f, indent=2)
PY

    # Inicializar /etc/skel la primera vez
    if [ ! -f ~/.init_done ]; then
      cp -rT /etc/skel ~ || true
      touch ~/.init_done
    fi

    # Refrescar accesos directos en el escritorio (si faltan)
    mkdir -p ~/Desktop
    if [ -f /usr/share/applications/ai.opencode.desktop.desktop ]; then
      ln -sfn /usr/share/applications/ai.opencode.desktop.desktop "$HOME/Desktop/OpenCode.desktop"
    fi
    for f in com.microsoft.VSCode.desktop github-desktop.desktop com.anthropic.Claude.desktop OpenCode.desktop firefox.desktop google-chrome.desktop geany.desktop appimagepool.desktop; do
      src="/usr/share/applications/$f"
      if [ -f "$src" ] && [ ! -e "$HOME/Desktop/$f" ]; then
        ln -sf "$src" "$HOME/Desktop/$f"
      fi
    done
    chmod +x ~/Desktop/*.desktop 2>/dev/null || true
    # Guia en el escritorio: modelos disponibles y como activar los de login.
    cat > "$HOME/Desktop/MODELOS-IA.md" <<'IAREADME'
# Modelos de IA en este workspace

## Listos sin login

- Ocabra se consulta en cada arranque. Solo aparecen modelos que el
  endpoint confirma como disponibles.
- OpenCode Zen (modelos gratuitos de OpenCode, ej. GLM-5.3-Flash) se puede
  desactivar con el parametro "[AI externa] Modelos gratuitos de OpenCode (Zen)".
- Si rellenas tu propia API key de Ollama Cloud o NVIDIA (build.nvidia.com)
  en los parametros "[AI externa]", aparecen tambien aqui con su catalogo vivo.

## Proveedores con login

Ejecuta:

    opencode auth login

OpenAI, Google y otros proveedores usan el catálogo actual de OpenCode/models.dev
y sus variantes de razonamiento. La plantilla no duplica esos modelos, así que
las altas y retiradas no requieren volver a publicar el workspace.

Antigravity sí está disponible en el escritorio (botón en la barra de apps de
Coder) junto a OpenCode.

Usa `/models` dentro de OpenCode para consultar el catálogo vivo y seleccionar
un modelo. La configuración existente del usuario se fusiona y no se reemplaza.
IAREADME

    # Entorno virtual de Python listo para usar
    mkdir -p "$HOME/.venvs"
    if [ ! -d "$HOME/.venvs/base" ]; then
      python3 -m venv "$HOME/.venvs/base" || true
      "$HOME/.venvs/base/bin/pip" install --upgrade pip setuptools wheel || true
    fi
    if ! grep -q "source \\$HOME/.venvs/base/bin/activate" "$HOME/.bashrc" 2>/dev/null; then
      echo 'if [ -f "$HOME/.venvs/base/bin/activate" ]; then source "$HOME/.venvs/base/bin/activate"; fi' >> "$HOME/.bashrc"
    fi

    # Autoprovisionar clave OpenCode Ocabra si está habilitado
    auto_flag="$${AUTO_PROVISION_OCABRA_API_KEY:-true}"
    if [ -z "$${OPENCODE_PROVIDER_URL:-}" ] && [ -n "$${OCABRA_ENDPOINT_BASE_URL:-}" ]; then
      OCABRA_OPENAI_BASE_URL="$${OCABRA_ENDPOINT_BASE_URL%/}"
      case "$OCABRA_OPENAI_BASE_URL" in */v1) ;; *) OCABRA_OPENAI_BASE_URL="$OCABRA_OPENAI_BASE_URL/v1" ;; esac
      OPENCODE_PROVIDER_URL="$OCABRA_OPENAI_BASE_URL"
      export OPENCODE_PROVIDER_URL
    fi
    if printf '%s' "$auto_flag" | grep -Eq '^(1|true|TRUE|yes|on)$'; then
      OCABRA_BASE_URL="$${OCABRA_BASE_URL:-$OPENCODE_PROVIDER_URL}"
      export OCABRA_BASE_URL
      payload=""
      if [ -z "$${OPENCODE_API_KEY:-}" ]; then
        KEY_ENDPOINT="$${OCABRA_ENDPOINT_BASE_URL%/}/ocabra/auth/keys"
        if [ -z "$${OCABRA_KEY:-}" ] || [ -z "$${OCABRA_ENDPOINT_BASE_URL:-}" ]; then
          echo "OCABRA_KEY no configurado; omitiendo autoprovision de key" >&2
        else
          workspace_slug="$(printf '%s' "$${CODER_WORKSPACE_NAME:-workspace}" | tr -cs '[:alnum:]._-' '-')"; email_slug="$(printf '%s' "$${CODER_USER_EMAIL:-unknown}" | tr -cs '[:alnum:]._-' '-')"; alias="coder-$${workspace_slug}-$${email_slug}-$(tr -dc 0-9 </dev/urandom 2>/dev/null | head -c 8 | sed 's/^$/00000000/')"
        payload=$(printf '{"name":"%s","expires_in_days":30}' "$alias")
        resp=$(curl -fsSL -X POST "$KEY_ENDPOINT" -H "Authorization: Bearer $${OCABRA_KEY:-}" -H "Content-Type: application/json" -d "$payload" 2>/dev/null || true)
        key=$(printf '%s' "$resp" | python3 -c 'import sys,json;x=json.load(sys.stdin);d=x if isinstance(x,dict) else {};dd=d.get("data") if isinstance(d.get("data"),dict) else {};print(d.get("key") or d.get("api_key") or d.get("apiKey") or dd.get("key") or dd.get("api_key") or dd.get("apiKey") or "")' 2>/dev/null || true)
        if [ -n "$key" ]; then
          OPENCODE_API_KEY="$key"
          export OPENCODE_API_KEY
          OCABRA_API_KEY="$key"
          export OCABRA_API_KEY
          mkdir -p /home/coder/.opencode
          printf "%s" "$key" > /home/coder/.opencode/.latest_ocabra_key || true
          printf "%s" "$payload" > /home/coder/.opencode/.latest_ocabra_request || true
        fi
      fi
      if [ -n "$${OPENCODE_API_KEY:-}" ]; then
        export OPENCODE_API_KEY
        OCABRA_API_KEY="$${OCABRA_API_KEY:-$OPENCODE_API_KEY}"
        export OCABRA_API_KEY
        mkdir -p /home/coder/.opencode
        if [ -n "$payload" ] && [ -n "$${OPENCODE_API_KEY:-}" ]; then
          printf "%s" "$${OPENCODE_API_KEY:-}" > /home/coder/.opencode/.latest_ocabra_key || true
          printf "%s" "$payload" > /home/coder/.opencode/.latest_ocabra_request || true
        fi
        fi
      fi
    fi

    # Propagar variables a nuevas shells interactivas
    if [ -n "$${OPENCODE_PROVIDER_URL:-}" ]; then
      OCABRA_BASE_URL="$${OCABRA_BASE_URL:-$OPENCODE_PROVIDER_URL}"
      export OCABRA_BASE_URL
      if ! grep -q "OCABRA_BASE_URL=" ~/.bashrc 2>/dev/null; then
        echo "export OCABRA_BASE_URL=\"$OCABRA_BASE_URL\"" >> ~/.bashrc
      fi
      if ! grep -q "OPENCODE_PROVIDER_URL=" ~/.bashrc 2>/dev/null; then
        echo "export OPENCODE_PROVIDER_URL=\"$OPENCODE_PROVIDER_URL\"" >> ~/.bashrc
      fi
    fi
    if [ -n "$${OPENCODE_API_KEY:-}" ]; then
      OCABRA_API_KEY="$${OCABRA_API_KEY:-$OPENCODE_API_KEY}"
      export OCABRA_API_KEY
      if ! grep -q "OCABRA_API_KEY=" ~/.bashrc 2>/dev/null; then
        echo "export OCABRA_API_KEY=\"$OCABRA_API_KEY\"" >> ~/.bashrc
      fi
      if ! grep -q "OPENCODE_API_KEY=" ~/.bashrc 2>/dev/null; then
        echo "export OPENCODE_API_KEY=\"$OPENCODE_API_KEY\"" >> ~/.bashrc
      fi
    fi
    # Instalar OpenCode CLI si Claude está activo (sin módulo)
    if printf '%s' "$${INSTALL_CLAUDE:-false}" | grep -Eq '^(1|true|TRUE|yes|on)$'; then
      if ! command -v opencode >/dev/null 2>&1; then
        echo ">> Installing OpenCode CLI (Claude active, module disabled)..."
        curl -fsSL https://opencode.ai/install | bash || true
      fi
    fi

    # Configuración de Continue solo cuando se autoprovisiona la key OpenAI-compatible
    if printf '%s' "$${AUTO_PROVISION_OCABRA_API_KEY:-false}" | grep -Eq '^(1|true|TRUE|yes|on)$' \
      && [ -n "$${OCABRA_API_KEY:-}" ] && [ -n "$${OCABRA_BASE_URL:-}" ]; then
      if [ ! -f ~/.continue/config.yaml ]; then
        mkdir -p ~/.continue
        cat > ~/.continue/config.yaml <<'CONTINUECFG'
${local.continue_default_config}
CONTINUECFG
        sed -i "s|OCABRA_BASE_PLACEHOLDER|$${OCABRA_BASE_URL}|g" ~/.continue/config.yaml
        sed -i "s|OCABRA_API_KEY_PLACEHOLDER|$${OCABRA_API_KEY}|g" ~/.continue/config.yaml
      fi
    fi

    # Script para regenerar y aplicar nueva key de Ocabra
    sudo tee /usr/local/bin/gen_ocabra_key >/dev/null <<'GENMKS'
#!/usr/bin/env bash
set -euo pipefail
KEY_ENDPOINT="$${OCABRA_ENDPOINT_BASE_URL%/}/ocabra/auth/keys"
PROVIDER="$${OPENCODE_PROVIDER_URL:-$${OCABRA_ENDPOINT_BASE_URL:-}}"
EMAIL="$${CODER_USER_EMAIL:-}"
          workspace_slug="$(printf '%s' "$${CODER_WORKSPACE_NAME:-workspace}" | tr -cs '[:alnum:]._-' '-')"; email_slug="$(printf '%s' "$${CODER_USER_EMAIL:-unknown}" | tr -cs '[:alnum:]._-' '-')"; alias="coder-$${workspace_slug}-$${email_slug}-$(tr -dc 0-9 </dev/urandom 2>/dev/null | head -c 8 | sed 's/^$/00000000/')"
if [ -z "$EMAIL" ]; then
  echo "Falta CODER_USER_EMAIL para solicitar la key" >&2
  exit 1
fi
if [ -z "$${OCABRA_KEY:-}" ] || [ -z "$${OCABRA_ENDPOINT_BASE_URL:-}" ]; then
  echo "Falta OCABRA_KEY para solicitar la key" >&2
  exit 1
fi
payload=$(printf '{"name":"%s","expires_in_days":30}' "$alias")
resp=$(curl -fsSL -X POST "$KEY_ENDPOINT" -H "Authorization: Bearer $${OCABRA_KEY:-}" -H "Content-Type: application/json" -d "$payload")
key=$(printf '%s' "$resp" | python3 -c 'import sys,json;x=json.load(sys.stdin);d=x if isinstance(x,dict) else {};dd=d.get("data") if isinstance(d.get("data"),dict) else {};print(d.get("key") or d.get("api_key") or d.get("apiKey") or dd.get("key") or dd.get("api_key") or dd.get("apiKey") or "")' 2>/dev/null || true)
if [ -z "$key" ]; then
  echo "No se obtuvo key de Ocabra" >&2
  exit 1
fi
export OPENCODE_API_KEY="$key"
export OPENCODE_PROVIDER_URL="$PROVIDER"
export OCABRA_BASE_URL="$PROVIDER"
export OCABRA_API_KEY="$key"
mkdir -p /home/coder/.opencode /home/coder/.config/opencode
printf "%s" "$key" > /home/coder/.opencode/.latest_ocabra_key || true
printf "%s" "$payload" > /home/coder/.opencode/.latest_ocabra_request || true
python3 - <<'PY'
import json,os
path="/home/coder/.config/opencode/opencode.json"
data={}
if os.path.exists(path):
  try:
    with open(path) as f:
      data=json.load(f)
  except Exception:
    data={}
prov_block=data.setdefault("provider",{}).setdefault("ocabra",{})
prov_block.setdefault("npm","@ai-sdk/openai-compatible")
prov_block.setdefault("name","Ocabra")
prov=prov_block.setdefault("options",{})
prov["baseURL"]=os.environ.get("OPENCODE_PROVIDER_URL") or os.environ.get("OCABRA_ENDPOINT_BASE_URL","")
prov["apiKey"]=os.environ.get("OPENCODE_API_KEY","")
os.makedirs(os.path.dirname(path),exist_ok=True)
with open(path,"w") as f:
  json.dump(data,f,indent=2)
PY
if [ -x /home/coder/.local/bin/sync-llm-models ]; then
  /home/coder/.local/bin/sync-llm-models --opencode /home/coder/.config/opencode/opencode.json --continue-config /home/coder/.continue/config.yaml || true
fi
ln -sf /home/coder/.config/opencode/opencode.json /home/coder/.opencode/opencode.json || true
ln -sf /home/coder/.config/opencode/opencode.json /home/coder/.opencode/config.json || true
echo "Nueva key guardada y aplicada"
GENMKS
    sudo chmod +x /usr/local/bin/gen_ocabra_key || true

    # Sincronizar catálogos vivos sin reemplazar la configuración del usuario.
    mkdir -p /home/coder/.local/bin /home/coder/.opencode /home/coder/.config/opencode /home/coder/.continue
    cat > /home/coder/.local/bin/sync-llm-models <<'PY'
${local.llm_model_sync_script}
PY
    chmod 0755 /home/coder/.local/bin/sync-llm-models
    /home/coder/.local/bin/sync-llm-models \
      --opencode /home/coder/.config/opencode/opencode.json \
      --continue-config /home/coder/.continue/config.yaml || \
      echo "WARN: no se pudo sincronizar el catálogo de modelos; se conserva la configuración anterior" >&2
    ln -sf /home/coder/.config/opencode/opencode.json /home/coder/.opencode/opencode.json || true
    ln -sf /home/coder/.config/opencode/opencode.json /home/coder/.opencode/config.json || true
    chown -R "$USER:$USER" /home/coder/.opencode /home/coder/.config/opencode /home/coder/.continue /home/coder/.local/bin || true

    # --------------------------------------------------------------------------------
    # UV: instalador universal para CLIs Python (opcional)
    # --------------------------------------------------------------------------------
    if ! command -v uv >/dev/null 2>&1; then
      echo ">> Installing uv (Python package/CLI installer)..."
      curl -LsSf https://astral.sh/uv/install.sh | sh || true

      # Intentar dejar uv en el PATH del sistema
      if [ -f "/root/.local/bin/uv" ]; then
        sudo ln -sf /root/.local/bin/uv /usr/local/bin/uv || true
      fi
      if [ -f "$HOME/.local/bin/uv" ]; then
        sudo ln -sf "$HOME/.local/bin/uv" /usr/local/bin/uv || true
      fi

      hash -r || true
    fi

    # --------------------------------------------------------------------------------
    # Docker in Docker: preparar cgroup v2 para anidar contenedores con límites
    # --------------------------------------------------------------------------------
    if [ -f /sys/fs/cgroup/cgroup.controllers ]; then
      echo ">> Enabling cgroup v2 delegation for DinD..."
      sudo mkdir -p /sys/fs/cgroup/init
      if [ ! -w /sys/fs/cgroup/init/cgroup.procs ] || [ ! -w /sys/fs/cgroup/cgroup.subtree_control ]; then
        echo ">> cgroup v2 not writable; skipping delegation (likely already handled by host)"
      else
        for _ in $(seq 1 20); do
          sudo xargs -rn1 < /sys/fs/cgroup/cgroup.procs > /sys/fs/cgroup/init/cgroup.procs 2>/dev/null || true
          if sudo sh -c 'sed -e "s/ / +/g" -e "s/^/+/" < /sys/fs/cgroup/cgroup.controllers > /sys/fs/cgroup/cgroup.subtree_control'; then
            break
          fi
          sleep 0.1
        done
      fi
    fi

    # --------------------------------------------------------------------------------
    # Docker in Docker: arrancar dockerd si no está corriendo
    # --------------------------------------------------------------------------------
    docker_ready() {
      sudo docker info >/dev/null 2>&1
    }

    stop_runtime_pid() {
      _pid="$1"
      sudo kill -TERM "$_pid" 2>/dev/null || true
      for _i in $(seq 1 10); do
        [ ! -e "/proc/$_pid" ] && return 0
        sleep 1
      done
      sudo kill -KILL "$_pid" 2>/dev/null || true
    }

    # A host reboot can leave PID files, sockets, or Docker's managed containerd
    # behind in the container writable layer. Give an existing daemon time to
    # recover, then clean only the DinD runtime state and retry once.
    if ! docker_ready; then
      if pgrep -x dockerd >/dev/null 2>&1; then
        echo ">> Waiting for existing dockerd (DinD)..."
        for _i in $(seq 1 30); do
          docker_ready && break
          sleep 1
        done
      fi

      if ! docker_ready; then
        echo ">> Recovering dockerd (DinD)..."
        for _pid in $(pgrep -x dockerd 2>/dev/null || true); do
          stop_runtime_pid "$_pid"
        done
        for _pid in $(pgrep -x containerd 2>/dev/null || true); do
          _args=$(sudo tr '\0' ' ' < "/proc/$_pid/cmdline" 2>/dev/null || true)
          case "$_args" in
            *"/run/docker/containerd/"*|*"/var/run/docker/containerd/"*) stop_runtime_pid "$_pid" ;;
          esac
        done

        sudo rm -f /run/docker.pid /run/docker.sock /run/docker/containerd/containerd.pid /tmp/dockerd.log
        sudo sh -c 'nohup dockerd --host=unix:///var/run/docker.sock --storage-driver=overlay2 >/tmp/dockerd.log 2>&1 &'

        for _i in $(seq 1 60); do
          docker_ready && break
          sleep 1
        done
      fi

      if docker_ready; then
        echo ">> dockerd ready"
      else
        echo ">> ERROR: dockerd failed to start" >&2
        sudo tail -n 50 /tmp/dockerd.log >&2 || true
        exit 1
      fi
    fi
  EOT

  env = {
    GIT_AUTHOR_NAME                = coalesce(data.coder_workspace_owner.me.full_name, data.coder_workspace_owner.me.name)
    GIT_AUTHOR_EMAIL               = data.coder_workspace_owner.me.email
    GIT_COMMITTER_NAME             = coalesce(data.coder_workspace_owner.me.full_name, data.coder_workspace_owner.me.name)
    GIT_COMMITTER_EMAIL            = data.coder_workspace_owner.me.email
    HOME                           = "/home/coder"
    OPENCODE_PROVIDER_URL          = local.openai_base_url
    OPENCODE_API_KEY               = local.openai_api_key
    OCABRA_ENDPOINT_BASE_URL       = local.ocabra_endpoint_base_url
    OCABRA_KEY                     = local.ocabra_key
    OCABRA_BASE_URL                = local.openai_base_url
    OCABRA_API_KEY                 = local.openai_api_key
    AUTO_PROVISION_OCABRA_API_KEY  = tostring(local.auto_provision_ocabra_key)
    OPENCODE_DEFAULT_MODEL         = local.opencode_default_model
    ENABLE_OPENCODE_FREE_MODELS    = tostring(local.enable_opencode_free_models)
    OLLAMA_API_KEY                 = local.ollama_api_key
    NVIDIA_API_KEY                 = local.nvidia_api_key
    CODER_USER_EMAIL               = data.coder_workspace_owner.me.email
    CODER_WORKSPACE_NAME           = data.coder_workspace.me.name
    INSTALL_CLAUDE                 = tostring(local.install_claude)
    AGENTAPI_CHAT_BASE_PATH        = "/@${data.coder_workspace_owner.me.name}/${data.coder_workspace.me.id}/apps/opencode/chat"
    DEFAULT_REPO_PATH              = local.default_repo_path
  }

  metadata {
    display_name = "CPU Usage"
    key          = "0_cpu_usage"
    script       = "coder stat cpu"
    interval     = 10
    timeout      = 1
  }

  metadata {
    display_name = "RAM Usage"
    key          = "1_ram_usage"
    script       = "coder stat mem"
    interval     = 10
    timeout      = 1
  }

  metadata {
    display_name = "Home Disk"
    key          = "3_home_disk"
    script       = "coder stat disk --path $${HOME}"
    interval     = 60
    timeout      = 1
  }

  metadata {
    display_name = "CPU Usage (Host)"
    key          = "4_cpu_usage_host"
    script       = "coder stat cpu --host"
    interval     = 10
    timeout      = 1
  }

  metadata {
    display_name = "Memory Usage (Host)"
    key          = "5_mem_usage_host"
    script       = "coder stat mem --host"
    interval     = 10
    timeout      = 1
  }

  metadata {
    display_name = "Load Average (Host)"
    key          = "6_load_host"
    script       = <<EOT
      echo "`cat /proc/loadavg | awk '{ print $1 }'` `nproc`" | \
      awk '{ printf "%0.2f", $1/$2 }'
    EOT
    interval     = 60
    timeout      = 1
  }

  metadata {
    display_name = "Swap Usage (Host)"
    key          = "7_swap_host"
    script       = <<EOT
      free -b | awk '/^Swap/ { printf("%.1f/%.1f", $3/1024/1024/1024, $2/1024/1024/1024) }'
    EOT
    interval     = 10
    timeout      = 1
  }
}

# ---------------------------------------------------------------
# MÓDULOS DE CODER
# ---------------------------------------------------------------

# Aplica el fondo de escritorio compartido si el montaje de solo lectura
# _provisioning/desktop/wallpapers esta disponible; conserva el fondo si el
# usuario lo ha cambiado despues.
resource "coder_script" "setup_wallpaper" {
  agent_id           = coder_agent.main.id
  display_name       = "Fondo de escritorio MakeSpace"
  icon               = "/icon/desktop.svg"
  run_on_start       = true
  start_blocks_login = false
  timeout            = 120
  script             = <<-EOT
    #!/usr/bin/env bash
    set -u

    wallpaper_source="/opt/makespace-provisioning/wallpapers/developer.png"
    if [ ! -r "$wallpaper_source" ]; then
      echo ">> Fondo privado de Developer no disponible; se omite."
      exit 0
    fi

    wallpaper_dir="$HOME/.local/share/wallpapers/MakeSpace"
    wallpaper="$wallpaper_dir/developer.png"
    helper="$HOME/.local/bin/makespace-apply-wallpaper"
    autostart="$HOME/.config/autostart/makespace-wallpaper.desktop"

    install -d -m 0700 "$wallpaper_dir" "$HOME/.local/bin" "$HOME/.config/autostart"
    install -m 0644 "$wallpaper_source" "$wallpaper"

    cat > "$helper" <<'EOF'
#!/usr/bin/env bash
set -u

wallpaper="$HOME/.local/share/wallpapers/MakeSpace/developer.png"
marker_dir="$HOME/.local/state/makespace"
marker="$marker_dir/wallpaper-developer.sha256"

[ -r "$wallpaper" ] || exit 0
expected="$(sha256sum "$wallpaper" | awk '{print $1}')"
[ "$(cat "$marker" 2>/dev/null || true)" != "$expected" ] || exit 0

for _attempt in $(seq 1 30); do
  # plasma-apply-wallpaperimage necesita DBUS_SESSION_BUS_ADDRESS/DISPLAY de
  # la sesion real de Plasma -- el coder_script corre desligado de esa sesion
  # y sin esto falla en silencio ("Not connected to D-Bus server"), aunque el
  # comando exista. Se descubren leyendo el entorno de un proceso de la
  # sesion ya viva (mismo patron que antes se usaba para mate-session).
  session_pid="$(pgrep -u "$(id -u)" -x plasmashell | head -1)"
  if [ -n "$session_pid" ] && [ -r "/proc/$session_pid/environ" ]; then
    unset DBUS_SESSION_BUS_ADDRESS DISPLAY
    while IFS= read -r envline; do
      case "$envline" in
        DBUS_SESSION_BUS_ADDRESS=*|DISPLAY=*) export "$envline" ;;
      esac
    done < <(tr '\0' '\n' < "/proc/$session_pid/environ")
    if [ -n "$${DBUS_SESSION_BUS_ADDRESS:-}" ] && command -v plasma-apply-wallpaperimage >/dev/null 2>&1 && \
       plasma-apply-wallpaperimage "$wallpaper" >/dev/null 2>&1; then
      install -d -m 0700 "$marker_dir"
      printf '%s\n' "$expected" > "$marker"
      exit 0
    fi
  fi
  sleep 2
done

exit 0
EOF
    chmod 0700 "$helper"

    cat > "$autostart" <<EOF
[Desktop Entry]
Type=Application
Name=MakeSpace Wallpaper
Exec=$helper
Terminal=false
OnlyShowIn=KDE;
X-KDE-autostart-after=panel
EOF
    chmod 0600 "$autostart"

    # Si Plasma ya esta levantado, aplica el fondo ahora. El autostart cubre
    # los casos en los que el escritorio se abre despues del script de Coder.
    nohup "$helper" >/dev/null 2>&1 &
    echo ">> Fondo de escritorio MakeSpace preparado."
  EOT
}

# Mantenimiento del Docker interno. El cron solo corre con el workspace
# encendido; run_on_start y el marcador persistente recuperan ejecuciones
# semanales que se hayan perdido mientras estaba apagado.
resource "coder_script" "docker_auto_prune" {
  count              = data.coder_parameter.p03_docker_auto_prune.value ? 1 : 0
  agent_id           = coder_agent.main.id
  display_name       = "Docker auto-prune"
  icon               = "/icon/docker.svg"
  cron               = "0 30 4 * * 0"
  run_on_start       = true
  start_blocks_login = false
  timeout            = 1800
  script             = <<-EOT
    #!/usr/bin/env bash
    set -euo pipefail

    state_dir="$HOME/.local/state/coder-maintenance"
    last_run_file="$state_dir/docker-prune.last"
    lock_file="$state_dir/docker-prune.lock"
    min_interval=$((7 * 24 * 60 * 60))
    now=$(date +%s)
    mkdir -p "$state_dir"

    exec 9>"$lock_file"
    if ! flock -n 9; then
      echo ">> Docker auto-prune: ya hay otra limpieza en curso; se omite."
      exit 0
    fi

    last_run=$(cat "$last_run_file" 2>/dev/null || echo 0)
    case "$last_run" in
      ''|*[!0-9]*) last_run=0 ;;
    esac
    if [ "$last_run" -gt 0 ] && [ "$now" -ge "$last_run" ] && [ $((now - last_run)) -lt "$min_interval" ]; then
      echo ">> Docker auto-prune: la última limpieza fue hace menos de 7 días; se omite."
      exit 0
    fi

    docker_ready=false
    for _ in $(seq 1 120); do
      if sudo docker info >/dev/null 2>&1; then
        docker_ready=true
        break
      fi
      sleep 1
    done
    if [ "$docker_ready" != "true" ]; then
      echo ">> Docker auto-prune: dockerd no está disponible después de 120 segundos." >&2
      exit 1
    fi

    echo ">> Uso de Docker antes de la limpieza:"
    sudo docker system df || true

    if sudo docker buildx version >/dev/null 2>&1; then
      sudo docker buildx prune --all --force --filter "until=168h"
    else
      sudo docker builder prune --all --force --filter "until=168h"
    fi
    sudo docker image prune --all --force --filter "until=720h"

    date +%s > "$last_run_file"
    echo ">> Uso de Docker después de la limpieza:"
    sudo docker system df || true
  EOT
}

# Script de preparación de pipx (debe ejecutarse antes de jupyterlab)
resource "coder_script" "setup_pipx" {
  agent_id           = coder_agent.main.id
  display_name       = "Setup pipx environment"
  icon               = "/icon/folder.svg"
  script             = <<-EOT
    #!/bin/bash
    set -e
    # Asegurar que /opt/pipx existe con permisos correctos
    sudo mkdir -p /opt/pipx /opt/pipx/bin
    sudo chown -R coder:coder /opt/pipx || true
    echo "✓ pipx environment ready"
  EOT
  run_on_start       = true
  start_blocks_login = false
}

# Script para crear venv y kernel por defecto de JupyterLab
resource "coder_script" "setup_jupyter_kernel" {
  agent_id           = coder_agent.main.id
  display_name       = "Setup Jupyter kernel"
  icon               = "/icon/folder.svg"
  script             = <<-EOT
    #!/bin/bash
    set -e

    VENV_DIR="$HOME/.venvs/jupyter"
    KERNEL_NAME="coder-py"
    DISPLAY_NAME="Python (coder)"

    if [ ! -d "$VENV_DIR" ]; then
      python3 -m venv "$VENV_DIR"
    fi

    "$VENV_DIR/bin/python" -m pip install --upgrade pip
    "$VENV_DIR/bin/python" -m pip install --upgrade ipykernel
    "$VENV_DIR/bin/python" -m ipykernel install --user --name "$KERNEL_NAME" --display-name "$DISPLAY_NAME"

    python3 - <<'PY'
from pathlib import Path

config = Path.home() / ".jupyter" / "jupyter_server_config.py"
config.parent.mkdir(parents=True, exist_ok=True)

block = """# >>> coder-managed-kernel
try:
    c
except NameError:
    c = get_config()

c.MappingKernelManager.default_kernel_name = "coder-py"
try:
    c.MultiKernelManager.default_kernel_name = "coder-py"
except Exception:
    pass
# <<< coder-managed-kernel
"""

text = config.read_text() if config.exists() else ""
start = text.find("# >>> coder-managed-kernel")
end = text.find("# <<< coder-managed-kernel")

if start != -1 and end != -1 and end > start:
    end += len("# <<< coder-managed-kernel")
    new = text[:start] + block + text[end:]
else:
    new = text.rstrip()
    if new:
        new += "\n\n"
    new += block + "\n"

config.write_text(new)
PY

    echo "✓ Jupyter kernel '$KERNEL_NAME' ready"
  EOT
  run_on_start       = true
  start_blocks_login = false
}

module "code-server" {
  count    = data.coder_workspace.me.start_count
  source   = "registry.coder.com/coder/code-server/coder"
  version  = "~> 1.1"
  agent_id = coder_agent.main.id
  folder   = "/home/coder/Projects"
  order    = 1
}

module "git-config" {
  count                  = data.coder_workspace.me.start_count
  source                 = "registry.coder.com/coder/git-config/coder"
  version                = "~> 1.0"
  agent_id               = coder_agent.main.id
  allow_username_change  = false
}

module "coder-login" {
  count    = data.coder_workspace.me.start_count
  source   = "registry.coder.com/coder/coder-login/coder"
  version  = "~> 1.1"
  agent_id = coder_agent.main.id
}

module "tmux" {
  source   = "registry.coder.com/anomaly/tmux/coder"
  version  = "~> 1.0"
  agent_id = coder_agent.main.id
}

module "selkies" {
  # Vendorizado en ./modules/selkies (el módulo selkies-project/selkies aún no
  # está mergeado en registry.coder.com, PR coder/registry#1149 abierto). Se
  # vendoriza en vez de referenciar el fork remoto para poder personalizar
  # display_name/icon: el módulo original hardcodea icon="/icon/selkies.svg",
  # que no existe en este servidor Coder (404 confirmado) -> botón roto.
  count    = data.coder_workspace.me.start_count
  source   = "./modules/selkies"
  agent_id = coder_agent.main.id
  # El keyword "kde" intenta ejecutar un binario literal llamado `kde`, que no
  # existe en Debian/Ubuntu (solo hay startplasma-x11/startkde) -> confirmado
  # con el error real: "dbus-run-session: failed to exec 'kde'". Se pasa el
  # comando real, tal como documenta el propio módulo ("or gives a command to run").
  desktop_environment = "startplasma-x11"
  subdomain           = true
  display_name        = "Desktop"
  icon                 = "/icon/desktop.svg"
}

resource "coder_script" "selkies_audio_fix" {
  # El drop-in /etc/pulse/default.pa.d/10-null-sink.pa de la imagen (pensado
  # para que KasmVNC capturase audio del sink "vcable") deja "vcable" como sink
  # por defecto en CUALQUIER pulseaudio que arranque, incluido el que Selkies
  # lanza para sí mismo -> el audio de las apps nunca llega al sink "output"
  # que Selkies realmente captura. Forzamos aquí el sink correcto tras arrancar
  # Selkies, hasta que se retire del todo esa preconfig de la imagen (solo
  # cuando KasmVNC ya no se use en ningún template).
  count              = data.coder_workspace.me.start_count
  agent_id           = coder_agent.main.id
  display_name       = "Fix Selkies default audio sink"
  run_on_start       = true
  start_blocks_login = false
  script             = <<-EOT
    #!/usr/bin/env bash
    set -uo pipefail
    # Con GPU/NVENC real, Selkies tarda más en inicializar que en modo software;
    # 300 intentos de 1s da margen de sobra en ambos casos.
    for i in $(seq 1 300); do
      sock=$(ls -t /tmp/selkies-session-*/pulse/native 2>/dev/null | head -1)
      if [ -n "$sock" ]; then
        export PULSE_SERVER="unix:$sock"
        if pactl list short sinks 2>/dev/null | grep -q '\boutput\b' \
          && pactl set-default-sink output 2>/dev/null; then
          pactl set-sink-mute output 0 2>/dev/null || true
          echo "Selkies: sink por defecto fijado a 'output' (intento $i)"
          exit 0
        fi
      fi
      sleep 1
    done
    echo "No se pudo fijar el sink por defecto de Selkies a 'output' tras 300s" >&2
  EOT
  depends_on         = [module.selkies]
}

module "opencode" {
  count        = local.install_claude ? 0 : 1
  source       = "registry.coder.com/coder-labs/opencode/coder"
  version      = "~> 0.1"
  agent_id     = coder_agent.main.id
  workdir      = "/home/coder/Projects"
  report_tasks = true
  cli_app      = false
  # El instalador "latest" del módulo (curl https://opencode.ai/install) solo
  # sirve OpenCode 1; OpenCode 2 vive en una URL separada. Si esto fuera
  # pre_install_script, install_opencode() igualmente reinstalaría v1 encima
  # (su propio "command -v opencode" corre en un proceso nuevo que no hereda
  # el PATH que exportamos aquí). Como post_install_script, corremos DESPUÉS
  # de esa v1 y la sobreescribimos con v2 en la misma ruta.
  post_install_script = <<-EOT
    #!/usr/bin/env bash
    set -euo pipefail
    export PATH="$HOME/.opencode/bin:$PATH"
    major=0
    if command -v opencode >/dev/null 2>&1; then
      major="$(opencode --version 2>/dev/null | grep -oE '[0-9]+' | head -1)"
    fi
    if [ "$${major:-0}" -lt 2 ] 2>/dev/null; then
      curl -fsSL https://opencode.ai/v2/install | bash
    fi
  EOT
}

resource "coder_script" "rea_setup" {
  agent_id           = coder_agent.main.id
  display_name       = "Configurar rea para los agentes de IA detectados"
  icon               = "/icon/opencode.svg"
  run_on_start       = true
  start_blocks_login = false
  timeout            = 180
  script             = <<-EOT
    #!/usr/bin/env bash
    set -uo pipefail
    export PATH="$HOME/.opencode/bin:$HOME/.local/bin:$PATH"
    log_file="$HOME/.rea-setup.log"
    echo ">> Configurando rea (https://github.com/morluto/rea)..." > "$log_file"
    # --all-detected: registra rea con cualquier agente de IA que encuentre
    # instalado en la imagen (OpenCode, Claude Code si hay token, Codex,
    # Gemini CLI, etc.). --yes: no interactivo. Sin --install-hopper a
    # proposito: Hopper es de pago y no se instala aqui.
    if npx -y rea-agents setup --all-detected --yes >>"$log_file" 2>&1; then
      echo ">> rea configurado." >> "$log_file"
    else
      echo ">> rea setup fallo; consulta $log_file" >&2
    fi
  EOT
  depends_on         = [module.opencode]
}

module "antigravity" {
  count    = data.coder_workspace.me.start_count
  source   = "registry.coder.com/coder/antigravity/coder"
  version  = "~> 1.0"
  agent_id = coder_agent.main.id
  folder   = "/home/coder/Projects"
}

module "jupyterlab" {
  count      = data.coder_workspace.me.start_count
  source     = "registry.coder.com/coder/jupyterlab/coder"
  version    = "~> 1.2"
  agent_id   = coder_agent.main.id
  depends_on = [coder_script.setup_pipx, coder_script.setup_jupyter_kernel]
}

resource "coder_ai_task" "opencode_task" {
  app_id     = module.opencode[0].task_app_id
  depends_on = [module.opencode]
}

# ---------------------------------------------------------------
# HOME Y DOCKER DATA PERSISTENTES
# ---------------------------------------------------------------

resource "docker_volume" "home_volume" {
  count = local.home_mount_host_path == "" ? 1 : 0
  name  = local.home_volume_resolved

  lifecycle {
    ignore_changes = all
  }

  labels {
    label = "coder.owner"
    value = data.coder_workspace_owner.me.name
  }
  labels {
    label = "coder.owner_id"
    value = data.coder_workspace_owner.me.id
  }
  labels {
    label = "coder.workspace_id"
    value = data.coder_workspace.me.id
  }
  labels {
    label = "coder.workspace_name_at_creation"
    value = data.coder_workspace.me.name
  }
}

resource "docker_volume" "docker_data" {
  count = 1
  name  = local.docker_data_volume_name

  lifecycle {
    ignore_changes = all
  }

  labels {
    label = "coder.owner"
    value = data.coder_workspace_owner.me.name
  }
  labels {
    label = "coder.owner_id"
    value = data.coder_workspace_owner.me.id
  }
  labels {
    label = "coder.workspace_id"
    value = data.coder_workspace.me.id
  }
  labels {
    label = "coder.workspace_name_at_creation"
    value = data.coder_workspace.me.name
  }
}

resource "null_resource" "ensure_host_paths" {
  count = (local.home_mount_host_path != "" || local.projects_mount_host_path != "" || local.host_mount_path != "") ? 1 : 0
  triggers = {
    home     = local.home_mount_host_path
    projects = local.projects_mount_host_path
    host     = local.host_mount_path
  }

  provisioner "local-exec" {
    command = <<-EOT
      set -e
      if [ -n "${self.triggers.home}" ]; then mkdir -p "${self.triggers.home}"; fi
      if [ -n "${self.triggers.projects}" ]; then mkdir -p "${self.triggers.projects}"; fi
      if [ -n "${self.triggers.host}" ]; then mkdir -p "${self.triggers.host}"; fi
    EOT
  }
}

# ---------------------------------------------------------------
# CONTENEDOR PRINCIPAL DEL WORKSPACE (DinD)
# ---------------------------------------------------------------

resource "docker_container" "workspace" {
  # count (no must_run: must_run=false en este provider significa "no
  # forzar que siga corriendo", NO "pararlo" -- confirmado en vivo que un
  # stop con must_run=false deja el contenedor corriendo igual). Con count
  # el contenedor se destruye de verdad al parar y se recrea al arrancar;
  # los volumes ya tienen ignore_changes=all para sobrevivir a eso.
  count      = data.coder_workspace.me.start_count
  depends_on = [null_resource.ensure_host_paths]
  image      = local.workspace_image
  restart    = "unless-stopped"

  name     = "coder-${data.coder_workspace_owner.me.name}-${lower(data.coder_workspace.me.name)}"
  hostname = data.coder_workspace.me.name

  user = local.host_mount_path != "" ? local.host_mount_uid : "coder"

  privileged = true

  entrypoint = [
    "sh",
    "-c",
    <<-EOT
      set -e
      mkdir -p /home/coder/.opencode /home/coder/.config/opencode
      if [ ! -f /home/coder/.config/opencode/opencode.json ]; then
        if [ -f /home/coder/.opencode/opencode.json ]; then
          cp /home/coder/.opencode/opencode.json /home/coder/.config/opencode/opencode.json
        else
          printf '{}' > /home/coder/.config/opencode/opencode.json
        fi
      fi
      ln -sf /home/coder/.config/opencode/opencode.json /home/coder/.opencode/opencode.json || true
      ln -sf /home/coder/.config/opencode/opencode.json /home/coder/.opencode/config.json || true
      ${replace(coder_agent.main.init_script, "/localhost|127\\.0\\.0\\.1/", "host.docker.internal")}
    EOT
  ]

  env = [
    "CODER_AGENT_TOKEN=${coder_agent.main.token}",
    "TZ=Europe/Madrid",
    "NVIDIA_VISIBLE_DEVICES=${local.enable_gpu ? "all" : ""}",
    "NVIDIA_DRIVER_CAPABILITIES=compute,utility,graphics,video"
  ]
  gpus = local.enable_gpu ? "all" : null
  dynamic "devices" {
    for_each = local.enable_dri ? ["/dev/dri"] : []
    content {
      host_path      = devices.value
      container_path = devices.value
      permissions    = "rwm"
    }
  }

  # Solo mapea puertos si expose_ports = true
  dynamic "ports" {
    for_each = local.port_range
    content {
      internal = ports.value
      external = ports.value
      ip       = "0.0.0.0"
    }
  }

  shm_size = 2 * 1024 * 1024 * 1024

  dynamic "mounts" {
    for_each = local.home_mount_host_path != "" ? [local.home_mount_host_path] : []
    content {
      target = "/home/coder"
      type   = "bind"
      source = mounts.value
    }
  }

  dynamic "volumes" {
    for_each = local.home_mount_host_path == "" ? [local.home_volume_resolved] : []
    content {
      container_path = "/home/coder"
      volume_name    = volumes.value
    }
  }

  dynamic "mounts" {
    for_each = local.projects_mount_host_path != "" ? [local.projects_mount_host_path] : []
    content {
      target = "/home/coder/Projects"
      type   = "bind"
      source = mounts.value
    }
  }

  dynamic "mounts" {
    for_each = local.host_mount_path != "" ? [local.host_mount_path] : []
    content {
      target = "/home/coder/host"
      type   = "bind"
      source = mounts.value
    }
  }

  dynamic "volumes" {
    for_each = [local.docker_data_volume_name]
    content {
      container_path = "/var/lib/docker"
      volume_name    = volumes.value
    }
  }

  dynamic "volumes" {
    for_each = local.wallpaper_path != "" ? [local.wallpaper_path] : []
    content {
      container_path = "/opt/makespace-provisioning/wallpapers"
      host_path      = volumes.value
      read_only      = true
    }
  }

  host {
    host = "host.docker.internal"
    ip   = "host-gateway"
  }

  labels {
    label = "coder.owner"
    value = data.coder_workspace_owner.me.name
  }
  labels {
    label = "coder.owner_id"
    value = data.coder_workspace_owner.me.id
  }
  labels {
    label = "coder.workspace_id"
    value = data.coder_workspace.me.id
  }
  labels {
    label = "coder.workspace_name"
    value = data.coder_workspace.me.name
  }
  labels {
    label = "com.centurylinklabs.watchtower.enable"
    value = "true"
  }
  labels {
    label = "com.centurylinklabs.watchtower.scope"
    value = "coder-workspaces"
  }
}

# --- Syncthing (opcional) ------------------------------------------------------
# Sincroniza carpetas (p. ej. vaults de Obsidian o Logseq) con los dispositivos
# del usuario. Binario oficial en ~/.local/bin (se instala una vez, en el HOME
# persistente, y se actualiza solo); config y base en ~/.local/state/syncthing.
# La GUI solo escucha en 127.0.0.1:8384 y la publica la app "Syncthing" (proxy
# autenticado de Coder) a través de gui-proxy (reescribe el Host, que Syncthing
# rechaza si no es local). Desactivado por defecto: los workspaces existentes
# no cambian al actualizar. Scripts: syncthing/ (copia de _shared/syncthing).
data "coder_parameter" "syncthing" {
  name         = "80_syncthing"
  display_name = "Syncthing"
  description  = "Sincroniza carpetas (p. ej. vaults de Obsidian o Logseq) con tus dispositivos. Añade la app *Syncthing* para configurarlo."
  icon         = "/emojis/1f504.png"
  type         = "bool"
  form_type    = "switch"
  default      = false
  mutable      = true
  order        = 80
}

data "coder_parameter" "kwallet_empty_password" {
  name         = "85_kwallet_empty_password"
  display_name = "KWallet sin contraseña"
  description  = "Crea un wallet KWallet vacío para que Claude Desktop y Unity Hub guarden secretos sin diálogos. Desactívalo si prefieres crear tu propio wallet con contraseña en el primer arranque."
  icon         = "/emojis/1f511.png"
  type         = "bool"
  form_type    = "switch"
  default      = false
  mutable      = true
  order        = 85
}

locals {
  syncthing_enabled           = data.coder_parameter.syncthing.value
  syncthing_ui_port           = 18384
  syncthing_start_script      = file("${path.module}/syncthing/start.sh")
  syncthing_stop_script       = file("${path.module}/syncthing/stop.sh")
  syncthing_check_script      = file("${path.module}/syncthing/check-folder-sync.sh")
  syncthing_gui_proxy_script  = file("${path.module}/syncthing/gui-proxy.mjs")
}

resource "coder_script" "syncthing" {
  count              = local.syncthing_enabled ? 1 : 0
  agent_id           = coder_agent.main.id
  display_name       = "Syncthing"
  icon               = "/emojis/1f504.png"
  run_on_start       = true
  start_blocks_login = false
  timeout            = 900
  script             = <<-EOT
    #!/usr/bin/env bash
    set -uo pipefail
    export PATH="$HOME/.npm-global/bin:$HOME/.local/bin:$PATH"
    mkdir -p "$HOME/.local/bin"
    # Syncthing (parámetro "[Integraciones] Syncthing"): binario oficial en
    # ~/.local/bin, una vez; luego se actualiza solo. Config y base en
    # ~/.local/state/syncthing. Los scripts se instalan siempre (datos
    # conservados); solo se arranca con la opción activa.
    if ! command -v syncthing >/dev/null 2>&1; then
      (
        set -e
        tmp=$(mktemp -d)
        trap 'rm -rf "$tmp"' EXIT
        tag=$(curl -fsSL https://api.github.com/repos/syncthing/syncthing/releases/latest | python3 -c 'import json, sys; print(json.load(sys.stdin)["tag_name"])')
        tgz="syncthing-linux-amd64-$tag.tar.gz"
        curl -fsSL -o "$tmp/$tgz" "https://github.com/syncthing/syncthing/releases/download/$tag/$tgz"
        curl -fsSL -o "$tmp/sha256sum.txt.asc" "https://github.com/syncthing/syncthing/releases/download/$tag/sha256sum.txt.asc"
        (cd "$tmp" && grep " $tgz\$" sha256sum.txt.asc | sha256sum -c - >/dev/null)
        tar -xzf "$tmp/$tgz" -C "$tmp"
        install -m 755 "$tmp/syncthing-linux-amd64-$tag/syncthing" "$HOME/.local/bin/syncthing"
      ) || echo "WARN: no se pudo instalar Syncthing; se reintentará en el próximo arranque." >&2
    fi
    cat > "$HOME/.local/bin/start-syncthing" <<'SYNCSTART'
${local.syncthing_start_script}
SYNCSTART
    cat > "$HOME/.local/bin/stop-syncthing" <<'SYNCSTOP'
${local.syncthing_stop_script}
SYNCSTOP
    cat > "$HOME/.local/bin/check-folder-sync" <<'SYNCCHECK'
${local.syncthing_check_script}
SYNCCHECK
    chmod 755 "$HOME/.local/bin/start-syncthing" "$HOME/.local/bin/stop-syncthing" "$HOME/.local/bin/check-folder-sync"
    # Proxy de la GUI (copia propia: no depende del orden con el startup_script).
    mkdir -p "$HOME/.local/share/syncthing-svc"
    cat > "$HOME/.local/share/syncthing-svc/gui-proxy.mjs" <<'GUIPROXY'
${local.syncthing_gui_proxy_script}
GUIPROXY

    # Syncthing + proxy de su GUI para la app de Coder. La GUI solo escucha en
    # 127.0.0.1:8384 y rechaza Host ajenos; loopback-proxy los reescribe.
    if command -v syncthing >/dev/null 2>&1; then
      if "$HOME/.local/bin/start-syncthing"; then
        mkdir -p /tmp/syncthing-run
        gui_pid=/tmp/syncthing-run/gui-proxy.pid
        if ! { [ -f "$gui_pid" ] && kill -0 "$(cat "$gui_pid")" 2>/dev/null; }; then
          nohup setsid bash -c 'while :; do node "$HOME/.local/share/syncthing-svc/gui-proxy.mjs" "$1" 8384; sleep 3; done' syncthing-gui "$${SYNCTHING_UI_PORT:-18384}" \
            >> "$HOME/.local/state/syncthing/gui-proxy.log" 2>&1 < /dev/null &
          echo $! > "$gui_pid"
        fi
      else
        echo "WARN: Syncthing no arrancó; revisa ~/.local/state/syncthing/launcher.log" >&2
      fi
    fi
  EOT
}

resource "coder_app" "syncthing" {
  count        = local.syncthing_enabled ? data.coder_workspace.me.start_count : 0
  agent_id     = coder_agent.main.id
  slug         = "syncthing"
  display_name = "Syncthing"
  icon         = "/emojis/1f504.png"
  url          = "http://localhost:${local.syncthing_ui_port}/"
  subdomain    = true
  open_in      = "tab"

  healthcheck {
    url       = "http://localhost:${local.syncthing_ui_port}/rest/noauth/health"
    interval  = 10
    threshold = 30
  }
}
