function Add-Log {
    param(
        [System.Windows.Forms.TextBox]$Box,
        [string]$Message
    )

    if (-not $Box) {
        Write-Host $Message
        return
    }

    $Box.AppendText($Message + [Environment]::NewLine)
    $Box.SelectionStart = $Box.Text.Length
    $Box.ScrollToCaret()
    [System.Windows.Forms.Application]::DoEvents()
}