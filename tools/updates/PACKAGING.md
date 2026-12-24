# 离线组包

在仓库根目录使用 Python 3.12、cryptography 和 Pillow。测试命令为 `python -B -m unittest discover -s tools/updates -v`。脚本不上传、不部署，也不自动生成生产密钥。

## 从已构建文件组包

```powershell
python -B tools/updates/package_release.py --out "$env:BUILD_OUT/9" --sequence 9 --version 1.2.3 --key "$env:SIGN_PEM" --windows-pck "$env:BUILD_INPUT/versus.pck" --web-zip "$env:BUILD_INPUT/web-fast.zip" --android-release "$env:BUILD_INPUT/game.apk" --android-build 9 --android-package "$env:ANDROID_PACKAGE" --android-cert "$env:ANDROID_CERT_SHA256"
```

- 每次指定一个全新目录。可只保留目标平台。生成到同盘临时目录，全部校验和签名成功后一次改名，目标已存在则拒绝覆盖。使用 `--previous "$env:BUILD_OUT/8"` 可验证旧清单签名与递增序号，复用内容一致的分块，新目录不依赖旧目录。
- `--windows` 可替代 `--windows-pck`，通过 Godot 的 Windows Desktop 预设导出 PCK。`--web` 可替代 `--web-zip`，调用现有 [Web 构建工具](../web/README.md)。这两种构建需要先导入资源，并配置 `--godot` 或 `GODOT_BIN`，建议在独立构建工作区操作。预制 PCK 只检查文件头和长度，需另行验收版本、内容与运行结果。
- 安卓输入必须是已签名 APK。正式包由 PowerShell 7.2+ 和 `tools/android/check-release.ps1` 校验证书、包名、版本、ABI、权限及相关项目资源。证书 SHA-256 必须来自可信记录。内部调试仅用 `--android-debug PATH --android-build CODE` 替代正式包参数，校验签名、调试包名、版本码、架构与权限，可额外指定调试证书指纹。Android 工具链默认在仓库同级的 toolchain，可用 `--toolchain` 指定。调试和正式发布应使用不同的输出目录与信任配置。
- `--assets PATH` 指向已整理的资源目录，例如其中的 `ui/a.png` 会成为 `assets/ui/a.png`。只收小写 png、webp、ogg、wav，不递归跟随链接。最多 256 个文件、每个 16 MiB、累计 64 MiB，图片长宽各限 4096。Ogg 仅检查 Vorbis 文件头和页结构，解码仍需客户端验证。不要直接传带有 .import 文件的整个项目资源树。
- 平台版本号用 `--windows-build`、`--web-build`、`--assets-build`，省略时取 sequence。Android 必须传实际 versionCode。版本格式为三段数字，规则默认读取 channel.gd，可通过 `--rules` 指定。可以追加 `--mandatory` 和 `--announcement "更新说明"`。
- 私钥放在仓库和输出目录之外，使用外部 RSA PEM，建议 3072 位，加密口令由环境变量 `ZJDD_SIGN_PASSWORD` 提供。工具在执行外部命令时移除该变量。签名按 release.json 的完整 UTF-8 字节进行，包含末尾换行。生成与 `openssl dgst -sha256 -sign` 一致的 PKCS#1 v1.5 二进制签名。验签后禁止修改清单或换行符。

## 交付内容

安卓推荐按 `<通道>/<序号>/release` 或 `<通道>/<序号>` 归档，正式和测试通道分别保存。使用 `package_release.py` 时自动查找同级数字目录下的历史清单。可用 `--previous 旧目录` 指明上一版，用可重复的 `--android-history 旧目录` 补充非标准布局。保留发布目录的清单、签名及其 chunks，或在对应上一级目录保存原始签名文件 `ZJ-VS-DD-版本号.apk`。每次都应检查统计输出中的 `android_deltas`，数值是单个旧构建直升所需补丁的字节数，`full` 表示该版本走旧分块路径。第一次打包或没有历史包时没有补丁。

打包工具验证旧清单签名和原包摘要，按实际构建号选最近五个基包。每个补丁都独立回放并核对新 APK 大小和摘要。超过 64 MiB 或没有比完整包更小的差分会跳过。上传完整 chunks 目录，补丁和整包共用哈希命名空间。注意 `new_bytes` 统计发布目录的新增字节，不能用它推算单台设备的下载量。具体步骤见[安卓发布说明](../../docs/安卓直连更新.md)。

本机可运行 `python -B tools/updates/delta_trial.py "$env:GODOT_BIN"` 验证签名、断线重试、完整包回退、缓存和版本回退拒绝。镜像验证使用 `python -B -m unittest discover -s tools/updates/jd/mirror -v`。

`release.json`、`release.json.sig` 和 `chunks/<sha256>` 组成升级包。每块最多 2 MiB。增量按固定偏移与内容哈希复用，前段插入可能改变后续大量分块。Web 另交付 `web.zip` 与 `web.zip.sha256`，其摘要用于传输校验，未纳入签名清单。Web 清单仅携带刷新版本，须在可信发布流程中单独验证和部署站点。

底层 `build_release.py` 仅面向已验证的输入和本地测试。它要求明确传入 `--rules`，支持在原目录追加分块，直接替换各个清单文件。正式组包请使用上面的 `package_release.py`，避免两个文件替换之间发生中断。
