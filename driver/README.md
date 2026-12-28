# myron 6.12 Quick Share 驱动实验

v2.4 已将配套驱动集成到 KernelSU 模块。实测内核为 myron 的 6.12.69-android16-6-g43b5ab7e247d-abogki561813157-4k。下文保留集成前的临时加载测试记录。两个 .ko 必须配套，不能混用旧版 Wonder 或高通驱动。

## 实现范围

以 Madrid 6.18 的站点管理、帧聚合和速率自适应接口为参照。使用公开的 Google Wonder 源码和高通 5.2.1.152V 的 Peach v2 支持，未直接使用 Madrid 的 6.18 二进制。上游源码及其修改遵循各文件原许可证。仓库的 MITNC 不替代这些许可证。

- wonder-612.patch 适配 6.12 的 mac80211 回调和 myron 的共享设备树节点，处理绑定失败、设备引用和资源清理。按站点协商的 HT 参数填充聚合字段，将固件拒绝站点和速率请求的错误传回调用方。启动时使用无线设备的重试上限。
- qca-612.patch 补齐 IPA 日志对象和原机配置路径，更新、删除和查询时跳过已释放的站点槽。
- diagnostics.patch 记录固件服务 416、496 和 506。默认允许固件支持时复用 STA 处理 P2P 设备操作，保留高通并发检查及 INI 覆盖。
- 早期一加 Peach v2 固件返回 WMI416=1、WMI496=0、WMI506=0。Mosey 看到 HW_AMPDU=false、HW_RA=false。站点命令已进入新驱动，但没有 506 能力时，驱动会返回 EOPNOTSUPP。未强行启用这些能力。Madrid 的本地 modem 镜像提供 Fig 固件，未用于 Peach。

## 复现离线构建

将 driver 目录的脚本、补丁和清单复制到独立的 Linux 工作目录。不要直接在 Windows 挂载目录中展开内核源码。需要 Git、curl、patch、GNU make、flex、bison、bc、pahole、libelf-dev、libdw-dev、libssl-dev、Python 3.10+ 和 pyelftools。将 Android clang-r536225 放到 clang19/ 下，或在 PATH 提供对应工具链。fetch.sh 固定了 ACK、WLAN、Wonder 和两个高通头文件的源码版本。

stock/myron.config 来自手机 /proc/config.gz 解压。stock/ 下的 wonder.ko 和 qca_cld3_peach_v2.ko 使用当前 KSU 模块的原文件。按 vendor_exports.py 中 PROVIDERS 取同一版本设备的厂商模块，其中 qcom_iommu_util.ko 来自当前槽的 vendor_boot ramdisk。不要混用不同固件版本的构建输入。

```sh
bash fetch.sh
bash build.sh prep
bash build.sh kernel
python3 vendor_exports.py
bash build.sh wonder modules
bash build.sh qca modules
bash validate.sh
```

使用 KBUILD_GENDWARFKSYMS_STABLE=1 从 ACK 编译内核符号版本。切换该选项必须使用新的输出目录。vendor_exports.py 从厂商提供方 ELF 的导出表读取版本，未改写任何现成 .ko。检查覆盖导入版本、模块布局、站点入口以及 mac80211、cfg80211、PCIe 和运行时电源管理回调。构建只到 modpost，没有 vmlinux 的模块 BTF。通过离线检查不能保证运行时安全。

## 测速

在 Windows 项目根目录运行以下命令，然后从 Mac 发起接收。工具只输出能力、状态及耗时，不保存设备名和文件名。

```powershell
python driver/measure.py --adb ..\adb.exe
```

payload 从 NearbySharing 的 IncomingPayloadTransferStart 计时。upload 从 Mosey 的 Receiving upload 开始，两者都到相同端点的 IncomingPayloadTransferEnd 结束。只统计成功状态，按十进制 MB/s 计算。多任务并发时建议以 payload 为准。

## 实机记录

同一台 Mac 向手机发送同一份 298,849,186 字节视频。两次均为单文件，状态 COMPLETE。第一轮临时停用空闲 p2p0 后接收，upload 用时 98.959 秒，3.020 MB/s。第二轮使用当前补丁，p2p0 保持 UP，upload 用时 99.619 秒，3.000 MB/s。两轮都未开启硬件聚合。该比较没有验证多文件连续接收，也不能证明比原驱动更快。

第二轮后系统恢复了全局自动选网，但当前保存网络在传输前就被标记为 NETWORK_SELECTION_DISABLED_NO_INTERNET_TEMPORARY。主动扫描仍跳过该网络。手动切换一次 Wi-Fi 后系统联网验证通过。驱动没有修改 Android 联网检测、强制连接已停用网络或定时切换 Wi-Fi。自动恢复仍需在网络验证失败场景下继续排查。

## 三星 S9480ZHS6BZL3 临时固件测试

2026-12-28，使用同一套 myron 6.12.69 实验驱动和手机原有板级配置，将三星 AP 包内 vendor/firmware/peach 下的 amss20.bin、phy_ucode20.elf 和 aux_ucode20.elf 临时挂载到 /data/vendor/bdf/peach 的对应文件。未替换 Data20.msc、校准数据、区域表或开机模块。三星的 .ko 未加载。

| 固件 | WMI 416 | WMI 496 | WMI 506 | Wonder AMPDU | Wonder RA | Wonder AMSDU |
| --- | --- | --- | --- | --- | --- | --- |
| 一加 01536，149956.31 | 1 | 0 | 0 | 0 | 0 | 0 |
| 三星 2.0.c1-00044，149478.113.192070.3 | 1 | 1 | 1 | 1 | 1 | 0 |

三星固件启动两次均报告 WMI 506，WMA 构建标识为 0x200b002e。Wi-Fi 成功连接并通过 Android 联网验证。能力上报和实际数据帧聚合需分别验证。测试使用 Mosey 90343 的临时 45768304 开关，保留 45789701 超时设置。重启会卸载临时挂载并恢复开机驱动。

同一视频 Mac → myron 实测 298,849,186 字节，08:01:09.060 至 08:01:17.789，耗时 8.729 秒，平均 34.236 MB/s，状态 COMPLETE。传完后 Wi-Fi 已连接并通过系统联网验证。Mosey 报告 HW_AMPDU=true、HW_RA=true，但启动参数为 driver_ampdu=false、rate_adaptation=true，内核 init=0 AMPDU=0 RA=1。没有证据表明此次提速来自显式开启 A-MPDU。测试后已撤销临时开关文件挂载，保留 45789701 超时设置。

发现问题曾表现为系统蓝牙 ON，NearbySharing 仍记录 Bluetooth is disabled 并停止广播。蓝牙无活动连接时关闭再开启，广播恢复。未验证是否会复发。

### 三星固件下的 A-MPDU 对照测试

Mosey 90343 此时使用 Google Play 服务的 app_phenotype_shared 配置。仅修改应用私有副本未生效，已恢复该副本。共享配置中 45768303、45768306 已开启，45768304 缺省。仅在临时挂载的共享副本中加入 45768304=true，保留其余项。该挂载重启后消失，挂载期间可能影响该文件刷新。共享配置中的 45789701 为 60000，私有副本中的 600000 不能视为已生效。

Mac → myron，同一视频 298,849,186 字节。以下以 Receiving upload 至 IncomingPayloadTransferEnd 为计时区间。

| 驱动请求 | 内核初始化 | 时间区间 | 耗时 | 平均速度 |
| --- | --- | --- | --- | --- |
| driver_ampdu=false | init=0 AMPDU=0 RA=1 | 08:08:40.212 至 08:08:48.898 | 8.686 s | 34.406 MB/s |
| driver_ampdu=true | init=0 AMPDU=1 RA=1 | 08:12:58.864 至 08:13:06.836 | 7.972 s | 37.487 MB/s |

两次均收到 status=1，开启后传完 Wi-Fi 已连接并通过系统联网验证。单轮速度差约 9%，尚未取得空口聚合统计。不能据此确认长期增益或多文件稳定性。


## v2.4 开机加载

开机时合并系统原有的 framework manifest 和模块的 Mosey HAL 声明，挂载到本次启动的系统视图。保留其他 HAL 声明。随后加载固件和驱动。service.sh 启动 Mosey 服务并等待系统就绪。首次解锁后，ampdu.sh 从 Google Play 服务共享目录查找 Mosey 配置，调用 bin/ampdu 解析压缩记录并启用 45768304。仅在 45768303 与 45768306 均开启且记录格式受支持时处理，无应用版本号判断。未使用来自测试手机的配置文件。若 Google 重写配置，下一次重启会重新检查。

在 driver 目录中使用 Go 1.22 编译辅助程序。

```sh
CGO_ENABLED=0 GOOS=linux GOARCH=arm64 go build -trimpath -ldflags="-s -w" -o ../ksu_module_v2/bin/ampdu ampdu.go
```


重启后服务声明和注册状态均可查询，Mosey 自动启用 ExternalSharingService。Mac → myron 复测 298,849,186 字节，08:27:07.048 至 08:27:15.503，8.455 秒，35.346 MB/s，状态 COMPLETE。内核记录 init=0 AMPDU=1 RA=1。传输结束后 Wi-Fi 恢复并通过联网验证。该轮开机时 Wi-Fi HAL 在驱动就绪前耗尽重试，手动重试成功，最终包加入一次有条件的启动重试。


## v2.4.1-test1 手机发送多文件测试

2026-12-28，myron → Mac。手机从相册发出 11 个附件。失败轮记录的是 TCP 确认字节，不能等同于已保存文件大小。时间来自手机本地日志。

| 测试条件 | 最后确认进度或结果 | 熄屏时间 |
| --- | --- | --- |
| A-MPDU 开，RA 开 | 约 297 MB，08:37:13 停滞 | 08:37:26 |
| A-MPDU 关，RA 开 | 约 634 MB，08:40:18 停滞 | 08:39:50 |
| A-MPDU 关，RA 开，FQ 128 Mbit/s | 约 577 MB，08:43:03 停滞 | 08:42:03 |
| A-MPDU 关，RA 开，BBR + FQ，GSO 关 | 约 72 MB，08:45:13 停滞 | 08:45:25 |
| A-MPDU 关，RA 关，原始网络队列 | 11 个附件，status 1，UPLOAD response SUCCESS | 08:47:11 |

成功轮从 08:47:06.780 到 08:50:19.668，Mosey 报告 105.05 Mbps。传完 Wi-Fi 已重连并通过联网验证。成功轮仍有队列满和发帧重试，不能单凭这些警告判定发送失败。未分离高通自动速率和关联站点管理的具体作用，也未复测反向接收速度。

### v2.4.1-test3 发送选项

在 KernelSU WebUI 中选择 A-MPDU 和自动速率。新安装默认双关，升级保留原选择。也可运行模块内的 `sh ampdu.sh set 10`，第一位控制 A-MPDU，第二位控制自动速率。退出两款应用的收发与广播页面再切换。`sh ampdu.sh status` 依次显示保存值、Mosey 快照、驱动允许的组合。未知值显示为 `--`。

构建时在 diagnostics.patch 后应用 tx-allow.patch。Wonder 在启动时将应用请求与硬件能力和 tx_allow 取交集。内核参数的低位代表 A-MPDU，次低位代表自动速率。驱动限制同时适用于小米互传和 Quick Share，不强制应用启用功能。以当次内核日志中的 myron612 init 结果核对。保留系统 TCP 和普通 Wi-Fi 设置。

### 小米互传发送到 Mac 的对照

两轮均为 9 个文件，大小不同。双开时总计 2,586,941,029 字节，TCP 确认停在 13,039,916 字节，应用连续 60 秒无法写入后超时。驱动双关时总计 2,567,636,956 字节，最后一次采样确认 738,229,415 字节，用户主动取消。双关轮的普通 Wi-Fi 断开前后速率都在 1.3 MB/s 左右。尚未验证双关能完成这批传输。

可选的 tx-telemetry.patch 仅供单独诊断构建，在 fetch.sh 后用 `patch --fuzz=0 -p1 < tx-telemetry.patch` 应用再编译 QCA。它对长度至少 1000 字节、由 TQM 返回的直通发送完成事件累计计数，每秒最多输出一条 myron612-tx。ack 表示硬件确认，retries 按 transmit_cnt 超过 1 的部分累计，均与 TCP 统计分开。仅在 sample=1 时解读当次速率字段。此补丁未纳入 test3。

### test4 与 test5 的混合发送对照

手机向 Mac 发送同一批 9 个文件，共 2,567,636,956 字节。test4 双开时，TCP 确认停在 118,130,258 字节。约 20 秒后手机息屏，60 秒后应用报告写入超时。QCA 返回的 TQM 状态 2 对应 Remove_transmitted_mpdus，传输正常时也出现，单个样本无法证明 Block ACK 会话失效。

在 test4 的 QCA 诊断驱动上临时替换 Wonder，双关并通过 sta-gate.patch 拒绝新增和更新加速站点。14:59:18.718 开始上传，15:31:18.261 报告 SUCCESS，约 1.34 MB/s。应用收到 EOPNOTSUPP 会重复请求新增站点。主机追踪没有记录到 mac80211 的 Block ACK 会话事件，固件内部状态未知。此轮同时改变速率、聚合和站点处理，无法单独归因。

test5 在双关时用 Wonder 私有站点表处理新增、更新、查询和删除，会话结束时清空。其他开关组合仍走原有 QCA 路径。手机更新模块后会沿用原设置，选用兼容模式需关闭两个开关。此版本不含针对特定 Mosey 版本的逻辑。

从 fetch.sh 准备好的源码构建 test5 时，先应用 tx-telemetry.patch 和 sta-local.patch，再编译并验证两份驱动。sta-gate.patch 是独立对照，仅用于替换 sta-local.patch。两者不可叠加。

test5 的 Wonder 通过 ADB 临时加载，配合同一份 test4 QCA 诊断驱动，核对内核 Build ID 后双关实测。小米互传发送 5 个文件，392,762,895 字节，15:33:28.662 开始上传，15:39:03.198 返回 SUCCESS，约 1.17 MB/s。此次仅记录到一次本地新增站点，返回 0。测试结束后恢复双开并确认内核初始化成功。未验证 test5 双开混合发送或完整安装重启。
