output "vm_id" {
  description = "Vault VM ID"
  value       = nirvana_compute_vm.vault.id
}

output "vm_public_ip" {
  description = "Vault VM public IP"
  value       = nirvana_compute_vm.vault.public_ip
}

output "vm_private_ip" {
  description = "Vault VM private IP"
  value       = nirvana_compute_vm.vault.private_ip
}

output "vpc_id" {
  description = "VPC ID"
  value       = nirvana_networking_vpc.vault.id
}

output "vault_url" {
  description = "Vault API URL"
  value       = "https://${nirvana_compute_vm.vault.public_ip}:8200"
}
