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
## V3 图层与角色增补

本节替代上文旧的共用像素拆层说明。沿用十幅场景，pack_stages 按各场景可见窗口切分，远景沿边缘扩展到视差所需的余量，灯链取自客栈。遮挡区仅做有限延展，不能任意扩大视差。

本轮以现有项目人物为参考，使用 OpenAI 图像生成工具制作分镜四联画、纸张底纹、拳术师、玄玲和砚秋各一张探索动作图。适用生成服务条款和原项目素材权限，不主张独占版权。未另行下载第三方素材，原项目配音、音效、人物与立绘按原权限沿用。本次未核验原项目对外商业发行权。

原图记录（文件名、生成标识、SHA-256）如下。

```text
paper.png	exec-95830d01-0857-4acc-8adf-0946874b3d5e.png	cbc6ca938119c476deb575c8256383de3e5e23d71a9d5b1a113d08a29a42f498
ending.png	exec-9e8846bd-a71e-442b-8ebc-d64474c60c2b.png	fcafdfc7351b051f6ed23bef42ba79616d3d77451684e7612358afc0563a25b0
boxer_walk.png	exec-cb917b1c-e924-4f0a-9a37-ad88fc96afee.png	2b1063da9fe77be55faccf4d98497738b6859a34a4b4edf471793380c6e95b9f
xuanling_walk.png	exec-40eb7be9-6fc3-4ad4-aba9-a8d37ba566b2.png	a6011ec4e920b7645ac7ecfa6cfb05e61f46f8b13e5bb6e0e669ff46ec493fb3
yanqiu_walk.png	exec-fc86dc90-b912-4b7a-b412-4f762a66c2c6.png	d69abce54685fe84bd8d46e751f1442baac5603013149345545b0382a5f0cf4f
 ```

## 第一章主角 · 沈归

角色原画 portrait.png 与三组动作 travel.png、martial.png、action.png 均由 OpenAI 图像生成工具为本项目生成，适用生成服务使用条款。未引用第三方角色素材。通过 tools/inn/pack_shengui.gd 整理为 assets/inn/folio/shengui 系列资源。以下为源图 SHA256。
- portrait.png CC5582227A41396C4DC2B2C1A665FF50F2B6AB2D272D1591C1B3652505E08CAD
- travel.png 07356A8C910EF627F669E63B567C1CF5A9699FC052842871BBAF784DE3492E9A
- martial.png FB9E45DC0D4A4550497B276A95CF8AE03C62E1759CB6C813726516C99F18CBAF
- action.png D536F51F4F52000A871F96715476D6B7137C8286CF3E74402030E7B7C2F69665

## 信使版的装配与来源

本页前文记录历次制作，旧版与当前显示层有差别。[卷一复验](inn-scroll.md)列出取材别名和显示层。[原画索引](inn-art-sources.csv)给出每张图的用途和来源。月门倒影取自旧版地宫远层编码后再解码的图像，现已在切图工具内复现当时的取样过程。
