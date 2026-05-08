$script:CertDir = "C:\local-certs"
$script:HostsPath = "$env:SystemRoot\System32\drivers\etc\hosts"
$script:CurrentDomainItems = @()

$script:Locales = @(
    "en",
    "es",
    "ar",
    "de",
    "fr",
    "hi",
    "id",
    "it",
    "ja",
    "ko",
    "nl",
    "pl",
    "pt-br",
    "pt-pt",
    "ru",
    "th",
    "tr",
    "uk",
    "zh-cn"
)

function Assert-Admin {
    $isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator
    )

    if (-not $isAdmin) {
        throw "This app must be run as Administrator."
    }
}

function Initialize-AppFolders {
    if (-not (Test-Path $script:CertDir)) {
        New-Item -ItemType Directory -Path $script:CertDir | Out-Null
    }
}