---
display_name: OpenClaw
description: "Workspace OpenClaw sin escritorio: gateway headless con Control UI web, sin privilegios"
icon: icon.svg
maintainer_github: makespacemadrid
tags: [openclaw, agents, workspace, ocabra]
---

# OpenClaw (Inicial)

Template para ejecutar OpenClaw sobre la imagen headless `ghcr.io/makespacemadrid/coder-mks-developer-cli:latest`, sin escritorio gráfico. OpenClaw es un gateway headless por diseño (pensado para `systemd`/`launchd`, sin necesidad de X11): Chrome corre sin interfaz gráfica. La imagen incluye además OpenCode 2 configurado contra Ocabra, con los MCP de Playwright y Chrome DevTools listos para automatización y depuración web.

## Cuándo usarlo
- Quieres un workspace orientado solo a agentes/OpenClaw accesible desde el navegador (app `OpenClaw UI`) o por terminal, sin el coste de un escritorio gráfico ni de tooling de otros CLIs de IA.
- Necesitas ajustar puerto/directorio de OpenClaw por proyecto.

## Qué incluye
- Imagen `ghcr.io/makespacemadrid/coder-mks-developer-cli:latest` (Node.js 24 ya incluido; sin escritorio).
- Contenedor **sin `privileged` y sin Docker in Docker** (ver Notas).
- Node.js se actualiza automáticamente a `>=24.22.1` solo si la imagen trae uno más antiguo (requisito actual de OpenClaw).
- Homebrew instalado en `~/.linuxbrew` (persistente en `/home/coder`) para facilitar instalación de skills/plugins opcionales de OpenClaw.
- Parámetros de OpenClaw: autoarranque, puerto y directorio.
- Instalación oficial de OpenClaw en primer arranque (`curl -fsSL https://openclaw.ai/install.sh | bash`) en modo no interactivo.
- Gateway y proxy de la UI supervisados: si se caen (o OpenClaw se reinicia tras un cambio de config) vuelven a arrancar solos.
- Scripts `~/.local/bin/start-openclaw` / `stop-openclaw`; logs en `~/.local/state/openclaw/openclaw.log` y `ui-proxy.log`.
- App `OpenClaw UI` en Coder: un clic y entras ya autenticado y con el navegador emparejado, sin pegar token ni aprobar dispositivos.
- App `Conectar móvil`: página con el QR para vincular la app oficial de OpenClaw (iOS/Android). Avisa si el gateway aún no es accesible desde Internet. Ver "Conectar el móvil".
- **Preconfiguración MakeSpace** (se reaplica en cada arranque):
  - Control UI en español y zona horaria del agente `Europe/Madrid`.
  - Voz con Ocabra: TTS `recomendado-tts` y transcripción de audio entrante con `recomendado-stt`. Talk (micrófono de la UI) en **tiempo real** con el WebSocket `/v1/realtime` de Ocabra y `recomendado-sota`: el gateway hace de relay (la clave no llega al navegador) y el modelo de voz delega en el agente de OpenClaw para herramientas y memoria. La voz se elige en la UI.
  - Memoria con búsqueda semántica: embeddings `recomendado-embedding` de Ocabra. Se reindexa solo si cambia el modelo. OpenClaw no tiene reranker configurable.
  - Comprensión de imágenes (`imageModel`): el modelo principal si acepta imágenes (hoy `recomendado-sota`); si no, el primero con visión del catálogo. Sin alternativas automáticas: si falla, se ve el error.
  - Generación y edición de imágenes con el router `recomendado-imagen` de Ocabra (`mediaModels.image`, adaptador `openai` de OpenClaw apuntando a Ocabra; la clave es una referencia al entorno, no se copia a `openclaw.json`). Sin imagen de entrada genera; con ella edita. Sin alternativas automáticas.
  - Catálogo de modelos con los límites y capacidades que publica Ocabra (`sync-llm-models`): ventana, entrada y salida coherentes (entrada + salida ≤ ventana) y modalidades (`image`, `audio`, `video`) y razonamiento según `ocabra.capabilities`, no por el nombre.
  - Compactación explícita (`safeguard`, `midTurnPrecheck`, `memoryFlush`…), solo si no tienes una política propia.
- **Arranque rápido:** toda la configuración de OpenClaw se aplica en un único `openclaw config patch` (generado por `config_patch.py`), en vez de ~40 `config set` de ~2 s cada uno. La clave de Ocabra (nueva en cada arranque, o la tuya) vive solo en `~/.openclaw/.env` y el proveedor la lee del entorno, sin perfil de credenciales que migrar: `openclaw doctor --fix` (~40 s) solo se ejecuta si cambia la versión de OpenClaw. Syncthing, Joplin y las herramientas se instalan y arrancan en scripts paralelos (`coder_script`), sin esperar a OpenClaw. Con todo instalado, OpenClaw responde en ~15 s y Syncthing en ~3 s.
- **Completar configuración:** con Joplin activo aparece la app **Completar configuración**: muestra los pasos manuales pendientes con un formulario para hacerlos sin terminal (servidor, usuario y contraseña de Joplin → sincronizar; la contraseña es opcional si ya hay una guardada). Syncthing se configura (y muestra el ID del dispositivo) en su propia app. En la página del workspace, la línea **Configuración** indica en vivo si queda algo pendiente (las apps de Coder no pueden ocultarse solas al completarse).
- **Se actualiza solo:** el script `OpenClaw auto-update` comprueba cada noche (y al arrancar) si hay versión nueva y, si la hay, para el gateway, actualiza y lo vuelve a arrancar (~1 min). El auto-updater integrado de OpenClaw necesita systemd, que aquí no hay. También puedes actualizar desde *Ajustes → Actualizaciones* de la UI.
- **Herramientas para el agente:** ImageMagick (`convert`, `identify` y un `magick` compatible con la sintaxis de la 7) y Pillow, instalados con apt en un script paralelo si faltan (~12 s; el contenedor se recrea en cada arranque). **OpenCode 2** (`opencode`) en `~/.opencode/bin`, configurado contra Ocabra con el mismo modelo por defecto que OpenClaw.
- **Navegador para OpenCode:** Chrome headless y los MCP `playwright` y `chrome-devtools`, instalados en la imagen y registrados sin reemplazar personalizaciones del usuario.
- **Ritual inicial:** en un workspace nuevo, OpenClaw hace una primera conversación para elegir su nombre, personalidad y avatar (con `recomendado-imagen`). La plantilla le añade un paso de bienvenida MakeSpace: confirma tu nombre (el de Coder) y lo guarda en `USER.md`, resume qué integraciones tiene el workspace y qué falta por completar. `USER.md` no se rellena de antemano a propósito: si deja de ser la plantilla, OpenClaw se salta el ritual. Las recomendaciones de apps del onboarding se desactivan (en un contenedor siempre salen vacías).
- **Herramientas de sincronización** (en `~/.local/bin`, se instalan una vez y quedan en el HOME): `rclone` (Dropbox, Google Drive…, con `rclone config`; se actualiza con `rclone selfupdate`) y Git con LFS. Sin configurar: identidades, remotos y tokens OAuth son tuyos.
- **Syncthing (opcional, `[Integraciones] Syncthing`):** sincroniza carpetas con tus dispositivos. **Todas viven en `~/Sync/<nombre>`**: es la carpeta por defecto de Syncthing en el workspace (se fija al arrancar si no la has cambiado), así que lo que aceptes desde el móvil o el portátil cae ahí. Una carpeta de Syncthing por vault de Obsidian, grafo de Logseq o carpeta de Joplin; no anides carpetas compartidas. Añade la app **Syncthing** para configurarlo desde el navegador (por el proxy autenticado de Coder; la GUI solo escucha en `127.0.0.1:8384`). Datos en `~/.local/state/syncthing`; se actualiza solo. `check-folder-sync <carpeta>` comprueba el estado de una carpeta. Regla: un solo motor de sincronización por carpeta (no mezclar Syncthing, `rclone bisync` y automatismos Git sobre el mismo árbol).
- **Notas: tres módulos independientes, Joplin, Obsidian y Logseq.** Cada uno con su interruptor en *Integraciones*, su MCP con su nombre (`joplin`, `obsidian`, `logseq`; en OpenClaw sus herramientas se ven como `joplin__…`, `obsidian__…` y `logseq__…`), sus ficheros en `~/.local/share/<módulo>-svc/` y su sección en `AGENTS.md`. Todo lo sincronizado vive en `~/Sync` (ver Syncthing). Joplin se describe más abajo.
  - **Con subagentes:** si la configuración de OpenClaw tiene el especialista `segundo-cerebro`, las notas son suyas. En cada arranque recibe `joplin__*`, `obsidian__*` y `logseq__*` de los módulos activos (sin las herramientas de borrar), sus rutas de búsqueda (`agents.entries.segundo-cerebro.memory.search.extraPaths`, no globales) y las reglas de cada módulo en una sección gestionada al final de su `AGENTS.md`. `main` las tiene denegadas y su `AGENTS.md` solo dice que delegue. El resto de la configuración del especialista no se toca. Sin `segundo-cerebro`, todo queda en `main`.
  - **Obsidian** (`Vaults de Obsidian`, por defecto `auto` = las carpetas de `~/Sync` con `.obsidian`) y **Logseq** (`Grafos de Logseq`, por defecto `auto` = las carpetas de `~/Sync` con `logseq/config.edn`; solo grafos **en Markdown**, no los de base de datos). También admiten rutas dentro del HOME separadas por comas, con o sin `auto`. Se leen al conectar: lo que llega después por Syncthing entra sin reiniciar.
  - Los dos usan [obsidian-mcp](https://github.com/StevenStavrakis/obsidian-mcp) 2.0.1 sobre los ficheros (sin la app): leer, buscar, crear y editar, y **mover o renombrar actualizando los enlaces** (`[[nota]]`, `[[nota|alias]]`, `[[nota#sección]]`, `![[nota]]`, enlaces Markdown y, en Logseq, `#[[nota]]` y `[texto]([[nota]])`; no toca el código). Las ediciones llevan control de versión (`etag`/`if_match`): si Syncthing cambió la nota, se rechaza y el agente vuelve a leer. En Logseq, un pequeño intermediario (`logseq-svc/proxy.mjs`) presenta las herramientas como `logseq_*` y oculta las de etiquetas, que las escribirían como frontmatter YAML (en Logseq van en `tags::` o como `#etiqueta`).
  - **Búsqueda por significado:** las carpetas se añaden a `memory.search.extraPaths` (embeddings de Ocabra, `evergreen`; entran en el siguiente arranque). En Logseq solo `pages/` y `journals/`; las carpetas ocultas no se indexan. Tus propias entradas de `extraPaths` se conservan.
  - En cada carpeta se añade a `.stignore` (local, no se sincroniza) `/.obsidian-mcp` (papelera y transacciones del MCP); en Logseq se crea además `.obsidian` vacía, que obsidian-mcp exige, y también se excluye.
  - obsidian-mcp se eligió tras comparar en un contenedor con `mcpvault` (mueve notas pero no actualiza ningún enlace), `obsidian-brain` (rompe enlaces Markdown y reescribe enlaces dentro de código; su Dataview necesita Obsidian abierto) y `matryca-logseq` (no renombra páginas; es un sistema de wiki propio que se solapa con la memoria de OpenClaw).
- **Joplin (opcional, `[Integraciones] Joplin`):** MCP de tus notas de Joplin. Dos modos en `Sincronización de Joplin`:
  - **Carpeta de Syncthing** (sin Joplin Server): en tus dispositivos, Joplin sincroniza con el destino *Sistema de archivos* en una carpeta compartida por Syncthing; en el workspace esa carpeta es `Carpeta de Joplin` (por defecto `~/Sync/Joplin`) y Joplin CLI se configura solo (`sync.target` 2), sin contraseña ni paso manual. Es el formato interno de Joplin: no lo edites a mano. Si usas cifrado de extremo a extremo en Joplin, desbloquéalo una vez en una terminal con `joplin e2ee decrypt`.
  - **Joplin Server**: Indica `[Joplin] Servidor` y `[Joplin] Usuario` y, tras crear el workspace, ejecuta **`openclaw-joplin-setup`** en una terminal: pide la contraseña (no va en los parámetros de Coder), la guarda en `~/.joplin-server-config` (600) y hace el primer sync. Joplin CLI mantiene una Data API solo en `127.0.0.1:41184` y sincroniza cada 5 min; `joplin-mcp` la usa. Para crear notas en un cuaderno usa `joplin use "<cuaderno>"` y luego `mknote`: `parent_id` exige el UUID, no el título.
  - Contexto de MakeSpace (`assistant_persona.md`) en una sección gestionada al final de `~/.openclaw/workspace/AGENTS.md`, entre marcadores `<!-- makespace:begin/end -->`. `SOUL.md`, `IDENTITY.md` y el resto de `AGENTS.md` no se tocan.
- **Modelos de NVIDIA (opcional, en *Opciones avanzadas* → `Modelos de NVIDIA`):** con una API key de [build.nvidia.com](https://build.nvidia.com/settings/api-keys) se activa el proveedor `nvidia` integrado de OpenClaw (Nemotron 3 Ultra, Nemotron 3.5, Kimi K2.6… con catálogo vivo), además de Ocabra. La clave vive solo en `~/.openclaw/.env` y se borra si quitas el parámetro. Para usarlo por defecto: `[OpenClaw] Modelo por defecto` = `nvidia/nvidia/nemotron-3-ultra-550b-a55b`. **Privacidad:** es un servicio externo gratuito y NVIDIA puede guardar y usar lo que le envíes (conversaciones, ficheros, resultados de herramientas); no lo uses con datos personales, de terceros o confidenciales. Ocabra sigue siendo el que se usa para voz, embeddings e imágenes.
- **Escritorio para el agente (experimental, en *Opciones avanzadas*):** OpenClaw tiene un escritorio XFCE propio que puede ver y manejar con su herramienta `computer` (ratón, teclado, ventanas, accesibilidad y un Chromium aislado). El gateway arranca y supervisa un TigerVNC solo en loopback (`desktop.host.managed`) al primer uso y lo para cuando nadie lo usa; el plugin `cua-computer` lo controla. Lo ves (y puedes intervenir) en el panel **Desktop** de la OpenClaw UI; si tocas mientras el agente actúa, os pisáis. Los paquetes (TigerVNC + XFCE mínimo, ~50) se instalan con apt en el script de herramientas, en paralelo. Necesita un modelo con visión (`recomendado-sota` lo es) y consume bastante contexto: cada acción manda una captura. Si has elegido el perfil de herramientas `coding`, añade `computer` a `tools.alsoAllow`. Al desactivarlo se apagan el escritorio y el plugin.
- **Telegram (opcional):** `[Telegram] Token del bot` conecta OpenClaw a tu bot de @BotFather. Con `[Telegram] IDs de usuario permitidos` solo esos usuarios pueden escribirle (allowlist). Sin IDs se usa emparejamiento: `openclaw pairing approve telegram <CODIGO>`, y el primero aprobado queda como owner. En grupos solo responde si lo mencionan.
- **Uso de memoria:**
  - Un único bus de sesión D-Bus por workspace (`DBUS_SESSION_BUS_ADDRESS=unix:path=/tmp/dbus-session/bus`, lo arranca el startup script). Sin él, cada consulta al llavero (p. ej. `gh auth status`) lanzaba un `dbus-daemon` que nunca se cerraba: cientos de procesos y más de 1 GB en unas horas.
  - `mcp.sessionIdleTtlMs` = 15 min (si no lo has configurado): OpenClaw mantiene un juego de servidores MCP por sesión; las sesiones sin uso lo liberan y lo vuelven a arrancar al retomarlas.
  - Plugin `github` desactivado por defecto (comprueba `gh auth status` cada pocos segundos). Para usarlo: `openclaw config set plugins.entries.github.enabled true`; la plantilla respeta lo que pongas.
- Home persistente en `/home/coder` (volumen Docker).
- Labels `com.centurylinklabs.watchtower.*` para actualizaciones con Watchtower.

## Creación rápida en Coder
- Crea el workspace y, cuando termine el arranque (el primero tarda 2-3 minutos por la instalación), pulsa **OpenClaw UI**. También tienes terminal (SSH/consola web); no hay escritorio gráfico ni code-server.
- `[OpenClaw] Auto-iniciar servicio`: arranca OpenClaw al iniciar.
- `[OpenClaw] Directorio de trabajo`: directorio desde el que se ejecuta OpenClaw (por defecto el HOME).
- `[Integraciones] Syncthing` / `[Integraciones] Joplin`: integraciones opcionales (ver arriba).
- `[OpenClaw] Modelo por defecto`: `auto` por defecto, que usa `recomendado-sota` de Ocabra (alias del mejor modelo de chat disponible) o, si no existe, el de mayor capacidad del catálogo vivo; también acepta `provider/model`.
- `Provisionar API key Ocabra automáticamente`: genera una key de 30 días si no aportas una.
- `TF_VAR_ocabra_endpoint_base_url`: base URL OpenAI-compatible de Ocabra por defecto.

## Conectar el móvil
1. Activa **`[OpenClaw] Acceso desde el móvil`** en los parámetros del workspace, al crearlo o después en *Settings → Parameters → Update*.
2. Pulsa la app **Conectar móvil**: muestra el QR y confirma que el gateway es accesible desde Internet.
3. En la app oficial de OpenClaw: *Settings → Gateway* (u *Onboarding → Scan QR*) y escanea el QR. Se vincula sola. El código es de un solo uso, caduca en unos minutos y con *Generar código nuevo* sale otro.

Cómo funciona:
- El checkbox crea una app de Coder **pública y oculta** (`openclaw-gateway`) que apunta directamente al gateway (`:3333`). Coder no permite marcar un puerto como público desde Terraform; una app con `share = "public"` es el equivalente.
- El QR codifica el *setup code* de `openclaw qr` con la URL `wss://openclaw-gateway--<workspace>--<owner>.<host-coder>/openclaw` (`plugins.entries.device-pair.config.publicUrl`).
- El gateway queda accesible desde Internet, protegido por su token y por el emparejamiento de dispositivos. `gateway.trustedProxies` en loopback hace que ese tráfico se atribuya al cliente real y se trate como remoto. La UI del navegador no cambia: sigue entrando por `loopback-proxy` como conexión local.
- Sin el checkbox, el QR apunta al puerto compartido `wss://3333--main--<workspace>--<owner>.<host-coder>`, que funciona si pones el **3333** en **Public** a mano desde el panel *Ports* de Coder.
- Para dejar de exponerlo, desactiva el checkbox. Los móviles ya vinculados se pueden revocar en *Configuración → Dispositivos* de la UI.

Para CLI o app de escritorio no hace falta hacer público nada: `coder port-forward <workspace> --tcp 18789:3333` y conecta a `ws://127.0.0.1:18789` con el token del gateway.

## Notas
- El arranque de OpenClaw es síncrono en startup: intenta dejar el gateway arriba antes de finalizar el arranque del workspace, lo que puede añadir 2-3 minutos al primer arranque del workspace.
- Los límites de `inotify` (`max_user_watches/max_user_instances/max_queued_events`) que necesita OpenClaw para evitar `EMFILE` no son por contenedor: se fijan en el host (`/etc/sysctl.d/99-inotify.conf`). El arranque avisa si están bajos.
- Si `openclaw` no está instalado y el autoarranque está activo, el template intenta instalarlo automáticamente con el instalador oficial.
- Tras el autoarranque, el template prueba salud operativa con `openclaw health` (best-effort) para detectar fallos tempranos del gateway.
- **Cómo funciona el acceso web**: la app `OpenClaw UI` no apunta al gateway (`:3333`) sino a `loopback-proxy` (`:13333`, script Node en `~/.local/bin`). El proxy reescribe Host/Origin a `127.0.0.1:3333` y elimina las cabeceras `X-Forwarded-*` que añade Coder, así que el gateway ve una conexión local: acepta el origen sin `allowedOrigins` y **auto-aprueba el pairing del navegador** (comportamiento documentado de OpenClaw para conexiones loopback directas). El token sigue siendo obligatorio y va en la URL de la app (`?token=`).
- Sin el proxy, el gateway trataba al navegador como remoto y cada navegador nuevo se quedaba en *"Approve this browser — openclaw devices approve …"*. `gateway.controlUi.dangerouslyDisableDeviceAuth` ya no existe en OpenClaw (inerte; `doctor --fix` lo borra), así que esa vía no sirve.
- Seguridad: el proxy solo escucha en `127.0.0.1` y solo se alcanza a través del proxy autenticado de Coder (app con sharing `owner`) o desde procesos del propio workspace, que ya pueden leer el token. Es la misma confianza que un `ssh -L` al gateway.
- La UI se sirve bajo `/openclaw` (`gateway.controlUi.basePath`), no en la raíz: como la URL de la app lleva `?token=`, Coder responde 307 a cualquier petición a `/` para añadir esa query, también al WebSocket, que la UI abre en `<basePath>`. En la raíz el WebSocket nunca se abría y la UI mostraba *"Gateway ocupado, reintentando…"*.
- La app usa subdominio (`subdomain=true`): la Control UI carga sus assets con rutas absolutas (`/assets/...`), que en modo ruta apuntarían al propio Coder. Requiere `CODER_WILDCARD_ACCESS_URL` configurado.
- En cada arranque el template retira `gateway.controlUi.allowedOrigins` y `dangerouslyAllowHostHeaderOriginFallback`, que ponían versiones anteriores. Con el proxy ya no hacen falta. `gateway.trustedProxies` se mantiene en loopback para el acceso del móvil y no afecta a la UI, porque el proxy quita las cabeceras `X-Forwarded-*`.
- El token del gateway se genera automáticamente (aleatorio) por workspace y se sincroniza en `gateway.auth.token`, de modo que `openclaw dashboard --no-open` y la app `OpenClaw UI` usan el mismo valor.
- El template fija `gateway.port` al puerto configurado del workspace (por defecto `3333`) para evitar desajustes del CLI con el puerto `18789`.
- Si abres la UI desde otro navegador/perfil (o en modo privado) se empareja de nuevo automáticamente; puedes limpiar entradas viejas con `openclaw devices list` / `openclaw devices remove <id>`.
- El template puede autoprovisionar la credencial API de Ocabra (`OCABRA_KEY`), con su propio toggle en el formulario.
- El template crea `auth-profiles.json` con el perfil `ocabra:manual`.
- El template descubre el catálogo vivo de Ocabra mediante `/v1/models` o `/models`; no mantiene un roster estático.
- Cuando está disponible `/model/info` (LiteLLM), enriquece automáticamente capacidades, tokens y costes por modelo.
- El template rellena `agents.defaults.models` con esos modelos para que aparezcan en el selector de agentes.
- El template asegura `agents.list` con entrada `id: "main"` para que los cambios de modelo en la UI de agentes se marquen como modificados y el botón `Save` se habilite.
- Las capacidades de razonamiento, visión y audio se obtienen de la metadata del endpoint, con una detección conservadora por familia como respaldo.
- En modo `auto`, el modelo por defecto se elige entre los modelos realmente descubiertos priorizando las familias de mayor capacidad; también se puede indicar cualquier `provider/model` explícito.
- Si `[OpenClaw] Modelo por defecto` no incluye prefijo de provider, el template asume `ocabra/<modelo>`.
- Si el provider del modelo por defecto no está configurado (falta base URL), el template no fuerza ese modelo para evitar `Unknown model`.
- El template persiste `OPENAI_API_KEY` y `OPENAI_BASE_URL` en `~/.openclaw/.env`.
- El template deja Homebrew inicializado en `~/.profile` y `~/.bashrc` usando `eval "$($HOME/.linuxbrew/bin/brew shellenv)"`.
- El template no parchea los assets de `control-ui`; usa el flujo nativo de OpenClaw para tomar `?token` y guardarlo en `localStorage`.
- Puedes relanzar manualmente con `~/.local/bin/start-openclaw`.
- Si ejecutas `openclaw dashboard` en una terminal sin GUI, es normal ver "No GUI detected"; en Coder abre directamente el app `OpenClaw UI`.
- **Sin `privileged` ni Docker in Docker** (antes sí): un contenedor privilegiado da root en el host a quien tenga `sudo` dentro, y aquí lo tienen tanto el usuario como el propio agente (que podría ejecutar lo que le pida una inyección de prompt). OpenClaw no necesita Docker para la UI ni para el agente. Si necesitas Docker, usa `Developer`.
- Tras merge a `main`, ejecuta `coder templates push` para publicar el template en Coder.

