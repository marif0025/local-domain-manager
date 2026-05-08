function Get-WslDistros {
    $items = wsl -l -q 2>$null
    $clean = @()

    foreach ($item in $items) {
        $name = ($item -replace "`0", "").Trim()
        if ($name) {
            $clean += $name
        }
    }

    return $clean
}

function Get-WslIp {
    param([string]$Distro)

    $ip = wsl -d $Distro -- sh -lc "hostname -I | awk '{print `$1}'"
    return $ip.Trim()
}

function Test-WslPort {
    param(
        [string]$Distro,
        [string]$Port
    )

    if (-not $Distro -or -not $Port -or $Port -notmatch '^[0-9]+$') {
        return $false
    }

    $result = wsl -d $Distro -- sh -lc "timeout 2 bash -c '</dev/tcp/127.0.0.1/$Port' >/dev/null 2>&1 && echo OK || echo FAIL"
    return ($result.Trim() -eq "OK")
}

function Write-LinuxScript {
    param(
        [string]$Path,
        [string]$Content
    )

    $Content = $Content -replace "`r`n", "`n"
    $Content = $Content -replace "`r", "`n"

    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($Path, $Content, $utf8NoBom)
}