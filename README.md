# android-re-toolkit — aarch64 App 逆向工具链

面向 **aarch64 / Ubuntu 24.04（Android 内核容器，root）** 的 Android App 逆向一站式工具链，
所有工具均取 **当前最新稳定版**，全部已在本机安装、验证并记录版本。

- 环境报告：[docs/environment-report.md](docs/environment-report.md)
- 版本快照：[reports/versions.txt](reports/versions.txt)
- 一键复现：`sudo bash install.sh`
- 版本重采：`bash scripts/collect-versions.sh`

## 1. 本机环境结论

| 项 | 值 |
|---|---|
| 架构 / 内核 | aarch64 / 6.18.21-android17 |
| 系统 | Ubuntu 24.04.5 LTS（erofs 只读根，`/opt`、`/usr/local` 可写） |
| 资源 | 8 核 / 10 GiB |
| Python / Node / Java | 3.12.15 / v24.22.3 / OpenJDK 25（另有 17、21） |
| 安装根目录 | `/opt/re-tools`，命令软链到 `/usr/local/bin` |
| 下载缓存 | `/tmp/re-dl`、`/tmp/dl` |

> 本机是 Android 内核上的 Ubuntu 容器，因此 **Android 版 frida-server / rizin 静态包可直接运行**；
> 动态分析需要先 `adb connect` 一台真机或模拟器。

## 2. 工具矩阵（全部为最新版）

### 静态分析

| 工具 | 版本 | 入口 | 用途 |
|---|---|---|---|
| Apktool | 3.0.3 | `apktool` | 反编译/重打包资源与 smali |
| jadx | 1.5.7 | `jadx` / `jadx-gui` | Dex→Java 反编译、GUI 搜索 |
| smali / baksmali | 3.0.10 | `smali` / `baksmali` | 汇编/反汇编 smali |
| dex2jar | 2.4 | `d2j-dex2jar` | dex→jar，配合 JD-GUI |
| androguard | 4.1.4 | `python3 -c "import androguard"` | APK 解析、签名/权限/组件分析 |
| apkid | 3.2.0 | `apkid` | 加壳/混淆/编译器指纹识别 |
| apkutils | 4.1.0 | `apkutils` | APK 元数据、图标、清单提取 |
| apkleaks | 2.6.3 | `apkleaks` | 扫描 APK 中的密钥/URL/令牌 |
| apkInspector | 1.4.0 | `apkInspector` | 清单/组件/权限可视化审计 |
| quark-engine | 26.12.1 | `quark` / `freshquark` | 恶意行为评分（量子引擎） |
| uber-apk-signer | 1.3.0 | `uber-apk-signer` | 重打包后自动 zipalign + 签名 |
| apksigner | 31.0.2 | `apksigner` | 官方 v1/v2/v3 签名校验 |
| jadx-mcp-server | 源码最新 | `jadx-mcp-server` | 让 AI/Agent 直接调用 jadx 反编译 |

### 动态分析

| 工具 | 版本 | 入口 | 用途 |
|---|---|---|---|
| frida | 17.32.3 | `frida` / `frida-ps` / `frida-trace` | 运行时 Hook 框架 |
| frida-tools | 14.13.2 | 同上 | CLI 工具集 |
| frida-server (android-arm64) | 17.32.3 | `/opt/re-tools/frida/frida-server-17.32.3-android-arm64` | 推送到设备后 root 运行 |
| frida-server (linux-arm64) | 17.32.3 | `/opt/re-tools/frida/frida-server-17.32.3-linux-arm64` | 本机 Linux 进程注入 |
| frida-gadget (android-arm64) | 17.32.3 | `/opt/re-tools/frida/frida-gadget-17.32.3-android-arm64.so` | 免 root 重打包注入 |
| objection | 1.12.5 | `objection` | Frida 之上的“一键”运行时探针 |
| frida-dexdump | 2.0.1 | `frida-dexdump` | 运行时脱壳导出 dex |
| mitmproxy | 12.3.2 | `mitmproxy` / `mitmdump` / `mitmweb` | HTTPS 抓包与改写 |
| apk-mitm | 1.3.0 | `apk-mitm` | 自动改 networkSecurityConfig + 重签名，让 APK 走代理 |

### 原生 / 二进制

| 工具 | 版本 | 入口 | 用途 |
|---|---|---|---|
| Ghidra | 12.2 | `ghidra` / `ghidraHeadless` | 反汇编 + 反编译（so/ELF） |
| rizin | 0.9.1 | `rizin` / `rz-bin` / `rz-asm` / `rz-diff` 等 | radare2 分支，CLI 逆向/补丁 |
| gdb | 15.1 | `gdb` | 原生调试 |
| LIEF | 1.0.0 | `python3 -c "import lief"` | ELF/PE/Mach-O 结构解析与改写 |
| Unicorn | 2.1.4 | `import unicorn` | CPU 模拟执行 |
| Keystone | 0.9.2 | `import keystone` | 汇编器（写 patch 用） |
| Capstone | 5.0.7 | `import capstone` | 反汇编引擎 |
| angr | 10.0.10 | `import angr` | 符号执行 / 约束求解 |
| Qiling | 1.4.6 | `import qiling` | 跨平台用户态模拟 + 沙箱 |
| UPX | 4.2.2 | `upx` | 壳识别/脱壳 |
| YARA | 4.5.0 | `yara` | 特征扫描 |
| patchelf | 0.18.0 | `patchelf` | 改 ELF 的 interpreter/rpath |
| binwalk | 2.3.3 | `binwalk` | 固件/容器特征提取 |

## 3. 用法示例

```bash
# 1) 解包 + 反编译
apktool d -f -o out_app target.apk
jadx -d out_jadx --show-bad-code target.apk

# 2) 指纹与敏感信息
apkid target.apk
apkleaks -f target.apk
quark -a target.apk -o report.json

# 3) 动态 Hook（先连设备）
adb connect 192.168.1.10:5555
adb push /opt/re-tools/frida/frida-server-17.32.3-android-arm64 /data/local/tmp/fs
adb shell "su -c 'chmod 755 /data/local/tmp/fs && /data/local/tmp/fs &'"
frida-ps -U
objection -g com.example.app explore

# 4) 免 root：gadget 注入 + 重签名
apk-mitm target.apk --wait
uber-apk-signer -a target.apk

# 5) 原生 .so 分析
ghidraHeadless /tmp/proj app -import lib/arm64-v8a/libnative.so
rizin -A lib/arm64-v8a/libnative.so
```

## 4. REA 对齐

本机已安装并体检 [REA 7.2.0](https://rea.tools/zh-CN/)（`rea-agents`，288 个 MCP 工具），
本工具链与其对齐：

- **修复的缺陷**：`/root/.dsh/cordis.patch.yml` 注册漂移 → `rea setup --yes --client dsh`，
  现在 `rea doctor --client dsh --skill` 为 `healthy: true`。
- **补齐的 REA 外部依赖**：tshark/capinfos 4.2.2、unblob 26.6.4（独立 venv）、wabt 1.0.42（arm64 官方包）、
  sigrok-cli 0.7.2；`REA_WABT_BIN_DIRECTORY` 已持久化，DSH 注册已注入
  `REA_UNBLOB_COMMAND` / `REA_WABT_BIN_DIRECTORY`。
- **共存策略**：REA 引擎副本在 `/root/tools/`（ghidra/jadx-mcp/kuna/rizin/frida），
  补充工具走 `/usr/local/bin` 共享，互不覆盖。
- 详细体检与端到端验证见 [docs/rea-alignment.md](docs/rea-alignment.md)。

## 5. 目录结构

```
android-re-toolkit/
├── install.sh              # 一键复现安装（幂等，含 REA 对齐段）
├── scripts/
│   └── collect-versions.sh # 采集版本快照（含 rea doctor 结论）
├── reports/
│   └── versions.txt        # 本机实测版本
├── docs/
│   ├── environment-report.md
│   └── rea-alignment.md
└── README.md
```

## 6. 已知限制

- **无已连接设备**：`adb devices` 为空，动态工具链已就绪但未做真机联调；接上设备即可直接用。
- **Ghidra headless 反编译**：裸 `analyzeHeadless` 在容器中会报一次
  `Unable to create decompiler`；REA 桥下的 Ghidra provider 反编译正常（实测通过）。
- **binwalk 2.3.3**：官方 v3.1.0 仅提供源码（需 Rust 工具链），本机沿用 apt 稳定版。
- **keystone-engine**：`pip check` 会提示 `not supported on this platform`，但 import 与汇编实测正常
  （aarch64 从源码构建）。
- **REA 的 Hopper/IDA**：Hopper 无 arm64 Linux 版；IDA 为商业工具未配置，均为可选引擎。
- 商业工具（IDA Pro、JEB Pro、Binary Ninja）未纳入本工具链，本套完全免费/开源。
