#!/usr/bin/env python3
"""Genera el parche de configuración de OpenClaw para el template de Coder.

Sustituye ~40 llamadas a `openclaw config set` (cada una arranca Node y tarda
~2 s) por un único `openclaw config patch --stdin` (una escritura validada).
Los objetos del parche se fusionan con la config existente, las listas y los
escalares la reemplazan y `null` borra la clave: la configuración propia del
usuario que no se menciona aquí se conserva.

Entradas (variables de entorno):
  OPENCLAW_PORT, OPENCLAW_GATEWAY_TOKEN, OPENCLAW_UI_BASE_PATH,
  OPENCLAW_PUBLIC_WS_URL, OPENAI_API_KEY, OPENAI_BASE_URL,
  PROVIDER_JSON   salida de `sync-llm-models --openclaw-provider ocabra`
  TARGET_MODEL    modelo por defecto ya resuelto (provider/modelo) o vacío
  TELEGRAM_BOT_TOKEN, TELEGRAM_ALLOWED_USERS, JOPLIN_ENABLED
  NVIDIA_API_KEY, OPENCLAW_DESKTOP
  OBSIDIAN_DIRS, LOGSEQ_DIRS  carpetas separadas por comas (relativas al HOME);
                  "auto" = las de ese tipo en ~/Sync; vacío = desactivado
  OPENCLAW_CONFIG_PATH  (por defecto ~/.openclaw/openclaw.json)
Salida: el parche JSON por stdout; avisos por stderr. Además escribe las
carpetas resueltas en ~/.local/state/openclaw/{obsidian,logseq}-dirs (las
leen los MCP "obsidian"/"logseq" al conectar y el arranque).
"""
import json
import os
import sys
from pathlib import Path


def env(name, default=""):
    return (os.environ.get(name) or default).strip()


def load_json(text, fallback):
    try:
        value = json.loads(text) if text else fallback
    except Exception:
        return fallback
    return value if isinstance(value, type(fallback)) else fallback


config_path = Path(env("OPENCLAW_CONFIG_PATH") or Path.home() / ".openclaw" / "openclaw.json")
try:
    current = json.loads(config_path.read_text(encoding="utf-8")) if config_path.exists() else {}
    config_readable = True
except Exception:
    # openclaw.json admite JSON5; si no se puede leer como JSON no se toca
    # nada que dependa del estado actual (p. ej. la compactación del usuario).
    current, config_readable = {}, False


def current_get(*keys):
    node = current
    for key in keys:
        if not isinstance(node, dict) or key not in node:
            return None
        node = node[key]
    return node


key = env("OPENAI_API_KEY")
base_url = env("OPENAI_BASE_URL")
have_ocabra = bool(key and base_url)

patch = {
    # La app de Coder entra por loopback-proxy, que presenta el tráfico como
    # local (pairing automático del navegador); por eso se retiran
    # allowedOrigins y el fallback de Host que ponían versiones antiguas.
    # trustedProxies en loopback: el acceso desde el móvil (app pública /
    # puerto compartido de Coder) llega con X-Forwarded-For y se trata como
    # remoto. basePath: Coder redirige "/" (307) en apps cuya URL lleva
    # ?token=, y el WebSocket de la UI va a <basePath>.
    "gateway": {
        "mode": "local",
        "port": int(env("OPENCLAW_PORT", "3333")),
        "auth": {"mode": "token", "token": env("OPENCLAW_GATEWAY_TOKEN")},
        "trustedProxies": ["127.0.0.1", "::1"],
        "controlUi": {
            "basePath": env("OPENCLAW_UI_BASE_PATH", "/openclaw"),
            "allowedOrigins": None,
            "dangerouslyAllowHostHeaderOriginFallback": None,
        },
    },
    # URL del gateway que llevan los QR de emparejamiento del móvil.
    "plugins": {"entries": {"device-pair": {"config": {"publicUrl": env("OPENCLAW_PUBLIC_WS_URL")}}}},
    "ui": {"prefs": {"locale": "es"}},
    # El paso "recomendaciones de apps" del onboarding busca apps instaladas en
    # el dispositivo: en un contenedor siempre sale vacío.
    "wizard": {"appRecommendations": False},
    "agents": {"defaults": {"userTimezone": "Europe/Madrid"}},
}
defaults = patch["agents"]["defaults"]

# Catálogo vivo de Ocabra (sync-llm-models) y modelos permitidos.
provider = load_json(env("PROVIDER_JSON"), {})
ocabra_models = [m for m in provider.get("models", []) if isinstance(m, dict) and isinstance(m.get("id"), str)]
if ocabra_models:
    patch["models"] = {"providers": {"ocabra": provider}}
    allowed = {f"ocabra/{m['id']}": {} for m in ocabra_models}
    # Los objetos se fusionan: retirar los modelos de Ocabra que ya no existen.
    for old in (current_get("agents", "defaults", "models") or {}):
        if old.startswith("ocabra/") and old not in allowed:
            allowed[old] = None
    defaults["models"] = allowed
else:
    ocabra_models = (current_get("models", "providers", "ocabra") or {}).get("models", []) or []

# Modelo por defecto (sin él la Control UI abre "Model Setup").
target = env("TARGET_MODEL")
known_providers = set((current_get("models", "providers") or {}).keys()) | ({"ocabra"} if ocabra_models else set())
# El proveedor "nvidia" de OpenClaw se activa solo con NVIDIA_API_KEY en el
# entorno, sin entrada en models.providers.
if env("NVIDIA_API_KEY"):
    known_providers.add("nvidia")
if target:
    if target.split("/", 1)[0] in known_providers:
        defaults["model"] = {"primary": target}
    else:
        print(f"WARN: modelo por defecto '{target}' omitido: su proveedor no está configurado.", file=sys.stderr)

if have_ocabra:
    # La clave de Ocabra se lee del entorno (~/.openclaw/.env), no de un perfil
    # de credenciales: así puede cambiar en cada arranque sin migraciones.
    patch.setdefault("models", {}).setdefault("providers", {}).setdefault("ocabra", {})["apiKey"] = {
        "source": "env", "provider": "default", "id": "OPENAI_API_KEY"}
    # Voz: TTS con Ocabra. "${OPENAI_API_KEY}" va literal: OpenClaw lo resuelve
    # desde ~/.openclaw/.env.
    patch["tts"] = {
        "auto": "off",
        "provider": "openai",
        "providers": {"openai": {
            "baseUrl": base_url, "apiKey": "${OPENAI_API_KEY}",
            "model": "recomendado-tts", "speakerVoice": "alloy", "responseFormat": "mp3",
        }},
    }
    # Talk en tiempo real con el WebSocket /v1/realtime de Ocabra (compatible con
    # la Realtime API de OpenAI). El gateway hace de relay: la clave no sale al
    # navegador. brain agent-consult: el modelo de voz delega en el agente de
    # OpenClaw (herramientas, memoria). La voz se elige en la propia UI.
    realtime_url = base_url.rstrip("/").replace("https://", "wss://", 1).replace("http://", "ws://", 1) + "/realtime"
    patch["talk"] = {"provider": "openai", "speechLocale": "es-ES", "realtime": {
        "provider": "openai", "mode": "realtime", "transport": "gateway-relay",
        "brain": "agent-consult", "model": "recomendado-sota",
        "providers": {"openai": {"baseUrl": realtime_url, "apiKey": {
            "source": "env", "provider": "default", "id": "OPENAI_API_KEY"}}},
    }}
    # Transcripción del audio entrante (notas de voz).
    patch["tools"] = {"media": {
        "audio": {"enabled": True, "language": "es"},
        "models": [{"provider": "openai", "model": "recomendado-stt", "baseUrl": base_url, "capabilities": ["audio"]}],
    }}
    # Memoria con embeddings de Ocabra (no usan el auth-profile del proveedor).
    patch["memory"] = {"search": {
        "enabled": True, "provider": "openai-compatible", "model": "recomendado-embedding",
        "remote": {"baseUrl": base_url, "apiKey": "${OPENAI_API_KEY}"},
    }}
    # Generación/edición de imágenes con el router recomendado-imagen. "openai"
    # es el adaptador de protocolo de imágenes de OpenClaw; baseUrl apunta a
    # Ocabra y la clave es una referencia al entorno (no se copia aquí).
    patch.setdefault("models", {}).setdefault("providers", {})["openai"] = {
        "baseUrl": base_url,
        "apiKey": {"source": "env", "provider": "default", "id": "OPENAI_API_KEY"},
        "auth": "api-key",
        "api": "openai-completions",
    }
    defaults["mediaModels"] = {"image": {"primary": "openai/recomendado-imagen", "fallbacks": [], "timeoutMs": 600000}}

    # Comprensión de imágenes: el modelo principal si acepta imágenes; si no,
    # el primero con visión (prioridad a recomendado-ha-chatbots). Sin fallback.
    vision = [m["id"] for m in ocabra_models if "image" in (m.get("input") or [])]
    primary_id = target.split("/", 1)[1] if target.startswith("ocabra/") else ""
    pick = primary_id if primary_id in vision else (
        "recomendado-ha-chatbots" if "recomendado-ha-chatbots" in vision else (vision[0] if vision else ""))
    if pick:
        defaults["imageModel"] = {"primary": f"ocabra/{pick}", "fallbacks": [], "timeoutMs": 600000}

# Compactación explícita, solo si el usuario no tiene una política propia.
if config_readable and current_get("agents", "defaults", "compaction") is None:
    defaults["compaction"] = {
        "enabled": True, "mode": "safeguard", "thinkingLevel": "low", "timeoutSeconds": 600,
        "keepRecentTokens": 20000, "recentTurnsPreserve": 3, "identifierPolicy": "strict",
        "qualityGuard": {"enabled": True, "maxRetries": 1},
        "midTurnPrecheck": {"enabled": True},
        "postIndexSync": "async", "notifyUser": True,
        "memoryFlush": {"enabled": True, "softThresholdTokens": 4000, "forceFlushTranscriptBytes": "2mb"},
    }

# Telegram. Con IDs: allowlist. Sin IDs: emparejamiento por código. En grupos
# solo responde si lo mencionan. El token vive en ~/.openclaw/.env.
if env("TELEGRAM_BOT_TOKEN"):
    ids = [i.strip() for i in env("TELEGRAM_ALLOWED_USERS").split(",") if i.strip()]
    telegram = {"enabled": True, "botToken": "${TELEGRAM_BOT_TOKEN}", "groupPolicy": "allowlist",
                "groups": {"*": {"requireMention": True}}}
    telegram.update({"dmPolicy": "allowlist", "allowFrom": ids} if ids else {"dmPolicy": "pairing", "allowFrom": None})
    patch["channels"] = {"telegram": telegram}
elif current_get("channels", "telegram") is not None:
    patch["channels"] = {"telegram": {"enabled": False}}

# MCP de Joplin: el wrapper arranca la Data API local y el sync al conectar.
if env("JOPLIN_ENABLED") == "true":
    patch["mcp"] = {"servers": {"joplin": {
        "command": str(Path.home() / ".local/share/joplin-svc/mcp.sh"), "connectionTimeoutMs": 30000}}}
elif current_get("mcp", "servers", "joplin") is not None:
    patch["mcp"] = {"servers": {"joplin": None}}

# Escritorio para el agente: el gateway supervisa un TigerVNC/XFCE en loopback
# (arranca al primer uso) y el plugin cua-computer lo controla. Al desactivarlo
# solo se deshace lo que pusimos nosotros (managed), no un escritorio propio.
if env("OPENCLAW_DESKTOP") == "true":
    patch["desktop"] = {"host": {"enabled": True, "managed": True}}
    patch.setdefault("plugins", {}).setdefault("entries", {})["cua-computer"] = {"enabled": True}
elif current_get("desktop", "host", "managed") is True:
    patch["desktop"] = {"host": {"enabled": False, "managed": None}}
    patch.setdefault("plugins", {}).setdefault("entries", {})["cua-computer"] = {"enabled": False}

# Obsidian y Logseq (en Markdown): carpetas dentro del HOME. Cada uno tiene su
# MCP con su nombre ("obsidian", "logseq"; ~/.local/share/<módulo>-svc/mcp.sh,
# que lee ~/.local/state/openclaw/<módulo>-dirs al conectar) y sus carpetas se
# indexan con embeddings vía memory.search.extraPaths. Las entradas de
# extraPaths que no puso la plantilla se conservan.
home = Path.home().resolve()
state_dir = Path.home() / ".local/state/openclaw"
sync_root = home / "Sync"
KINDS = {"obsidian": "OBSIDIAN_DIRS", "logseq": "LOGSEQ_DIRS"}


def read_state(path):
    if not path.exists():
        return []
    return [l for l in path.read_text(encoding="utf-8").splitlines() if l and l != "auto"]


def is_kind_dir(d, kind):
    """Misma regla que los wrappers: grafo de Logseq = logseq/config.edn; vault
    de Obsidian = .obsidian, sin ser grafo ni la carpeta de sync de Joplin."""
    logseq = (d / "logseq" / "config.edn").is_file()
    if kind == "logseq":
        return logseq
    return (d / ".obsidian").is_dir() and not logseq and not (d / "info.json").is_file()


def resolve_dirs(kind, value):
    dirs, auto = [], False
    for raw in value.split(","):
        raw = raw.strip().rstrip("/")
        if not raw:
            continue
        if raw == "auto":
            # Una carpeta de Syncthing por vault/grafo en ~/Sync. Lo que llegue
            # después entra en el MCP al conectar y en la búsqueda en el
            # siguiente arranque.
            auto = True
            if sync_root.is_dir():
                for d in sorted(sync_root.iterdir()):
                    if d.is_dir() and not d.is_symlink() and not d.name.startswith(".") and is_kind_dir(d, kind) and str(d) not in dirs:
                        dirs.append(str(d))
            continue
        path = Path(raw).expanduser()
        path = (path if path.is_absolute() else home / path).resolve()
        if path == home or home not in path.parents:
            print(f"WARN: carpeta de {kind} '{raw}' omitida: debe estar dentro de {home} (y no ser el HOME).", file=sys.stderr)
        elif str(path) not in dirs:
            dirs.append(str(path))
    return dirs, auto


# Ficheros de versiones anteriores de la plantilla (MCP "notas").
legacy_states = [state_dir / n for n in ("notes-dirs", "notes-dirs-obsidian", "notes-dirs-logseq")]
prev_notes = [d for f in legacy_states for d in read_state(f)]
prev_notes += read_state(state_dir / "obsidian-dirs") + read_state(state_dir / "logseq-dirs")
if current_get("mcp", "servers", "notas") is not None:
    patch.setdefault("mcp", {}).setdefault("servers", {})["notas"] = None
for f in legacy_states:
    f.unlink(missing_ok=True)

our_entries = []
for kind, var in KINDS.items():
    state = state_dir / f"{kind}-dirs"
    if env(var):
        dirs, auto = resolve_dirs(kind, env(var))
        patch.setdefault("mcp", {}).setdefault("servers", {})[kind] = {
            "command": str(Path.home() / f".local/share/{kind}-svc/mcp.sh"), "connectionTimeoutMs": 30000,
            "args": None}  # la versión anterior pasaba el tipo como argumento
        state.parent.mkdir(parents=True, exist_ok=True)
        state.write_text("".join(d + "\n" for d in (["auto"] if auto else []) + dirs), encoding="utf-8")
        # Logseq: solo páginas y diario (logseq/bak y version-files son copias).
        pattern = "{pages,journals}/**/*.md" if kind == "logseq" else "**/*.md"
        our_entries += [{"path": d, "pattern": pattern, "evergreen": True} for d in dirs]
    else:
        if state.exists() or current_get("mcp", "servers", kind) is not None:
            patch.setdefault("mcp", {}).setdefault("servers", {})[kind] = None
        state.unlink(missing_ok=True)

# Con el subagente "segundo-cerebro" (preconfiguración de especialistas), las
# notas son suyas: sus herramientas (joplin__*, obsidian__*, logseq__*, sin
# las de borrar) y la búsqueda por significado van a él, y main las tiene
# denegadas. Sin él, todo queda en main (búsqueda global). Solo se tocan las
# entradas de los tres módulos; el resto de su configuración no.
NOTES_AGENT = "segundo-cerebro"
notes_agent = current_get("agents", "entries", NOTES_AGENT) if config_readable else None
enabled_groups = [g for g, on in (("joplin", env("JOPLIN_ENABLED") == "true"),
                                  ("obsidian", bool(env("OBSIDIAN_DIRS"))),
                                  ("logseq", bool(env("LOGSEQ_DIRS")))) if on]
MODULE_TOOLS = {f"{g}__*" for g in ("joplin", "obsidian", "logseq")}
MODULE_DENY = {f"{g}__*delete*" for g in ("obsidian", "logseq")}


def entry_path(e):
    return e if isinstance(e, str) else (e or {}).get("path")


def set_extra_paths(keys, entries):
    """extraPaths en esa ruta: las entradas ajenas se conservan; las de la
    plantilla (carpetas de notas de antes y de ahora) se sustituyen."""
    ours = set(prev_notes) | {e["path"] for e in our_entries}
    extra = current_get(*keys) or []
    wanted = [e for e in extra if entry_path(e) not in ours] + entries
    if wanted != extra:
        node = patch
        for key in keys[:-1]:
            node = node.setdefault(key, {})
        node[keys[-1]] = wanted or None


notes_ws_state = state_dir / "notes-agent-workspace"
if isinstance(notes_agent, dict):
    set_extra_paths(("memory", "search", "extraPaths"), [])
    set_extra_paths(("agents", "entries", NOTES_AGENT, "memory", "search", "extraPaths"), our_entries)
    tools = notes_agent.get("tools") or {}
    allow = list(tools.get("allow") or [])
    deny = list(tools.get("deny") or [])
    new_allow = [t for t in allow if t not in MODULE_TOOLS or t.split("__")[0] in enabled_groups]
    new_allow += [f"{g}__*" for g in enabled_groups if f"{g}__*" not in new_allow]
    new_deny = [t for t in deny if t not in MODULE_DENY or t.split("__")[0] in enabled_groups]
    new_deny += [f"{g}__*delete*" for g in enabled_groups if g != "joplin" and f"{g}__*delete*" not in new_deny]
    agent_patch = {}
    if new_allow != allow:
        agent_patch["allow"] = new_allow
    if new_deny != deny:
        agent_patch["deny"] = new_deny
    if agent_patch:
        patch.setdefault("agents", {}).setdefault("entries", {}).setdefault(NOTES_AGENT, {})["tools"] = agent_patch
    main_tools = current_get("agents", "entries", "main", "tools")
    if isinstance(main_tools, dict):
        main_deny = list(main_tools.get("deny") or [])
        new_main_deny = main_deny + [f"{g}__*" for g in enabled_groups if f"{g}__*" not in main_deny]
        if new_main_deny != main_deny:
            patch.setdefault("agents", {}).setdefault("entries", {}).setdefault("main", {})["tools"] = {"deny": new_main_deny}
    ws = notes_agent.get("workspace") or str(Path.home() / f".openclaw/workspace-{NOTES_AGENT}")
    notes_ws_state.parent.mkdir(parents=True, exist_ok=True)
    notes_ws_state.write_text(str(Path(ws).expanduser()) + "\n", encoding="utf-8")
else:
    if our_entries or prev_notes:
        if config_readable:
            set_extra_paths(("memory", "search", "extraPaths"), our_entries)
        else:
            print("WARN: openclaw.json no es JSON estricto; no se tocan memory.search.extraPaths.", file=sys.stderr)
    notes_ws_state.unlink(missing_ok=True)

# Memoria: OpenClaw mantiene un juego completo de servidores MCP por sesión y
# no lo cierra nunca por defecto; con 15 min sin uso se liberan (~600 MB por
# juego con 5 MCP) y se vuelven a arrancar al retomarla. Solo si el usuario no
# lo ha configurado.
if config_readable and current_get("mcp", "sessionIdleTtlMs") is None:
    patch.setdefault("mcp", {})["sessionIdleTtlMs"] = 900000

# Plugin "github": verifica la identidad con "gh auth status" cada pocos
# segundos. Desactivado salvo que el usuario lo haya activado o desactivado
# explícitamente (plugins.entries.github.enabled).
if config_readable and current_get("plugins", "entries", "github", "enabled") is None:
    patch.setdefault("plugins", {}).setdefault("entries", {}).setdefault("github", {})["enabled"] = False

json.dump(patch, sys.stdout, ensure_ascii=False)
