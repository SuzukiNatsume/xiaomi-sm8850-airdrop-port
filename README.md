# Xiaomi SM8850 AirDrop Port

面向小米 SM8850 设备的 KernelSU 模块，为小米互传和 Google Quick Share（Mosey）提供 AirDrop 互通支持。

## 安装

目标环境为 HyperOS 4、GKI 6.12 和 Peach v2。模块信息中记录的测试机型是 REDMI K90 Pro Max（myron）。其他机型的兼容性尚未确认。

1. 备份重要数据，确保能在启动异常时禁用模块。模块会替换 Wi-Fi 驱动和固件，并修改 Google Play 服务配置，版本不匹配可能导致 Wi-Fi 不可用或启动失败。
2. 从 [v2.2 Release](https://github.com/SuzukiNatsume/xiaomi-sm8850-airdrop-port/releases/tag/v2.2) 下载 `xiaomi-sm8850-airdrop-port-v2.2.zip`。GitHub 自动生成的源码压缩包不能直接刷入。
3. 在 KernelSU 模块管理中安装 ZIP，重启并解锁设备。

## 项目文件

- `ksu_module_v2/` 包含 v2.2 安装包的完整内容，`ksu_module/` 保留初版模块。
- `firmware/`、`modules/`、`mosey/` 和 `xoscomm/` 存放相关组件。
- 根目录保留各版本的安装包。

## 许可

本项目的原创部分采用 [MIT + NO CLAUDE License (MITNC-1.0)](LICENSE)。第三方固件、内核模块、应用和库的权利归各自权利人所有，适用其各自的许可条款。
