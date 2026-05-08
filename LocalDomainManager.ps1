$ErrorActionPreference = "Stop"

$AppScriptPath = $PSCommandPath
$BaseDir = Split-Path -Parent $AppScriptPath
$ModulesDir = Join-Path $BaseDir "modules"
$GuiDir = Join-Path $ModulesDir "Gui"

. "$ModulesDir\Config.ps1"
. "$ModulesDir\Logger.ps1"
. "$ModulesDir\Wsl.ps1"
. "$ModulesDir\Hosts.ps1"
. "$ModulesDir\Mkcert.ps1"
. "$ModulesDir\Nginx.ps1"
. "$ModulesDir\Prerequisites.ps1"
. "$ModulesDir\DomainActions.ps1"

. "$GuiDir\Theme.ps1"
. "$GuiDir\Helpers.ps1"
. "$GuiDir\Layout.ps1"
. "$GuiDir\Events.ps1"
. "$GuiDir\Start.ps1"

Assert-Admin
Initialize-AppFolders
Start-LocalDomainManagerGui