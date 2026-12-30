# .NET 10 comes from Ubuntu's own feed on 26.04, .NET 11 from the backports PPA.
FROM ubuntu:26.04

# Without pipefail, a failed "curl | bash" still counts as a successful build step.
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

ENV DEBIAN_FRONTEND=noninteractive

# 1. Base dependencies, CLI tools Claude Code relies on, and nftables for the firewall
RUN apt-get update && apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        gnupg \
        git \
        openssh-client \
        ripgrep \
        jq \
        build-essential \
        software-properties-common \
        nftables \
        util-linux \
    && rm -rf /var/lib/apt/lists/*

# 2. .NET 10 & .NET 11 SDKs
RUN add-apt-repository -y ppa:dotnet/backports \
    && apt-get update \
    && apt-get install -y --no-install-recommends \
        dotnet-sdk-10.0 \
        dotnet-sdk-11.0 \
    && rm -rf /var/lib/apt/lists/*

# 3. Node.js 24 & latest TypeScript
RUN curl -fsSL https://deb.nodesource.com/setup_24.x | bash - \
    && apt-get install -y --no-install-recommends nodejs \
    && npm install -g typescript \
    && rm -rf /var/lib/apt/lists/*

# 4. Rust, system-wide
ENV RUSTUP_HOME=/usr/local/rustup \
    CARGO_HOME=/usr/local/cargo \
    PATH=/usr/local/cargo/bin:$PATH

RUN curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --no-modify-path \
    && chmod -R a+w /usr/local/rustup /usr/local/cargo

# GitHub CLI, from GitHub's own package repository
RUN curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg \
        -o /usr/share/keyrings/githubcli-archive-keyring.gpg \
    && chmod 644 /usr/share/keyrings/githubcli-archive-keyring.gpg \
    && echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
        > /etc/apt/sources.list.d/github-cli.list \
    && apt-get update \
    && apt-get install -y --no-install-recommends gh \
    && rm -rf /var/lib/apt/lists/*

RUN gh extension install github/gh-stack \
    && gh skill install github/gh-stack

# 5. Non-root user. The Ubuntu image ships an "ubuntu" user on UID 1000; remove it so
#    "claude" can have your host UID and write to the mounted project folder.
ARG CLAUDE_UID=1000
RUN if id ubuntu >/dev/null 2>&1; then userdel -r ubuntu 2>/dev/null; fi; \
    useradd -m -s /bin/bash -u "${CLAUDE_UID}" claude \
    && mkdir -p /workspace /home/claude/.claude /home/claude/.ssh /home/claude/.config/gh \
    && chmod 700 /home/claude/.ssh \
    && chown -R claude:claude /workspace /home/claude

# GitHub's current SSH host keys, fetched over HTTPS so SSH can verify it's really GitHub
RUN curl -fsSL https://api.github.com/meta \
    | jq -er '.ssh_keys[] | "github.com " + .' > /etc/ssh/ssh_known_hosts

# 6. Claude Code, via the native installer. CLAUDE_CONFIG_DIR keeps all of its settings
#    and login in one folder, so one volume persists them.
ENV CLAUDE_CONFIG_DIR=/home/claude/.claude \
    PATH="/home/claude/.local/bin:${PATH}"
USER claude
RUN curl -fsSL https://claude.ai/install.sh | bash

# 7. Start as root only to load the firewall; the entrypoint then drops to "claude"
#    permanently, with no capabilities left to undo it.
USER root
COPY --chmod=0755 entrypoint.sh /usr/local/sbin/entrypoint.sh
WORKDIR /workspace
ENTRYPOINT ["/usr/local/sbin/entrypoint.sh"]
CMD ["claude"]
