function Start-LocalDomainManagerGui {
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing

    $ui = New-LocalDomainManagerLayout

    Register-LocalDomainManagerEvents -Ui $ui

    $ui.Form.Add_Shown({
        Set-FormTitleBarTheme -Form $ui.Form -Theme $ui.Theme
    })

    Add-Log $ui.Output "Local Domain Manager ready."
    Add-Log $ui.Output "Select a domain from the list or create a new one."
    Add-Log $ui.Output ""

    Refresh-DomainList -Ui $ui

    Invoke-PrerequisiteCheck -Distro $ui.SelectDistro.SelectedItem -LogBox $ui.Output | Out-Null

    [void]$ui.Form.ShowDialog()
}