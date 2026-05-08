function Add-PrerequisiteResult {
    param(
        [System.Collections.ArrayList]$Results,
        [string]$Name,
        [bool]$Passed,
        [string]$Message,
        [string]$Level = "Required",
        [string[]]$FixSteps = @()
    )

    [void]$Results.Add([PSCustomObject]@{
        Name     = $Name
        Passed   = $Passed
        Message  = $Message
        Level    = $Level
        FixSteps = $FixSteps
    })
}

function Test-IsAdministrator {
    return ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator
    )
}

function Test-CommandExists {
    param(
        [string]$Command
    )

    return $null -ne (Get-Command $Command -ErrorAction SilentlyContinue)
}

function Test-HostsFileReadable {
    try {
        $null = Get-Content $script:HostsPath -Raw -ErrorAction Stop
        return $true
    } catch {
        return $false
    }
}

function Test-HostsFileWritable {
    try {
        $testContent = Get-Content $script:HostsPath -Raw -ErrorAction Stop
        Set-Content -Path $script:HostsPath -Value $testContent -NoNewline -ErrorAction Stop
        return $true
    } catch {
        return $false
    }
}

function Test-WslCommand {
    param(
        [string]$Distro,
        [string]$Command
    )

    try {
        $result = wsl -d $Distro -- bash -lc "$Command" 2>&1

        return [PSCustomObject]@{
            Ok     = $LASTEXITCODE -eq 0
            Output = ($result -join "`n").Trim()
        }
    } catch {
        return [PSCustomObject]@{
            Ok     = $false
            Output = $_.Exception.Message
        }
    }
}

function Get-WslUsername {
    param(
        [string]$Distro
    )

    $result = Test-WslCommand -Distro $Distro -Command "whoami"

    if ($result.Ok -and $result.Output) {
        return $result.Output.Trim()
    }

    return "YOUR_WSL_USERNAME"
}

function Test-LimitedPasswordlessSudo {
    param(
        [string]$Distro
    )

    $requiredSudoCommands = @(
        @{
            Name = "mkdir"
            Test = "mkdir -p /etc/nginx/ssl"
        },
        @{
            Name = "cp"
            Test = "cp --version >/dev/null 2>&1"
        },
        @{
            Name = "chmod"
            Test = "chmod --version >/dev/null 2>&1"
        },
        @{
            Name = "tee"
            Test = "tee --version >/dev/null 2>&1"
        },
        @{
            Name = "ln"
            Test = "ln --version >/dev/null 2>&1"
        },
        @{
            Name = "rm"
            Test = "rm --version >/dev/null 2>&1"
        },
        @{
            Name = "nginx"
            Test = "nginx -t >/dev/null 2>&1"
        },
        @{
            Name = "service"
            Test = "service nginx status >/dev/null 2>&1 || true"
        }
    )

    $failed = @()

    foreach ($item in $requiredSudoCommands) {
        $check = Test-WslCommand -Distro $Distro -Command "sudo -n $($item.Test)"

        if (-not $check.Ok) {
            $failed += $item.Name
        }
    }

    return [PSCustomObject]@{
        Ok      = $failed.Count -eq 0
        Failed  = $failed
        Message = if ($failed.Count -eq 0) {
            "Limited passwordless sudo is available for required commands."
        } else {
            "Missing passwordless sudo for: $($failed -join ', ')"
        }
    }
}

function Get-WslCommandPathReport {
    param(
        [string]$Distro
    )

    $command = @'
for cmd in nginx service systemctl mkdir cp chmod ln tee rm; do
  path="$(command -v "$cmd" 2>/dev/null || true)"
  if [ -n "$path" ]; then
    echo "$cmd=$path"
  else
    echo "$cmd=NOT_FOUND"
  fi
done
'@

    $result = Test-WslCommand -Distro $Distro -Command $command

    if (-not $result.Ok -or -not $result.Output) {
        return @(
            "/usr/sbin/nginx",
            "/usr/sbin/service",
            "/bin/systemctl",
            "/usr/bin/mkdir",
            "/usr/bin/cp",
            "/usr/bin/chmod",
            "/usr/bin/ln",
            "/usr/bin/tee",
            "/usr/bin/rm"
        )
    }

    $paths = @()

    foreach ($line in ($result.Output -split "`n")) {
        $parts = $line.Trim().Split("=", 2)

        if ($parts.Count -eq 2 -and $parts[1] -ne "NOT_FOUND") {
            $paths += $parts[1]
        }
    }

    return @($paths | Sort-Object -Unique)
}

function Get-SudoersFixSteps {
    param(
        [string]$Distro
    )

    $username = Get-WslUsername -Distro $Distro

    $paths = Get-WslCommandPathReport -Distro $Distro
    $paths = @($paths | Where-Object { $_ -and $_ -ne "NOT_FOUND" } | Sort-Object -Unique)

    if ($paths.Count -eq 0) {
        $paths = @(
            "/usr/sbin/nginx",
            "/usr/sbin/service",
            "/bin/systemctl",
            "/usr/bin/mkdir",
            "/usr/bin/cp",
            "/usr/bin/chmod",
            "/usr/bin/ln",
            "/usr/bin/tee",
            "/usr/bin/rm"
        )
    }

    $sudoersLine = "$username ALL=(ALL) NOPASSWD: " + ($paths -join ", ")

    return @(
        "Open WSL/Ubuntu terminal.",
        "Run: whoami",
        "Detected WSL username: $username",
        "Run: sudo visudo -f /etc/sudoers.d/$username-local-dev",
        "Add this line:",
        $sudoersLine,
        "Save and exit.",
        "Test with: sudo -n nginx -t",
        "If it still fails, check exact command paths with:",
        "which nginx service systemctl mkdir cp chmod ln tee rm"
    )
}

function Test-LocalDomainPrerequisites {
    param(
        [string]$Distro
    )

    $results = New-Object System.Collections.ArrayList

    # ------------------------------------------------------------
    # Windows checks
    # ------------------------------------------------------------

    Add-PrerequisiteResult `
        -Results $results `
        -Name "Windows Administrator" `
        -Passed (Test-IsAdministrator) `
        -Message "Required to update Windows hosts file and run elevated tasks." `
        -FixSteps @(
            "Close this app.",
            "Right-click LocalDomainManager.bat or PowerShell.",
            "Choose: Run as administrator.",
            "Run the app again."
        )

    Add-PrerequisiteResult `
        -Results $results `
        -Name "PowerShell STA Mode" `
        -Passed ([System.Threading.Thread]::CurrentThread.GetApartmentState() -eq "STA") `
        -Message "Required for reliable WinForms GUI behavior." `
        -Level "Recommended" `
        -FixSteps @(
            "Run the app with -STA:",
            'powershell -NoProfile -ExecutionPolicy Bypass -STA -File "C:\local-dev\LocalDomainManager\LocalDomainManager.ps1"',
            "Or use the provided LocalDomainManager.bat launcher."
        )

    Add-PrerequisiteResult `
        -Results $results `
        -Name "WSL command" `
        -Passed (Test-CommandExists -Command "wsl") `
        -Message "Required to communicate with Ubuntu/WSL." `
        -FixSteps @(
            "Install WSL from PowerShell as Administrator:",
            "wsl --install",
            "Restart Windows if requested.",
            "Install Ubuntu from Microsoft Store if needed.",
            "Verify with: wsl -l -v"
        )

    Add-PrerequisiteResult `
        -Results $results `
        -Name "mkcert command" `
        -Passed (Test-CommandExists -Command "mkcert") `
        -Message "Required to generate trusted local SSL certificates." `
        -FixSteps @(
            "Install mkcert in Windows PowerShell:",
            "winget install FiloSottile.mkcert",
            "Close and reopen PowerShell.",
            "Verify with: mkcert -version",
            "Install local CA with: mkcert -install"
        )

    Add-PrerequisiteResult `
        -Results $results `
        -Name "Windows hosts file exists" `
        -Passed (Test-Path $script:HostsPath) `
        -Message "Expected hosts file path: $script:HostsPath" `
        -FixSteps @(
            "Verify Windows hosts file exists at:",
            $script:HostsPath,
            "If missing, create an empty file named hosts without extension.",
            "Run this app as Administrator."
        )

    Add-PrerequisiteResult `
        -Results $results `
        -Name "Windows hosts file readable" `
        -Passed (Test-HostsFileReadable) `
        -Message "Required to read local DNS entries." `
        -FixSteps @(
            "Run this app as Administrator.",
            "Check file permissions for:",
            $script:HostsPath,
            "Open Notepad as Administrator and verify the file can be opened."
        )

    Add-PrerequisiteResult `
        -Results $results `
        -Name "Windows hosts file writable" `
        -Passed (Test-HostsFileWritable) `
        -Message "Required to update local DNS entries." `
        -FixSteps @(
            "Run this app as Administrator.",
            "Check if antivirus/security software is blocking hosts file writes.",
            "Open Notepad as Administrator and test saving:",
            $script:HostsPath
        )

    if (-not (Test-Path $script:CertDir)) {
        try {
            New-Item -ItemType Directory -Path $script:CertDir -Force | Out-Null
        } catch {}
    }

    Add-PrerequisiteResult `
        -Results $results `
        -Name "Certificate directory" `
        -Passed (Test-Path $script:CertDir) `
        -Message "Expected cert directory: $script:CertDir" `
        -FixSteps @(
            "Create the cert directory manually:",
            "mkdir C:\local-certs",
            "Run this app as Administrator."
        )

    # ------------------------------------------------------------
    # WSL distro checks
    # ------------------------------------------------------------

    $distros = @(Get-WslDistros)
    $hasDistros = $distros.Count -gt 0

    Add-PrerequisiteResult `
        -Results $results `
        -Name "WSL distributions" `
        -Passed $hasDistros `
        -Message "At least one WSL distro must be installed." `
        -FixSteps @(
            "Install Ubuntu in PowerShell:",
            "wsl --install -d Ubuntu",
            "Verify installed distros:",
            "wsl -l -v"
        )

    if (-not $Distro -and $hasDistros) {
        $Distro = $distros[0]
    }

    if (-not $Distro) {
        Add-PrerequisiteResult `
            -Results $results `
            -Name "Selected WSL distro" `
            -Passed $false `
            -Message "No WSL distro selected." `
            -FixSteps @(
                "Install at least one WSL distro.",
                "Restart this app.",
                "Select a distro from the WSL Distro dropdown."
            )

        return $results
    }

    $distroExists = $false

    foreach ($item in $distros) {
        if ($item -eq $Distro) {
            $distroExists = $true
            break
        }
    }

    Add-PrerequisiteResult `
        -Results $results `
        -Name "Selected WSL distro exists" `
        -Passed $distroExists `
        -Message "Selected distro: $Distro" `
        -FixSteps @(
            "Check installed distros:",
            "wsl -l -v",
            "Select an existing distro in the GUI.",
            "If missing, install Ubuntu:",
            "wsl --install -d Ubuntu"
        )

    if (-not $distroExists) {
        return $results
    }

    $username = Get-WslUsername -Distro $Distro

    Add-PrerequisiteResult `
        -Results $results `
        -Name "WSL username detected" `
        -Passed ($username -and $username -ne "YOUR_WSL_USERNAME") `
        -Message "Detected WSL username: $username" `
        -Level "Recommended" `
        -FixSteps @(
            "Open WSL/Ubuntu.",
            "Run: whoami",
            "If the username is different, use that username in the sudoers NOPASSWD line."
        )

    $wslOnline = Test-WslCommand -Distro $Distro -Command "echo OK"

    Add-PrerequisiteResult `
        -Results $results `
        -Name "WSL shell access" `
        -Passed $wslOnline.Ok `
        -Message "Required to run Nginx setup scripts inside WSL. $($wslOnline.Output)" `
        -FixSteps @(
            "Open PowerShell and test:",
            "wsl -d $Distro",
            "If WSL is stuck, restart it:",
            "wsl --shutdown",
            "Then reopen Ubuntu."
        )

    if (-not $wslOnline.Ok) {
        return $results
    }

    $ipResult = Test-WslCommand -Distro $Distro -Command "ip route get 8.8.8.8 2>/dev/null | awk '{for(i=1;i<=NF;i++) if (`$i==""src"") print `$(i+1)}' | head -n1"
    $hasIp = $ipResult.Ok -and ($ipResult.Output.Trim().Length -gt 0)

    if (-not $hasIp) {
        $ipResult = Test-WslCommand -Distro $Distro -Command "hostname -I | awk '{print `$1}'"
        $hasIp = $ipResult.Ok -and ($ipResult.Output.Trim().Length -gt 0)
    }

    Add-PrerequisiteResult `
        -Results $results `
        -Name "WSL IP address" `
        -Passed $hasIp `
        -Message "Detected WSL IP: $($ipResult.Output)" `
        -FixSteps @(
            "Restart WSL:",
            "wsl --shutdown",
            "Open Ubuntu again.",
            "Test IP manually in WSL:",
            "hostname -I",
            "or:",
            "ip route get 8.8.8.8"
        )

    $nginxInstalled = Test-WslCommand -Distro $Distro -Command "command -v nginx >/dev/null 2>&1"

    Add-PrerequisiteResult `
        -Results $results `
        -Name "Nginx installed in WSL" `
        -Passed $nginxInstalled.Ok `
        -Message "Required. Install in WSL with: sudo apt update && sudo apt install nginx -y" `
        -FixSteps @(
            "Open WSL/Ubuntu.",
            "Run:",
            "sudo apt update",
            "sudo apt install nginx -y",
            "Verify:",
            "nginx -v"
        )

    # Limited sudo check. This supports restricted NOPASSWD sudo instead of requiring NOPASSWD:ALL.
    $sudoResult = Test-LimitedPasswordlessSudo -Distro $Distro
    $sudoFixSteps = Get-SudoersFixSteps -Distro $Distro

    Add-PrerequisiteResult `
        -Results $results `
        -Name "Limited passwordless sudo in WSL" `
        -Passed $sudoResult.Ok `
        -Message $sudoResult.Message `
        -FixSteps $sudoFixSteps

    if ($nginxInstalled.Ok) {
        $nginxConfigTest = Test-WslCommand -Distro $Distro -Command "sudo -n nginx -t >/dev/null 2>&1"

        Add-PrerequisiteResult `
            -Results $results `
            -Name "Nginx config test" `
            -Passed $nginxConfigTest.Ok `
            -Message "Checks if Nginx config is valid using: sudo nginx -t" `
            -FixSteps @(
                "Open WSL/Ubuntu.",
                "Run:",
                "sudo nginx -t",
                "Fix any configuration errors shown by Nginx.",
                "Then reload Nginx:",
                "sudo service nginx reload"
            )

        $sitesAvailable = Test-WslCommand -Distro $Distro -Command "[ -d /etc/nginx/sites-available ]"

        Add-PrerequisiteResult `
            -Results $results `
            -Name "Nginx sites-available directory" `
            -Passed $sitesAvailable.Ok `
            -Message "Expected: /etc/nginx/sites-available" `
            -FixSteps @(
                "Open WSL/Ubuntu.",
                "Create the directory:",
                "sudo mkdir -p /etc/nginx/sites-available",
                "Confirm nginx.conf includes sites-enabled:",
                "sudo nginx -T | grep sites-enabled"
            )

        $sitesEnabled = Test-WslCommand -Distro $Distro -Command "[ -d /etc/nginx/sites-enabled ]"

        Add-PrerequisiteResult `
            -Results $results `
            -Name "Nginx sites-enabled directory" `
            -Passed $sitesEnabled.Ok `
            -Message "Expected: /etc/nginx/sites-enabled" `
            -FixSteps @(
                "Open WSL/Ubuntu.",
                "Create the directory:",
                "sudo mkdir -p /etc/nginx/sites-enabled",
                "Confirm nginx.conf includes:",
                "include /etc/nginx/sites-enabled/*;"
            )

        $confD = Test-WslCommand -Distro $Distro -Command "[ -d /etc/nginx/conf.d ]"

        Add-PrerequisiteResult `
            -Results $results `
            -Name "Nginx conf.d directory" `
            -Passed $confD.Ok `
            -Message "Expected: /etc/nginx/conf.d" `
            -FixSteps @(
                "Open WSL/Ubuntu.",
                "Create the directory:",
                "sudo mkdir -p /etc/nginx/conf.d",
                "Confirm nginx.conf includes:",
                "include /etc/nginx/conf.d/*.conf;"
            )

        $sslDir = Test-WslCommand -Distro $Distro -Command "sudo -n mkdir -p /etc/nginx/ssl >/dev/null 2>&1 && [ -d /etc/nginx/ssl ]"

        Add-PrerequisiteResult `
            -Results $results `
            -Name "Nginx SSL directory" `
            -Passed $sslDir.Ok `
            -Message "Expected: /etc/nginx/ssl" `
            -FixSteps @(
                "Open WSL/Ubuntu.",
                "Create the SSL directory:",
                "sudo mkdir -p /etc/nginx/ssl",
                "If this asks for a password in the GUI, configure limited passwordless sudo."
            )

        $mapExists = Test-WslCommand -Distro $Distro -Command 'sudo -n nginx -T 2>/dev/null | grep -q "connection_upgrade"'

        Add-PrerequisiteResult `
            -Results $results `
            -Name "Nginx WebSocket map" `
            -Passed $mapExists.Ok `
            -Message "Recommended for Next.js HMR. The app can create /etc/nginx/conf.d/websocket-map.conf automatically." `
            -Level "Recommended" `
            -FixSteps @(
                "Open WSL/Ubuntu.",
                "Create WebSocket map config:",
                "sudo nano /etc/nginx/conf.d/websocket-map.conf",
                "Add:",
                "map `$http_upgrade `$connection_upgrade {",
                "    default upgrade;",
                "    '' close;",
                "}",
                "Then run:",
                "sudo nginx -t",
                "sudo service nginx reload"
            )

        $port80 = Test-WslCommand -Distro $Distro -Command "ss -tulpn 2>/dev/null | grep -q ':80 '"

        Add-PrerequisiteResult `
            -Results $results `
            -Name "Nginx listening on port 80" `
            -Passed $port80.Ok `
            -Message "Required for HTTP redirect to HTTPS." `
            -Level "Recommended" `
            -FixSteps @(
                "Open WSL/Ubuntu.",
                "Start or restart Nginx:",
                "sudo service nginx restart",
                "Check:",
                "sudo ss -tulpn | grep -E ':80|:443'",
                "If port 80 is in use, find the process:",
                "sudo lsof -i :80"
            )

        $port443 = Test-WslCommand -Distro $Distro -Command "ss -tulpn 2>/dev/null | grep -q ':443 '"

        Add-PrerequisiteResult `
            -Results $results `
            -Name "Nginx listening on port 443" `
            -Passed $port443.Ok `
            -Message "Required for HTTPS local domains." `
            -Level "Recommended" `
            -FixSteps @(
                "Open WSL/Ubuntu.",
                "Make sure at least one Nginx site has:",
                "listen 443 ssl;",
                "Then restart Nginx:",
                "sudo service nginx restart",
                "Check:",
                "sudo ss -tulpn | grep -E ':80|:443'",
                "If port 443 is in use, find the process:",
                "sudo lsof -i :443"
            )
    }

    return $results
}

function Write-PrerequisiteReport {
    param(
        [System.Collections.IEnumerable]$Results,
        [System.Windows.Forms.TextBox]$LogBox
    )

    Add-Log $LogBox "------------------------------------------------------------"
    Add-Log $LogBox "Prerequisites check"
    Add-Log $LogBox "------------------------------------------------------------"

    $requiredFailed = 0
    $recommendedFailed = 0

    foreach ($result in $Results) {
        $status = if ($result.Passed) { "OK" } else { "FAIL" }

        if (-not $result.Passed -and $result.Level -eq "Required") {
            $requiredFailed++
        }

        if (-not $result.Passed -and $result.Level -ne "Required") {
            $recommendedFailed++
        }

        Add-Log $LogBox "[$status] $($result.Name)"
        Add-Log $LogBox "     $($result.Message)"

        if (-not $result.Passed -and $result.FixSteps -and $result.FixSteps.Count -gt 0) {
            Add-Log $LogBox "     How to fix:"

            foreach ($step in $result.FixSteps) {
                Add-Log $LogBox "       - $step"
            }
        }
    }

    Add-Log $LogBox ""

    if ($requiredFailed -gt 0) {
        Add-Log $LogBox "Required checks failed: $requiredFailed"
        Add-Log $LogBox "Fix required checks before creating/updating domains."
        return $false
    }

    if ($recommendedFailed -gt 0) {
        Add-Log $LogBox "Recommended checks failed: $recommendedFailed"
        Add-Log $LogBox "You can continue, but some behavior may be limited."
    }

    Add-Log $LogBox "All required checks passed."
    return $true
}

function Invoke-PrerequisiteCheck {
    param(
        [string]$Distro,
        [System.Windows.Forms.TextBox]$LogBox
    )

    $results = Test-LocalDomainPrerequisites -Distro $Distro
    return Write-PrerequisiteReport -Results $results -LogBox $LogBox
}