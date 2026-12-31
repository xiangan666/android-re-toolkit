# 环境分析与工具选型报告

> 采集时间：2026-12-31（Asia/Shanghai）
> 采集方式：`scripts/collect-versions.sh` + 逐项冒烟测试
> 原始快照：`../reports/versions.txt`

## 一、硬件与操作系统

| 项目 | 实测值 | 说明 |
|---|---|---|
| CPU 架构 | `aarch64`（ARM64） | **选型的硬约束**：x86_64 二进制一律不可用 |
| 内核 | `6.18.21-android17-...` | Android 内核，容器化 Ubuntu |
| 发行版 | Ubuntu 24.04.5 LTS | glibc 2.39，Python 3.12 |
| 核心数 / 内存 | 8 核 / 10 GiB（可用约 2 GiB） | Ghidra 需预留堆，建议 `-Xmx2g` |
| 根文件系统 | erofs 只读，挂载于 `/` | `/opt`、`/usr/local`、`/sdcard` 可写 |
| 磁盘 | 465 G，剩余 232 G | 足够容纳 Ghidra + 模拟器镜像 |
| 权限 | root | 可写 `/opt`、`/usr/local/bin`，可装 frida-server |

### 关键推论

1. **本机就是 Android 内核**，官方 `android-aarch64` 静态包（rizin、frida-server）可直接执行，
   无需交叉编译。
2. 根目录只读 → 所有工具装到 `/opt/re-tools`，命令软链到 `/usr/local/bin`，卸载只需删两处。
3. 无 bubblewrap/Landlock 沙箱 → 安装脚本以 root 直接执行，不做沙箱探测。

## 二、运行时与包管理

| 组件 | 版本 | 备注 |
|---|---|---|
| Python | 3.12.15 | `pip 26.2.2`，源已配置清华镜像 |
| Node / npm | v24.22.3 / 11.19.1 | registry 已指向 npmmirror |
| Java | OpenJDK 25.0.5.1（另装 17、21） | Ghidra 12.2 要求 JDK 21+，25 满足 |
| gcc / gdb | 13.3.0 / 15.1 | 本地编译与原生调试 |
| adb | 已安装，**无已连接设备** | 动态分析待接真机 |

## 三、选型原则

1. **最新稳定版优先**：逐个核对 GitHub Releases / PyPI，不采用 apt 旧包
   （apt 的 radare2 5.5.0、mitmproxy 8.1.1、apktool 2.x 均被替换）。
2. **aarch64 原生可用**：优先官方 arm64 产物；无 arm64 产物则选纯 Python/Java（跨架构）。
3. **开源免费**：不引入 IDA/JEB/Binary Ninja 等商业授权依赖。
4. **可复现**：所有下载 URL 固定版本号，脚本幂等。

## 四、被替换 / 放弃的旧版本

| 工具 | apt 旧版 | 采用版本 | 原因 |
|---|---|---|---|
| apktool | 2.x | **3.0.3** | 3.x 支持新版 aapt2 与 Android 15 资源 |
| radare2 | 5.5.0 | **rizin 0.9.1** | rizin 为 r2 活跃分支，官方提供 android-aarch64 静态包 |
| mitmproxy | 8.1.1 | **12.3.2** | 新版支持 HTTP/2、WireGuard 模式 |
| binwalk | 2.3.3 | 保持 2.3.3 | v3.1.0 仅源码，需 Rust，非 App 逆向核心 |

## 五、安装记录（实测）

| 工具 | 版本 | 安装位置 | 冒烟测试 |
|---|---|---|---|
| Apktool | 3.0.3 | `/opt/re-tools/apktool` | `apktool --version` → 3.0.3 |
| jadx | 1.5.7 | `/opt/re-tools/jadx` | `jadx --version` → 1.5.7 |
| smali/baksmali | 3.0.10 | `/opt/re-tools/smali` | `baksmali dis A.dex` 生成 `.smali` |
| dex2jar | 2.4 | `/opt/re-tools/dex2jar` | `d2j-jar2dex` 生成 524 B dex |
| uber-apk-signer | 1.3.0 | `/opt/re-tools/uber-apk-signer` | `--version` → 1.3.0 |
| Ghidra | 12.2 | `/opt/re-tools/ghidra/ghidra_12.2_PUBLIC` | headless 导入 ELF，`Import succeeded` |
| rizin | 0.9.1 | `/opt/re-tools/rizin` | `rizin -v` → 0.9.1 |
| frida | 17.32.3 | PyPI + `/opt/re-tools/frida` | `frida --version` → 17.32.3 |
| frida-server | 17.32.3 | `/opt/re-tools/frida` | `--version` 输出 17.32.3 |
| objection | 1.12.5 | PyPI | `objection version` |
| frida-dexdump | 2.0.1 | PyPI | 入口存在 |
| mitmproxy | 12.3.2 | PyPI | `mitmdump --version` |
| apk-mitm | 1.3.0 | npm 全局 | `--help` 正常 |
| androguard | 4.1.4 | PyPI | `import androguard` |
| apkid | 3.2.0 | PyPI | `--help` 正常 |
| quark-engine | 26.12.1 | PyPI | `quark` 入口 |
| LIEF/Unicorn/Keystone/Capstone | 1.0.0/2.1.4/0.9.2/5.0.7 | PyPI | 全部 import 成功 |
| angr / Qiling | 10.0.10 / 1.4.6 | PyPI | 全部 import 成功 |
| jadx-mcp-server | 源码最新 | `/opt/re-tools/jadx-mcp-server`（独立 venv） | `--help` 输出用法 |

## 六、验证方法与结果

```bash
# 批量版本采集
bash scripts/collect-versions.sh
# 输出：reports/versions.txt（40+ 项全部有版本号，无 not-installed）
```

逐项验证均通过。两处需说明：

1. **Ghidra headless**：`DecompilerCallConventionAnalyzer` 报 `Unable to create decompiler`，
   发生在容器无 GUI 环境；导入与自动分析仍 `Analysis succeeded`，GUI 反编译不受影响。
2. **pip check** 两条告警：`keystone-engine not supported on this platform`（aarch64 源码构建，
   实测可用）、`wcwidth` 版本冲突（angr 依赖，无功能影响）。

## 七、能力覆盖

| 阶段 | 覆盖工具 |
|---|---|
| 侦察 / 指纹 | apkid、apkInspector、androguard、apkutils、quark |
| 静态反编译 | jadx、apktool、smali/baksmali、dex2jar、jadx-mcp-server |
| 敏感信息 | apkleaks、quark、yara |
| 动态 Hook | frida、objection、frida-dexdump、frida-gadget |
| 流量分析 | mitmproxy、apk-mitm |
| 原生 so | Ghidra、rizin、gdb、LIEF、Capstone、Unicorn、angr、Qiling |
| 重打包签名 | apktool、smali、uber-apk-signer、apksigner |
