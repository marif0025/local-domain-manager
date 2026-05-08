function Get-DomainsFromNginx {
    param([string]$Distro)

    if (-not $Distro) {
        return @()
    }

    $scannerScriptFile = Join-Path $script:CertDir "scan-nginx-domains.sh"

    $scannerScript = @'
#!/usr/bin/env bash

set -euo pipefail

for file in /etc/nginx/sites-enabled/* /etc/nginx/sites-available/*; do
  [ -f "$file" ] || continue

  filename="$(basename "$file")"

  if [ "$filename" = "default" ]; then
    continue
  fi

  if ! grep -q "server_name" "$file"; then
    continue
  fi

  server_name="$(grep -m1 -E "server_name[[:space:]]+" "$file" | sed -E "s/^[[:space:]]*server_name[[:space:]]+//; s/;//")"
  primary_domain="$(echo "$server_name" | awk '{print $1}')"

  if [ -z "$primary_domain" ]; then
    continue
  fi

  port="$(grep -m1 -E "proxy_pass[[:space:]]+http://127\.0\.0\.1:[0-9]+" "$file" | sed -E "s#.*127\.0\.0\.1:([0-9]+).*#\1#")"

  if [ -z "$port" ]; then
    continue
  fi

  ssl="false"
  if grep -q "listen 443 ssl" "$file"; then
    ssl="true"
  fi

  enabled="false"
  if [ -L "/etc/nginx/sites-enabled/$filename" ] || [ -f "/etc/nginx/sites-enabled/$filename" ]; then
    enabled="true"
  fi

  printf "%s|%s|%s|%s|%s|%s\n" "$primary_domain" "$port" "$ssl" "$enabled" "$file" "$filename"
done
'@

    Write-LinuxScript -Path $scannerScriptFile -Content $scannerScript

    $raw = wsl -d $Distro -- bash "/mnt/c/local-certs/scan-nginx-domains.sh"

    Remove-Item $scannerScriptFile -ErrorAction SilentlyContinue

    $items = @()

    foreach ($line in $raw) {
        $line = $line.Trim()

        if (-not $line) {
            continue
        }

        $parts = $line.Split("|")

        if ($parts.Count -lt 6) {
            continue
        }

        $items += [PSCustomObject]@{
            domain  = $parts[0]
            port    = $parts[1]
            ssl     = $parts[2]
            enabled = $parts[3]
            config  = $parts[4]
            file    = $parts[5]
            distro  = $Distro
            url     = "https://$($parts[0])"
        }
    }

    return @(
        $items |
            Sort-Object domain, enabled -Descending |
            Group-Object domain |
            ForEach-Object { $_.Group[0] } |
            Sort-Object domain
    )
}

function Invoke-NginxSetup {
    param(
        [string]$Domain,
        [string]$Port,
        [string]$Distro,
        [System.Windows.Forms.TextBox]$LogBox
    )

    $bashScriptFile = Join-Path $script:CertDir "setup-$Domain.sh"

    $bashScriptTemplate = @'
#!/usr/bin/env bash

set -euo pipefail

DOMAIN="__DOMAIN__"
PORT="__PORT__"

CERT_SRC="/mnt/c/local-certs/__DOMAIN__.pem"
KEY_SRC="/mnt/c/local-certs/__DOMAIN__-key.pem"

SSL_CERT="/etc/nginx/ssl/__DOMAIN__.pem"
SSL_KEY="/etc/nginx/ssl/__DOMAIN__-key.pem"

SITE_AVAILABLE="/etc/nginx/sites-available/__DOMAIN__"
SITE_ENABLED="/etc/nginx/sites-enabled/__DOMAIN__"

echo "------------------------------------------------------------"
echo "WSL/Nginx setup"
echo "------------------------------------------------------------"
echo "Domain: $DOMAIN"
echo "Port:   $PORT"
echo

if ! command -v nginx >/dev/null 2>&1; then
  echo "Error: nginx is not installed in WSL."
  echo "Install it with:"
  echo "  sudo apt update && sudo apt install nginx -y"
  exit 1
fi

if [[ ! -f "$CERT_SRC" ]]; then
  echo "Error: certificate file not found:"
  echo "  $CERT_SRC"
  exit 1
fi

if [[ ! -f "$KEY_SRC" ]]; then
  echo "Error: certificate key file not found:"
  echo "  $KEY_SRC"
  exit 1
fi

echo "Copying SSL certificate files..."
sudo mkdir -p /etc/nginx/ssl

sudo cp "$CERT_SRC" "$SSL_CERT"
sudo cp "$KEY_SRC" "$SSL_KEY"

sudo chmod 644 "$SSL_CERT"
sudo chmod 600 "$SSL_KEY"

echo "Ensuring Nginx WebSocket map exists..."

if ! sudo nginx -T 2>/dev/null | grep -Fq 'map $http_upgrade $connection_upgrade'; then
  sudo tee /etc/nginx/conf.d/websocket-map.conf >/dev/null <<'MAPEOF'
map $http_upgrade $connection_upgrade {
    default upgrade;
    '' close;
}
MAPEOF
  echo "Created /etc/nginx/conf.d/websocket-map.conf"
else
  echo "WebSocket map already exists."
fi

echo "Writing Nginx site config:"
echo "  $SITE_AVAILABLE"

sudo tee "$SITE_AVAILABLE" >/dev/null <<'NGINXEOF'
server {
    listen 80;
    server_name __DOMAIN__ *.__DOMAIN__;

    return 301 https://$host$request_uri;
}

server {
    listen 443 ssl;
    server_name __DOMAIN__ *.__DOMAIN__;

    ssl_certificate /etc/nginx/ssl/__DOMAIN__.pem;
    ssl_certificate_key /etc/nginx/ssl/__DOMAIN__-key.pem;

    location / {
        proxy_pass http://127.0.0.1:__PORT__;

        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection $connection_upgrade;

        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto https;

        proxy_read_timeout 86400;
        proxy_send_timeout 86400;
    }
}
NGINXEOF

echo "Enabling Nginx site..."
sudo ln -sf "$SITE_AVAILABLE" "$SITE_ENABLED"

echo "Testing Nginx config..."
sudo nginx -t

echo "Reloading Nginx..."
if command -v systemctl >/dev/null 2>&1 && systemctl is-system-running >/dev/null 2>&1; then
  sudo systemctl reload nginx
else
  sudo service nginx reload
fi

echo
echo "Nginx setup complete for:"
echo "  https://__DOMAIN__"
echo "  https://en.__DOMAIN__"
echo "  https://pt-br.__DOMAIN__"
echo "  https://zh-cn.__DOMAIN__"
'@

    $bashScript = $bashScriptTemplate.Replace("__DOMAIN__", $Domain).Replace("__PORT__", $Port)
    Write-LinuxScript -Path $bashScriptFile -Content $bashScript

    wsl -d $Distro -- bash "/mnt/c/local-certs/setup-$Domain.sh" | ForEach-Object {
        Add-Log $LogBox $_
    }
}

function Invoke-NginxDelete {
    param(
        [string]$Domain,
        [string]$Distro,
        [System.Windows.Forms.TextBox]$LogBox
    )

    $deleteScriptFile = Join-Path $script:CertDir "delete-$Domain.sh"

    $deleteScriptTemplate = @'
#!/usr/bin/env bash

set -euo pipefail

DOMAIN="__DOMAIN__"

SITE_AVAILABLE="/etc/nginx/sites-available/__DOMAIN__"
SITE_ENABLED="/etc/nginx/sites-enabled/__DOMAIN__"

SSL_CERT="/etc/nginx/ssl/__DOMAIN__.pem"
SSL_KEY="/etc/nginx/ssl/__DOMAIN__-key.pem"

echo "Removing Nginx site..."
sudo rm -f "$SITE_ENABLED"
sudo rm -f "$SITE_AVAILABLE"

echo "Removing SSL cert files from WSL..."
sudo rm -f "$SSL_CERT"
sudo rm -f "$SSL_KEY"

echo "Testing Nginx config..."
sudo nginx -t

echo "Reloading Nginx..."
if command -v systemctl >/dev/null 2>&1 && systemctl is-system-running >/dev/null 2>&1; then
  sudo systemctl reload nginx
else
  sudo service nginx reload
fi

echo "Deleted __DOMAIN__ from WSL/Nginx."
'@

    $deleteScript = $deleteScriptTemplate.Replace("__DOMAIN__", $Domain)
    Write-LinuxScript -Path $deleteScriptFile -Content $deleteScript

    wsl -d $Distro -- bash "/mnt/c/local-certs/delete-$Domain.sh" | ForEach-Object {
        Add-Log $LogBox $_
    }
}

function Remove-GeneratedNginxScripts {
    param([string]$Domain)

    Remove-Item "$script:CertDir\setup-$Domain.sh" -ErrorAction SilentlyContinue
    Remove-Item "$script:CertDir\delete-$Domain.sh" -ErrorAction SilentlyContinue
}