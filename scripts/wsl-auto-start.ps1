# WSL 开机自启脚本
# 在 Windows 任务计划程序中配置"系统启动时"运行
# 使用真实用户账户（非 SYSTEM）

$log = "$env:USERPROFILE\wsl-autostart.log"
"$(Get-Date) WSL AutoStart" | Out-File $log

# 防火墙规则（根据需要修改端口）
netsh advfirewall firewall add rule name="WSL-SSH" dir=in action=allow `
    protocol=TCP localport=22 profile=any >> $log 2>&1
netsh advfirewall firewall add rule name="WSL-HTTP" dir=in action=allow `
    protocol=TCP localport=8080 profile=any >> $log 2>&1

# 启动 WSL 并保持运行
Start-Process -WindowStyle Hidden -FilePath "wsl.exe" `
    -ArgumentList "-d Ubuntu -- sudo nohup sleep 999999" >> $log 2>&1

# 等待 systemd 就绪
for ($i=1; $i -le 12; $i++) {
    $s = (wsl -d Ubuntu -- systemctl is-system-running 2>&1).Trim()
    if ($s -eq "running" -or $s -eq "degraded") { break }
    Start-Sleep -Seconds 10
}

"$(Get-Date) Done" | Out-File $log -Append
