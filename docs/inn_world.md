# 客栈惊梦 · 场景与探索人物

> 本页记录早期场景和部分沿用的小物件。当前全景、支路、人物、剧情和复建入口见[信使版记录](inn-scroll.md)。

场景位于 `assets/inn/world/`，原创文件 36 张，PNG 总计 2,600,416 字节。以下所有新增图像均由 Codex 在本地使用程序绘制，绘制工具为 Pillow，构图和色板按本章确定。未下载外部图像，未使用第三方素材库或图像生成服务。无外部原始链接和附加的第三方授权或署名条件。项目方可以自行修改和用于本作，公开发行前仍需审核整包权利。

|文件名|实际使用位置|
|---|---|
|room、hall、town、path、grove、temple、shrine、vault、roof、dream，各含同名 .png 和 _sky.png|客房、大堂、小镇、竹径、灵狐浅滩、前庭、主殿、密室、悬月台、残梦。远景 960×360 以镜头一半速度滚动，中景为 1280×360|
|除 dream 外九张地图同名的 _detail.png|西窗红幔、酒柜、大桥幡市、苔石、浅滩花树与社门、庭院石佛、主殿双锣、地宫齿轮、天台双塔。以相同的本地程序像素绘制方式原创。|
|lamp.png、halo.png|灯笼、光晕和交互提示|
|host.png、guest.png、trader.png、child.png、monk.png|掌柜、湿衣客、茶娘、阿满、守寺人|

`scripts/inn/world.gd` 在运行时绘制平台、机关、道具、动态环境及前景。人物动作复用现有 `scripts/characters/pose_factory.gd`、`scripts/presentation/equipped_weapons.gd`、`scripts/presentation/fx/ink.gd` 映射的角色和武器，另外引用项目内 `assets/arena/robot.webp`、`assets/characters/xuanling/combo/fox.png`。这些既有文件未修改，原作者、外部链接、修改许可、署名义务和商业发行许可未核实。特别是已有异世界角色及关联资源应在获得授权或替换之前限本地测试，不能据此清单认定可商业发行。
