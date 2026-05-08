function New-FieldLabel {
    param(
        [string]$Text,
        [int]$X,
        [int]$Y,
        $Theme
    )

    $label = New-Object System.Windows.Forms.Label
    $label.Text = $Text
    $label.Location = New-Object System.Drawing.Point($X, $Y)
    $label.Size = New-Object System.Drawing.Size(95, 22)
    $label.ForeColor = $Theme.MutedText

    return $label
}

function New-AppButton {
    param(
        [string]$Text,
        [int]$X,
        [int]$Y,
        [int]$W = 150,
        [int]$H = 36,
        [string]$Variant = "Neutral",
        $Theme
    )

    $button = New-Object System.Windows.Forms.Button
    $button.Text = $Text
    $button.Location = New-Object System.Drawing.Point($X, $Y)
    $button.Size = New-Object System.Drawing.Size($W, $H)
    $button.FlatStyle = "Flat"
    $button.Font = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Regular)
    $button.Cursor = [System.Windows.Forms.Cursors]::Hand

    switch ($Variant) {
        "Primary" {
            $button.BackColor = $Theme.PrimaryBg
            $button.ForeColor = $Theme.PrimaryText
        }
        "Success" {
            $button.BackColor = $Theme.SuccessBg
            $button.ForeColor = $Theme.SuccessText
        }
        "Danger" {
            $button.BackColor = $Theme.DangerBg
            $button.ForeColor = $Theme.DangerText
        }
        "Warning" {
            $button.BackColor = $Theme.WarningBg
            $button.ForeColor = $Theme.WarningText
        }
        default {
            $button.BackColor = $Theme.NeutralBg
            $button.ForeColor = $Theme.NeutralText
        }
    }

    $button.FlatAppearance.BorderColor = $Theme.CardBorder
    $button.FlatAppearance.MouseOverBackColor = $button.BackColor
    $button.FlatAppearance.MouseDownBackColor = $button.BackColor

    return $button
}

function Set-ControlTheme {
    param(
        $Control,
        $Theme
    )

    if ($Control -is [System.Windows.Forms.TextBox]) {
        $Control.BackColor = $Theme.InputBg
        $Control.ForeColor = $Theme.InputText
        $Control.BorderStyle = "FixedSingle"
    }

    if ($Control -is [System.Windows.Forms.ComboBox]) {
        $Control.BackColor = $Theme.InputBg
        $Control.ForeColor = $Theme.InputText
    }

    if ($Control -is [System.Windows.Forms.ListBox]) {
        $Control.BackColor = $Theme.ListBg
        $Control.ForeColor = $Theme.ListText
        $Control.BorderStyle = "FixedSingle"
    }
}

function Set-PortStatus {
    param(
        [System.Windows.Forms.Label]$Label,
        [System.Windows.Forms.Button]$Button,
        [bool]$Ok,
        $Theme
    )

    if ($Ok) {
        $Label.Text = "Accessible in WSL"
        $Label.ForeColor = $Theme.Good
        $Button.Text = "[OK] Tested"
        $Button.BackColor = $Theme.SuccessBg
        $Button.ForeColor = $Theme.SuccessText
    } else {
        $Label.Text = "Not accessible"
        $Label.ForeColor = $Theme.Bad
        $Button.Text = "[X] Failed"
        $Button.BackColor = $Theme.DangerBg
        $Button.ForeColor = $Theme.DangerText
    }
}

function Reset-PortStatus {
    param(
        [System.Windows.Forms.Label]$Label,
        [System.Windows.Forms.Button]$Button,
        $Theme
    )

    $Label.Text = "Not tested"
    $Label.ForeColor = $Theme.MutedText
    $Button.Text = "Test"
    $Button.BackColor = $Theme.NeutralBg
    $Button.ForeColor = $Theme.NeutralText
}

function Test-DomainExistsInCurrentItems {
    param(
        [string]$Domain
    )

    if (-not $Domain) {
        return $false
    }

    if (-not $script:CurrentDomainItems) {
        return $false
    }

    foreach ($item in $script:CurrentDomainItems) {
        if ($item.domain -eq $Domain.Trim().ToLower()) {
            return $true
        }
    }

    return $false
}

function Update-OpenButtonVisibility {
    param(
        [hashtable]$Ui
    )

    $domain = $Ui.InputDomain.Text.Trim().ToLower()
    $exists = Test-DomainExistsInCurrentItems -Domain $domain

    $Ui.ButtonOpen.Visible = $exists
}