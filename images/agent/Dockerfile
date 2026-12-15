# Kelos agent container: omp run unattended as a Kelos task pod.
# Layers on whichever language image bake points the `base` context at (the
# agent layer itself is language-independent).
# Dotfiles are NOT baked in: the image is agnostic to any particular dotfiles
# setup, and kelos_entrypoint.sh applies them at pod start from DOTFILES_URI.
# Kelos overrides ENTRYPOINT with /kelos_entrypoint.sh and sets WorkingDir to
# the cloned repo; it does NOT set RunAsUser on the agent container, so the USER
# directive at the bottom is what pins the runtime UID.
# Contract: https://github.com/kelos-dev/kelos/blob/main/docs/agent-image-interface.md

ARG BASE=base

FROM ${BASE}

USER root

# Kelos runs the git-clone init container and the agent container as the same
# UID (AgentUID, 61100) so both can read and write the workspace without
# ownership fixups; see "User ID" in the Kelos interface doc linked at the top.
# The image's own `user` takes that UID rather than a second account taking it,
# so the agent keeps the same name, home and tool paths as a workspace: MIX_HOME,
# HEX_HOME, CARGO_HOME and NPM_CONFIG_PREFIX all point under /home/user. Every
# file the language images handed to UID 1000 moves with it, wherever it lives,
# so a path the next language image adds needs no change here.
RUN groupmod --gid 61100 user \
    && usermod --uid 61100 --gid 61100 user \
    && find / -xdev \( -uid 1000 -o -gid 1000 \) -exec chown -h user:user {} + \
    && mv /run/user/1000 /run/user/61100

# Print mode exits 1 if a configured MCP server is still pending or has failed,
# rather than running the first turn without it (OMP_MCP_REQUIRE_READY, and
# "Headless/SDK" in mcp-runtime-lifecycle.md), so a missing server fails loudly
# instead of silently going missing.
ENV OMP_MCP_REQUIRE_READY=1

# Kelos runs this exact path with the task prompt as $1, overriding ENTRYPOINT.
COPY images/agent/kelos_entrypoint.sh /kelos_entrypoint.sh
RUN chmod 0755 /kelos_entrypoint.sh

# Kelos sets WorkingDir to the cloned repo; this is the fallback when no
# workspace is configured.
WORKDIR /home/user

# Numeric UID, not the name: Kelos sets RunAsUser on the init containers only,
# so this directive is what makes the agent process run as AgentUID 61100.
USER 61100
