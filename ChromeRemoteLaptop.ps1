# AlwaysOn v2 - start/stop panel for keeping this laptop reachable via Chrome Remote Desktop.
#  Always-on mode: never sleeps (lid closed too), no password after screen off, optional auto sign-in.
#  Chrome Remote Desktop service: start/stop it from the same window.

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Start-Process powershell -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    exit
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$winlogon = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'
$stateDir = Join-Path $env:ProgramData 'AlwaysOn'
$stateFile = Join-Path $stateDir 'on.flag'
New-Item -ItemType Directory -Force $stateDir | Out-Null

$form = New-Object Windows.Forms.Form
$form.Text = 'AlwaysOn'
$form.Size = New-Object Drawing.Size(440, 560)
$form.StartPosition = 'CenterScreen'
$form.FormBorderStyle = 'FixedDialog'
$form.MaximizeBox = $false

function New-Lbl($text, $x, $y, $w, $h) {
    $l = New-Object Windows.Forms.Label
    $l.Text = $text; $l.Location = "$x,$y"; $l.Size = "$w,$h"
    $form.Controls.Add($l); return $l
}

# ---- status ----
$null = New-Lbl 'Always-on mode:' 15 15 130 22
$lblMode = New-Lbl '' 150 15 250 22; $lblMode.Font = New-Object Drawing.Font('Segoe UI', 10, [Drawing.FontStyle]::Bold)
$null = New-Lbl 'Remote Desktop service:' 15 42 130 22
$lblSvc = New-Lbl '' 150 42 250 22; $lblSvc.Font = New-Object Drawing.Font('Segoe UI', 10, [Drawing.FontStyle]::Bold)

# ---- always-on settings ----
$chkAuto = New-Object Windows.Forms.CheckBox
$chkAuto.Text = 'Auto sign-in after restarts (no password screen)'
$chkAuto.Location = '15,85'; $chkAuto.Size = '400,24'; $chkAuto.Checked = $true
$form.Controls.Add($chkAuto)
$null = New-Lbl 'Windows password for this account (blank if it has none):' 15 115 400 20
$txtPw = New-Object Windows.Forms.TextBox
$txtPw.UseSystemPasswordChar = $true; $txtPw.Location = '15,137'; $txtPw.Size = '250,24'
$form.Controls.Add($txtPw)
$warn = New-Lbl 'A password typed here is stored unencrypted in the registry (how Windows auto sign-in works). It is deleted when you press Stop always-on.' 15 168 400 44
$warn.ForeColor = 'DarkRed'

$btnStart = New-Object Windows.Forms.Button
$btnStart.Text = 'START always-on'; $btnStart.Location = '15,225'; $btnStart.Size = '190,48'
$btnStart.BackColor = 'LightGreen'
$btnStop = New-Object Windows.Forms.Button
$btnStop.Text = 'STOP always-on'; $btnStop.Location = '220,225'; $btnStop.Size = '190,48'
$btnStop.BackColor = 'LightCoral'

$btnSvcStart = New-Object Windows.Forms.Button
$btnSvcStart.Text = 'Start Remote Desktop'; $btnSvcStart.Location = '15,290'; $btnSvcStart.Size = '190,40'
$btnSvcStop = New-Object Windows.Forms.Button
$btnSvcStop.Text = 'Stop Remote Desktop'; $btnSvcStop.Location = '220,290'; $btnSvcStop.Size = '190,40'

$btnPower = New-Object Windows.Forms.Button
$btnPower.Text = 'Shut down laptop now'; $btnPower.Location = '15,345'; $btnPower.Size = '190,36'
$btnRestart = New-Object Windows.Forms.Button
$btnRestart.Text = 'Restart laptop now'; $btnRestart.Location = '220,345'; $btnRestart.Size = '190,36'
$form.Controls.AddRange(@($btnStart, $btnStop, $btnSvcStart, $btnSvcStop, $btnPower, $btnRestart))

$status = New-Lbl '' 15 400 400 110
$status.ForeColor = 'DarkBlue'

# ---- helpers ----
function Get-Svc { Get-Service -Name 'chromoting' -ErrorAction SilentlyContinue }

function Update-Status {
    if (Test-Path $stateFile) { $lblMode.Text = 'ON'; $lblMode.ForeColor = 'DarkGreen' }
    else { $lblMode.Text = 'OFF'; $lblMode.ForeColor = 'DarkRed' }
    $s = Get-Svc
    if (-not $s) { $lblSvc.Text = 'Not installed'; $lblSvc.ForeColor = 'DarkRed' }
    elseif ($s.Status -eq 'Running') { $lblSvc.Text = 'Running'; $lblSvc.ForeColor = 'DarkGreen' }
    else { $lblSvc.Text = "$($s.Status)"; $lblSvc.ForeColor = 'DarkRed' }
}

function Confirm($msg) {
    return ([Windows.Forms.MessageBox]::Show($msg, 'AlwaysOn', 'YesNo', 'Warning') -eq 'Yes')
}

$btnStart.Add_Click({
    try {
        powercfg /change standby-timeout-ac 0 | Out-Null
        powercfg /change standby-timeout-dc 0 | Out-Null
        powercfg /change hibernate-timeout-ac 0 | Out-Null
        powercfg /change hibernate-timeout-dc 0 | Out-Null
        powercfg /change disk-timeout-ac 0 | Out-Null
        powercfg /change monitor-timeout-ac 5 | Out-Null
        powercfg /change monitor-timeout-dc 5 | Out-Null
        powercfg /setacvalueindex SCHEME_CURRENT SUB_BUTTONS LIDACTION 0 | Out-Null
        powercfg /setdcvalueindex SCHEME_CURRENT SUB_BUTTONS LIDACTION 0 | Out-Null
        powercfg /setacvalueindex SCHEME_CURRENT SUB_NONE CONSOLELOCK 0 | Out-Null
        powercfg /setdcvalueindex SCHEME_CURRENT SUB_NONE CONSOLELOCK 0 | Out-Null
        powercfg /setactive SCHEME_CURRENT | Out-Null
        Set-ItemProperty 'HKCU:\Control Panel\Desktop' ScreenSaverIsSecure '0' -ErrorAction SilentlyContinue
        if ($chkAuto.Checked) {
            Set-ItemProperty $winlogon AutoAdminLogon '1'
            Set-ItemProperty $winlogon DefaultUserName $env:USERNAME
            Set-ItemProperty $winlogon DefaultDomainName $env:USERDOMAIN
            Set-ItemProperty $winlogon DefaultPassword $txtPw.Text
        }
        Set-Content $stateFile 'on'
        $s = Get-Svc; if ($s -and $s.Status -ne 'Running') { Start-Service chromoting -ErrorAction SilentlyContinue }
        $status.Text = 'Always-on mode started: no sleep, lid close does nothing, no password on wake.'
    } catch { $status.Text = "Error: $($_.Exception.Message)" }
    Update-Status
})

$btnStop.Add_Click({
    if (-not (Confirm 'If you are connected remotely, the laptop may go to sleep and you will not be able to reconnect.  Stop always-on mode?')) { return }
    try {
        powercfg /change standby-timeout-ac 30 | Out-Null
        powercfg /change standby-timeout-dc 15 | Out-Null
        powercfg /change hibernate-timeout-ac 180 | Out-Null
        powercfg /change hibernate-timeout-dc 60 | Out-Null
        powercfg /setacvalueindex SCHEME_CURRENT SUB_BUTTONS LIDACTION 1 | Out-Null
        powercfg /setdcvalueindex SCHEME_CURRENT SUB_BUTTONS LIDACTION 1 | Out-Null
        powercfg /setacvalueindex SCHEME_CURRENT SUB_NONE CONSOLELOCK 1 | Out-Null
        powercfg /setdcvalueindex SCHEME_CURRENT SUB_NONE CONSOLELOCK 1 | Out-Null
        powercfg /setactive SCHEME_CURRENT | Out-Null
        Set-ItemProperty $winlogon AutoAdminLogon '0'
        Remove-ItemProperty $winlogon DefaultPassword -ErrorAction SilentlyContinue
        Remove-Item $stateFile -ErrorAction SilentlyContinue
        $status.Text = 'Always-on mode stopped: normal sleep and password settings restored, stored password deleted.'
    } catch { $status.Text = "Error: $($_.Exception.Message)" }
    Update-Status
})

$btnSvcStart.Add_Click({
    try {
        if (-not (Get-Svc)) { $status.Text = 'Chrome Remote Desktop host is not installed on this PC.'; return }
        Start-Service chromoting
        $status.Text = 'Remote Desktop service started.'
    } catch { $status.Text = "Error: $($_.Exception.Message)" }
    Update-Status
})

$btnSvcStop.Add_Click({
    if (-not (Confirm 'Stopping Remote Desktop will disconnect you if you are connected remotely, and you will NOT be able to start it again from a distance.  Stop it?')) { return }
    try {
        if (-not (Get-Svc)) { $status.Text = 'Chrome Remote Desktop host is not installed on this PC.'; return }
        Stop-Service chromoting -Force
        $status.Text = 'Remote Desktop service stopped.'
    } catch { $status.Text = "Error: $($_.Exception.Message)" }
    Update-Status
})

$btnPower.Add_Click({
    if (Confirm 'Shut down the laptop now? You will not be able to turn it back on remotely.') { shutdown.exe /s /f /t 5 }
})
$btnRestart.Add_Click({
    if (Confirm 'Restart the laptop now? It only comes back on its own if auto sign-in is enabled.') { shutdown.exe /r /f /t 5 }
})

$timer = New-Object Windows.Forms.Timer
$timer.Interval = 3000
$timer.Add_Tick({ Update-Status })
$timer.Start()

Update-Status
[void]$form.ShowDialog()
