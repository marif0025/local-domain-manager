cat > README.md <<'EOF'

# Local Domain Manager

A Windows PowerShell GUI tool for managing HTTPS local domains for Next.js projects running through WSL/Ubuntu and Nginx.

## Features

- Create local domains such as `addon.local`
- Create locale subdomains such as `en.addon.local`, `pt-br.addon.local`
- Generate trusted local SSL certificates with mkcert
- Update Windows hosts file
- Create and reload WSL Nginx configs
- Test app ports
- List and delete existing Nginx local domains

## Requirements

- Windows
- WSL/Ubuntu
- Nginx installed in WSL
- mkcert installed in Windows
- Git optional
- PowerShell run as Administrator

## Run

Double-click:

```bat
LocalDomainManager.bat
```

Or run:

```
powershell -NoProfile -ExecutionPolicy Bypass -STA -File ".\LocalDomainManager.ps1"
```
