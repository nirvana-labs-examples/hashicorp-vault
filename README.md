<div align="center">
  <a href="https://nirvanalabs.io">
    <img src="https://nirvanalabs.io/brand-kit/logo/nirvana-logo-color-black-text.svg" alt="Nirvana Labs" width="320" />
  </a>

  [Sign Up](https://nirvanalabs.io/sign-up) · [Docs](https://docs.nirvanalabs.io) · [API](https://docs.nirvanalabs.io/api) · [Examples](https://github.com/nirvana-labs-examples) · [Terraform](https://registry.terraform.io/providers/nirvana-labs/nirvana/latest) · [TypeScript SDK](https://www.npmjs.com/package/@nirvana-labs/nirvana) · [Go SDK](https://github.com/Nirvana-Labs/nirvana-go) · [CLI](https://github.com/nirvana-labs/nirvana-cli) · [MCP](https://www.npmjs.com/package/@nirvana-labs/nirvana-mcp)
</div>

---

# HashiCorp Vault on Nirvana Labs

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://assets.nirvanalabs.io/logos/dark-logo.svg">
  <source media="(prefers-color-scheme: light)" srcset="https://assets.nirvanalabs.io/logos/light-logo.svg">
  <img alt="Nirvana Labs" src="https://assets.nirvanalabs.io/logos/light-logo.svg" width="250">
</picture>

Terraform & Ansible example for deploying HashiCorp Vault for secrets management on Nirvana Labs.

## Architecture

- Single Vault server with Raft integrated storage
- TLS enabled with self-signed certificates
- Web UI enabled
- Systemd service with security hardening

## Prerequisites

- [Terraform](https://www.terraform.io/downloads.html) >= 1.0
- [Ansible](https://docs.ansible.com/ansible/latest/installation_guide/intro_installation.html) >= 2.9
- [Nirvana Labs API Key](https://console.nirvanalabs.io)
- SSH key pair

## Quick Start (Automated)

### 1. Configure Terraform

```bash
cd terraform

# Create terraform.tfvars
cat > terraform.tfvars << EOF
project_id     = "your-project-id"
ssh_public_key = "ssh-ed25519 AAAA... user@host"
EOF

# Set API key
export NIRVANA_LABS_API_KEY="your-api-key"
```

### 2. Deploy Infrastructure

```bash
terraform init
terraform apply
```

### 3. Generate Ansible Inventory

```bash
cd ..
chmod +x scripts/generate-inventory.sh
./scripts/generate-inventory.sh
```

### 4. Run Ansible Playbook

```bash
cd ansible
ansible-playbook playbook.yml
```

### 5. Initialize Vault

SSH into the server and initialize Vault:

```bash
ssh ubuntu@<PUBLIC_IP>

# Set environment variables
export VAULT_ADDR='https://127.0.0.1:8200'
export VAULT_SKIP_VERIFY=true

# Initialize Vault
vault operator init
```

**Important:** Save the 5 unseal keys and root token securely!

### 6. Unseal Vault

Vault starts sealed and requires 3 of 5 unseal keys:

```bash
vault operator unseal <key1>
vault operator unseal <key2>
vault operator unseal <key3>
```

### 7. Login to Vault

```bash
vault login <root-token>
```

Access the Web UI at `https://<PUBLIC_IP>:8200`

## Manual Installation

### 1. Install Vault

```bash
# Add HashiCorp GPG key
curl -fsSL https://apt.releases.hashicorp.com/gpg | sudo gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg

# Add repository
echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com $(lsb_release -cs) main" | sudo tee /etc/apt/sources.list.d/hashicorp.list

# Install Vault
sudo apt update && sudo apt install -y vault
```

### 2. Create Directories

```bash
sudo mkdir -p /opt/vault/{data,tls}
sudo mkdir -p /etc/vault.d
sudo mkdir -p /var/log/vault
sudo useradd --system --home /opt/vault --shell /bin/false vault
sudo chown -R vault:vault /opt/vault /etc/vault.d /var/log/vault
```

### 3. Generate TLS Certificates

```bash
sudo openssl genrsa -out /opt/vault/tls/vault.key 4096
sudo openssl req -new -x509 -days 365 \
  -key /opt/vault/tls/vault.key \
  -out /opt/vault/tls/vault.crt \
  -subj "/CN=$(hostname -I | awk '{print $1}')" \
  -addext "subjectAltName=DNS:localhost,IP:127.0.0.1,IP:$(hostname -I | awk '{print $1}')"
sudo chown vault:vault /opt/vault/tls/*
sudo chmod 600 /opt/vault/tls/vault.key
```

### 4. Configure Vault

```bash
sudo tee /etc/vault.d/vault.hcl << EOF
storage "raft" {
  path    = "/opt/vault/data"
  node_id = "vault-1"
}

listener "tcp" {
  address       = "0.0.0.0:8200"
  tls_cert_file = "/opt/vault/tls/vault.crt"
  tls_key_file  = "/opt/vault/tls/vault.key"
}

api_addr = "https://$(hostname -I | awk '{print $1}'):8200"
cluster_addr = "https://$(hostname -I | awk '{print $1}'):8201"
ui = true
disable_mlock = false
EOF
sudo chown vault:vault /etc/vault.d/vault.hcl
```

### 5. Create Systemd Service

```bash
sudo tee /etc/systemd/system/vault.service << EOF
[Unit]
Description=HashiCorp Vault
After=network-online.target
Requires=network-online.target

[Service]
Type=notify
User=vault
Group=vault
ExecStart=/usr/bin/vault server -config=/etc/vault.d/vault.hcl
ExecReload=/bin/kill -HUP \$MAINPID
KillSignal=SIGINT
Restart=on-failure
RestartSec=5
LimitNOFILE=65536
LimitMEMLOCK=infinity
AmbientCapabilities=CAP_IPC_LOCK

[Install]
WantedBy=multi-user.target
EOF
```

### 6. Start Vault

```bash
sudo systemctl daemon-reload
sudo systemctl enable vault
sudo systemctl start vault
```

## Usage Examples

### Store a Secret

```bash
vault kv put secret/myapp/config username="admin" password="s3cr3t"
```

### Retrieve a Secret

```bash
vault kv get secret/myapp/config
```

### Enable AppRole Auth

```bash
vault auth enable approle
vault write auth/approle/role/my-app \
    token_ttl=1h \
    token_max_ttl=4h \
    secret_id_ttl=10m
```

### Create a Policy

```bash
vault policy write my-policy - << EOF
path "secret/data/myapp/*" {
  capabilities = ["create", "read", "update", "delete", "list"]
}
EOF
```

## Production Considerations

1. **High Availability**: Deploy 3-5 nodes for HA using Raft consensus
2. **Auto-Unseal**: Use cloud KMS (AWS KMS, GCP KMS, Azure Key Vault)
3. **TLS Certificates**: Use proper CA-signed certificates
4. **Backup**: Regularly backup Raft snapshots
5. **Audit Logging**: Enable audit devices for compliance
6. **Network Security**: Restrict access to port 8200

## Ports

| Port | Description |
|------|-------------|
| 8200 | Vault API and UI (HTTPS) |
| 8201 | Vault cluster communication |

## Cleanup

```bash
cd terraform
terraform destroy
```

## Resources

- [Vault Documentation](https://www.vaultproject.io/docs)
- [Vault Tutorial](https://learn.hashicorp.com/vault)
- [Nirvana Labs Documentation](https://docs.nirvanalabs.io)
