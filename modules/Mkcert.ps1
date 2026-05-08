function Assert-MkcertInstalled {
    if (-not (Get-Command mkcert -ErrorAction SilentlyContinue)) {
        throw "mkcert is not installed or not available in PATH. Install it with: winget install FiloSottile.mkcert"
    }
}

function Install-MkcertCa {
    mkcert -install | Out-Host
}

function New-LocalDomainCertificate {
    param([string]$Domain)

    $certFile = Join-Path $script:CertDir "$Domain.pem"
    $keyFile = Join-Path $script:CertDir "$Domain-key.pem"

    mkcert `
        -cert-file $certFile `
        -key-file $keyFile `
        $Domain `
        "*.$Domain" | Out-Host

    return [PSCustomObject]@{
        CertFile = $certFile
        KeyFile  = $keyFile
    }
}

function Remove-LocalDomainCertificate {
    param([string]$Domain)

    Remove-Item "$script:CertDir\$Domain.pem" -ErrorAction SilentlyContinue
    Remove-Item "$script:CertDir\$Domain-key.pem" -ErrorAction SilentlyContinue
}