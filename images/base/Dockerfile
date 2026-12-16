# Shared devcontainer base — system tools, CLI utilities, user setup
# Language toolchains layer on top via COPY --from or package managers.

# Build args (no defaults — docker-bake.hcl supplies all values)
ARG UBUNTU_VERSION
ARG TZ
# renovate: datasource=github-releases depName=neovim/neovim extractVersion=^(?<version>.*)$
ARG NVIM_VERSION
# renovate: datasource=github-releases depName=dandavison/delta extractVersion=^(?<version>.*)$
ARG DELTA_VERSION
# renovate: datasource=github-releases depName=BurntSushi/ripgrep extractVersion=^(?<version>.*)$
ARG RIPGREP_VERSION
# renovate: datasource=github-releases depName=sharkdp/bat extractVersion=^v(?<version>.+)$
ARG BAT_VERSION
# renovate: datasource=github-releases depName=can1357/oh-my-pi extractVersion=^v(?<version>.+)$
ARG OMP_VERSION
# renovate: datasource=github-releases depName=zellij-org/zellij extractVersion=^v(?<version>.+)$
ARG ZELLIJ_VERSION
# renovate: datasource=github-releases depName=oven-sh/bun extractVersion=^bun-v(?<version>.+)$
ARG BUN_VERSION
# renovate: datasource=node-version depName=node
ARG NODE_VERSION
# renovate: datasource=github-releases depName=sharkdp/fd extractVersion=^v(?<version>.+)$
ARG FD_VERSION
# renovate: datasource=github-releases depName=hyperlogue/captain-miao extractVersion=^v(?<version>.+)$
ARG MIAO_VERSION
# renovate: datasource=github-releases depName=sxyazi/yazi extractVersion=^v(?<version>.+)$
ARG YAZI_VERSION
# renovate: datasource=deb depName=git-graph
ARG GIT_GRAPH_VERSION
# renovate: datasource=github-releases depName=typst/typst extractVersion=^v(?<version>.+)$
ARG TYPST_VERSION
# renovate: datasource=github-releases depName=lycheeverse/lychee extractVersion=^v(?<version>.+)$
ARG LYCHEE_VERSION
# renovate: datasource=npm depName=markdownlint-cli2
ARG MDLINT_VERSION
# renovate: datasource=forgejo-releases depName=forgejo-contrib/forgejo-cli registryUrl=https://codeberg.org
ARG FORGEJO_CLI_VERSION
# renovate: datasource=deb depName=rex
ARG REX_VERSION

FROM ubuntu:${UBUNTU_VERSION}

# Only the args this stage needs before its first RUN are re-declared here.
# Every other version ARG is declared immediately above the RUN that first uses
# it: BuildKit folds an ARG into the cache key of every following RUN, so one
# pin bump here would otherwise evict every later layer.
ARG UBUNTU_VERSION
ARG TZ

ENV DEBIAN_FRONTEND=noninteractive \
    TZ=${TZ} \
    LANG=en_AU.UTF-8 \
    EDITOR=nvim \
    VISUAL=nvim \
    NPM_CONFIG_PREFIX=/home/user/.local \
    PATH="/home/user/.local/bin:${PATH}"

# System packages, locale, timezone, GitHub CLI
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt,sharing=locked \
    set -e \
    && apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl gpg \
    && curl -fsSL "https://keyserver.ubuntu.com/pks/lookup?op=get&search=0xF911AB184317630C59970973E363C90F8F1B6217" \
    | gpg --dearmor -o /usr/share/keyrings/git-core-ppa.gpg \
    && echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/git-core-ppa.gpg] https://ppa.launchpadcontent.net/git-core/ppa/ubuntu resolute main" \
    > /etc/apt/sources.list.d/git-core-ppa.list \
    && apt-get update \
    && apt-get install -y --no-install-recommends \
    less \
    file \
    git \
    procps \
    sudo \
    fzf \
    zsh \
    unzip \
    curl \
    ca-certificates \
    jq \
    locales \
    python3-pip \
    pipx \
    openssh-client \
    build-essential \
    gpg \
    gpg-agent \
    zoxide \
    xz-utils \
    poppler-utils \
    librsvg2-bin \
    imagemagick \
    fonts-inter \
    fonts-jetbrains-mono \
    fonts-noto-color-emoji \
    && git_version=$(git --version | awk '{print $3}') \
    && if ! dpkg --compare-versions "$git_version" ge 2.54; then \
         echo "git ${git_version} is older than 2.54 (config hooks need 2.54+)" >&2; exit 1; \
       fi \
    && sed -i 's/^# *en_AU.UTF-8/en_AU.UTF-8/' /etc/locale.gen \
    && locale-gen en_AU.UTF-8 \
    && ln -snf /usr/share/zoneinfo/${TZ} /etc/localtime \
    && echo ${TZ} > /etc/timezone \
    && curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg \
    | gpg --dearmor -o /usr/share/keyrings/githubcli-archive-keyring.gpg \
    && echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
    > /etc/apt/sources.list.d/github-cli.list \
    && apt-get update \
    && apt-get install -y --no-install-recommends gh \
    && rm -rf /tmp/* /var/tmp/*

# Runtime libraries for the Chromium build omp's browser tool drives (headless
# shell / Playwright's bundled chromium). Without them the browser binary aborts
# at startup on a missing shared object. Names are resolute's: the 64-bit time_t
# transition renamed several of these (`libatk1.0-0t64`, `libcups2t64`,
# `libasound2t64`, `libatspi2.0-0t64`) — the plain names no longer exist in the
# archive, so don't "simplify" them back.
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt,sharing=locked \
    set -e \
    && apt-get update \
    && apt-get install -y --no-install-recommends \
    libnss3 \
    libnspr4 \
    libatk1.0-0t64 \
    libatk-bridge2.0-0t64 \
    libatspi2.0-0t64 \
    libcups2t64 \
    libasound2t64 \
    libdrm2 \
    libgbm1 \
    libxkbcommon0 \
    libxcomposite1 \
    libxdamage1 \
    libxfixes3 \
    libxrandr2 \
    libpango-1.0-0 \
    libcairo2 \
    && rm -rf /tmp/* /var/tmp/*

# Create the workspace user. /home/dev is a link to the home because workspaces
# created before the rename from `dev` carry that path in their home volume:
# dotfiles symlinks, git config, shell history, tool caches. The link keeps
# every one of them resolving without rewriting the volume.
RUN userdel -r ubuntu \
    && (groupdel ubuntu 2>/dev/null || true) \
    && groupadd --gid 1000 user \
    && useradd --uid 1000 --gid 1000 --shell /bin/zsh --create-home user \
    && ln -s /home/user /home/dev \
    && echo "user ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/user \
    && chmod 0440 /etc/sudoers.d/user

# Install Neovim (multi-arch)
ARG TARGETARCH
ARG NVIM_VERSION
RUN case "${TARGETARCH}" in \
    amd64) NvimArch="x86_64" ;; \
    arm64) NvimArch="arm64" ;; \
    *) echo "Unsupported arch: ${TARGETARCH}" && exit 1 ;; \
    esac \
    && curl -fsSL -o /tmp/nvim.tar.gz \
    "https://github.com/neovim/neovim/releases/download/${NVIM_VERSION}/nvim-linux-${NvimArch}.tar.gz" \
    && tar -xzf /tmp/nvim.tar.gz -C /opt \
    && mv /opt/nvim-linux-${NvimArch} /opt/nvim \
    && ln -sf /opt/nvim/bin/nvim /usr/local/bin/nvim \
    && rm /tmp/nvim.tar.gz

# zsh skeleton, directories, ownership, Coder rootless pod support.
# The trailing safe.directory entry is written with `--system` so every user in
# the image gets it. A `--global` write would land in /root/.gitconfig, because
# this part of the build runs as root, and `user` never reads it. A bind mount or
# a re-owned workspace (host UID differs from the container user) then fails the
# ownership check with "dubious ownership".
USER root
RUN mkdir -p /etc/zsh \
    && printf '%s\n' \
    'zstyle ":completion:*" menu select' \
    'autoload -Uz compinit && compinit' \
    '[ -d "$HOME/workspace" ] && cd "$HOME/workspace"' \
    > /etc/zsh/zshrc \
    && chown root:root /etc/zsh/zshrc \
    && chmod 644 /etc/zsh/zshrc \
    && mkdir -p \
    /home/user/.config \
    /home/user/.local/bin \
    /run/user/1000/gnupg \
    && touch /etc/gitconfig && chown user:user /etc/gitconfig \
    && chown user:user /usr/local/bin \
    && chown -R user:user /home/user /run/user/1000 \
    && chsh -s /bin/zsh user \
    && git config --system --add safe.directory '*'

# Install bun (JavaScript runtime & toolkit)
ARG BUN_VERSION
RUN case "${TARGETARCH}" in \
    amd64) BunArch="x64" ;; \
    arm64) BunArch="aarch64" ;; \
    *) echo "Unsupported arch: ${TARGETARCH}" && exit 1 ;; \
    esac \
    && curl -fsSL -o /tmp/bun.zip \
    "https://github.com/oven-sh/bun/releases/download/bun-v${BUN_VERSION}/bun-linux-${BunArch}.zip" \
    && unzip -o /tmp/bun.zip -d /tmp/ \
    && mv /tmp/bun-linux-${BunArch}/bun /usr/local/bin/ \
    && chmod +x /usr/local/bin/bun \
    && rm -rf /tmp/bun*

# Node.js from the official release tarball, checked against the release's
# SHASUMS256.txt. Bun is not used as node: under that name it drops the first
# argument after an `-e` script and lacks node-only CLI flags, so scripts that
# work on a host with real node failed here. The tarball carries the matching
# npm and npx. --no-same-owner keeps the files root-owned rather than taking the
# UID the release was packed with, and --no-overwrite-dir leaves /usr/local/bin
# owned by the user. The C headers (65 MiB) are left out: node-gyp downloads
# them for the running version when a native addon builds.
USER root
ARG NODE_VERSION
RUN case "${TARGETARCH}" in \
    amd64) NodeArch="x64" ;; \
    arm64) NodeArch="arm64" ;; \
    *) echo "Unsupported arch: ${TARGETARCH}" && exit 1 ;; \
    esac \
    && NodeTar="node-v${NODE_VERSION}-linux-${NodeArch}.tar.xz" \
    && cd /tmp \
    && curl -fsSLO "https://nodejs.org/dist/v${NODE_VERSION}/${NodeTar}" \
    && curl -fsSL "https://nodejs.org/dist/v${NODE_VERSION}/SHASUMS256.txt" \
    | grep " ${NodeTar}\$" | sha256sum -c - \
    && tar -xJf "${NodeTar}" --no-same-owner --no-overwrite-dir \
    --strip-components=1 -C /usr/local --no-wildcards-match-slash \
    --exclude='node-v*/include' --exclude='node-v*/CHANGELOG.md' \
    --exclude='node-v*/LICENSE' --exclude='node-v*/README.md' \
    && rm -f "/tmp/${NodeTar}" \
    && node --version \
    && npm --version

# markdownlint-cli2 lints the Markdown these images exist to produce. Global
# installs honour NPM_CONFIG_PREFIX (the user's own prefix, set above), so it is
# overridden to put the tool in /usr/local beside node, root-owned.
ARG MDLINT_VERSION
RUN --mount=type=cache,target=/root/.npm \
    NPM_CONFIG_PREFIX=/usr/local npm install -g markdownlint-cli2@${MDLINT_VERSION} \
    && markdownlint-cli2 --version \
    && rm -rf /tmp/* /root/.npm/_logs

# Install delta (syntax-highlighting pager for git)
ARG DELTA_VERSION
RUN case "${TARGETARCH}" in \
    amd64) DeltaArch="x86_64-unknown-linux-musl" ;; \
    arm64) DeltaArch="aarch64-unknown-linux-gnu" ;; \
    *) echo "Unsupported arch: ${TARGETARCH}" && exit 1 ;; \
    esac \
    && curl -fsSL -o /tmp/delta.tar.gz \
    "https://github.com/dandavison/delta/releases/download/${DELTA_VERSION}/delta-${DELTA_VERSION}-${DeltaArch}.tar.gz" \
    && tar -xzf /tmp/delta.tar.gz -C /tmp/ \
    && mv /tmp/delta-${DELTA_VERSION}-${DeltaArch}/delta /usr/local/bin/ \
    && chmod +x /usr/local/bin/delta \
    && rm -rf /tmp/delta*

# Install ripgrep (fast search tool)
ARG RIPGREP_VERSION
RUN case "${TARGETARCH}" in \
    amd64) RgArch="x86_64"; RgLibc="unknown-linux-musl" ;; \
    arm64) RgArch="aarch64"; RgLibc="unknown-linux-gnu" ;; \
    *) echo "Unsupported arch: ${TARGETARCH}" && exit 1 ;; \
    esac \
    && curl -fsSL -o /tmp/ripgrep.tar.gz \
    "https://github.com/BurntSushi/ripgrep/releases/download/${RIPGREP_VERSION}/ripgrep-${RIPGREP_VERSION}-${RgArch}-${RgLibc}.tar.gz" \
    && tar -xzf /tmp/ripgrep.tar.gz -C /tmp/ \
    && mv /tmp/ripgrep-${RIPGREP_VERSION}-${RgArch}-${RgLibc}/rg /usr/local/bin/ \
    && chmod +x /usr/local/bin/rg \
    && rm -rf /tmp/ripgrep*

# Install bat (syntax-highlighting cat)
ARG BAT_VERSION
RUN case "${TARGETARCH}" in \
    amd64) BatArch="x86_64-unknown-linux-musl" ;; \
    arm64) BatArch="aarch64-unknown-linux-gnu" ;; \
    *) echo "Unsupported arch: ${TARGETARCH}" && exit 1 ;; \
    esac \
    && curl -fsSL -o /tmp/bat.tar.gz \
    "https://github.com/sharkdp/bat/releases/download/v${BAT_VERSION}/bat-v${BAT_VERSION}-${BatArch}.tar.gz" \
    && tar -xzf /tmp/bat.tar.gz -C /tmp/ \
    && mv /tmp/bat-v${BAT_VERSION}-${BatArch}/bat /usr/local/bin/ \
    && chmod +x /usr/local/bin/bat \
    && rm -rf /tmp/bat*

# Install zellij (terminal workspace)
ARG ZELLIJ_VERSION
RUN case "${TARGETARCH}" in \
    amd64) ZellijArch="x86_64-unknown-linux-musl" ;; \
    arm64) ZellijArch="aarch64-unknown-linux-musl" ;; \
    *) echo "Unsupported arch: ${TARGETARCH}" && exit 1 ;; \
    esac \
    && curl -fsSL -o /tmp/zellij.tar.gz \
    "https://github.com/zellij-org/zellij/releases/download/v${ZELLIJ_VERSION}/zellij-${ZellijArch}.tar.gz" \
    && tar -xzf /tmp/zellij.tar.gz -C /usr/local/bin/ \
    && chmod +x /usr/local/bin/zellij \
    && rm /tmp/zellij.tar.gz

# Install fd (modern find)
ARG FD_VERSION
RUN case "${TARGETARCH}" in \
    amd64) FdArch="x86_64-unknown-linux-musl" ;; \
    arm64) FdArch="aarch64-unknown-linux-gnu" ;; \
    *) echo "Unsupported arch: ${TARGETARCH}" && exit 1 ;; \
    esac \
    && curl -fsSL -o /tmp/fd.tar.gz \
    "https://github.com/sharkdp/fd/releases/download/v${FD_VERSION}/fd-v${FD_VERSION}-${FdArch}.tar.gz" \
    && tar -xzf /tmp/fd.tar.gz -C /tmp/ \
    && mv /tmp/fd-v${FD_VERSION}-${FdArch}/fd /usr/local/bin/ \
    && chmod +x /usr/local/bin/fd \
    && rm -rf /tmp/fd*

# Install yazi (terminal file manager) with its `ya` companion CLI
ARG YAZI_VERSION
RUN case "${TARGETARCH}" in \
    amd64) YaziArch="x86_64-unknown-linux-gnu" ;; \
    arm64) YaziArch="aarch64-unknown-linux-gnu" ;; \
    *) echo "Unsupported arch: ${TARGETARCH}" && exit 1 ;; \
    esac \
    && curl -fsSL -o /tmp/yazi.zip \
    "https://github.com/sxyazi/yazi/releases/download/v${YAZI_VERSION}/yazi-${YaziArch}.zip" \
    && unzip -o /tmp/yazi.zip -d /tmp/ \
    && mv /tmp/yazi-${YaziArch}/yazi /tmp/yazi-${YaziArch}/ya /usr/local/bin/ \
    && chmod +x /usr/local/bin/yazi /usr/local/bin/ya \
    && yazi --version \
    && rm -rf /tmp/yazi*

# Install typst (typesetting engine for documentation and PDF output)
ARG TYPST_VERSION
RUN case "${TARGETARCH}" in \
    amd64) TypstArch="x86_64" ;; \
    arm64) TypstArch="aarch64" ;; \
    *) echo "Unsupported arch: ${TARGETARCH}" && exit 1 ;; \
    esac \
    && curl -fsSL -o /tmp/typst.tar.xz \
    "https://github.com/typst/typst/releases/download/v${TYPST_VERSION}/typst-${TypstArch}-unknown-linux-musl.tar.xz" \
    && tar -xJf /tmp/typst.tar.xz -C /tmp/ \
    && mv /tmp/typst-${TypstArch}-unknown-linux-musl/typst /usr/local/bin/ \
    && chmod +x /usr/local/bin/typst \
    && typst --version \
    && rm -rf /tmp/typst*

# Install lychee (link checker for documentation). Each release publishes a
# .sha256 beside the tarball, so verify it before extracting; the tarball keeps
# its upstream name so the checksum file's recorded name matches.
ARG LYCHEE_VERSION
RUN case "${TARGETARCH}" in \
    amd64) LycheeArch="x86_64" ;; \
    arm64) LycheeArch="aarch64" ;; \
    *) echo "Unsupported arch: ${TARGETARCH}" && exit 1 ;; \
    esac \
    && curl -fsSL -o /tmp/lychee-${LycheeArch}-unknown-linux-musl.tar.gz \
    "https://github.com/lycheeverse/lychee/releases/download/lychee-v${LYCHEE_VERSION}/lychee-${LycheeArch}-unknown-linux-musl.tar.gz" \
    && curl -fsSL -o /tmp/lychee-${LycheeArch}-unknown-linux-musl.tar.gz.sha256 \
    "https://github.com/lycheeverse/lychee/releases/download/lychee-v${LYCHEE_VERSION}/lychee-${LycheeArch}-unknown-linux-musl.tar.gz.sha256" \
    && (cd /tmp && sha256sum -c lychee-${LycheeArch}-unknown-linux-musl.tar.gz.sha256) \
    && tar -xzf /tmp/lychee-${LycheeArch}-unknown-linux-musl.tar.gz -C /tmp/ \
    && mv /tmp/lychee-${LycheeArch}-unknown-linux-musl/lychee /usr/local/bin/ \
    && chmod +x /usr/local/bin/lychee \
    && lychee --version \
    && rm -rf /tmp/lychee*

# Install fj (Forgejo CLI, the gh/glab equivalent). Upstream publishes no
# checksum for these flat tarballs, so the pinned version is the only anchor.
ARG FORGEJO_CLI_VERSION
RUN case "${TARGETARCH}" in \
    amd64) FjArch="x86_64" ;; \
    arm64) FjArch="aarch64" ;; \
    *) echo "Unsupported arch: ${TARGETARCH}" && exit 1 ;; \
    esac \
    && curl -fsSL -o /tmp/fj.tar.gz \
    "https://codeberg.org/forgejo-contrib/forgejo-cli/releases/download/${FORGEJO_CLI_VERSION}/forgejo-cli-${FjArch}-linux.tar.gz" \
    && tar -xzf /tmp/fj.tar.gz -C /usr/local/bin/ \
    && chmod +x /usr/local/bin/fj \
    && fj version \
    && rm /tmp/fj.tar.gz

# Coder rootless pod support: replace su with passthrough wrapper
USER root
RUN mv /usr/bin/su /usr/bin/su.real && \
    ln -sf /usr/bin/su.real /usr/sbin/su.real 2>/dev/null || true
COPY shared/su-wrapper.sh /usr/bin/su
USER user

# Coder rootless pod support: replace sudo with passthrough wrapper
USER root
RUN mv /usr/bin/sudo /usr/bin/sudo.real
COPY shared/sudo-wrapper.sh /usr/bin/sudo
USER user

# Install omp (Oh My Pi coding agent, multi-arch)
ARG OMP_VERSION
RUN case "${TARGETARCH}" in \
    amd64) OmpArch="x64" ;; \
    arm64) OmpArch="arm64" ;; \
    *) echo "Unsupported arch: ${TARGETARCH}" && exit 1 ;; \
    esac \
    && curl -fsSL -o /usr/local/bin/omp \
    "https://github.com/can1357/oh-my-pi/releases/download/v${OMP_VERSION}/omp-linux-${OmpArch}" \
    && chmod +x /usr/local/bin/omp \
    && omp --version

# Install captain-miao (agent session manager): `miao` (dashboard) and
# `miao-server` (per-host daemon hosting the libshpool pty pool). The daemon's
# `launch`/`attach`/`daemon ensure` entrypoints are what the Coder template's
# Start buttons drive; both binaries are published per-arch in the same release.
ARG MIAO_VERSION
RUN case "${TARGETARCH}" in \
    amd64) MiaoTriple="x86_64-unknown-linux-gnu" ;; \
    arm64) MiaoTriple="aarch64-unknown-linux-gnu" ;; \
    *) echo "Unsupported arch: ${TARGETARCH}" && exit 1 ;; \
    esac \
    && curl -fsSL -o /tmp/miao-server.tar.gz \
    "https://github.com/hyperlogue/captain-miao/releases/download/v${MIAO_VERSION}/miao-server-v${MIAO_VERSION}-${MiaoTriple}.tar.gz" \
    && tar -xzf /tmp/miao-server.tar.gz -C /tmp/ \
    && mv /tmp/miao-server /usr/local/bin/ \
    && chmod +x /usr/local/bin/miao-server \
    && rm -f /tmp/miao-server.tar.gz \
    && curl -fsSL -o /tmp/miao.tar.gz \
    "https://github.com/hyperlogue/captain-miao/releases/download/v${MIAO_VERSION}/miao-bundled-all-server-v${MIAO_VERSION}-${MiaoTriple}.tar.gz" \
    && tar -xzf /tmp/miao.tar.gz -C /tmp/ \
    && mv "/tmp/miao-bundled-all-server-v${MIAO_VERSION}-${MiaoTriple}/miao" /usr/local/bin/ \
    && chmod +x /usr/local/bin/miao \
    && rm -rf /tmp/miao-bundled-all-server-v${MIAO_VERSION}-${MiaoTriple} /tmp/miao.tar.gz

# The home directory, not ~/workspace: Coder mounts the home volume over
# /home/user, and runc creates a missing working directory as root after
# mounting volumes, which would leave a root-owned ~/workspace on the volume.
WORKDIR /home/user

# git-graph (git history visualizer): Debian binary package, not in Ubuntu
# resolute. Fetched from the forky pool instead. Its deps (libc6 >= 2.39,
# libgcc-s1, libgit2-1.9 >= 1.9.0) resolve from resolute (libgit2-1.9 is 1.9.1).
# Renovate: datasource=deb, suite=forky, see .github/renovate.json.
USER root
ARG GIT_GRAPH_VERSION
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt,sharing=locked \
    set -e \
    && apt-get update \
    && curl -fsSL -o /tmp/git-graph.deb \
        "https://deb.debian.org/debian/pool/main/g/git-graph/git-graph_${GIT_GRAPH_VERSION}_${TARGETARCH}.deb" \
    && apt-get install -y --no-install-recommends /tmp/git-graph.deb \
    && rm -f /tmp/git-graph.deb \
    && git-graph --version

# Rex terminal server (personal mode; coder_script.rex in the template starts
# it). The apt pin outranks the unrelated Perl package also named `rex`.
# The package also installs the xterm-rex terminfo and the ssh TERM fallback;
# its systemd units stay unused since the container has no init.
ARG REX_VERSION
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt,sharing=locked \
    set -e \
    && install -d -m 0755 /etc/apt/keyrings \
    && curl -fsSL -o /etc/apt/keyrings/rex-archive-keyring.gpg \
        https://pkgs.superlogical.com/rex/keys/rex-archive-keyring.gpg \
    && chmod 0644 /etc/apt/keyrings/rex-archive-keyring.gpg \
    && printf 'Types: deb\nURIs: https://pkgs.superlogical.com/rex/apt\nSuites: snapshot\nComponents: main\nSigned-By: /etc/apt/keyrings/rex-archive-keyring.gpg\n' \
        > /etc/apt/sources.list.d/rex.sources \
    && printf 'Package: rex\nPin: origin pkgs.superlogical.com\nPin-Priority: 1001\n' \
        > /etc/apt/preferences.d/rex \
    && apt-get update \
    && apt-get install -y --no-install-recommends "rex=${REX_VERSION}" \
    && rex version
USER user

# Default command keeps the container alive when run bare (Coder overrides
# this with the agent init script).
CMD ["tail", "-f", "/dev/null"]

