// docker-bake.hcl — multi-image build manifest for devcontainers
// All pinned versions live here. Dockerfiles consume them via ARG (no defaults).
// Tags and labels are composed in HCL; no metadata-action needed.

// ── Version variables ──────────────────────────────────────────────────────

variable "VERSION" {
  default = ""
}
variable "GIT_SHA" {
  default = ""
}
variable "CREATED" {
  default = ""
}

variable "ELIXIR_VERSION" {
  default = "1.20.3"
}
variable "OTP_VERSION" {
  default = "28.5.0.5"
}
// Dated point release on purpose: Renovate cannot follow Ubuntu's dated tags
// safely, so this pin is bumped by hand. A stale base costs twice, because the
// apt RUN upgrades libc/libssl to the current point release while the base
// layer keeps shipping the old copies.
//
// The elixir stage also reads this pin, as
// hexpm/elixir:...-ubuntu-<pin>, and hexpm publishes only some Ubuntu points.
// Move this only to a point that hexpm has for the ELIXIR_VERSION and
// OTP_VERSION pair below.
variable "UBUNTU_VERSION" {
  default = "resolute-20260811.1"
}
variable "TZ" {
  default = "Australia/Sydney"
}
// renovate: datasource=github-releases depName=neovim/neovim extractVersion=^(?<version>.*)$
variable "NVIM_VERSION" {
  default = "v0.13.0"
}
// renovate: datasource=github-releases depName=dandavison/delta extractVersion=^(?<version>.*)$
variable "DELTA_VERSION" {
  default = "0.25.0"
}
// renovate: datasource=github-releases depName=BurntSushi/ripgrep extractVersion=^(?<version>.*)$
variable "RIPGREP_VERSION" {
  default = "16.0.0"
}
// renovate: datasource=github-releases depName=sharkdp/bat extractVersion=^v(?<version>.+)$
variable "BAT_VERSION" {
  default = "0.27.0"
}
// renovate: datasource=github-releases depName=can1357/oh-my-pi extractVersion=^v(?<version>.+)$
variable "OMP_VERSION" {
  default = "19.8.14"
}
// renovate: datasource=github-releases depName=zellij-org/zellij extractVersion=^v(?<version>.+)$
variable "ZELLIJ_VERSION" {
  default = "0.46.2"
}
// renovate: datasource=github-releases depName=oven-sh/bun extractVersion=^bun-v(?<version>.+)$
variable "BUN_VERSION" {
  default = "1.5.0"
}
// renovate: datasource=node-version depName=node
variable "NODE_VERSION" {
  default = "26.15.1"
}
// renovate: datasource=github-releases depName=sharkdp/fd extractVersion=^v(?<version>.+)$
variable "FD_VERSION" {
  default = "10.5.2"
}
// renovate: datasource=github-releases depName=hyperlogue/captain-miao extractVersion=^v(?<version>.+)$
variable "MIAO_VERSION" {
  default = "0.19.0"
}
// renovate: datasource=github-releases depName=sxyazi/yazi extractVersion=^v(?<version>.+)$
variable "YAZI_VERSION" {
  default = "26.9.1"
}
// renovate: datasource=deb depName=git-graph
variable "GIT_GRAPH_VERSION" {
  default = "0.9.1-1"
}
// renovate: datasource=github-releases depName=typst/typst extractVersion=^v(?<version>.+)$
variable "TYPST_VERSION" {
  default = "0.15.1"
}
// renovate: datasource=github-releases depName=lycheeverse/lychee extractVersion=^v(?<version>.+)$
variable "LYCHEE_VERSION" {
  default = "0.24.2"
}
// renovate: datasource=npm depName=markdownlint-cli2
variable "MDLINT_VERSION" {
  default = "0.25.0"
}
// renovate: datasource=forgejo-releases depName=forgejo-contrib/forgejo-cli registryUrl=https://codeberg.org
variable "FORGEJO_CLI_VERSION" {
  default = "v0.7.0"
}
// Rex terminal server, from Superlogical's apt repo (snapshot channel until a
// stable release exists). registryUrls live in .github/renovate.json.
// renovate: datasource=deb depName=rex
variable "REX_VERSION" {
  default = "1.1.0~alpha.3784"
}

// renovate: datasource=rust-version depName=rust
variable "RUST_VERSION" {
  default = "1.101.0"
}

// ── Target groups ──────────────────────────────────────────────────────────

group "all" {
  targets = ["base", "elixir", "rust", "agent-elixir", "agent-rust"]
}

// ── Common args ────────────────────────────────────────────────────────────

function "common_args" {
  params = []
  result = {
    UBUNTU_VERSION   = "${UBUNTU_VERSION}"
    TZ               = "${TZ}"
    NVIM_VERSION     = "${NVIM_VERSION}"
    DELTA_VERSION    = "${DELTA_VERSION}"
    RIPGREP_VERSION  = "${RIPGREP_VERSION}"
    BAT_VERSION      = "${BAT_VERSION}"
    OMP_VERSION      = "${OMP_VERSION}"
    BUN_VERSION      = "${BUN_VERSION}"
    NODE_VERSION     = "${NODE_VERSION}"
    ZELLIJ_VERSION   = "${ZELLIJ_VERSION}"
    FD_VERSION       = "${FD_VERSION}"
    MIAO_VERSION     = "${MIAO_VERSION}"
    YAZI_VERSION     = "${YAZI_VERSION}"
    GIT_GRAPH_VERSION = "${GIT_GRAPH_VERSION}"
    TYPST_VERSION    = "${TYPST_VERSION}"
    LYCHEE_VERSION   = "${LYCHEE_VERSION}"
    MDLINT_VERSION   = "${MDLINT_VERSION}"
    FORGEJO_CLI_VERSION = "${FORGEJO_CLI_VERSION}"
    REX_VERSION      = "${REX_VERSION}"
  }
}

// ── Common labels ──────────────────────────────────────────────────────────

function "common_labels" {
  params = [title, description]
  result = {
    "org.opencontainers.image.source"      = "https://github.com/TomGrozev/devcontainers"
    "org.opencontainers.image.revision"    = "${GIT_SHA}"
    "org.opencontainers.image.created"     = "${CREATED}"
    "org.opencontainers.image.version"     = "${VERSION}"
    "org.opencontainers.image.title"       = "${title}"
    "org.opencontainers.image.description" = "${description}"
  }
}

// ── Base image ─────────────────────────────────────────────────────────────

target "base" {
  dockerfile  = "images/base/Dockerfile"
  platforms   = ["linux/amd64", "linux/arm64"]
  args        = common_args()
  cache-from  = ["type=gha,scope=base"]
  cache-to    = ["type=gha,scope=base,mode=max"]

  labels = merge(
    common_labels("devcontainer-base", "Shared devcontainer base image: Ubuntu ${UBUNTU_VERSION}"),
    {}
  )

  tags = concat(
    ["ghcr.io/tomgrozev/devcontainer-base:latest"],
    VERSION != "" ? ["ghcr.io/tomgrozev/devcontainer-base:${VERSION}"] : [],
    GIT_SHA != "" ? ["ghcr.io/tomgrozev/devcontainer-base:sha-${substr(GIT_SHA, 0, 7)}"] : [],
    ["ghcr.io/tomgrozev/devcontainer-base:ubuntu-resolute"],
  )
}

// ── Elixir ─────────────────────────────────────────────────────────────────

target "elixir" {
  dockerfile  = "images/elixir/Dockerfile"
  platforms   = ["linux/amd64", "linux/arm64"]
  contexts    = { base = "target:base" }
  cache-from  = ["type=gha,scope=elixir"]
  cache-to    = ["type=gha,scope=elixir,mode=max"]
  args = merge(common_args(), {
    ELIXIR_VERSION = "${ELIXIR_VERSION}"
    OTP_VERSION    = "${OTP_VERSION}"
  })

  labels = merge(
    common_labels("devcontainer-elixir", "Elixir devcontainer — Elixir ${ELIXIR_VERSION}, OTP ${OTP_VERSION}"),
    {
      "dev.tomgrozev.toolchain.elixir" = "${ELIXIR_VERSION}"
      "dev.tomgrozev.toolchain.otp"    = "${OTP_VERSION}"
    }
  )

  tags = concat(
    ["ghcr.io/tomgrozev/devcontainer-elixir:latest"],
    VERSION != "" ? ["ghcr.io/tomgrozev/devcontainer-elixir:${VERSION}"] : [],
    GIT_SHA != "" ? ["ghcr.io/tomgrozev/devcontainer-elixir:sha-${substr(GIT_SHA, 0, 7)}"] : [],
    ["ghcr.io/tomgrozev/devcontainer-elixir:elixir-${regex_replace(ELIXIR_VERSION, "(\\d+\\.\\d+).*", "$1")}"],
    ["ghcr.io/tomgrozev/devcontainer-elixir:elixir-${ELIXIR_VERSION}-otp-${OTP_VERSION}"],
    VERSION != "" ? ["ghcr.io/tomgrozev/devcontainer-elixir:${VERSION}-elixir-${ELIXIR_VERSION}-otp-${OTP_VERSION}"] : [],
  )
}

// ── Rust ───────────────────────────────────────────────────────────────────

target "rust" {
  dockerfile  = "images/rust/Dockerfile"
  platforms   = ["linux/amd64", "linux/arm64"]
  contexts    = { base = "target:base" }
  cache-from  = ["type=gha,scope=rust"]
  cache-to    = ["type=gha,scope=rust,mode=max"]
  args = merge(common_args(), {
    RUST_VERSION = "${RUST_VERSION}"
  })

  labels = merge(
    common_labels("devcontainer-rust", "Rust devcontainer — Rust ${RUST_VERSION}"),
    {
      "dev.tomgrozev.toolchain.rust" = "${RUST_VERSION}"
    }
  )

  tags = concat(
    ["ghcr.io/tomgrozev/devcontainer-rust:latest"],
    VERSION != "" ? ["ghcr.io/tomgrozev/devcontainer-rust:${VERSION}"] : [],
    GIT_SHA != "" ? ["ghcr.io/tomgrozev/devcontainer-rust:sha-${substr(GIT_SHA, 0, 7)}"] : [],
    ["ghcr.io/tomgrozev/devcontainer-rust:rust-${regex_replace(RUST_VERSION, "(\\d+\\.\\d+).*", "$1")}"],
    ["ghcr.io/tomgrozev/devcontainer-rust:rust-${RUST_VERSION}"],
    VERSION != "" ? ["ghcr.io/tomgrozev/devcontainer-rust:${VERSION}-rust-${RUST_VERSION}"] : [],
  )
}

// ── Agent ──────────────────────────────────────────────────────────────────
//
// The agent layer is one Dockerfile over a variable base. Everything it adds —
// the Kelos entrypoint — is language-independent, so it layers on whichever
// language image bake points the `base` context at. Adding a language is a target
// that inherits `agent-elixir` and overrides `contexts.base` plus both cache
// scopes; the Dockerfile never changes.

target "agent-elixir" {
  dockerfile  = "images/agent/Dockerfile"
  platforms   = ["linux/amd64", "linux/arm64"]
  contexts    = { base = "target:elixir" }
  cache-from  = ["type=gha,scope=agent"]
  cache-to    = ["type=gha,scope=agent,mode=max"]
  args = common_args()

  labels = merge(
    common_labels("devcontainer-agent-elixir", "Unattended omp agent container on the Elixir language image — runs as UID 61100"),
    {
      "dev.tomgrozev.toolchain.omp" = "${OMP_VERSION}"
    }
  )

  tags = concat(
    ["ghcr.io/tomgrozev/devcontainer-agent-elixir:latest"],
    VERSION != "" ? ["ghcr.io/tomgrozev/devcontainer-agent-elixir:${VERSION}"] : [],
    GIT_SHA != "" ? ["ghcr.io/tomgrozev/devcontainer-agent-elixir:sha-${substr(GIT_SHA, 0, 7)}"] : [],
    ["ghcr.io/tomgrozev/devcontainer-agent-elixir:omp-${regex_replace(OMP_VERSION, "(\\d+\\.\\d+).*", "$1")}"],
    ["ghcr.io/tomgrozev/devcontainer-agent-elixir:omp-${OMP_VERSION}"],
    VERSION != "" ? ["ghcr.io/tomgrozev/devcontainer-agent-elixir:${VERSION}-omp-${OMP_VERSION}"] : [],
  )
}

// Rust agent: identical Dockerfile, pins, platforms and args, inherited from
// `agent-elixir`. The base context and the cache scope are restated: both agent
// targets export mode=max into one GHA backend, so a shared scope would let the
// last writer evict the other target's cache records.
target "agent-rust" {
  inherits = ["agent-elixir"]
  contexts = { base = "target:rust" }
  cache-from = ["type=gha,scope=agent-rust"]
  cache-to   = ["type=gha,scope=agent-rust,mode=max"]

  labels = merge(
    common_labels("devcontainer-agent-rust", "Unattended omp agent container on the Rust language image — runs as UID 61100"),
    {
      "dev.tomgrozev.toolchain.omp" = "${OMP_VERSION}"
    }
  )

  tags = concat(
    ["ghcr.io/tomgrozev/devcontainer-agent-rust:latest"],
    VERSION != "" ? ["ghcr.io/tomgrozev/devcontainer-agent-rust:${VERSION}"] : [],
    GIT_SHA != "" ? ["ghcr.io/tomgrozev/devcontainer-agent-rust:sha-${substr(GIT_SHA, 0, 7)}"] : [],
    ["ghcr.io/tomgrozev/devcontainer-agent-rust:omp-${regex_replace(OMP_VERSION, "(\\d+\\.\\d+).*", "$1")}"],
    ["ghcr.io/tomgrozev/devcontainer-agent-rust:omp-${OMP_VERSION}"],
    VERSION != "" ? ["ghcr.io/tomgrozev/devcontainer-agent-rust:${VERSION}-omp-${OMP_VERSION}"] : [],
  )
}
