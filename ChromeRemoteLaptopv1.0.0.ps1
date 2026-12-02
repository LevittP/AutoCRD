$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

if (-not $isAdmin) {
    Start-Process powershell -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    exit
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$form = New-Object Windows.Forms.Form
$form.Text = 'AutoCRD'
$form.Size = New-Object Drawing.Size(440, 390)
$form.StartPosition = 'CenterScreen'
$form.FormBorderStyle = 'FixedDialog'
$form.MaximizeBox = $false

function New-Lbl($text, $x, $y, $w, $h) {
    $l = New-Object Windows.Forms.Label
    $l.Text = $text
    $l.Location = "$x,$y"
    $l.Size = "$w,$h"
    $form.Controls.Add($l)
    return $l
}

New-Lbl 'AutoCRD' 15 15 400 35 | ForEach-Object {
    $_.Font = New-Object Drawing.Font('Segoe UI', 17, [Drawing.FontStyle]::Bold)
}

New-Lbl 'Chrome Remote Desktop startup manager' 15 50 400 22

New-Lbl 'Startup configuration:' 15 95 140 22
$lblMode = New-Lbl '' 160 95 240 22
$lblMode.Font = New-Object Drawing.Font('Segoe UI', 10, [Drawing.FontStyle]::Bold)

New-Lbl 'Remote Desktop service:' 15 125 140 22
$lblSvc = New-Lbl '' 160 125 240 22
$lblSvc.Font = New-Object Drawing.Font('Segoe UI', 10, [Drawing.FontStyle]::Bold)

$btnEnable = New-Object Windows.Forms.Button
$btnEnable.Text = 'Enable Auto-Start'
$btnEnable.Location = '15,175'
$btnEnable.Size = '190,45'
$btnEnable.BackColor = 'LightGreen'

$btnDisable = New-Object Windows.Forms.Button
$btnDisable.Text = 'Disable Auto-Start'
$btnDisable.Location = '220,175'
$btnDisable.Size = '190,45'
$btnDisable.BackColor = 'LightCoral'

$btnStart = New-Object Windows.Forms.Button
$btnStart.Text = 'Start Remote Desktop'
$btnStart.Location = '15,235'
$btnStart.Size = '190,40'

$btnStop = New-Object Windows.Forms.Button
$btnStop.Text = 'Stop Remote Desktop'
$btnStop.Location = '220,235'
$btnStop.Size = '190,40'

$form.Controls.AddRange(@($btnEnable, $btnDisable, $btnStart, $btnStop))

$status = New-Lbl '' 15 295 400 50
$status.ForeColor = 'DarkBlue'

function Get-Svc {
    Get-Service -Name 'chromoting' -ErrorAction SilentlyContinue
}

function Update-Status {
    $s = Get-Svc

    if (-not $s) {
        $lblMode.Text = 'Not installed'
        $lblMode.ForeColor = 'DarkRed'
        $lblSvc.Text = 'Not installed'
        $lblSvc.ForeColor = 'DarkRed'
        return
    }

    $startup = Get-CimInstance Win32_Service -Filter "Name='chromoting'" -ErrorAction SilentlyContinue

    if ($startup.StartMode -eq 'Auto') {
        $lblMode.Text = 'Enabled'
        $lblMode.ForeColor = 'DarkGreen'
    }
    else {
        $lblMode.Text = 'Disabled'
        $lblMode.ForeColor = 'DarkRed'
    }

    if ($s.Status -eq 'Running') {
        $lblSvc.Text = 'Running'
        $lblSvc.ForeColor = 'DarkGreen'
    }
    else {
        $lblSvc.Text = "$($s.Status)"
        $lblSvc.ForeColor = 'DarkRed'
    }
}

function Confirm($msg) {
    return ([Windows.Forms.MessageBox]::Show($msg, 'AutoCRD', 'YesNo', 'Question') -eq 'Yes')
}

$btnEnable.Add_Click({
    try {
        if (-not (Get-Svc)) {
            $status.Text = 'Chrome Remote Desktop is not installed.'
            return
        }

        Set-Service -Name 'chromoting' -StartupType Automatic
        Start-Service -Name 'chromoting'

        $status.Text = 'Auto-start enabled. Chrome Remote Desktop will start automatically with Windows.'

    }
    catch {
        $status.Text = "Error: $($_.Exception.Message)"
    }

    Update-Status
})

$btnDisable.Add_Click({
    if (-not (Confirm 'Disable automatic startup for Chrome Remote Desktop? This will not change your Windows power or sign-in settings.')) {
        return
    }

    try {
        Set-Service -Name 'chromoting' -StartupType Manual

        $status.Text = 'Auto-start disabled. The service will no longer start automatically with Windows.'

    }
    catch {
        $status.Text = "Error: $($_.Exception.Message)"
    }

    Update-Status
})

$btnStart.Add_Click({
    try {
        if (-not (Get-Svc)) {
            $status.Text = 'Chrome Remote Desktop is not installed.'
            return
        }

        Start-Service -Name 'chromoting'
        $status.Text = 'Chrome Remote Desktop started.'
    }
    catch {
        $status.Text = "Error: $($_.Exception.Message)"
    }

    Update-Status
})

$btnStop.Add_Click({
    if (-not (Confirm 'Stop Chrome Remote Desktop? This will disconnect active remote sessions.')) {
        return
    }

    try {
        if (-not (Get-Svc)) {
            $status.Text = 'Chrome Remote Desktop is not installed.'
            return
        }

        Stop-Service -Name 'chromoting' -Force
        $status.Text = 'Chrome Remote Desktop stopped.'
    }
    catch {
        $status.Text = "Error: $($_.Exception.Message)"
    }

    Update-Status
})

$timer = New-Object Windows.Forms.Timer
$timer.Interval = 3000
$timer.Add_Tick({ Update-Status })
$timer.Start()

Update-Status

[void]$form.ShowDialog()
