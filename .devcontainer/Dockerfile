FROM mcr.microsoft.com/devcontainers/base:ubuntu24.04

# Keep the lab small: Linux administration tools, no desktop/VNC/web server.
USER root
RUN apt-get update \
    && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
        acl \
        bash-completion \
        coreutils \
        findutils \
        git \
        grep \
        gzip \
        htop \
        less \
        man-db \
        nano \
        passwd \
        procps \
        shellcheck \
        sudo \
        tar \
        tree \
        unzip \
        util-linux \
        zip \
    && rm -rf /var/lib/apt/lists/*

USER vscode
