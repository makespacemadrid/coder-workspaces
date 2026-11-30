# Base de tooling de desarrollo sin escritorio: Docker Engine, Node + CLIs de IA,
# utilidades de consola. La usan tanto templates headless (DeveloperCLI) como la
# base de escritorio (Desktop-KDE), para que la versión de Node y el set de CLIs
# de IA vivan en un solo sitio.
FROM codercom/example-base:ubuntu-noble

LABEL org.opencontainers.image.title="coder-mks-devtools-base" \
      org.opencontainers.image.description="Docker Engine + Node24/CLIs IA + utilidades de consola, sin escritorio" \
      org.opencontainers.image.source="https://github.com/makespacemadrid/coder-workspaces" \
      org.opencontainers.image.url="ghcr.io/makespacemadrid/coder-mks-devtools-base:latest"

USER root

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        build-essential \
        pkg-config \
        python3 python3-venv python3-pip pipx \
        jq \
        gnupg \
        git-lfs \
        pre-commit \
        dbus \
        cifs-utils \
        nfs-common \
        sshfs \
        fuse3 \
        libfuse2 \
        desktop-file-utils \
        dnsutils \
        net-tools \
        lsof \
        htop \
        ripgrep \
        fzf \
        bat \
        eza \
        tmux \
        direnv \
        yq \
        sqlite3 \
        zip unzip p7zip-full \
        command-not-found \
        bash-completion \
        nano \
        iputils-ping \
        byobu \
    && rm -rf /var/lib/apt/lists/*

# FUSE para permitir AppImages con allow_other (usado por templates de escritorio
# que heredan de esta base; inocuo en headless).
RUN echo "user_allow_other" > /etc/fuse.conf

# Chrome headless para las herramientas de navegador de los agentes. Vive en
# la base común para que Playwright y Chrome DevTools funcionen también en los
# templates sin escritorio (Developer y OpenClaw). En los escritorios KDE el
# mismo wrapper sirve tanto en modo visible como headless.
RUN install -m 0755 -d /etc/apt/keyrings && \
    curl -fsSL https://dl.google.com/linux/linux_signing_key.pub | gpg --dearmor -o /etc/apt/keyrings/google-chrome.gpg && \
    chmod a+r /etc/apt/keyrings/google-chrome.gpg && \
    echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/google-chrome.gpg] https://dl.google.com/linux/chrome/deb/ stable main" \
      | tee /etc/apt/sources.list.d/google-chrome.list > /dev/null && \
    apt-get update && \
    apt-get install -y --no-install-recommends google-chrome-stable && \
    rm -rf /var/lib/apt/lists/* && \
    if [ -x /opt/google/chrome/google-chrome ]; then \
      mv /usr/bin/google-chrome-stable /usr/bin/google-chrome-stable.real 2>/dev/null || true; \
      printf '%s\n' '#!/bin/sh' \
        'exec /opt/google/chrome/google-chrome --no-sandbox --disable-gpu-sandbox --disable-setuid-sandbox \' \
        '  --use-gl=angle --use-angle=swiftshader --enable-unsafe-swiftshader \' \
        '  --ignore-gpu-blocklist --disable-dev-shm-usage "$@"' \
        > /usr/bin/google-chrome-stable; \
      chmod +x /usr/bin/google-chrome-stable; \
      ln -sf google-chrome-stable /usr/bin/google-chrome 2>/dev/null || true; \
    fi

# Locales
RUN locale-gen es_ES.UTF-8 en_US.UTF-8 && \
    update-locale LANG=es_ES.UTF-8

ENV LANG=es_ES.UTF-8 \
    LC_ALL=es_ES.UTF-8

# Docker Engine y Docker Compose. Siempre instalado: si se arranca dockerd o no
# (DinD) es un coder_parameter del template, no una decisión de imagen.
RUN install -m 0755 -d /etc/apt/keyrings && \
    curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg && \
    chmod a+r /etc/apt/keyrings/docker.gpg && \
    echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo "$VERSION_CODENAME") stable" \
      | tee /etc/apt/sources.list.d/docker.list > /dev/null && \
    apt-get update && \
    apt-get install -y --no-install-recommends \
        docker-ce \
        docker-ce-cli \
        containerd.io \
        docker-buildx-plugin \
        docker-compose-plugin \
        docker-ce-rootless-extras \
        slirp4netns \
        fuse-overlayfs \
        uidmap \
    && rm -rf /var/lib/apt/lists/*

# GitHub CLI (repositorio oficial)
RUN install -m 0755 -d /etc/apt/keyrings && \
    curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg | gpg --dearmor -o /etc/apt/keyrings/githubcli-archive-keyring.gpg && \
    chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg && \
    echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
      | tee /etc/apt/sources.list.d/github-cli.list > /dev/null && \
    apt-get update && \
    apt-get install -y --no-install-recommends gh && \
    rm -rf /var/lib/apt/lists/*

# Node.js 24 LTS y el set común de CLIs de IA (igual para todos los templates:
# Developer/Designer/DeveloperAndroid ya no tienen subsets distintos).
RUN install -m 0755 -d /etc/apt/keyrings && \
    curl -fsSL https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key | gpg --dearmor -o /etc/apt/keyrings/nodesource.gpg && \
    echo "deb [signed-by=/etc/apt/keyrings/nodesource.gpg] https://deb.nodesource.com/node_24.x nodistro main" \
      | tee /etc/apt/sources.list.d/nodesource.list > /dev/null && \
    apt-get update && \
    apt-get install -y --no-install-recommends nodejs && \
    npm install -g --omit=dev --no-update-notifier --no-fund \
        pnpm \
        yarn \
        @playwright/mcp \
        chrome-devtools-mcp \
        @openai/codex \
        @anthropic-ai/claude-code \
        @google/gemini-cli \
        @continuedev/cli \
        @qwen-code/qwen-code && \
    npm cache clean --force && \
    rm -rf /var/lib/apt/lists/*

# Los MCP usan navegador visible cuando heredan una sesión gráfica y caen a
# headless en OpenCode Web/CLI y en los templates sin escritorio. Mantener esta
# decisión en launchers evita duplicar configuraciones por template.
RUN printf '%s\n' '#!/bin/sh' \
      'set -eu' \
      'if [ -z "${DISPLAY:-}" ] && [ -z "${WAYLAND_DISPLAY:-}" ]; then' \
      '  set -- --headless "$@"' \
      'fi' \
      'exec playwright-mcp --browser=chrome --executable-path=/usr/bin/google-chrome-stable "$@"' \
      > /usr/local/bin/mks-playwright-mcp && \
    printf '%s\n' '#!/bin/sh' \
      'set -eu' \
      'if [ -z "${DISPLAY:-}" ] && [ -z "${WAYLAND_DISPLAY:-}" ]; then' \
      '  set -- --headless "$@"' \
      'fi' \
      'exec chrome-devtools-mcp --executable-path=/usr/bin/google-chrome-stable "$@"' \
      > /usr/local/bin/mks-chrome-devtools-mcp && \
    chmod 0755 /usr/local/bin/mks-playwright-mcp /usr/local/bin/mks-chrome-devtools-mcp

ENV PIPX_HOME=/opt/pipx \
    PIPX_BIN_DIR=/opt/pipx/bin \
    PATH="/opt/pipx/bin:/usr/local/bin:${PATH}"

RUN mkdir -p /opt/pipx /opt/pipx/bin /opt/pipx/venvs && \
    chown -R 1000:1000 /opt/pipx && \
    mkdir -p /home/coder/.local && \
    ln -sfn /opt/pipx/bin /home/coder/.local/bin && \
    chown -R 1000:1000 /home/coder/.local
