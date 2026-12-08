variable "image" {
  type        = string
  description = "Image built from deploy/novnc/Dockerfile"
}

# shortcut: registry creds end up in plain text in the job spec (Nomad UI/API); move to ACR scope map on node creds when possible.
variable "registry_username" {
  type = string
}

variable "registry_password" {
  type = string
}

variable "host" {
  type        = string
  description = "Internal Traefik host for noVNC"
}

variable "node_name" {
  type        = string
  description = "Node to pin to; the named docker volume lives there"
}

variable "basic_auth_users" {
  type        = string
  description = "htpasswd line(s) for Traefik basicauth, e.g. output of `htpasswd -nB admin`"
}

job "proton-bridge" {
  datacenters = ["dc1"]
  type        = "service"

  group "bridge" {
    count = 1

    # Named docker volume lives on one node; pin so vault/keychain survive restarts.
    constraint {
      attribute = "${node.unique.name}"
      value     = var.node_name
    }

    network {
      port "novnc" {
        to = 6080
      }
      # Node has only a private IP, so IMAP stays internal. 1144 = socat -> Bridge's 127.0.0.1:1143.
      port "imap" {
        static = 1143
        to     = 1144
      }
    }

    service {
      name     = "proton-bridge"
      provider = "nomad"
      port     = "novnc"

      # Internal entrypoint only (resolves to a private IP); never on public websecure.
      tags = [
        "traefik.enable=true",
        "traefik.http.routers.proton-bridge.entrypoints=websecureinternal",
        "traefik.http.routers.proton-bridge.rule=Host(`${var.host}`)",
        "traefik.http.routers.proton-bridge.middlewares=proton-bridge-auth",
        "traefik.http.middlewares.proton-bridge-auth.basicauth.users=${var.basic_auth_users}",
      ]

      check {
        type     = "tcp"
        interval = "30s"
        timeout  = "5s"
      }
    }

    task "bridge" {
      driver = "docker"

      config {
        image   = var.image

        auth {
          username = var.registry_username
          password = var.registry_password
        }
        ports   = ["novnc", "imap"]
        # Holds vault, cache and the pass/GPG keychain; losing it means logging in again.
        # A real docker named volume: plain `volumes = ["name:/path"]` binds a dir inside the alloc, wiped on stop.
        mount {
          type     = "volume"
          source   = "proton-bridge-data"
          target   = "/home/bridge"
          readonly = false
        }
      }

      resources {
        cpu    = 5000
        memory = 3000
      }

      restart {
        attempts = 3
        interval = "5m"
        delay    = "15s"
        mode     = "delay"
      }
    }
  }
}
