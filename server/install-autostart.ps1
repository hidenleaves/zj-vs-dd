# 在登录时启动 zj vs dd 房间服务器
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$target = Join-Path $root 'run-server.cmd'
if (-not (Test-Path -LiteralPath $target)) {
    throw 'run-server.cmd not found next to this script.'
}
$startup = [Environment]::GetFolderPath('Startup')
$link = Join-Path $startup 'zj-vs-dd-server.lnk'
$shell = New-Object -ComObject WScript.Shell
$shortcut = $shell.CreateShortcut($link)
$shortcut.TargetPath = $target
$shortcut.WorkingDirectory = $root
$shortcut.WindowStyle = 7
$shortcut.Description = 'zj vs dd room server'
$shortcut.Save()
Write-Host "Added login autostart: $link"
Write-Host 'Remove it with uninstall-autostart.ps1 or by deleting that shortcut.'
Write-Host 'Tip: disable sleep in Windows power settings while this PC acts as the server.'
