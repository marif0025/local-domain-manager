function Get-WindowsAppTheme {
    $themeValue = 1

    try {
        $themeValue = Get-ItemPropertyValue `
            -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize" `
            -Name "AppsUseLightTheme" `
            -ErrorAction Stop
    } catch {
        $themeValue = 1
    }

    if ($themeValue -eq 0) {
        return "Dark"
    }

    return "Light"
}

function New-Color {
    param(
        [int]$R,
        [int]$G,
        [int]$B
    )

    return [System.Drawing.Color]::FromArgb($R, $G, $B)
}

function Get-AppTheme {
    $mode = Get-WindowsAppTheme

    if ($mode -eq "Dark") {
        return [PSCustomObject]@{
            Mode = "Dark"

            WindowBg = New-Color 15 23 42
            CardBg = New-Color 30 41 59
            CardBorder = New-Color 71 85 105

            HeaderBg = New-Color 2 6 23
            HeaderText = New-Color 248 250 252
            HeaderSubText = New-Color 148 163 184

            Text = New-Color 248 250 252
            MutedText = New-Color 148 163 184

            InputBg = New-Color 15 23 42
            InputText = New-Color 248 250 252
            InputBorder = New-Color 71 85 105

            TerminalBg = New-Color 2 6 23
            TerminalText = New-Color 187 247 208

            ListBg = New-Color 15 23 42
            ListText = New-Color 226 232 240

            PrimaryBg = New-Color 37 99 235
            PrimaryText = New-Color 255 255 255

            SuccessBg = New-Color 22 163 74
            SuccessText = New-Color 255 255 255

            DangerBg = New-Color 127 29 29
            DangerText = New-Color 254 226 226

            NeutralBg = New-Color 51 65 85
            NeutralText = New-Color 248 250 252

            WarningBg = New-Color 120 53 15
            WarningText = New-Color 255 237 213

            Good = New-Color 34 197 94
            Bad = New-Color 248 113 113
        }
    }

    return [PSCustomObject]@{
        Mode = "Light"

        WindowBg = New-Color 245 247 250
        CardBg = New-Color 255 255 255
        CardBorder = New-Color 203 213 225

        HeaderBg = New-Color 30 41 59
        HeaderText = New-Color 255 255 255
        HeaderSubText = New-Color 203 213 225

        Text = New-Color 15 23 42
        MutedText = New-Color 100 116 139

        InputBg = New-Color 255 255 255
        InputText = New-Color 15 23 42
        InputBorder = New-Color 203 213 225

        TerminalBg = New-Color 15 23 42
        TerminalText = New-Color 226 232 240

        ListBg = New-Color 255 255 255
        ListText = New-Color 15 23 42

        PrimaryBg = New-Color 37 99 235
        PrimaryText = New-Color 255 255 255

        SuccessBg = New-Color 16 185 129
        SuccessText = New-Color 255 255 255

        DangerBg = New-Color 254 226 226
        DangerText = New-Color 153 27 27

        NeutralBg = New-Color 226 232 240
        NeutralText = New-Color 15 23 42

        WarningBg = New-Color 254 243 199
        WarningText = New-Color 146 64 14

        Good = New-Color 22 163 74
        Bad = New-Color 220 38 38
    }
}

function Initialize-DwmTitleBarSupport {
    if ($script:DwmTitleBarSupportLoaded) {
        return
    }

    Add-Type @"
using System;
using System.Runtime.InteropServices;

public static class DwmTitleBar {
    [DllImport("dwmapi.dll")]
    public static extern int DwmSetWindowAttribute(
        IntPtr hwnd,
        int attr,
        ref int attrValue,
        int attrSize
    );
}
"@

    $script:DwmTitleBarSupportLoaded = $true
}

function Set-FormTitleBarTheme {
    param(
        [System.Windows.Forms.Form]$Form,
        $Theme
    )

    if (-not $Form) {
        return
    }

    Initialize-DwmTitleBarSupport

    $useDark = 0

    if ($Theme.Mode -eq "Dark") {
        $useDark = 1
    }

    # Windows 10 1903+ / Windows 11
    $DWMWA_USE_IMMERSIVE_DARK_MODE = 20

    try {
        [DwmTitleBar]::DwmSetWindowAttribute(
            $Form.Handle,
            $DWMWA_USE_IMMERSIVE_DARK_MODE,
            [ref]$useDark,
            [System.Runtime.InteropServices.Marshal]::SizeOf([type][int])
        ) | Out-Null
    } catch {
        # Fallback for older Windows 10 builds
        try {
            $fallbackAttr = 19

            [DwmTitleBar]::DwmSetWindowAttribute(
                $Form.Handle,
                $fallbackAttr,
                [ref]$useDark,
                [System.Runtime.InteropServices.Marshal]::SizeOf([type][int])
            ) | Out-Null
        } catch {
            # Ignore unsupported Windows versions.
        }
    }
}
