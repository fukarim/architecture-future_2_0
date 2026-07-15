terraform {
  required_version = ">= 1.5.0"

  required_providers {
    yandex = {
      source  = "yandex-cloud/yandex"
      version = ">= 0.140.0, < 1.0.0"
    }
  }
}

provider "yandex" {
  cloud_id  = var.cloud_id
  folder_id = var.folder_id
  zone      = var.zone
}

locals {
  common_labels = {
    project     = var.project_name
    environment = var.environment
    managed_by  = "terraform"
  }
}

data "yandex_compute_image" "ubuntu" {
  family = var.image_family
}

resource "yandex_vpc_network" "main" {
  name   = "${var.project_name}-${var.environment}-network"
  labels = local.common_labels
}

resource "yandex_vpc_gateway" "egress" {
  name   = "${var.project_name}-${var.environment}-nat"
  labels = local.common_labels

  shared_egress_gateway {}
}

resource "yandex_vpc_route_table" "private" {
  name       = "${var.project_name}-${var.environment}-private-rt"
  network_id = yandex_vpc_network.main.id
  labels     = local.common_labels

  static_route {
    destination_prefix = "0.0.0.0/0"
    gateway_id         = yandex_vpc_gateway.egress.id
  }
}

resource "yandex_vpc_subnet" "public" {
  name           = "${var.project_name}-${var.environment}-public"
  zone           = var.zone
  network_id     = yandex_vpc_network.main.id
  v4_cidr_blocks = [var.public_subnet_cidr]
  labels         = local.common_labels
}

resource "yandex_vpc_subnet" "private" {
  name           = "${var.project_name}-${var.environment}-private"
  zone           = var.zone
  network_id     = yandex_vpc_network.main.id
  v4_cidr_blocks = [var.private_subnet_cidr]
  route_table_id = yandex_vpc_route_table.private.id
  labels         = local.common_labels
}

resource "yandex_vpc_security_group" "bastion" {
  name       = "${var.project_name}-${var.environment}-bastion-sg"
  network_id = yandex_vpc_network.main.id
  labels     = local.common_labels

  ingress {
    description    = "SSH only from administrator addresses"
    protocol       = "TCP"
    port           = 22
    v4_cidr_blocks = var.admin_cidrs
  }

  egress {
    description    = "Updates and administration"
    protocol       = "ANY"
    from_port      = 0
    to_port        = 65535
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "yandex_vpc_security_group" "portal" {
  name       = "${var.project_name}-${var.environment}-portal-sg"
  network_id = yandex_vpc_network.main.id
  labels     = local.common_labels

  ingress {
    description       = "SSH from bastion security group"
    protocol          = "TCP"
    port              = 22
    security_group_id = yandex_vpc_security_group.bastion.id
  }

  ingress {
    description       = "Network load balancer health checks"
    protocol          = "TCP"
    port              = var.application_port
    predefined_target = "loadbalancer_healthchecks"
  }

  ingress {
    description    = "Portal traffic through external NLB"
    protocol       = "TCP"
    port           = var.application_port
    v4_cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description    = "Package repositories and external APIs through NAT gateway"
    protocol       = "ANY"
    from_port      = 0
    to_port        = 65535
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "yandex_compute_disk" "portal_data" {
  count = var.portal_instance_count

  name   = "${var.project_name}-${var.environment}-data-${count.index + 1}"
  type   = var.data_disk_type
  zone   = var.zone
  size   = var.data_disk_size_gb
  labels = local.common_labels
}

resource "yandex_compute_instance" "portal" {
  count = var.portal_instance_count

  name                      = "${var.project_name}-${var.environment}-portal-${count.index + 1}"
  hostname                  = "portal-${count.index + 1}"
  platform_id               = var.platform_id
  zone                      = var.zone
  allow_stopping_for_update = true
  labels                    = local.common_labels

  resources {
    cores         = var.portal_cores
    memory        = var.portal_memory_gb
    core_fraction = var.core_fraction
  }

  boot_disk {
    auto_delete = true

    initialize_params {
      image_id = data.yandex_compute_image.ubuntu.id
      type     = var.disk_type
      size     = var.boot_disk_size_gb
    }
  }

  secondary_disk {
    disk_id     = yandex_compute_disk.portal_data[count.index].id
    device_name = "portal-data"
    mode        = "READ_WRITE"
    auto_delete = false
  }

  network_interface {
    subnet_id          = yandex_vpc_subnet.private.id
    nat                = false
    security_group_ids = [yandex_vpc_security_group.portal.id]
  }

  scheduling_policy {
    preemptible = var.preemptible
  }

  metadata = {
    ssh-keys           = "ubuntu:${var.ssh_public_key}"
    serial-port-enable = "0"
  }
}

resource "yandex_compute_instance" "bastion" {
  name                      = "${var.project_name}-${var.environment}-bastion"
  hostname                  = "bastion"
  platform_id               = var.platform_id
  zone                      = var.zone
  allow_stopping_for_update = true
  labels                    = local.common_labels

  resources {
    cores         = 2
    memory        = 2
    core_fraction = var.core_fraction
  }

  boot_disk {
    auto_delete = true

    initialize_params {
      image_id = data.yandex_compute_image.ubuntu.id
      type     = var.disk_type
      size     = 20
    }
  }

  network_interface {
    subnet_id          = yandex_vpc_subnet.public.id
    nat                = true
    security_group_ids = [yandex_vpc_security_group.bastion.id]
  }

  scheduling_policy {
    preemptible = var.preemptible
  }

  metadata = {
    ssh-keys           = "ubuntu:${var.ssh_public_key}"
    serial-port-enable = "0"
  }
}

resource "yandex_lb_target_group" "portal" {
  name   = "${var.project_name}-${var.environment}-portal-tg"
  labels = local.common_labels

  dynamic "target" {
    for_each = yandex_compute_instance.portal

    content {
      subnet_id = yandex_vpc_subnet.private.id
      address   = target.value.network_interface[0].ip_address
    }
  }
}

resource "yandex_lb_network_load_balancer" "portal" {
  name   = "${var.project_name}-${var.environment}-nlb"
  labels = local.common_labels

  listener {
    name        = "portal-http"
    port        = 80
    target_port = var.application_port
    protocol    = "tcp"

    external_address_spec {
      ip_version = "ipv4"
    }
  }

  attached_target_group {
    target_group_id = yandex_lb_target_group.portal.id

    healthcheck {
      name                = "portal-tcp-healthcheck"
      interval            = 5
      timeout             = 2
      unhealthy_threshold = 2
      healthy_threshold   = 2

      tcp_options {
        port = var.application_port
      }
    }
  }
}
