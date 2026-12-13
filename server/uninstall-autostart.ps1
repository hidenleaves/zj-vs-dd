# 移除 zj vs dd 房间服务器的登录自启
$link = Join-Path ([Environment]::GetFolderPath('Startup')) 'zj-vs-dd-server.lnk'
if (Test-Path -LiteralPath $link) {
    Remove-Item -LiteralPath $link
    Write-Host "Removed $link"
} else {
    Write-Host 'No autostart shortcut found.'
}
