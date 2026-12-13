# zj vs dd 房间服务器 · Windows 部署包

把一台闲置 Windows 电脑变成固定的《zj vs dd》房间服务器。服务端不渲染画面，只运行房间管理和 60 Hz 战斗模拟；玩家用六位房间号加入。

## 包内结构

```text
zj-vs-dd-server-YYYYMMDD/
  run-server.cmd            启动服务端（首次会自动导入素材）
  install-autostart.ps1     添加登录自启
  uninstall-autostart.ps1   移除登录自启
  README.md                 本文件
  Godot/                    Godot 4.8 stable（未修改的官方 Windows 构建）
    LICENSE.txt             Godot 引擎许可（MIT）
  app/                      游戏/服务端工程
  logs/                     首次导入、运行日志
```

服务端和客户端必须使用**同一版本的游戏包**。

## 第一次运行

1. 把整个压缩包解压到一个固定目录，例如 `C:\zj-server`。不要直接在压缩包里双击。
2. 双击 `run-server.cmd`。第一次会先导入素材（可能一两分钟），然后启动服务端。
3. 窗口出现类似下面的行即成功：

   ```text
   SERVER_READY name=zj vs dd 房间服 port=24760 bind=:: panel=127.0.0.1:8080 lan=192.168.1.24 ipv6=240e:b8f:2b5:8200:... version=1
   ```

   `lan=` 是同一 WiFi 下客户端要填的 IPv4 地址；`ipv6=` 是跨网络的 IPv6 地址。`bind=::` 表示同时监听 IPv4 和 IPv6（Godot 4.8 实测双栈可用），系统没有 IPv6 时会自动退回 IPv4。窗口需要保持打开；关闭窗口或按 Ctrl+C 会停止服务端。
4. Windows 防火墙询问时，只允许**专用网络**。若没有弹窗，可用管理员 PowerShell 添加规则：

   ```powershell
   New-NetFirewallRule -DisplayName "zj-vs-dd room server" `
     -Direction Inbound -Protocol UDP -LocalPort 24760 -Action Allow -Profile Private
   ```

   这条规则同时放行 IPv4 和 IPv6 入站。WiFi 被 Windows 识别为“公用网络”时，要么把网络改为专用，要么把 `-Profile Private` 改成 `Public`。

## 玩家怎么加入

1. 打开游戏 → 联网模式 → 顶部「大厅」。
2. 服务器地址填 `lan=` 显示的地址（例如 `192.168.1.24`），端口 `24760`，点「连接服务器」。地址会保存，下次自动连接。
3. 一人「创建房间」得到六位房间号，另一人输入房间号「加入房间」，或点「随机匹配」。
4. 双方选角、准备即开始。R 申请再战，Esc 离开房间。

同一台电脑测试：服务器保持运行，游戏里填 `127.0.0.1` 即可；再开第二个游戏窗口即可对战。

## 管理面板

在服务器这台电脑的浏览器打开：

```text
http://127.0.0.1:8080/
```

可查看在线人数、房间、座位、角色、回合、帧数、每座 RTT、运行时长、帧耗时和引擎内存。面板是只读的，没有任何踢人或改配置的入口。

默认只监听本机。想从另一台电脑看，把 `run-server.cmd` 里的 `--panel-bind 127.0.0.1` 改为 `--panel-bind 0.0.0.0`，并在防火墙放行 TCP 8080（仅专用网络）。不要把它映射到公网。

## 登录自启

在服务器电脑上，右键开始菜单 → Windows PowerShell，执行：

```powershell
cd C:\zj-server
powershell -ExecutionPolicy Bypass -File .\install-autostart.ps1
```

会在当前用户的「启动」文件夹里放一个最小化的快捷方式；登录后自动运行 `run-server.cmd`。移除：

```powershell
powershell -ExecutionPolicy Bypass -File .\uninstall-autostart.ps1
```

建议同时：

- 在电源设置里关闭睡眠（接电运行时）。
- 优先使用网线；WiFi 也能用，但抖动会表现为对战卡顿。
- 不要在服务器上同时跑大型游戏或下载任务。

## 修改端口

编辑 `run-server.cmd` 中的：

```text
--port 24760 --panel 8080
```

客户端在大厅里填相同的 UDP 端口。改端口后记得同步防火墙规则。

## 跨 WiFi / 公网

服务端没有自动 NAT 穿透。按你的网络条件选一种：

- **公网 IPv4**：路由器把 UDP 24760 转发到这台电脑，配合 DDNS；客户端填公网地址。
- **IPv6（已支持）**：服务端默认绑定 `::`，IPv6 和 IPv4 客户端都能连。需要路由器 IPv6 防火墙放行到这台电脑的 UDP 24760，并执行上面的 Windows 防火墙规则；客户端填 `ipv6=` 显示的完整地址。优先用稳定的公网地址：`netsh interface ipv6 show addresses` 里 Address Type 为 `Public` 的那个；`Temporary` 会轮换，`Deprecated` 不要用。运营商前缀变化后地址也会变，可配支持 AAAA 的 DDNS。想强制只开 IPv4，把 `run-server.cmd` 里的启动参数加上 `--bind 0.0.0.0`。
- **没有公网地址**：用 Tailscale、ZeroTier 等虚拟局域网，把两台电脑放进同一虚拟网段，客户端填服务器的虚拟网 IP。
- 跨网络时仍然只允许信任的朋友；没有账号、密码或加密，房间号就是入场券。

管理面板不要暴露公网。

## 更新版本

1. 在服务器窗口按 Ctrl+C 停止。
2. 用新版本的 `app/` 整个替换旧 `app/`（保留 `logs/`、`Godot/`、脚本）。
3. 重新双击 `run-server.cmd`。新版本第一次运行会重新导入素材。

客户端也要同步更新到同一版本，否则握手会提示版本不一致。

## 常见问题

- **`SERVER_ERROR port 24760: Can't create`**：端口已被其他程序占用（可能是旧的服务器进程）。关闭旧进程，或改端口。
- **客户端一直“正在连接”**：检查地址是否为服务器的局域网 IPv4 或 `ipv6=` 地址（IPv6 直接填完整地址，不要加方括号）、防火墙是否放行 UDP 24760、两台电脑是否在同一网络。
- **IPv6 连不上**：确认启动行是 `bind=::`；Windows 和路由器的 IPv6 防火墙都要允许入站 UDP 24760；运营商前缀变化后旧地址会失效。
- **“房间不存在”**：房间号输错、房主已关闭房间，或服务器重启过（服务端只在内存中保存房间）。
- **对局中突然回到大厅**：对手掉线超过 30 秒、网络中断，或服务端关闭。重连后需要重新选角准备。
- **双方卡住不同步**：两端版本不一致或网络长时间中断；双方更新到同一游戏包后重试。

## 限制

- 服务端重启会清空全部房间和玩家。
- 掉线会中止当前对局；30 秒内回到同一房间可以重新选角，不能原地续战。
- 没有账号、排位、观战、回放或持久化。
- 未在两台真实设备/真实 WiFi 上验证过的部分，请以实际运行结果为准。

## 许可

- Godot Engine 4.8 stable：MIT，见 `Godot/LICENSE.txt`。
- 游戏与工程代码：私有项目，未授予再分发许可。
- 角色/特效素材的来源与许可见 `app/THIRD_PARTY_NOTICES.md`。
