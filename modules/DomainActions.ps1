function Invoke-DomainCreateOrUpdate {
    param(
        [string]$Domain,
        [string]$Port,
        [string]$Distro,
        [System.Windows.Forms.TextBox]$LogBox
    )

    if (-not $Domain -or -not $Port -or -not $Distro) {
        throw "Domain, port, and WSL distro are required."
    }

    $Domain = $Domain.Trim().ToLower()
    $Port = $Port.Trim()

    if ($Domain -notmatch '^[a-z0-9-]+(\.[a-z0-9-]+)+$') {
        throw "Invalid domain format. Example: addon.local"
    }

    if ($Port -notmatch '^[0-9]+$') {
        throw "Port must be a number."
    }

    $prereqOk = Invoke-PrerequisiteCheck -Distro $Distro -LogBox $LogBox

    if (-not $prereqOk) {
        throw "Prerequisites check failed. Fix required checks and try again."
    }

    Assert-MkcertInstalled

    Add-Log $LogBox "------------------------------------------------------------"
    
    Add-Log $LogBox "Create / Update local domain"
    Add-Log $LogBox "------------------------------------------------------------"
    Add-Log $LogBox "Domain:     $Domain"
    Add-Log $LogBox "Port:       $Port"
    Add-Log $LogBox "WSL distro: $Distro"
    Add-Log $LogBox ""

    Add-Log $LogBox "Detecting WSL IP..."
    $wslIp = Get-WslIp -Distro $Distro

    if (-not $wslIp) {
        throw "Could not detect WSL IP."
    }

    Add-Log $LogBox "WSL IP: $wslIp"

    if (Test-WslPort -Distro $Distro -Port $Port) {
        Add-Log $LogBox "Port check: GOOD - 127.0.0.1:$Port is accessible in WSL."
    } else {
        Add-Log $LogBox "Port check: BAD - 127.0.0.1:$Port is not accessible right now."
        Add-Log $LogBox "This is okay if your app is not running yet."
    }

    Add-Log $LogBox ""
    Add-Log $LogBox "Installing mkcert CA..."
    Install-MkcertCa

    Add-Log $LogBox ""
    Add-Log $LogBox "Generating certificate..."
    New-LocalDomainCertificate -Domain $Domain | Out-Null

    Add-Log $LogBox ""
    Add-Log $LogBox "Updating Windows hosts file..."
    Update-HostsBlock -Domain $Domain -WslIp $wslIp

    Add-Log $LogBox "Flushing Windows DNS..."
    Flush-WindowsDns

    Add-Log $LogBox ""
    Add-Log $LogBox "Updating WSL/Nginx..."
    Invoke-NginxSetup -Domain $Domain -Port $Port -Distro $Distro -LogBox $LogBox

    Add-Log $LogBox ""
    Add-Log $LogBox "Done."
    Add-Log $LogBox "Open: https://$Domain"
}

function Invoke-DomainDelete {
    param(
        [string]$Domain,
        [string]$Distro,
        [System.Windows.Forms.TextBox]$LogBox
    )

    if (-not $Domain -or -not $Distro) {
        throw "Select a domain and WSL distro first."
    }

    $Domain = $Domain.Trim().ToLower()

    Add-Log $LogBox "------------------------------------------------------------"
    Add-Log $LogBox "Deleting local domain"
    Add-Log $LogBox "------------------------------------------------------------"
    Add-Log $LogBox "Domain:     $Domain"
    Add-Log $LogBox "WSL distro: $Distro"
    Add-Log $LogBox ""

    Remove-HostsBlock -Domain $Domain
    Add-Log $LogBox "Removed Windows hosts block."

    Add-Log $LogBox "Flushing Windows DNS..."
    Flush-WindowsDns

    Add-Log $LogBox "Removing WSL/Nginx config..."
    Invoke-NginxDelete -Domain $Domain -Distro $Distro -LogBox $LogBox

    Add-Log $LogBox "Removing local certificate files..."
    Remove-LocalDomainCertificate -Domain $Domain
    Remove-GeneratedNginxScripts -Domain $Domain

    Add-Log $LogBox ""
    Add-Log $LogBox "Deleted $Domain."
}