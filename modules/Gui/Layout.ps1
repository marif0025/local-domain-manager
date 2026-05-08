function New-LocalDomainManagerLayout {
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing

    $theme = Get-AppTheme
    $ui = @{}
    $ui.Theme = $theme

    # ------------------------------------------------------------
    # Form
    # ------------------------------------------------------------

    $Form = New-Object System.Windows.Forms.Form
    $Form.Text = "Local Domain Manager"
    $Form.ShowIcon = $true
    $Form.Size = New-Object System.Drawing.Size(1120, 720)
    $Form.MinimumSize = New-Object System.Drawing.Size(980, 640)
    $Form.StartPosition = "CenterScreen"
    $Form.BackColor = $theme.WindowBg
    $Form.Font = New-Object System.Drawing.Font("Segoe UI", 9)
    $ui.Form = $Form

    # ------------------------------------------------------------
    # Header
    # ------------------------------------------------------------

    $HeaderPanel = New-Object System.Windows.Forms.Panel
    $HeaderPanel.Location = New-Object System.Drawing.Point(0, 0)
    $HeaderPanel.Size = New-Object System.Drawing.Size(1120, 76)
    $HeaderPanel.Anchor = "Top,Left,Right"
    $HeaderPanel.BackColor = $theme.HeaderBg
    $Form.Controls.Add($HeaderPanel)

    $Title = New-Object System.Windows.Forms.Label
    $Title.Text = "Local Domain Manager"
    $Title.ForeColor = $theme.HeaderText
    $Title.Font = New-Object System.Drawing.Font("Segoe UI", 18, [System.Drawing.FontStyle]::Bold)
    $Title.Location = New-Object System.Drawing.Point(24, 14)
    $Title.Size = New-Object System.Drawing.Size(430, 32)
    $HeaderPanel.Controls.Add($Title)

    $Subtitle = New-Object System.Windows.Forms.Label
    $Subtitle.Text = "Manage HTTPS local domains, locale subdomains, Windows hosts, and WSL Nginx configs"
    $Subtitle.ForeColor = $theme.HeaderSubText
    $Subtitle.Font = New-Object System.Drawing.Font("Segoe UI", 9)
    $Subtitle.Location = New-Object System.Drawing.Point(27, 49)
    $Subtitle.Size = New-Object System.Drawing.Size(760, 18)
    $HeaderPanel.Controls.Add($Subtitle)

    $ThemeBadge = New-Object System.Windows.Forms.Label
    $ThemeBadge.Text = "$($theme.Mode) theme"
    $ThemeBadge.ForeColor = $theme.HeaderSubText
    $ThemeBadge.TextAlign = "MiddleRight"
    $ThemeBadge.Location = New-Object System.Drawing.Point(900, 24)
    $ThemeBadge.Size = New-Object System.Drawing.Size(170, 24)
    $ThemeBadge.Anchor = "Top,Right"
    $HeaderPanel.Controls.Add($ThemeBadge)

    # ------------------------------------------------------------
    # Domain Setup Card
    # ------------------------------------------------------------

    $FormCard = New-Object System.Windows.Forms.GroupBox
    $FormCard.Text = "  Domain Setup  "
    $FormCard.Location = New-Object System.Drawing.Point(20, 94)
    $FormCard.Size = New-Object System.Drawing.Size(430, 270)
    $FormCard.Anchor = "Top,Left"
    $FormCard.BackColor = $theme.CardBg
    $FormCard.ForeColor = $theme.Text
    $Form.Controls.Add($FormCard)

    $LabelDomain = New-FieldLabel -Text "Domain" -X 22 -Y 36 -Theme $theme
    $FormCard.Controls.Add($LabelDomain)

    $InputDomain = New-Object System.Windows.Forms.TextBox
    $InputDomain.Location = New-Object System.Drawing.Point(122, 33)
    $InputDomain.Size = New-Object System.Drawing.Size(270, 24)
    $InputDomain.Text = "addon.local"
    Set-ControlTheme -Control $InputDomain -Theme $theme
    $FormCard.Controls.Add($InputDomain)
    $ui.InputDomain = $InputDomain

    $LabelPort = New-FieldLabel -Text "Port" -X 22 -Y 76 -Theme $theme
    $FormCard.Controls.Add($LabelPort)

    $InputPort = New-Object System.Windows.Forms.TextBox
    $InputPort.Location = New-Object System.Drawing.Point(122, 73)
    $InputPort.Size = New-Object System.Drawing.Size(105, 24)
    $InputPort.Text = "3001"
    Set-ControlTheme -Control $InputPort -Theme $theme
    $FormCard.Controls.Add($InputPort)
    $ui.InputPort = $InputPort

    $ButtonTestPort = New-AppButton `
        -Text "Test" `
        -X 245 `
        -Y 70 `
        -W 110 `
        -H 30 `
        -Variant "Neutral" `
        -Theme $theme
    $FormCard.Controls.Add($ButtonTestPort)
    $ui.ButtonTestPort = $ButtonTestPort

    $PortStatus = New-Object System.Windows.Forms.Label
    $PortStatus.Text = "Not tested"
    $PortStatus.Location = New-Object System.Drawing.Point(122, 105)
    $PortStatus.Size = New-Object System.Drawing.Size(280, 22)
    $PortStatus.ForeColor = $theme.MutedText
    $FormCard.Controls.Add($PortStatus)
    $ui.PortStatus = $PortStatus

    $LabelDistro = New-FieldLabel -Text "WSL Distro" -X 22 -Y 142 -Theme $theme
    $FormCard.Controls.Add($LabelDistro)

    $SelectDistro = New-Object System.Windows.Forms.ComboBox
    $SelectDistro.Location = New-Object System.Drawing.Point(122, 139)
    $SelectDistro.Size = New-Object System.Drawing.Size(270, 24)
    $SelectDistro.DropDownStyle = "DropDownList"
    Set-ControlTheme -Control $SelectDistro -Theme $theme

    $distros = Get-WslDistros
    foreach ($distro in $distros) {
        [void]$SelectDistro.Items.Add($distro)
    }

    if ($SelectDistro.Items.Count -gt 0) {
        $SelectDistro.SelectedIndex = 0
    }

    $FormCard.Controls.Add($SelectDistro)
    $ui.SelectDistro = $SelectDistro

    $ButtonCheckRequirements = New-AppButton `
        -Text "Check Requirements" `
        -X 122 `
        -Y 174 `
        -W 270 `
        -H 30 `
        -Variant "Neutral" `
        -Theme $theme
    $FormCard.Controls.Add($ButtonCheckRequirements)
    $ui.ButtonCheckRequirements = $ButtonCheckRequirements

    $ButtonCreateUpdate = New-AppButton `
        -Text "Create / Update" `
        -X 122 `
        -Y 215 `
        -W 165 `
        -H 36 `
        -Variant "Primary" `
        -Theme $theme
    $FormCard.Controls.Add($ButtonCreateUpdate)
    $ui.ButtonCreateUpdate = $ButtonCreateUpdate

    $ButtonOpen = New-AppButton `
        -Text "Open" `
        -X 300 `
        -Y 215 `
        -W 92 `
        -H 36 `
        -Variant "Success" `
        -Theme $theme
    $ButtonOpen.Visible = $false
    $FormCard.Controls.Add($ButtonOpen)
    $ui.ButtonOpen = $ButtonOpen

    # ------------------------------------------------------------
    # Domain List Card
    # ------------------------------------------------------------

    $ListCard = New-Object System.Windows.Forms.GroupBox
    $ListCard.Text = "  Nginx Domains  "
    $ListCard.Location = New-Object System.Drawing.Point(20, 374)
    $ListCard.Size = New-Object System.Drawing.Size(430, 272)
    $ListCard.Anchor = "Top,Bottom,Left"
    $ListCard.BackColor = $theme.CardBg
    $ListCard.ForeColor = $theme.Text
    $Form.Controls.Add($ListCard)

    $DomainList = New-Object System.Windows.Forms.ListBox
    $DomainList.Location = New-Object System.Drawing.Point(18, 32)
    $DomainList.Size = New-Object System.Drawing.Size(394, 177)
    $DomainList.Anchor = "Top,Bottom,Left,Right"
    $DomainList.Font = New-Object System.Drawing.Font("Consolas", 9)
    Set-ControlTheme -Control $DomainList -Theme $theme
    $ListCard.Controls.Add($DomainList)
    $ui.DomainList = $DomainList

    $ButtonRefresh = New-AppButton `
        -Text "Refresh" `
        -X 18 `
        -Y 222 `
        -W 120 `
        -H 34 `
        -Variant "Neutral" `
        -Theme $theme
    $ButtonRefresh.Anchor = "Bottom,Left"
    $ListCard.Controls.Add($ButtonRefresh)
    $ui.ButtonRefresh = $ButtonRefresh

    $ButtonDelete = New-AppButton `
        -Text "Delete" `
        -X 146 `
        -Y 222 `
        -W 110 `
        -H 34 `
        -Variant "Danger" `
        -Theme $theme
    $ButtonDelete.Anchor = "Bottom,Left"
    $ListCard.Controls.Add($ButtonDelete)
    $ui.ButtonDelete = $ButtonDelete

    $ButtonOpenSelected = New-AppButton `
        -Text "Open Selected" `
        -X 264 `
        -Y 222 `
        -W 148 `
        -H 34 `
        -Variant "Success" `
        -Theme $theme
    $ButtonOpenSelected.Anchor = "Bottom,Left"
    $ButtonOpenSelected.Visible = $false
    $ListCard.Controls.Add($ButtonOpenSelected)
    $ui.ButtonOpenSelected = $ButtonOpenSelected

    # ------------------------------------------------------------
    # Activity Log Card
    # ------------------------------------------------------------

    $LogCard = New-Object System.Windows.Forms.GroupBox
    $LogCard.Text = "  Activity Log  "
    $LogCard.Location = New-Object System.Drawing.Point(470, 94)
    $LogCard.Size = New-Object System.Drawing.Size(610, 552)
    $LogCard.Anchor = "Top,Bottom,Left,Right"
    $LogCard.BackColor = $theme.CardBg
    $LogCard.ForeColor = $theme.Text
    $Form.Controls.Add($LogCard)

    $ButtonClear = New-AppButton `
        -Text "Clear Log" `
        -X 480 `
        -Y 0 `
        -W 92 `
        -H 30 `
        -Variant "Neutral" `
        -Theme $theme
    $ButtonClear.Anchor = "Top,Right"
    $LogCard.Controls.Add($ButtonClear)
    $ui.ButtonClear = $ButtonClear

    $Output = New-Object System.Windows.Forms.TextBox
    $Output.Location = New-Object System.Drawing.Point(18, 34)
    $Output.Size = New-Object System.Drawing.Size(572, 498)
    $Output.Anchor = "Top,Bottom,Left,Right"
    $Output.Multiline = $true
    $Output.ScrollBars = "Vertical"
    $Output.ReadOnly = $true
    $Output.Font = New-Object System.Drawing.Font("Consolas", 9)
    $Output.BackColor = $theme.TerminalBg
    $Output.ForeColor = $theme.TerminalText
    $Output.BorderStyle = "FixedSingle"
    $LogCard.Controls.Add($Output)
    $ui.Output = $Output

    return $ui
}