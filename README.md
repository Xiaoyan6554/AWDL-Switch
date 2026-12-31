# AWDL 开关

在 Mac 菜单栏点一下，就能切换 AWDL。适合用 Mac 远程连电脑时，想排查 Wi-Fi 周期性卡顿的人。

**[下载 Mac 版](https://github.com/Xiaoyan6554/AWDL-Switch/releases/latest/download/AWDL-Switch-v1.0.0-arm64.zip)** · [版本说明和校验值](https://github.com/Xiaoyan6554/AWDL-Switch/releases/latest) · [查看实测数据](docs/measurements.csv)

适用 Apple 芯片的 Mac，最低构建目标为 macOS 13。在 MacBook Air M2 上测试。

## 怎么用

1. 解压后，把「AWDL 开关」拖到「应用程序」并打开。它只出现在菜单栏，没有主窗口。若看不到，点菜单栏双箭头找找。
2. 看右上角的 **AWDL 开** 或 **AWDL 关**。这里显示当前状态。左键单击切换，按 macOS 提示完成管理员验证。
3. 右键可设置登录时启动。用完想恢复苹果设备互联，先切回「开」再退出。

AWDL 是苹果设备间的无线直连功能。关闭它可能影响隔空投送、接力、通用剪贴板等功能。系统有时会重新开启它，菜单栏约每两秒刷新一次。退出工具会保留接口当时的状态。

## 为什么做这个

我用 Mac 连 Wi-Fi，通过 UU 远程操作插网线的 Windows 电脑。鼠标拖着拖着就顿一下。测了几轮，发现延迟大约每 0.52 秒就飙一次。

| AWDL 状态 | 平均往返延迟 | 峰值 | 延迟 ≥ 30 毫秒 |
| --- | ---: | ---: | ---: |
| 关闭前 | 15.08 ms | 96.84 ms | 55 / 400 |
| 临时关闭 | 14.65 ms | 140.45 ms | 44 / 400 |
| 重新开启 | 22.02 ms | 95.41 ms | 103 / 400 |

![三轮网络往返延迟曲线](docs/latency.svg)

关掉 AWDL 后，原来每半秒一次的尖峰消失了。中间仍有一阵卡顿，正好碰上系统扫描 Wi-Fi。重新开启后又出现了周期性波动。这只是我这套设备上的一次对照，不保证其他网络也有同样效果。

每轮向同一台有线 Windows 电脑发送 400 个 ping，持续约 26 秒，三轮均收到 400 个回复。测的是局域网往返延迟，UU 编码、解码和屏幕显示耗时不在里面。[CSV 文件](docs/measurements.csv)只保留轮次、序号、相对发送时间和延迟，后两列单位为毫秒。

## 权限与安装

工具通过系统接口读取 awdl0 的状态。切换时由 macOS 验证管理员身份，只运行下面两条固定命令中的一条。应用不保存密码，不安装常驻特权服务。

| 操作 | 系统命令 |
| --- | --- |
| 关闭 | `/sbin/ifconfig awdl0 down` |
| 开启 | `/sbin/ifconfig awdl0 up` |

发布包使用本地临时签名，未经 Apple 公证，macOS 可能拦截首次打开。可以先查看 [Swift 源码](main.swift)，在装有 Xcode 的 Apple 芯片 Mac 上自行构建。

```sh
git clone https://github.com/Xiaoyan6554/AWDL-Switch.git
cd AWDL-Switch
bash build.sh
```

构建脚本生成图标、编译并签名，然后检查状态读取、脚本语法和模拟切换。自测不会修改网络设置。生成的应用是当前目录下的 `AWDL 开关.app`。

要卸载，先恢复 AWDL，取消登录时启动，退出后把 App 移到废纸篓。
