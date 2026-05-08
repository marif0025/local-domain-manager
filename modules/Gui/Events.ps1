function Refresh-DomainList {
    param(
        [hashtable]$Ui
    )

    $Ui.DomainList.Items.Clear()

    $distro = $Ui.SelectDistro.SelectedItem

    if (-not $distro) {
        return
    }

    try {
        $items = @(Get-DomainsFromNginx -Distro $distro)
        $script:CurrentDomainItems = $items

        foreach ($item in $items) {
            $sslLabel = if ($item.ssl -eq "true") { "SSL" } else { "HTTP" }
            $enabledLabel = if ($item.enabled -eq "true") { "ENABLED" } else { "AVAILABLE" }

            $label = "{0,-24} -> {1,-5} [{2}, {3}]" -f $item.domain, $item.port, $sslLabel, $enabledLabel
            [void]$Ui.DomainList.Items.Add($label)
        }

        Add-Log $Ui.Output "Loaded $($items.Count) domain config(s) from Nginx."
        Update-OpenButtonVisibility -Ui $Ui
        $Ui.ButtonOpenSelected.Visible = $false
    } catch {
        Add-Log $Ui.Output "Failed to read Nginx domain configs:"
        Add-Log $Ui.Output $_.Exception.Message
    }
}

function Get-SelectedDomainItem {
    param(
        [hashtable]$Ui
    )

    if ($Ui.DomainList.SelectedIndex -lt 0) {
        return $null
    }

    if (-not $script:CurrentDomainItems) {
        return $null
    }

    return $script:CurrentDomainItems[$Ui.DomainList.SelectedIndex]
}

function Open-CurrentOrSelectedDomain {
    param(
        [hashtable]$Ui
    )

    $selected = Get-SelectedDomainItem -Ui $Ui

    if ($selected) {
        Start-Process "https://$($selected.domain)"
        return
    }

    $domain = $Ui.InputDomain.Text.Trim().ToLower()

    if ($domain -and (Test-DomainExistsInCurrentItems -Domain $domain)) {
        Start-Process "https://$domain"
    }
}

function Register-LocalDomainManagerEvents {
    param(
        [hashtable]$Ui
    )

    $Ui.ButtonClear.Add_Click({
        $Ui.Output.Clear()
    })

    $Ui.ButtonRefresh.Add_Click({
        Refresh-DomainList -Ui $Ui
    })

    $Ui.SelectDistro.Add_SelectedIndexChanged({
        Refresh-DomainList -Ui $Ui
    })

    $Ui.InputDomain.Add_TextChanged({
        Update-OpenButtonVisibility -Ui $Ui
        Reset-PortStatus -Label $Ui.PortStatus -Button $Ui.ButtonTestPort -Theme $Ui.Theme
    })

    $Ui.InputPort.Add_TextChanged({
        Reset-PortStatus -Label $Ui.PortStatus -Button $Ui.ButtonTestPort -Theme $Ui.Theme
    })

    $Ui.ButtonTestPort.Add_Click({
        try {
            $distro = $Ui.SelectDistro.SelectedItem
            $port = $Ui.InputPort.Text.Trim()

            $Ui.ButtonTestPort.Enabled = $false
            $Ui.ButtonTestPort.Text = "Testing..."

            $ok = Test-WslPort -Distro $distro -Port $port
            Set-PortStatus -Label $Ui.PortStatus -Button $Ui.ButtonTestPort -Ok $ok -Theme $Ui.Theme

            if ($ok) {
                Add-Log $Ui.Output "Port $port is accessible in WSL."
            } else {
                Add-Log $Ui.Output "Port $port is not accessible in WSL."
            }
        } catch {
            $Ui.PortStatus.Text = "ERROR"
            $Ui.PortStatus.ForeColor = $Ui.Theme.Bad
            $Ui.ButtonTestPort.Text = "[X] Failed"
            $Ui.ButtonTestPort.BackColor = $Ui.Theme.DangerBg
            $Ui.ButtonTestPort.ForeColor = $Ui.Theme.DangerText
            Add-Log $Ui.Output $_.Exception.Message
        } finally {
            $Ui.ButtonTestPort.Enabled = $true
        }
    })

    $Ui.InputPort.Add_KeyDown({
        param($sender, $eventArgs)

        if ($eventArgs.KeyCode -eq [System.Windows.Forms.Keys]::Enter) {
            $Ui.ButtonTestPort.PerformClick()
            $eventArgs.SuppressKeyPress = $true
        }
    })

    $Ui.ButtonCreateUpdate.Add_Click({
        try {
            $Ui.ButtonCreateUpdate.Enabled = $false
            $Ui.ButtonCreateUpdate.Text = "Working..."

            Invoke-DomainCreateOrUpdate `
                -Domain $Ui.InputDomain.Text `
                -Port $Ui.InputPort.Text `
                -Distro $Ui.SelectDistro.SelectedItem `
                -LogBox $Ui.Output

            Refresh-DomainList -Ui $Ui

            $url = "https://$($Ui.InputDomain.Text.Trim().ToLower())"
            Add-Log $Ui.Output ""
            Add-Log $Ui.Output "Opening website:"
            Add-Log $Ui.Output "  $url"

            $Ui.ButtonOpen.Visible = $true
            Start-Process $url
        } catch {
            Add-Log $Ui.Output ""
            Add-Log $Ui.Output "ERROR:"
            Add-Log $Ui.Output $_.Exception.Message
        } finally {
            $Ui.ButtonCreateUpdate.Enabled = $true
            $Ui.ButtonCreateUpdate.Text = "Create / Update"
        }
    })

    $Ui.ButtonOpen.Add_Click({
        $domain = $Ui.InputDomain.Text.Trim().ToLower()

        if ($domain -and (Test-DomainExistsInCurrentItems -Domain $domain)) {
            Start-Process "https://$domain"
        }
    })

    $Ui.ButtonOpenSelected.Add_Click({
        Open-CurrentOrSelectedDomain -Ui $Ui
    })

    $Ui.DomainList.Add_DoubleClick({
        Open-CurrentOrSelectedDomain -Ui $Ui
    })

    $Ui.ButtonDelete.Add_Click({
        try {
            $selected = Get-SelectedDomainItem -Ui $Ui

            if (-not $selected) {
                throw "Select a domain from the list first."
            }

            $confirm = [System.Windows.Forms.MessageBox]::Show(
                "Delete $($selected.domain)?`n`nThis will remove Windows hosts entries, WSL Nginx config, and local cert files.",
                "Confirm delete",
                [System.Windows.Forms.MessageBoxButtons]::YesNo,
                [System.Windows.Forms.MessageBoxIcon]::Warning
            )

            if ($confirm -ne [System.Windows.Forms.DialogResult]::Yes) {
                return
            }

            Invoke-DomainDelete `
                -Domain $selected.domain `
                -Distro $selected.distro `
                -LogBox $Ui.Output

            Refresh-DomainList -Ui $Ui
            $Ui.ButtonOpenSelected.Visible = $false
            Update-OpenButtonVisibility -Ui $Ui
        } catch {
            Add-Log $Ui.Output ""
            Add-Log $Ui.Output "ERROR:"
            Add-Log $Ui.Output $_.Exception.Message
        }
    })

    $Ui.DomainList.Add_SelectedIndexChanged({
        $selected = Get-SelectedDomainItem -Ui $Ui

        if ($selected) {
            $Ui.InputDomain.Text = $selected.domain
            $Ui.InputPort.Text = $selected.port

            for ($i = 0; $i -lt $Ui.SelectDistro.Items.Count; $i++) {
                if ($Ui.SelectDistro.Items[$i] -eq $selected.distro) {
                    $Ui.SelectDistro.SelectedIndex = $i
                    break
                }
            }

            Reset-PortStatus -Label $Ui.PortStatus -Button $Ui.ButtonTestPort -Theme $Ui.Theme
            $Ui.ButtonOpen.Visible = $true
            $Ui.ButtonOpenSelected.Visible = $true
        } else {
            $Ui.ButtonOpenSelected.Visible = $false
            Update-OpenButtonVisibility -Ui $Ui
        }
    })

    $Ui.ButtonCheckRequirements.Add_Click({
        try {
            $Ui.ButtonCheckRequirements.Enabled = $false
            $Ui.ButtonCheckRequirements.Text = "Checking..."

            Invoke-PrerequisiteCheck `
                -Distro $Ui.SelectDistro.SelectedItem `
                -LogBox $Ui.Output | Out-Null
        } catch {
            Add-Log $Ui.Output ""
            Add-Log $Ui.Output "ERROR:"
            Add-Log $Ui.Output $_.Exception.Message
        } finally {
            $Ui.ButtonCheckRequirements.Enabled = $true
            $Ui.ButtonCheckRequirements.Text = "Check Requirements"
        }
    })
}