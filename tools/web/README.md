# 网页按需加载版

在项目根目录运行。需要匹配项目版本的 Godot 4.8 及 Web 导出模板、可用图形环境、Python 3.12 和 fonttools。先在源项目完成资源导入。浏览器回归另需 Playwright 和本机 Edge。

```powershell
& $env:GODOT_BIN --headless --path . --import
python -B tools/web/build.py --godot "$env:GODOT_BIN"
python -B tools/web/smoke.py
```

构建工具用原始大厅脚本渲染七名角色的待机图集，随后在临时副本内替换网页加载入口。原始字体、桌面素材、常规导出均保留。网页版大厅每四个模拟帧采样一次，共 24 帧。头像长边上限 640 像素，首页静态图长边上限 1280 像素。字体覆盖项目文本、常用标点和拉丁字符，用户输入的罕见汉字依赖系统字体。

## 加载顺序

- 首屏加载压缩引擎和启动包。菜单显示静态背景，停留约 12 秒后才请求循环视频。进入选角会取消未完成的视频请求。
- 单人、双人模式进入选角时请求头像与选角资源。六张地图预览来自引擎同尺寸截图。选图时用预览，确认开战时加载对应地图和声音。天台远景在启动包，栏杆与地面由场景绘制。
- 确认对战时载入公共战斗包及双方所需的专属包。玄一和青崖共用动作图集，血夜单独加载。部分小图、通用效果和过场图仍由公共包提供。
- 挑战选人加载 select 和 battle，每场确认后按双方角色与地图补包。教学额外需要 fox。联网大厅可以直接打开，等候、选角和确认期间准备双方所需数据。网页仅使用同源 /ws，大厅协议和房间服保持一致，版本见 [protocol.gd](../../scripts/net/protocol.gd)。按双方整队预加载角色和终结资源，验收见[本地与联机终结演出](../../docs/本地终结卡.md)。
- 冒险入口继续使用自身的 story 与 story_walk 分包。
- 每个包按内容边界分块，按压缩数据摘要命名。前台进度按已解压的大小统计。IndexedDB 以站点路径隔离。每次启动只清理已不在当前清单的旧块，未访问的有效分块仍保留。浏览器隐私设置、磁盘不足、清理站点数据、切换域名或协议可能导致重新下载。

## 部署

将 build/web-fast.zip 解压到新的静态目录。保持文件同级，先传所有资源，最后切换 index.html。入口保持 no-cache。带哈希的 game-*.js 和 *.bin 可长期缓存。分块内容由浏览器主动解压，不要为原始 bin 固定添加 Content-Encoding。保留上版资源一段时间，避免正在下载的用户中断。回滚时恢复原目录。build/web 是单独的普通导出。

游戏需要支持 DecompressionStream 的现代浏览器。单机功能只需静态 HTTP 服务。联机另需 WebSocket 房间服。不要通过 file:// 打开游戏。

## 维护与验证

stages.py 适配 Godot 4.8 的 PCK v4、现有脚本及预加载声明。修改资源路径、角色、地图、导出模板或升级引擎时核对分包和挂载依赖。packs.gd 在进入场景前完成挂载，loader.js 负责解压和缓存。项目内 .gdignore 避免桌面版导入网页构建模板。

smoke.py 在本机临时 HTTP 服务上禁用普通 HTTP 缓存，验证主菜单、选角、七名角色组合、切图进场、重复访问及大厅视频。线上在浏览器网络面板筛选 .bin 请求，观察进入各场景时的新增传输量。实际等待时间还取决于带宽、解压和 WebAssembly 初始化。

## 本机试玩和更多回归

私测网页 ZIP 在标准 web-fast.zip 的基础上附带 local/Preview.cs、启动脚本和相关说明。Windows 上运行「启动网页试玩.cmd」，保持终端开启，浏览器进入 http://127.0.0.1:18761/。源码中如需自行使用启动器，将 tools/web/local/Preview.cs 放到已解压网页的 local/ 目录，把同目录的 launch.cmd 放在 index.html 旁。

联机时先运行 Windows 试玩包中的「房间服-网页.cmd」。预览器仅在本机提供游戏文件和同源 /ws 转发，目标端口固定为 24762。浏览器验收使用独立上下文。

```powershell
python -B tools/web/smoke_modes.py --screens artifacts/modes
python -B tools/web/smoke_modes.py --screens artifacts/online --port 18761 online archive
python -B tools/web/smoke_rooms.py --screens artifacts/rooms --port 18761 --server-log "$serverLog" paired elevated
```

archive 会打完一场本地双人对战，检查当前测试浏览器的 IndexedDB 存档，重新加载页面后从 F9 查看首击和末帧。

最后一项要求指向本次本机测试专用的服务端日志，读取启动后的房间事件。paired 使用两个浏览器上下文创建、加入、选图、战斗、再战和退出。elevated 进入人机房、登上月下楼台屋脊，并等待局末与再战。
