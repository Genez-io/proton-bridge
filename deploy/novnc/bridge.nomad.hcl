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
  description = "Node to pin to, so IMAP stays on a known node IP (data is on shared /mnt/storage)"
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

    # IMAP is published on the node IP; drop this to let it move (data follows via /mnt/storage).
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
        # Vault, cache and pass/GPG keychain on storage shared by all nodes, so any node can run it.
        volumes = ["/mnt/storage/proton-bridge:/home/bridge:rw"]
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
