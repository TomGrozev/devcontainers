terraform {
  required_providers {
    coder = {
      source  = "coder/coder"
      version = "~> 2.0"
    }
    kubernetes = {
      source = "hashicorp/kubernetes"
    }
  }
}

provider "coder" {}
provider "kubernetes" {
  config_path = var.use_kubeconfig ? "~/.kube/config" : null
}

data "coder_provisioner" "me" {}
data "coder_workspace" "me" {}
data "coder_workspace_owner" "me" {}

variable "use_kubeconfig" {
  type        = bool
  description = "Use ~/.kube/config (set true if Coder host runs outside the cluster)."
  default     = false
}

variable "namespace" {
  type        = string
  default     = "coder-workspaces"
  description = "Kubernetes namespace for workspace resources."
}

variable "r3_url" {
  type        = string
  default     = ""
  description = "r3 server URL for workspaces to register as clients of. Leave empty to skip r3 client setup."
}

variable "rex_tailscale_control_url" {
  type        = string
  default     = ""
  description = "Tailscale control server (such as a Headscale URL) the workspace's Rex server joins as device coder-<owner>-<workspace>. Leave empty to keep Rex off the tailnet."

  validation {
    # The URL is spliced into a single-quoted shell command in coder_script.rex.
    condition     = var.rex_tailscale_control_url == "" || can(regex("^https?://[A-Za-z0-9.:/_-]+$", var.rex_tailscale_control_url))
    error_message = "rex_tailscale_control_url must be empty or an http(s) URL of letters, digits and . : / _ -"
  }
}

// renovate: datasource=github-releases depName=filebrowser/filebrowser extractVersion=^v(?<version>.+)$
variable "filebrowser_version" {
  type        = string
  default     = "2.63.23"
  description = "File Browser release installed into each workspace by coder_script.filebrowser."
}

# ????????? Parameters ??????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????

data "coder_parameter" "language" {
  name         = "language"
  display_name = "Language"
  type         = "string"
  default      = "elixir"
  description  = "Language toolchain for the workspace image."
  mutable      = true
  order        = 1
  option {
    name  = "Elixir"
    value = "elixir"
  }
  option {
    name  = "Rust"
    value = "rust"
  }
}

data "coder_parameter" "image" {
  name         = "image"
  display_name = "Container Image"
  type         = "string"
  default      = ""
  description  = "Override the container image (defaults to the selected language)."
  mutable      = true
  order        = 2
}

data "coder_parameter" "repo" {
  name         = "repo"
  display_name = "Repository"
  type         = "string"
  default      = ""
  description  = "Git repo URL to clone (e.g. git@github.com:you/repo.git). Leave empty for no auto-clone."
  mutable      = true
  order        = 3
}

data "coder_parameter" "cpu" {
  name         = "cpu"
  display_name = "CPU"
  type         = "number"
  default      = "4"
  description  = "CPU limit (cores)."
  mutable      = true
  order        = 4
}

data "coder_parameter" "memory" {
  name         = "memory"
  display_name = "Memory"
  type         = "number"
  default      = "8"
  description  = "Memory limit (GiB)."
  mutable      = true
  order        = 5
}

data "coder_parameter" "home_volume_size" {
  name         = "home_volume_size"
  display_name = "Home Volume Size"
  type         = "number"
  default      = "20"
  description  = "Size of the /home/user persistent volume (GiB)."
  mutable      = false
  order        = 6
}

data "coder_parameter" "storage_class_name" {
  name         = "storage_class_name"
  display_name = "Storage Class"
  type         = "string"
  default      = ""
  description  = "Kubernetes StorageClass (empty = cluster default)."
  mutable      = false
  order        = 7
}

data "coder_parameter" "dotfiles_uri" {
  name         = "dotfiles_uri"
  display_name = "Dotfiles Repository URI"
  type         = "string"
  default      = "https://github.com/TomGrozev/dots"
  description  = "Git repository URL containing your dotfiles (applied via `coder dotfiles`)."
  mutable      = true
  order        = 8
}

data "coder_parameter" "git_name" {
  name         = "git_name"
  display_name = "Git Name"
  type         = "string"
  default      = ""
  description  = "Git user name for commits. Leave empty to use workspace owner name or existing git config."
  mutable      = true
  order        = 9
}

data "coder_parameter" "git_email" {
  name         = "git_email"
  display_name = "Git Email"
  type         = "string"
  default      = ""
  description  = "Git email for commits. Leave empty to use workspace owner email or existing git config."
  mutable      = true
  order        = 10
}

# ????????? Locals ??????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????

locals {
  workspace_name = "coder-${lower(data.coder_workspace.me.id)}"
  # Tailnet device name, unique across owners. A DNS label holds 63 bytes;
  # Coder allows 32 for each name, so a long pair is cut.
  rex_tailnet_hostname = trimsuffix(substr(lower("coder-${data.coder_workspace_owner.me.name}-${data.coder_workspace.me.name}"), 0, 63), "-")
  # Git identity: prefer explicit parameters, then workspace owner data, then fallbacks
  git_name  = coalesce(data.coder_parameter.git_name.value, data.coder_workspace_owner.me.full_name, data.coder_workspace_owner.me.name, "TomGrozev")
  git_email = coalesce(data.coder_parameter.git_email.value, data.coder_workspace_owner.me.email, "dev@coder.com")
  image     = data.coder_parameter.image.value != "" ? data.coder_parameter.image.value : "ghcr.io/tomgrozev/devcontainer-${data.coder_parameter.language.value}:latest"

  # Where `coder dotfiles` actually keeps its checkout: the CLI joins its global
  # config dir with the `--repo-dir` value (cli/dotfiles.go:
  # filepath.Join(cfgDir, dotfilesRepoDir); --repo-dir defaults to "dotfiles",
  # env CODER_DOTFILES_REPO_DIR). On Linux that config dir defaults to
  # ~/.config/coderv2, so the checkout lands at the path below — NOT the
  # ~/.coder/dotfiles this template used to assume, which nothing ever created:
  # the `-d "$DOTFILES_DIR/.git"` guard below then skipped silently and the sync
  # was a no-op. CODER_CONFIG_DIR is pinned to the same local on the container
  # (see the env block) so the CLI's choice and this sync cannot drift apart.
  dotfiles_config_dir = "/home/user/.config/coderv2"
  dotfiles_checkout   = "${local.dotfiles_config_dir}/dotfiles"

  # Hard-sync the dotfiles checkout to its upstream branch, then let
  # `coder dotfiles` re-apply it. The dotfiles repo's install.sh symlinks
  # ~/.gitconfig and friends into this checkout (and ~/.omp/agent/extensions
  # too), so ANY write to those files — a `git config --global` call, an edit
  # made from a workspace, a plugin install, an omp lock file — leaves the
  # checkout dirty, and the `git pull --ff-only` inside `coder dotfiles` then
  # refuses to run and silently re-applies the stale checkout instead, so the
  # dotfiles stop updating. This checkout is therefore kept as a mirror of the
  # remote: local changes are discarded, never applied. Shared by the startup
  # script and the Refresh Dotfiles button so the two cannot drift.
  dotfiles_sync = <<-EOT
    DOTFILES_DIR="${local.dotfiles_checkout}"
    if [ -d "$DOTFILES_DIR/.git" ]; then
      DOTFILES_BRANCH=$(git -C "$DOTFILES_DIR" rev-parse --abbrev-ref HEAD 2>/dev/null || echo master)
      DOTFILES_UPSTREAM="origin/$DOTFILES_BRANCH"
      git -C "$DOTFILES_DIR" fetch --prune origin || true
      git -C "$DOTFILES_DIR" reset --hard "$DOTFILES_UPSTREAM" || true
      git -C "$DOTFILES_DIR" clean -fd || true
    fi
  EOT
}

# ????????? Agent ?????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????

resource "coder_agent" "main" {
  arch = data.coder_provisioner.me.arch
  os   = "linux"

  startup_script = <<-EOT
    #!/bin/sh
    set -e

    # Pods from template versions before working_dir was set left ~/workspace
    # owned by root: runc creates a missing working directory as root after
    # mounting volumes. Replace it with a `user`-owned one. Renaming it in
    # place and removing it needs only write access to /home/user; moving its
    # entries out works because fsGroup makes it group-writable.
    if [ -d /home/user/workspace ] && [ ! -O /home/user/workspace ] && [ ! -e /home/user/workspace.root-owned ]; then
      if mv /home/user/workspace /home/user/workspace.root-owned \
        && mkdir /home/user/workspace \
        && find /home/user/workspace.root-owned -mindepth 1 -maxdepth 1 -exec mv -t /home/user/workspace {} + \
        && rmdir /home/user/workspace.root-owned; then
        echo "Replaced root-owned /home/user/workspace with one owned by $(id -un)"
      else
        echo "warning: could not replace root-owned /home/user/workspace; check it and /home/user/workspace.root-owned" >&2
      fi
    fi

    # Ensure common dirs exist on the freshly-mounted PVC
    mkdir -p /home/user/workspace /home/user/.local/bin /home/user/.local/share /home/user/.config /home/user/.ssh

    # Workspace safety for git (avoids dubious ownership errors) is supplied by
    # the base image's /etc/gitconfig and by the GIT_CONFIG_* env vars on the
    # deployment, NOT by a `git config --global` write here: ~/.gitconfig is a
    # symlink into the dotfiles checkout, so writing it would dirty that
    # checkout and block the dotfiles sync below.

    # Set git identity only if not already configured
    if [ -z "$(git config --global user.name)" ]; then
      git config --global user.name "${local.git_name}"
    fi
    if [ -z "$(git config --global user.email)" ]; then
      git config --global user.email "${local.git_email}"
    fi

    # Run language-specific bootstrap if present
    if [ -x /usr/local/share/devcontainer/bootstrap.sh ]; then
      /usr/local/share/devcontainer/bootstrap.sh
    fi

    # Clone the repo parameter if set and not already present
    REPO="${data.coder_parameter.repo.value}"
    if [ -n "$REPO" ]; then
      if [ ! -e "/home/user/workspace/.git" ]; then
        GIT_SSH_COMMAND="$GIT_SSH_COMMAND -o StrictHostKeyChecking=accept-new" \
          git clone "$REPO" /home/user/workspace || true
      fi
    fi

    # Apply dotfiles synchronously. Inlined here (rather than via the
    # coder/dotfiles module) so anything dotfiles write to ~/.zshenv is
    # guaranteed to be in place before the boot scripts below spawn their zsh
    # shells (zellij web, ompweb), which source it.
    # Always re-applies dotfiles on every workspace start.
    ${local.dotfiles_sync}
    GIT_SSH_COMMAND="$GIT_SSH_COMMAND -o StrictHostKeyChecking=accept-new" \
      coder dotfiles "${data.coder_parameter.dotfiles_uri.value}" -y 2>&1 | tee /home/user/.dotfiles.log || true

    # Register this workspace as an r3 client with the shared API key. Both
    # vars must be present: R3_URL is empty when r3 client setup is disabled,
    # and R3_API_KEY is empty until the r3-workspace-credentials Secret
    # exists. The key goes in on stdin and is never echoed. A failure here
    # (r3 down, key revoked) only warns — workspace startup must not depend
    # on r3.
    if [ -n "$R3_URL" ] && [ -n "$R3_API_KEY" ]; then
      printf '%s' "$R3_API_KEY" | npx --yes @hyperlogue/r3@latest login --api-key-stdin \
        || echo "warning: r3 login failed; this workspace will not act as an r3 client" >&2
    fi

    # The ompweb browser UI (kahme247/ompweb) is NOT installed here: it is a
    # standalone Node server (not an omp extension), run via npx by the Start
    # ompweb button as a plain daemon (npm cache lives on the PVC, so it
    # downloads once and stays warm). Remove the legacy
    # tau-mirror extension from older PVCs so it does not auto-load (non-fatal,
    # stdin-closed so any prompt fails fast instead of hanging startup).
    omp plugin uninstall --force tau-mirror </dev/null 2>/tmp/tau-uninstall.log || true

    # captain-miao config comes from the dotfiles: the shared config.toml, plus
    # (in this dev container) pooled mode enabled via install.sh writing
    # ~/.local/state/captain-miao/dashboard-overrides.json.
  EOT
}

# ????????? Persistent Volume Claim ???????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????

resource "kubernetes_persistent_volume_claim_v1" "home" {
  metadata {
    name      = "${local.workspace_name}-home"
    namespace = var.namespace
    labels = {
      "app.kubernetes.io/name"     = "${local.workspace_name}-home"
      "app.kubernetes.io/instance" = "${local.workspace_name}-home"
      "app.kubernetes.io/part-of"  = "coder"
      "com.coder.resource"         = "true"
      "com.coder.workspace.id"     = data.coder_workspace.me.id
      "com.coder.workspace.name"   = data.coder_workspace.me.name
      "com.coder.user.id"          = data.coder_workspace_owner.me.id
      "com.coder.user.username"    = data.coder_workspace_owner.me.name
    }
    annotations = {
      "com.coder.user.email" = data.coder_workspace_owner.me.email
    }
  }
  wait_until_bound = false
  spec {
    access_modes = ["ReadWriteOnce"]
    resources {
      requests = {
        storage = "${data.coder_parameter.home_volume_size.value}Gi"
      }
    }
    storage_class_name = data.coder_parameter.storage_class_name.value != "" ? data.coder_parameter.storage_class_name.value : null
  }
}

# ????????? Deployment ??????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????

resource "kubernetes_deployment_v1" "main" {
  count = data.coder_workspace.me.start_count

  depends_on = [
    kubernetes_persistent_volume_claim_v1.home
  ]

  wait_for_rollout = false

  metadata {
    name      = local.workspace_name
    namespace = var.namespace
    labels = {
      "app.kubernetes.io/name"     = "coder-workspace"
      "app.kubernetes.io/instance" = local.workspace_name
      "app.kubernetes.io/part-of"  = "coder"
      "com.coder.resource"         = "true"
      "com.coder.workspace.id"     = data.coder_workspace.me.id
      "com.coder.workspace.name"   = data.coder_workspace.me.name
      "com.coder.user.id"          = data.coder_workspace_owner.me.id
      "com.coder.user.username"    = data.coder_workspace_owner.me.name
    }
    annotations = {
      "com.coder.user.email" = data.coder_workspace_owner.me.email
    }
  }

  spec {
    replicas = 1

    selector {
      match_labels = {
        "app.kubernetes.io/name" = "coder-workspace"
      }
    }

    strategy {
      type = "Recreate"
    }

    template {
      metadata {
        labels = {
          "app.kubernetes.io/name"   = "coder-workspace"
          "com.coder.resource"       = "true"
          "com.coder.workspace.pod"  = "true"
          "com.coder.workspace.name" = data.coder_workspace.me.name
        }
      }

      spec {
        # Workspace pods need no Kubernetes API access: no ServiceAccount token.
        automount_service_account_token = false

        # Pod-level security context (rootless)
        security_context {
          run_as_user            = 1000
          run_as_group           = 1000
          run_as_non_root        = true
          fs_group               = 1000
          fs_group_change_policy = "Always"
          seccomp_profile {
            type = "RuntimeDefault"
          }
        }

        # Main workspace container
        # The init_script (from coder_agent.main) bootstraps the agent:
        # it downloads the coder CLI and runs "coder agent" which connects
        # to the Coder server. Source: Terraform provider agent docs example.
        container {
          name              = "dev"
          image             = local.image
          image_pull_policy = "Always"

          command = ["sh", "-c", coder_agent.main.init_script]

          # Set explicitly because runc creates a missing working directory as
          # root after mounting volumes: with ~/workspace here, a fresh PVC
          # would get a root-owned ~/workspace. /home/user is the mount point
          # and always exists; the startup script creates ~/workspace as `user`.
          working_dir = "/home/user"

          security_context {
            run_as_user                = 1000
            run_as_group               = 1000
            run_as_non_root            = true
            allow_privilege_escalation = false
            capabilities {
              drop = ["ALL"]
            }
          }

          env {
            name  = "CODER_AGENT_TOKEN"
            value = coder_agent.main.token
          }

          env {
            name  = "DEVCONTAINER"
            value = "true"
          }

          env {
            name  = "ZELLIJ_AUTOATTACH"
            value = "0"
          }

          # Pin the coder CLI's global config dir. `coder dotfiles` clones and
          # updates "<config dir>/dotfiles", so this is what keeps the checkout
          # path in `local.dotfiles_checkout` — used by the sync that runs before
          # `coder dotfiles` — exact rather than a guess about the CLI default.
          env {
            name  = "CODER_CONFIG_DIR"
            value = local.dotfiles_config_dir
          }

          # safe.directory via git's env-config mechanism, which git treats as
          # "command line" scope — the highest-precedence protected config, so
          # it covers the ownership check without persisting anything to disk.
          # The base image also writes it to /etc/gitconfig; this env form keeps
          # workspaces safe when the template runs an older published image.
          # (Writing `git config --global` at startup instead would dirty the
          # symlinked ~/.gitconfig inside the dotfiles checkout.)
          env {
            name  = "GIT_CONFIG_COUNT"
            value = "1"
          }
          env {
            name  = "GIT_CONFIG_KEY_0"
            value = "safe.directory"
          }
          env {
            name  = "GIT_CONFIG_VALUE_0"
            value = "*"
          }

          # r3 client setup: point the workspace at the r3 server. Omitted
          # entirely when r3_url is empty, which disables r3 client setup.
          dynamic "env" {
            for_each = var.r3_url != "" ? [var.r3_url] : []

            content {
              name  = "R3_URL"
              value = env.value
            }
          }

          # Shared r3 API key, from a Secret that is minted and sealed after
          # the r3 server is deployed in the workspace namespace (var.namespace).
          # optional = true lets workspaces start before it exists; the startup
          # script then skips r3 login.
          env {
            name = "R3_API_KEY"
            value_from {
              secret_key_ref {
                name     = "r3-workspace-credentials"
                key      = "api-key"
                optional = true
              }
            }
          }

          resources {
            requests = {
              cpu    = "1"
              memory = "2Gi"
            }
            limits = {
              cpu    = data.coder_parameter.cpu.value
              memory = "${data.coder_parameter.memory.value}Gi"
            }
          }

          volume_mount {
            name       = "home"
            mount_path = "/home/user"
            sub_path   = ""
          }
        }

        volume {
          name = "home"
          persistent_volume_claim {
            claim_name = kubernetes_persistent_volume_claim_v1.home.metadata[0].name
            read_only  = false
          }
        }

        affinity {
          pod_anti_affinity {
            preferred_during_scheduling_ignored_during_execution {
              weight = 1
              pod_affinity_term {
                topology_key = "kubernetes.io/hostname"
                label_selector {
                  match_expressions {
                    key      = "app.kubernetes.io/name"
                    operator = "In"
                    values   = ["coder-workspace"]
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}

# zellij web server + login token, started once at boot. The web server serves
# the mobile terminal (proxied via coder_app.zellij_web); login tokens are
# minted once and stashed on the PVC (zellij displays them only at creation),
# surfaced by coder_app.zellij_token. The script runs under zsh (via zsh -c)
# so the user's ~/.zshenv is sourced — zsh reads it for every invocation,
# not just interactive shells — and the daemonized web server (and every
# session it spawns) inherits the proper omp environment.
resource "coder_script" "zellij_web" {
  agent_id     = coder_agent.main.id
  display_name = "zellij web"
  icon         = "/icon/terminal.svg"
  run_on_start = true

  script = <<-EOT
    set -e

    # Run under zsh so ~/.zshenv is sourced (zsh reads it for every
    # invocation, including -c). The web server daemon — and every session
    # it spawns — inherits the user's proper omp environment instead of
    # the coder agent's bare one.
    zsh -c '
      set -e
      TOKEN_DIR=/home/user/.local/share/captain-miao
      mkdir -p "$TOKEN_DIR"

      # Mint the login token once (zellij only shows a token when it is created).
      if [ ! -s "$TOKEN_DIR/zellij-web.token" ]; then
        zellij web --create-token > "$TOKEN_DIR/zellij-web.token" 2>/dev/null || true
        chmod 600 "$TOKEN_DIR/zellij-web.token"
      fi

      # Daemonize the web server if not already answering.
      if ! curl -sf http://localhost:8082 >/dev/null 2>&1; then
        zellij web --ip 127.0.0.1 --port 8082 --daemonize
      fi
    '
  EOT
}

# ompweb: browser UI for the omp coding agent (kahme247/ompweb via npx; npm
# cache lives on the PVC so it downloads once and stays warm). Started once at
# boot as a standalone Node daemon on loopback :30177 (a plain HTTP server, not
# a pty session, so it does not belong in the miao pool), proxied via
# coder_app.ompweb. Runs under a zsh login shell so ~/.zshenv supplies PATH,
# the devcontainer yolo overlay (PI_CONFIG_FILES) and OMP_WEB_OMP_BIN, which
# ompweb and its omp children inherit. ompweb spawns its own fork build
# (ompweb-omp), not plain `omp` on PATH; setting OMP_WEB_OMP_BIN overrides the
# binary ompweb uses for sessions. Its chat sessions are ompweb's own children,
# not captain-miao launches. The :30177 health guard keeps it idempotent (one
# ompweb at a time).
resource "coder_script" "ompweb" {
  agent_id     = coder_agent.main.id
  display_name = "ompweb"
  icon         = "/icon/code.svg"
  run_on_start = true

  script = <<-EOT
    set -e
    if curl -sf http://localhost:30177/api/home >/dev/null 2>&1; then
      echo "ompweb is already running"
      exit 0
    fi
    # Fetch the runner before launch with OMP_WEB_OMP_BIN unset: an override
    # makes ompweb skip its own runner fetch at launch, and a missing runner
    # then fails ompweb's first bounded --version probe. A failed prefetch is
    # non-fatal.
    timeout 120 zsh -lc 'env -u OMP_WEB_OMP_BIN npx -y @kahme247/ompweb fetch-omp' >/tmp/ompweb-fetch.log 2>&1 || true
    # setsid detaches the daemon from this script's session so it survives the
    # script returning; nohup guards SIGHUP. OMP_WEB_NO_OPEN keeps ompweb from
    # trying to open a browser.
    setsid nohup zsh -lc 'cd /home/user/workspace && exec env OMP_WEB_NO_OPEN=1 npx -y @kahme247/ompweb --port 30177' >/tmp/ompweb.log 2>&1 </dev/null &
  EOT
}

# ompweb: browser UI for the omp coding agent. A standalone Node server running
# on loopback :30177 (started at boot by coder_script.ompweb as a plain daemon,
# not a miao pooled session), proxied via subdomain. Healthy only while that
# daemon is running.
resource "coder_app" "ompweb" {
  agent_id     = coder_agent.main.id
  slug         = "ompweb"
  display_name = "ompweb"
  icon         = "/icon/code.svg"
  url          = "http://localhost:30177"
  subdomain    = true
  share        = "owner"
  open_in      = "tab"

  healthcheck {
    url       = "http://localhost:30177/api/home"
    interval  = 5
    threshold = 6
  }
}

# Rex terminal server: a personal server (runs as user) that Rex for Mac reaches
# over `coder config-ssh` hosts (ssh://user@<host>). With
# rex_tailscale_control_url set it also joins that tailnet as device
# coder-<owner>-<workspace>. Started here so it outlives its sessions; a server that a
# connection autostarts exits ~10 s after the last session closes. `rex server
# start` is a no-op when one is running, so the tailnet flags only take effect
# at workspace start. The tailnet login is kept under /home/user (the PVC), so
# the one-time sign-in survives restarts. A Coder file secret at
# ~/.local/state/rex/ts-authkey (a reusable Headscale auth key) skips that
# sign-in; Rex takes the key only through --tailscale-auth-key-file, not from
# TS_AUTHKEY. The key stays out of ~/.config/rex: the dotfiles install links
# that directory into its checkout and cleans untracked files there, deleting
# the key before Rex reads it.
#
# A new Rex server keeps only a minimal env (HOME, PATH, LANG, TZ, SHELL, USER),
# so the container env set here and in the image never reaches Rex panes
# unless named with --env. Only static, non-secret vars pass: DEVCONTAINER
# (dotfiles mode detection, which picks the omp sandbox), R3_URL, and the
# image toolchain homes. Rex skips a name that is unset, so one list covers
# every image. Coder's agent token, git helpers and secrets stay out of the
# long-lived server env every pane inherits; omp reads its provider keys from
# files under ~/.config/omp-agent.
# ponytail: the toolchain homes mirror the image ENV lines by hand; a new image
# ENV var needs adding here.
resource "coder_script" "rex" {
  agent_id     = coder_agent.main.id
  display_name = "Rex"
  icon         = "/icon/terminal.svg"
  run_on_start = true

  script = <<-EOT
    set -e
    env_flags=
    for name in DEVCONTAINER R3_URL NPM_CONFIG_PREFIX MIX_HOME HEX_HOME RUSTUP_HOME CARGO_HOME; do
      env_flags="$env_flags --env $name"
    done
    key=/home/user/.local/state/rex/ts-authkey
    key_flag=
    if [ -s "$key" ]; then key_flag=" --tailscale-auth-key-file $key"; fi
    zsh -lc "cd /home/user/workspace && rex server start$env_flags${var.rex_tailscale_control_url == "" ? "" : " --tailscale --tailscale-control-url ${var.rex_tailscale_control_url} --tailscale-hostname ${local.rex_tailnet_hostname}$key_flag"}"
  EOT
}

# Restart ompweb: kills the running ompweb daemon (if any) and starts a fresh
# one on :30177. ompweb normally comes up at boot (coder_script.ompweb); this
# button is for picking up a new version or recovering a wedged process. Same
# standalone daemon as the boot script, with no captain-miao involvement.
resource "coder_app" "restart_ompweb" {
  agent_id     = coder_agent.main.id
  slug         = "restart-ompweb"
  display_name = "Restart ompweb"
  icon         = "/icon/code.svg"
  command      = <<-EOT
    set -e
    pkill -f '@kahme247/ompweb' 2>/dev/null || true
    # Wait for the port to free before relaunching.
    i=0
    while [ "$i" -lt 10 ] && curl -sf http://localhost:30177/api/home >/dev/null 2>&1; do
      i=$((i+1))
      sleep 1
    done
    # Pick up a new ompweb version's pinned runner before launch (see the boot
    # script); a failed prefetch is non-fatal.
    timeout 120 zsh -lc 'env -u OMP_WEB_OMP_BIN npx -y @kahme247/ompweb fetch-omp' >/tmp/ompweb-fetch.log 2>&1 || true
    setsid nohup zsh -lc 'cd /home/user/workspace && exec env OMP_WEB_NO_OPEN=1 npx -y @kahme247/ompweb --port 30177' >/tmp/ompweb.log 2>&1 </dev/null &
    i=0
    while [ "$i" -lt 30 ] && ! curl -sf http://localhost:30177/api/home >/dev/null 2>&1; do
      i=$((i+1))
      sleep 2
    done
    tail -n 5 /tmp/ompweb.log || true
    if curl -sf http://localhost:30177/api/home >/dev/null 2>&1; then
      echo "ompweb restarted — open the ompweb app."
    else
      echo "ompweb failed to start — see /tmp/ompweb.log"
    fi
    sleep 5
  EOT
  share        = "owner"
}

# Zellij web: mobile browser terminal, served by the boot-started zellij web
# server on loopback :8082. First visit asks for a token (see Zellij token).
resource "coder_app" "zellij_web" {
  agent_id     = coder_agent.main.id
  slug         = "zellij-web"
  display_name = "Zellij"
  icon         = "/icon/terminal.svg"
  url          = "http://localhost:8082"
  subdomain    = true
  share        = "owner"
  open_in      = "tab"

  healthcheck {
    url       = "http://localhost:8082"
    interval  = 5
    threshold = 6
  }
}

# Zellij token: shows the login token minted at boot (zellij never re-displays
# it). Copy it into the Zellij app once per device; it persists ~4 weeks.
resource "coder_app" "zellij_token" {
  agent_id     = coder_agent.main.id
  slug         = "zellij-token"
  display_name = "Zellij token"
  icon         = "/icon/terminal.svg"
  command      = "cat /home/user/.local/share/captain-miao/zellij-web.token 2>/dev/null || echo 'no token yet — the zellij web boot script mints one next start'"
  share        = "owner"
}

# File Browser: web file manager for the home volume. The pinned GitHub release
# is installed on the PVC, not in the image, so the app works with the image
# already published; a version stamp beside the binary prevents a re-download
# on every start. Upstream archived the project in 2026, so this pin is the
# final release and Renovate only updates it while releases exist. File Browser
# binds loopback and runs with auth disabled: Coder's owner-only app proxy
# authenticates every request before it reaches this port.
resource "coder_script" "filebrowser" {
  agent_id     = coder_agent.main.id
  display_name = "File Browser"
  icon         = "/icon/filebrowser.svg"
  run_on_start = true

  script = <<-EOT
    set -e

    PORT=13339
    VERSION="${var.filebrowser_version}"
    ARCH="${data.coder_provisioner.me.arch}"
    BIN=/home/user/.local/bin/filebrowser
    DB=/home/user/.local/share/filebrowser/filebrowser.db
    ASSET="linux-$ARCH-filebrowser.tar.gz"

    # Idempotent like the other boot daemons: the health endpoint is also the
    # already-running guard. Everything below changes the BoltDB, which a live
    # daemon keeps locked, so it all runs only when no server answers.
    if ! curl -sf "http://127.0.0.1:$PORT/health" >/dev/null 2>&1; then
      # A process that is alive but not answering still holds the database lock.
      pkill -f "$BIN --database" 2>/dev/null || true
      sleep 1

      mkdir -p /home/user/.local/bin "$(dirname "$DB")"

      # Reinstall only when the pinned version changes.
      if [ "$(cat "$BIN.version" 2>/dev/null)" != "$VERSION" ]; then
        curl -fsSL -o /tmp/filebrowser.tar.gz \
          "https://github.com/filebrowser/filebrowser/releases/download/v$VERSION/$ASSET"
        tar -xzf /tmp/filebrowser.tar.gz -C /home/user/.local/bin filebrowser
        chmod +x "$BIN"
        echo "$VERSION" > "$BIN.version"
        rm -f /tmp/filebrowser.tar.gz
      fi

      # The database holds the settings; init it once, then re-assert the
      # runtime config on every start so an edited database cannot drift from
      # this file.
      if [ ! -f "$DB" ]; then
        "$BIN" --database "$DB" config init >/dev/null
      fi
      "$BIN" --database "$DB" config set \
        --root /home/user --address 127.0.0.1 --port "$PORT" --auth.method=noauth >/dev/null

      # noauth signs every request in as user 1. A database without that user
      # answers 401, and the UI shows a login form that no credentials satisfy.
      # The password is unused while auth stays off, but store one so switching
      # the auth method later does not lock the account.
      if ! "$BIN" --database "$DB" users ls 2>/dev/null | awk '$1 == 1 {found = 1} END {exit !found}'; then
        PASS_FILE="$(dirname "$DB")/admin-password"
        if [ ! -s "$PASS_FILE" ]; then
          (umask 077 && od -An -N32 -tx1 /dev/urandom | tr -d ' \n' > "$PASS_FILE")
        fi
        "$BIN" --database "$DB" users add admin "$(cat "$PASS_FILE")" --perm.admin >/dev/null
      fi

      setsid nohup "$BIN" --database "$DB" >/tmp/filebrowser.log 2>&1 </dev/null &
    fi
  EOT
}

# File Browser app tile: the boot-started daemon on loopback :13339, served
# over Coder's authenticated subdomain proxy.
resource "coder_app" "filebrowser" {
  agent_id     = coder_agent.main.id
  slug         = "filebrowser"
  display_name = "File Browser"
  icon         = "/icon/filebrowser.svg"
  url          = "http://localhost:13339"
  subdomain    = true
  share        = "owner"
  open_in      = "tab"

  healthcheck {
    url       = "http://localhost:13339/health"
    interval  = 5
    threshold = 6
  }
}

# Refresh dotfiles: opens a terminal in the workspace UI and re-runs
# `coder dotfiles` to pull the latest and re-apply.
resource "coder_app" "refresh_dotfiles" {
  agent_id     = coder_agent.main.id
  slug         = "refresh-dotfiles"
  display_name = "Refresh Dotfiles"
  icon         = "/icon/dotfiles.svg"
  command      = <<-EOT
    ${local.dotfiles_sync}
    coder dotfiles "${data.coder_parameter.dotfiles_uri.value}" -y
  EOT
  share        = "owner"
}
