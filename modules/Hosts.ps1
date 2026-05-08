function Update-HostsBlock {
    param(
        [string]$Domain,
        [string]$WslIp
    )

    $domains = @($Domain)

    foreach ($locale in $script:Locales) {
        $domains += "$locale.$Domain"
    }

    $markerStart = "# >>> local-dev:$Domain"
    $markerEnd = "# <<< local-dev:$Domain"

    $newBlockLines = @()
    $newBlockLines += $markerStart

    foreach ($hostName in $domains) {
        $newBlockLines += "$WslIp    $hostName"
    }

    $newBlockLines += $markerEnd
    $newBlock = ($newBlockLines -join [Environment]::NewLine)

    $hostsContent = Get-Content $script:HostsPath -Raw
    $escapedDomain = [regex]::Escape($Domain)
    $pattern = "(?ms)^# >>> local-dev:$escapedDomain\r?\n.*?^# <<< local-dev:$escapedDomain\r?\n?"

    if ($hostsContent -match $pattern) {
        $hostsContent = [regex]::Replace($hostsContent, $pattern, $newBlock + [Environment]::NewLine)
    } else {
        if (-not $hostsContent.EndsWith([Environment]::NewLine)) {
            $hostsContent += [Environment]::NewLine
        }

        $hostsContent += [Environment]::NewLine + $NewBlock + [Environment]::NewLine
    }

    Set-Content -Path $script:HostsPath -Value $hostsContent -NoNewline
}

function Remove-HostsBlock {
    param([string]$Domain)

    if (-not (Test-Path $script:HostsPath)) {
        return
    }

    $hostsContent = Get-Content $script:HostsPath -Raw
    $escapedDomain = [regex]::Escape($Domain)
    $pattern = "(?ms)^# >>> local-dev:$escapedDomain\r?\n.*?^# <<< local-dev:$escapedDomain\r?\n?"

    $hostsContent = [regex]::Replace($hostsContent, $pattern, "")
    Set-Content -Path $script:HostsPath -Value $hostsContent -NoNewline
}

function Flush-WindowsDns {
    ipconfig /flushdns | Out-Host
}