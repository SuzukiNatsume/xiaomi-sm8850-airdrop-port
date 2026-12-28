# Xiaomi SM8850 AirDrop Port

面向小米 SM8850 设备的 KernelSU 模块，为小米互传和 Google Quick Share（Mosey）提供 AirDrop 互通支持。

## v3.0

- **彻底修复双开（硬件 A-MPDU + 自动速率 RA）混合多文件发送卡死**：`wonder.ko` 恢复 `mgmt_retry_limit = 0`、`data_retry_limit = 0`（沿用高通 Peach v2 固件默认重传阈值，避免截断 RA 降速回退链导致 `status=2` 0-ACK 死锁），并保留 `sta-local.patch` 兼容双关模式。
- **彻底修复小米互传双向限速与接收断流**：修补 `libxos.so` 五处瓶颈——单播发送队列容量 `32 → 1024`、禁用打乱 TCP 顺序的 `rotate-defer`、AWDL 时隙末尾保护间隔 `3 TU → 8 TU`、同窗口连续排空队列（解除 `poll()` 1 ms/包上限），以及接收侧放行无 `_airdrop._tcp` 服务记录的对端注册 `SET_STATION_INFO`（恢复 RX A-MPDU ADDBA 协商）。
- **Quick Share 与 WebUI**：内置更新版 MoseyApp（`1.0.1019059359`），解决接收卡 `Verifying` / 100% 问题；KernelSU WebUI 提供独立的 A-MPDU 与 RA 开关（默认 `11 11 11` 双开）。
- **实测表现（REDMI K90 Pro Max ↔ Mac，A-MPDU + RA 双开）**：
  - Google Quick Share：发送混合大小文件峰值 ~32 MB/s（`257 Mbps`），接收 ~35–37 MB/s。
  - 小米互传：发送混合大小文件持续 20–26 MB/s（峰值 37 MB/s），接收 ~17–20 MB/s。

## 已知限制

- **小米互传单次接收 2 GiB 上限**：小米官方 `com.miui.mishare.connectivity` 应用层的 `AirDropServer` 存在有符号 32 位整型上限（`Integer.MAX_VALUE` = `2,147,483,647` 字节，约 2.00 GiB）。单次接收总大小超过 2 GiB 时，小米互传 App 会自行抛出 `IOException: Upload body exceeds limit` 并中止传输（界面提示对方取消/失败）。此为小米互传 App 自身限制，非驱动或本模块问题：
  - 单次 ≤ 2 GiB 的文件，小米互传与 Google Quick Share 均可满速双向收发；
  - 单次 > 2 GiB 的文件接收，请直接使用 **Google Quick Share**（无此 2 GiB 限制）。

## v2.4

- 使用三星 SM-S9480（S9480ZHS6BZL3）的 Peach v2 固件和配套的 6.12 QCA、Wonder 驱动，保留现有 Data20.msc 和小米板级校准数据。
- 开机解锁后，自动为兼容的 Mosey 共享配置启用 A-MPDU。按配置结构和配套开关判断，不绑定 Mosey 版本号。缺少配套参数或格式无法识别时跳过。Google 刷新配置后可能需要重启才能重新应用。
- 同一视频 Mac → myron 单次测试从 34.41 MB/s 提升到 37.49 MB/s。实际速度会随无线环境变化，多文件稳定性尚待验证。详见[驱动和测试记录](driver/README.md)。

## 安装

安装器检查内核版本标识 `6.12.*-android16-*` 和 Peach v2 驱动路径。实测环境为 HyperOS 4（Android 17）、6.12.69。模块信息中记录的测试机型是 REDMI K90 Pro Max（myron）。其他机型的兼容性尚未确认。

1. 备份重要数据，确保能在启动异常时禁用模块。模块会替换 Wi-Fi 驱动和固件，并修改 Google Play 服务配置，版本不匹配可能导致 Wi-Fi 不可用或启动失败。
2. 从 [v3.0 Release](https://github.com/SuzukiNatsume/xiaomi-sm8850-airdrop-port/releases/tag/v3.0) 下载 `xiaomi-sm8850-airdrop-port-v3.0.zip`。GitHub 自动生成的源码压缩包不能直接刷入。
3. 在 KernelSU 模块管理中安装 ZIP，重启并解锁设备。已安装旧版可直接升级。
4. 若 Wi-Fi 异常，在 KernelSU 卸载模块并重启。卸载脚本仅在共享配置仍与模块写入的内容一致时恢复该项备份。

## 项目文件

- `ksu_module_v2/` 包含 v3.0 安装包的完整内容，`ksu_module/` 保留初版模块。
- `firmware/`、`modules/`、`mosey/` 和 `xoscomm/` 存放相关组件。
- 根目录仅保留最新 `v3.0` 安装包（历史版本请见 GitHub Releases）。

## 许可

本项目的原创部分采用 [MIT + NO CLAUDE License (MITNC-1.0)](LICENSE)。第三方固件、内核模块、应用和库的权利归各自权利人所有，适用其各自的许可条款。
