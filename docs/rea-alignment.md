# REA 对齐分析报告

> 分析对象：[rea.tools](https://rea.tools/zh-CN/) / GitHub [morluto/rea](https://github.com/morluto/rea)
> 本机安装：`rea-agents` 7.2.0（npm 全局，`/usr/local/bin/rea`，即 npm `latest`）
> 分析时间：2026-12-31

## 一、REA 在本机的现状

| 项 | 值 |
|---|---|
| CLI 版本 | 7.2.0（最新，231 个 CLI 命令 / 288 个 MCP 工具） |
| 运行方式 | MCP server：`node /usr/local/bin/rea mcp`，由 DSH 挂载 |
| 引擎目录 | `/root/tools/`（rea 专用副本，共约 1.9 G） |
| 配置文件 | `/root/.dsh/cordis.patch.yml`（DSH 客户端注册补丁） |
| Kuna 缓存 | `/root/.cache/rea/kuna`（上限 4 GiB） |

### provider 体检（`rea doctor`）

| provider | 状态 | 版本 | 说明 |
|---|---|---|---|
| ghidra | ✅ healthy | 12.2 | `/root/tools/rea/ghidra_12.2_PUBLIC`，原生 arm64 反编译器通过校验，JDK 25 |
| jadx | ✅ healthy | MCP bridge 0.8.0 | `/root/tools/jadx-mcp/jadx-headless-mcp-0.8.0-all.jar` |
| kuna | ✅ healthy | 1.1000 | `/root/tools/kuna/kuna-v1.1000-linux-arm64/kuna` |
| ida | ⚠️ 未配置 | — | 商业工具；需 `REA_IDA_MCP_CONFIG` 指向 IDA MCP 注册 JSON |
| hopper | ⚠️ 平台不支持 | — | Hopper 自动安装仅支持 x86_64 Linux/macOS/Windows，arm64 无法安装 |

## 二、发现的缺陷与修复

**缺陷：DSH 注册漂移（config_drift）**。`/root/.dsh/cordis.patch.yml` 内容为空 `[]`，
导致 `rea doctor` 顶层 `healthy: false`，`registration:dsh` 检查失败，
DSH 端 REA MCP 注册与 rea 7.2.0 目录不一致。

修复（已执行并验证）：

```bash
rea setup --dry-run --yes --client dsh   # 先看计划：仅写入 cordis.patch.yml，自动备份
rea setup --yes --client dsh              # 应用：写入 rea-mcp stdio 注册
rea doctor --client dsh --skill           # 复检 → healthy: true
```

写入的注册：`serverName: rea, transport: stdio, command: node, args: [rea, mcp],
toolCallTimeoutMs: 450000`；备份保存在 `cordis.patch.yml.rea.backup`。

## 三、补齐的 REA 外部依赖

`rea doctor` 只检查引擎 provider；以下 CLI 依赖是 REA 各命令的调用方要求，
本机原先缺失，本次已补齐并对齐版本：

| 工具 | 版本 | REA 用途 | 约束 |
|---|---|---|---|
| tshark / capinfos | 4.2.2 | `inspect_packet_capture`、`inspect_pcap_client`、`inspect_pcap_capture` | 需 TShark 4.x/5.x ✅ |
| unblob | **26.6.4**（独立 venv `/opt/re-tools/unblob-26.6`） | `extract_firmware` | 仅接受 26.6.x；26.11.26 会被拒绝 ❌→已回退 ✅ |
| wabt | 1.0.42 | `inspect_wasm_artifact` | 要求 ≥1.0.42 且 <1.1.0 ✅（官方 linux-arm64 包） |
| sigrok-cli | 0.7.2 | `decode_signal_recording` | — |

### 需通过环境变量提供的两项

REA 的 `rea config` 只持久化 9 个 provider 设置；`unblob` 路径必须走环境变量：

```bash
rea config --set REA_WABT_BIN_DIRECTORY=/opt/re-tools/wabt/bin   # 已持久化到 ~/.config/rea/rea.json
# DSH MCP 注册（/root/.dsh/cordis.patch.yml）已注入 env：
#   REA_UNBLOB_COMMAND: /opt/re-tools/unblob-26.6/bin/unblob
#   REA_WABT_BIN_DIRECTORY: /opt/re-tools/wabt/bin
```

其余 REA 依赖此前已就绪：`apktool`（decode-android-resources）、`frida`、`adb`、`gdb`、
`rizin`、`yara` 均在 PATH。

## 四、端到端验证（官方测试样本 + MCP/CLI 实测）

使用官方仓库 `scripts/fixtures/` 的样本（下载到 `/root/rea-fixtures/`）：

| 样本 | 官方校验 | 实测结果 |
|---|---|---|
| `ApiDemos-debug.apk` v6.0.18（`apidemos.json`） | sha256 `a9eecf37…f686` 匹配 | `inspect-android-package` 成功；`inspect-apk-signature` v2 签名存在；`inspect-android-method` 反编译 `ApiDemos.onCreate` 成功（jadx bridge 0.8.0，2876 类）；`decode-android-resources`（apktool）成功 |
| `firmware.bin`（`firmware/generate.py`） | oracle 记录偏移 64 / 长度 3232 | `REA_UNBLOB_COMMAND=unblob-26.6.4` → `extract-firmware` 成功，解出 `64-3296.gzip_extract/gzip.uncompressed` |
| `add.wasm`（wat2wasm 生成） | — | `inspect-wasm-artifact` → provider `wabt@1.0.42`，导出 `add(i32,i32)->i32`，校验 `valid` |
| `sample.pcap`（生成的 DNS 查询） | — | `inspect-pcap-capture` → provider `Packet capture analysis / TShark 4.2.2` |
| `/tmp/ghtest/t`（ELF arm64） | — | `open_binary(ghidra)` → `binary_overview` 27 procedures / 77 strings → `analyze_function(main)` 反编译 45 code units → `close_binary` 正常释放 |

Ghidra provider 在 MCP 桥下反编译正常（与裸 `analyzeHeadless` 的容器告警不同，
REA 的 Ghidra 注册环境原生反编译器校验通过）。

## 五、目录共存策略

REA 自带引擎副本在 `/root/tools/`，本工具链在 `/opt/re-tools/`，两者刻意共存：

- **不动 REA 的副本**：Ghidra 12.2、rizin、frida-server、jadx、kuna 的版本与
  `rea doctor` 校验绑定，改动会引入漂移风险。
- **补充工具走 PATH 共享**：tshark、unblob、wabt、sigrok、apktool、frida、gdb、yara、
  rizin 由两套共同使用，`/usr/local/bin` 统一软链。
- `install.sh` 的 REA 段幂等：未安装则 `npm i -g rea-agents@latest`，已安装则刷新
  `--client dsh` 注册、持久化 `REA_WABT_BIN_DIRECTORY` 并给注册写入 env。

## 六、剩余限制（无法在本平台消除）

1. **Hopper**：无 arm64 Linux 发行版，`rea setup --install-hopper` 永远跳过。
2. **IDA**：需购买授权并配置 `REA_IDA_MCP_CONFIG` 后才可作为 provider。
3. **unblob 版本锁定**：REA 只接受 26.6.x，故固定在独立 venv 的 26.6.4；
   主环境不再安装 unblob，`arpy==1.1.1` 保持与 angr 10.0.10 一致。
4. `registration:dsh` 修复、env 注入与 `REA_WABT_BIN_DIRECTORY` 生效需**重启 DSH 客户端**
   （或新开会话）才会用新注册拉起 `rea mcp`。
