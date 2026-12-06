FROM debian:testing

RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \

    bash \
    build-essential \
    git \
    php-cli \
    sqlite3 \
    jq \

    tmux \
    rsync \
    lsof \

    iproute2 dnsutils \
    netcat-openbsd \
    curl \

    ca-certificates \

    && rm -rf /var/lib/apt/lists/*

ENV LANG=C.UTF-8

RUN groupadd --gid 1000 user \
    && useradd --uid 1000 --gid 1000 -m -s /bin/bash user \
    && mkdir -p /etc/opencode

RUN git config --system user.name "OpenCode Agent" \
    && git config --system user.email "opencode@agent.com"

USER user
RUN curl -fsSL https://opencode.ai/v2/install | bash -s -- --no-modify-path

USER root
RUN mv /home/user/.opencode/bin/opencode /usr/local/bin/opencode \
    && rm -rf /home/user/.opencode

USER user
WORKDIR /home/user/
