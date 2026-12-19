# 客栈惊梦 · 本轮美术来源及加工记录

新增的十张全景和一张道具图、一张六格店员动作图和一张机关门原图均为本轮使用 OpenAI 图像生成工具按原创场景说明生成，未下载第三方图包，未引入额外第三方素材许可。生成内容的使用遵循生成服务的适用条款，不声明独占版权或第三方授权。原游戏人物、武器、特写、村民、辉光、音乐和音效沿用项目资源，未重新授权，也不包含在独立美术包内。

使用 Godot 4.8 执行 godot --headless -s tools/inn/pack_stages.gd -- <concepts绝对路径>。输出目录为 assets/inn/stages。十组场景各拆成 far、mid、floor、front。远景保留遮挡下的原画，中景沿手工指定的轮廓取样，两层共用部分像素，被遮区域未独立重绘。地面后沿 y=249，角色站位 y=280。近景从 y=304 开始，战斗时位于人物后方。道具编号 0 至 8 依次对应书信、玉佩、木匣、纸鸢、药草、机芯、告示牌、灯笼、拳谱。waiter 为店员端茶，gate 为机关门，passage 取自本章地宫远景。水流、火光、风叶和交互反馈由 scripts/inn/world.gd 实时叠加。

|原图|生成文件|SHA-256|
|---|---|---|
|cave.png|exec-8f6a9b6b-5c63-4b78-bb42-9da662e54b05.png|d11247b4687d57f9a83e24f3fa33afcb60dd678bc3fdb558c577808133a42c1e|
|gate.png|exec-9e59e880-e20c-4e4b-be21-501539db380c.png|1d80e69c07880090845d846db83847b0d30d07e5f0992c2d9f657d11780fafc7|
|grove.png|exec-0671bffc-92f7-45ad-8c42-311e79d235c4.png|45a8e267f5515c75b2873d0f8ae5ee099b0eb3fa20a46c4a5dee152448f49bf2|
|hall.png|exec-022c0da1-dc06-4274-b4f1-255ae5d423df.png|8e9dd9dfd0ae13d687d749a2ed5e6aa6d13edcbad6a7ea278e9e01c4a0066db4|
|path.png|exec-2430b273-63b2-4d02-80a3-8235c5239489.png|9b7c4cf4b6ca19eb2abb0d84626bb085c9654b45ca0b96651509f4c57c49ec06|
|props.png|exec-9b90d941-4829-4801-bba8-3f12f8036bf5.png|9d78b08022488f8ce368986f7569f09e3f5bb5aab1fb95740e4e0c7632b7b96c|
|roof.png|exec-fc03b59c-7053-4972-97af-0663c9f66079.png|6968f32d747a7c04d9d06a9cd3375ea8b85f819e68b75cc93113cbd5809a4401|
|room.png|exec-6ef6a6a0-0f88-4458-9375-b72e0c4731f8.png|55d9a12528d6af71245494cc856a2d51393d482912cd0273514105adb1c51d12|
|shrine.png|exec-c2b66711-0bc5-4da5-96c9-1d981dafcd98.png|c2398c11e68c21dfab3051214fd9eb6a04b02a2ca0a703d794d250d85da7a30e|
|temple.png|exec-4fd71046-94f0-43f0-be19-09a40303ba5f.png|0c4bfc6c4cdc7dde08e66285cc74a597af42c28b059c80c3de9367ef13cac38a|
|town.png|exec-7abf9831-b82b-4980-a58b-0d6495941596.png|75e351004418d66a6d8f1f18d3017afd8cda711c4e3b51c3790c1fff2434135f|
|vault.png|exec-0e678cb2-f865-43ed-8177-2bed135cff41.png|944454bd2599896d733a21825b1bc97dd7648207756245eec09988577a051918|
|waiter.png|exec-48d16848-ac91-4eb5-b228-9eec44868345.png|478ebd1b83c1f9bd77a7b8fedd16854fea29b656077a9e00bf5cb1c450f9b459|
