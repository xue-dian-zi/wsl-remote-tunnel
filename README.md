# wsl-remote-tunnel

从 Linux 通过云服务器远程连接 Windows WSL 的完整方案。

解决三大痛点：WSL 开机不自启、重启后端口不可达、跨网络无法维护。

## 适用场景

- 一台 Windows 台式机 跑 WSL2 作为服务器
- 需要通过 阿里云/腾讯云/AWS 等云服务器 做跳板
- 运维端是 Linux 或 macOS，可能在任意网络

## 架构

```
运维端(Linux/Mac) ──→ 云服务器(公网IP) ──反向隧道─→ Windows WSL2
   任意网络             47.x.x.x:18822             192.168.x.x
```

## 快速开始

### 1. WSL 侧（Windows 台式机）

```bash
# 安装 autossh
sudo apt install autossh

# 创建 systemd 隧道服务
sudo tee /etc/systemd/system/wsl-tunnel.service << 'EOF'
[Unit]
Description=SSH Reverse Tunnel
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
ExecStartPre=/bin/sleep 30
ExecStart=/usr/bin/autossh -M 0 \
    -o StrictHostKeyChecking=no \
    -o TCPKeepAlive=yes \
    -o ServerAliveInterval=30 \
    -o ServerAliveCountMax=3 \
    -o ExitOnForwardFailure=yes \
    -R 0.0.0.0:18822:127.0.0.1:22 \
    -N root@YOUR_CLOUD_SERVER_IP
Restart=always
RestartSec=15

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl enable --now wsl-tunnel.service
```

### 2. 云服务器侧

```bash
# SSH 配置
sudo tee -a /etc/ssh/sshd_config << 'EOF'
GatewayPorts clientspecified
ClientAliveInterval 15
ClientAliveCountMax 2
EOF

sudo systemctl restart sshd

# 安全组/防火墙放行 18822
```

### 3. 运维端连接

```bash
# 跳板连接 WSL
ssh -J root@YOUR_CLOUD_SERVER_IP user@localhost -p 18822
```

## WSL 开机自启

Windows 任务计划程序，创建"系统启动时"任务，用**真实用户**（非 SYSTEM）：

```powershell
$action = New-ScheduledTaskAction -Execute "wsl.exe" `
    -Argument "-d Ubuntu -- sudo nohup sleep 999999"
$trigger = New-ScheduledTaskTrigger -AtStartup
$principal = New-ScheduledTaskPrincipal `
    -UserId "$env:USERDOMAIN\$env:USERNAME" `
    -LogonType S4U -RunLevel Highest
Register-ScheduledTask -TaskName "WSL_AutoStart" `
    -Action $action -Trigger $trigger -Principal $principal
```

## 踩过的大坑

| 问题 | 原因 | 解决 |
|------|------|------|
| 隧道反复断连 | systemd 的 `ExecStartPre pkill` 误杀正常隧道 | 去掉 pkill，让 autossh 自己管 |
| 冷启动绑不上端口 | mirrored 网络下 `localhost` DNS 失效 | 用 `127.0.0.1` |
| 冷启动隧道失败 | WSL 网络初始化未完成 | `ExecStartPre sleep 30` |
| 云服务器旧连接不释放 | SSH alive interval 太长 | `ClientAliveInterval 15` |
| SYSTEM 账户 WSL 不持久 | Win11 WSL 需要用户上下文 | 用真实用户账户 |
| netsh portproxy SSH RST | Windows TCP 栈 + 第三方防火墙 | 启用 WSL mirrored 网络 |

## 特别感谢

调试过程中参考了多个 LLM 的深度研究报告，帮助定位了冷启动 DNS 和 SYSTEM 账户问题。

## 许可

MIT
