terraform {
  required_providers {
    nirvana = {
      source = "nirvana-labs/nirvana"
    }
  }
}

provider "nirvana" {}

# Create VPC for Vault
resource "nirvana_networking_vpc" "vault" {
  name        = var.vpc_name
  region      = var.region
  project_id  = var.project_id
  subnet_name = "${var.vpc_name}-subnet"
  tags        = var.tags
}

# Firewall rule - SSH access
resource "nirvana_networking_firewall_rule" "vault_ssh" {
  name                = "vault-ssh"
  vpc_id              = nirvana_networking_vpc.vault.id
  protocol            = "tcp"
  source_address      = "0.0.0.0/0"
  destination_address = nirvana_networking_vpc.vault.subnet.cidr
  destination_ports   = ["22"]
  tags                = var.tags
}

# Firewall rule - Vault API (HTTPS)
resource "nirvana_networking_firewall_rule" "vault_api" {
  name                = "vault-api"
  vpc_id              = nirvana_networking_vpc.vault.id
  protocol            = "tcp"
  source_address      = "0.0.0.0/0"
  destination_address = nirvana_networking_vpc.vault.subnet.cidr
  destination_ports   = ["8200"]
  tags                = var.tags
}

# Firewall rule - Vault Cluster (for HA setups)
resource "nirvana_networking_firewall_rule" "vault_cluster" {
  name                = "vault-cluster"
  vpc_id              = nirvana_networking_vpc.vault.id
  protocol            = "tcp"
  source_address      = nirvana_networking_vpc.vault.subnet.cidr
  destination_address = nirvana_networking_vpc.vault.subnet.cidr
  destination_ports   = ["8201"]
  tags                = var.tags
}

# Vault VM
resource "nirvana_compute_vm" "vault" {
  name              = var.vm_name
  project_id        = var.project_id
  region            = var.region
  subnet_id         = nirvana_networking_vpc.vault.subnet.id
  public_ip_enabled = true
  os_image_name     = var.os_image

  cpu_config = {
    vcpu = var.cpu_cores
  }

  memory_config = {
    size = var.memory_gb
  }

  boot_volume = {
    size = var.boot_volume_size
    type = "abs"
    tags = var.tags
  }

  ssh_key = {
    public_key = var.ssh_public_key
  }

  tags = var.tags
}
