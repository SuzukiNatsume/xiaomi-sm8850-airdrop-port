# Xiaomi SM8850 AirDrop Port

面向小米 SM8850 设备的 KernelSU 模块，为小米互传和 Google Quick Share（Mosey）提供 AirDrop 互通支持。

## v2.4

- 使用三星 SM-S9480（S9480ZHS6BZL3）的 Peach v2 固件和配套的 6.12 QCA、Wonder 驱动，保留现有 Data20.msc 和小米板级校准数据。
- 开机解锁后，自动为兼容的 Mosey 共享配置启用 A-MPDU。按配置结构和配套开关判断，不绑定 Mosey 版本号。缺少配套参数或格式无法识别时跳过。Google 刷新配置后可能需要重启才能重新应用。
- 同一视频 Mac → myron 单次测试从 34.41 MB/s 提升到 37.49 MB/s。实际速度会随无线环境变化，多文件稳定性尚待验证。详见[驱动和测试记录](driver/README.md)。

## 安装

安装器检查内核版本标识 `6.12.*-android16-*` 和 Peach v2 驱动路径。实测环境为 HyperOS 4（Android 17）、6.12.69。模块信息中记录的测试机型是 REDMI K90 Pro Max（myron）。其他机型的兼容性尚未确认。

1. 备份重要数据，确保能在启动异常时禁用模块。模块会替换 Wi-Fi 驱动和固件，并修改 Google Play 服务配置，版本不匹配可能导致 Wi-Fi 不可用或启动失败。
2. 从 [v2.4 Release](https://github.com/SuzukiNatsume/xiaomi-sm8850-airdrop-port/releases/tag/v2.4) 下载 `xiaomi-sm8850-airdrop-port-v2.4.zip`。GitHub 自动生成的源码压缩包不能直接刷入。
3. 在 KernelSU 模块管理中安装 ZIP，重启并解锁设备。已安装旧版可直接升级。
4. 若 Wi-Fi 异常，在 KernelSU 卸载模块并重启。卸载脚本仅在共享配置仍与模块写入的内容一致时恢复该项备份。

## 项目文件

- `ksu_module_v2/` 包含 v2.4 安装包的完整内容，`ksu_module/` 保留初版模块。
- `firmware/`、`modules/`、`mosey/` 和 `xoscomm/` 存放相关组件。
- 根目录保留各版本的安装包。

## 许可

本项目的原创部分采用 [MIT + NO CLAUDE License (MITNC-1.0)](LICENSE)。第三方固件、内核模块、应用和库的权利归各自权利人所有，适用其各自的许可条款。
