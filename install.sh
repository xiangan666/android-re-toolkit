#!/usr/bin/env bash
# ============================================================
# aarch64 Ubuntu 24.04 App 逆向工具链一键安装脚本
# 幂等：重复执行只会跳过已安装部分或覆盖为同一版本
# 用法： sudo bash install.sh
# ============================================================
set -euo pipefail

PREFIX=/opt/re-tools
DL=/tmp/re-dl
BIN=/usr/local/bin
mkdir -p "$PREFIX" "$DL" "$BIN"

log() { printf '\n\033[1;36m[+]\033[0m %s\n' "$*"; }
have() { command -v "$1" >/dev/null 2>&1; }
dl() {  # dl <url> <outfile>
  [ -s "$2" ] || curl -fL --retry 3 -m 900 -A "Mozilla/5.0" -o "$2" "$1"
}
wrap() {  # wrap <name> <content>
  printf '%s\n' "$2" > "$BIN/$1"; chmod +x "$BIN/$1"
}

# ---------- 0. 系统依赖 ----------
log "安装系统依赖"
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq git curl wget xz-utils unzip zip openjdk-21-jdk-headless \
  build-essential gdb patchelf upx-ucl yara binwalk apksigner python3 python3-pip \
  python3-venv nodejs npm >/dev/null

# ---------- 1. 静态分析 ----------
log "Apktool 3.0.3"
mkdir -p "$PREFIX/apktool"
dl "https://github.com/iBotPeaches/Apktool/releases/download/v3.0.3/apktool_3.0.3.jar" "$PREFIX/apktool/apktool_3.0.3.jar"
wrap apktool "#!/bin/bash
exec java -jar $PREFIX/apktool/apktool_3.0.3.jar \"\$@\""

log "jadx 1.5.7"
if [ ! -d "$PREFIX/jadx/bin" ]; then
  dl "https://github.com/skylot/jadx/releases/download/v1.5.7/jadx-1.5.7.zip" "$DL/jadx-1.5.7.zip"
  mkdir -p "$PREFIX/jadx"; unzip -q -o "$DL/jadx-1.5.7.zip" -d "$PREFIX/jadx"
fi
chmod +x "$PREFIX/jadx/bin/jadx" "$PREFIX/jadx/bin/jadx-gui"
ln -sf "$PREFIX/jadx/bin/jadx" "$BIN/jadx"; ln -sf "$PREFIX/jadx/bin/jadx-gui" "$BIN/jadx-gui"

log "smali / baksmali 3.0.10"
mkdir -p "$PREFIX/smali"
for f in baksmali-3.0.10-fat.jar smali-3.0.10-fat.jar; do
  dl "https://github.com/baksmali/smali/releases/download/3.0.10/$f" "$PREFIX/smali/$f"
done
wrap baksmali "#!/bin/bash
exec java -jar $PREFIX/smali/baksmali-3.0.10-fat.jar \"\$@\""
wrap smali "#!/bin/bash
exec java -jar $PREFIX/smali/smali-3.0.10-fat.jar \"\$@\""

log "dex2jar 2.4"
if [ ! -d "$PREFIX/dex2jar/dex-tools-v2.4" ]; then
  dl "https://github.com/pxb1988/dex2jar/releases/download/v2.4/dex-tools-v2.4.zip" "$DL/dex2jar.zip"
  mkdir -p "$PREFIX/dex2jar"; unzip -q -o "$DL/dex2jar.zip" -d "$PREFIX/dex2jar"
fi
chmod +x "$PREFIX/dex2jar/dex-tools-v2.4"/*.sh
wrap d2j-dex2jar "#!/bin/bash
exec $PREFIX/dex2jar/dex-tools-v2.4/d2j-dex2jar.sh \"\$@\""

log "uber-apk-signer 1.3.0"
mkdir -p "$PREFIX/uber-apk-signer"
dl "https://github.com/patrickfav/uber-apk-signer/releases/download/1.3.0/uber-apk-signer-1.3.0.jar" "$PREFIX/uber-apk-signer/uber-apk-signer.jar"
wrap uber-apk-signer "#!/bin/bash
exec java -jar $PREFIX/uber-apk-signer/uber-apk-signer.jar \"\$@\""

# ---------- 2. Python 静态/分析库 ----------
log "Python 工具库（PyPI 最新）"
pip3 install -q --upgrade --break-system-packages \
  androguard apkid apkutils apkleaks apkInspector quark-engine qiling angr \
  lief unicorn capstone keystone-engine r2pipe 2>&1 | tail -3 || true
for c in apkid apkInspector apkinfo quark freshquark apkutils apkleaks; do
  [ -x "/opt/python/bin/$c" ] && ln -sf "/opt/python/bin/$c" "$BIN/$c"
  [ -x "/usr/local/bin/$c" ] || true
done

log "jadx-mcp-server（源码 + 独立 venv，避免污染主环境依赖）"
if [ ! -d "$PREFIX/jadx-mcp-server/.git" ]; then
  git clone --depth 1 https://github.com/zinja-coder/jadx-mcp-server.git "$PREFIX/jadx-mcp-server"
fi
python3 -m venv "$PREFIX/jadx-mcp-server/.venv"
"$PREFIX/jadx-mcp-server/.venv/bin/pip" install -q -r "$PREFIX/jadx-mcp-server/requirements.txt"
wrap jadx-mcp-server "#!/bin/bash
exec $PREFIX/jadx-mcp-server/.venv/bin/python $PREFIX/jadx-mcp-server/jadx_mcp_server.py \"\$@\""

# ---------- 3. 动态分析 ----------
log "frida 17.32.3 + frida-tools + objection + frida-dexdump + mitmproxy"
pip3 install -q --break-system-packages --upgrade frida==17.32.3 frida-tools==14.13.2 \
  objection frida-dexdump mitmproxy 2>&1 | tail -3 || true
pip3 install -q --break-system-packages "websockets>=13.0.0,<14.0.0" || true
for c in frida frida-ps frida-trace frida-ls-devices frida-kill frida-discover \
         objection frida-dexdump mitmproxy mitmdump mitmweb; do
  src="$(python3 -c "import sysconfig;print(sysconfig.get_path('scripts'))" 2>/dev/null)/$c"
  [ -x "$src" ] && ln -sf "$src" "$BIN/$c"
done

log "frida-server android-arm64 / linux-arm64 / frida-gadget android-arm64"
mkdir -p "$PREFIX/frida"
dl "https://github.com/frida/frida/releases/download/17.32.3/frida-server-17.32.3-android-arm64.xz" "$DL/fs-android.xz"
xz -dkc "$DL/fs-android.xz" > "$PREFIX/frida/frida-server-17.32.3-android-arm64"
chmod +x "$PREFIX/frida/frida-server-17.32.3-android-arm64"
dl "https://github.com/frida/frida/releases/download/17.32.3/frida-server-17.32.3-linux-arm64.xz" "$DL/fs-linux.xz"
xz -dkc "$DL/fs-linux.xz" > "$PREFIX/frida/frida-server-17.32.3-linux-arm64"
chmod +x "$PREFIX/frida/frida-server-17.32.3-linux-arm64"
dl "https://github.com/frida/frida/releases/download/17.32.3/frida-gadget-17.32.3-android-arm64.so.xz" "$DL/gadget.xz"
xz -dkc "$DL/gadget.xz" > "$PREFIX/frida/frida-gadget-17.32.3-android-arm64.so"

log "apk-mitm 1.3.0（npm 全局）"
npm install -g apk-mitm@1.3.0 >/dev/null 2>&1 || npm install -g apk-mitm@latest >/dev/null 2>&1

# ---------- 4. 原生逆向 ----------
log "Ghidra 12.2"
if [ ! -d "$PREFIX/ghidra/ghidra_12.2_PUBLIC" ]; then
  dl "https://github.com/NationalSecurityAgency/ghidra/releases/download/Ghidra_12.2_build/ghidra_12.2_PUBLIC_20261016.zip" "$DL/ghidra.zip"
  mkdir -p "$PREFIX/ghidra"; unzip -q -o "$DL/ghidra.zip" -d "$PREFIX/ghidra"
fi
wrap ghidraHeadless "#!/bin/bash
exec $PREFIX/ghidra/ghidra_12.2_PUBLIC/support/analyzeHeadless \"\$@\""
wrap ghidra "#!/bin/bash
exec $PREFIX/ghidra/ghidra_12.2_PUBLIC/ghidraRun \"\$@\""

log "rizin 0.9.1（官方 android-aarch64 静态包）"
if [ ! -d "$PREFIX/rizin/data/data/org.rizinorg.rizininstaller" ]; then
  dl "https://github.com/rizinorg/rizin/releases/download/v0.9.1/rizin-v0.9.1-android-aarch64.tar.gz" "$DL/rizin.tar.gz"
  mkdir -p "$PREFIX/rizin"; tar -xzf "$DL/rizin.tar.gz" -C "$PREFIX/rizin"
fi
RDIR="$PREFIX/rizin/data/data/org.rizinorg.rizininstaller"
chmod +x "$RDIR"/bin/* 2>/dev/null || true
for c in rizin rz-bin rz-asm rz-diff rz-find rz-hash rz-sign rz-ar rz-ax rz-gg rz-run rz-test; do
  [ -x "$RDIR/bin/$c" ] && wrap "$c" "#!/bin/bash
exec $RDIR/bin/$c \"\$@\""
done

# ---------- 5. REA 对齐（REA 7.2.0 外部依赖与注册） ----------
log "REA 外部依赖：tshark / sigrok-cli / unblob 26.6.4 / wabt 1.0.42"
apt-get install -y -qq tshark sigrok-cli >/dev/null 2>&1 || true
# REA 只接受 Unblob 26.6.x，装进独立 venv，避免污染主环境
if [ ! -x "$PREFIX/unblob-26.6/bin/unblob" ]; then
  python3 -m venv "$PREFIX/unblob-26.6"
  "$PREFIX/unblob-26.6/bin/pip" install -q "unblob==26.6.4"
fi
ln -sf "$PREFIX/unblob-26.6/bin/unblob" "$BIN/unblob"
if [ ! -d "$PREFIX/wabt/bin" ]; then
  dl "https://github.com/WebAssembly/wabt/releases/download/1.0.42/wabt-1.0.42-linux-arm64.tar.gz" "$DL/wabt.tar.gz"
  mkdir -p "$PREFIX/wabt"; tar -xzf "$DL/wabt.tar.gz" -C "$PREFIX/wabt" --strip-components=1
fi
for b in "$PREFIX/wabt/bin"/*; do [ -x "$b" ] && ln -sf "$b" "$BIN/$(basename "$b")"; done

log "REA（rea-agents 最新版）与其 DSH 注册"
if ! have rea; then npm install -g rea-agents@latest >/dev/null 2>&1 || true; fi
if have rea; then
  rea setup --dry-run --yes --client dsh >/dev/null 2>&1 || true
  rea setup --yes --client dsh >/dev/null 2>&1 || true
  rea config --set "REA_WABT_BIN_DIRECTORY=$PREFIX/wabt/bin" >/dev/null 2>&1 || true
  # 给 DSH 的 rea-mcp 注册注入 unblob/wabt 环境变量（setup 会保留已有 env 覆盖）
  python3 - "$PREFIX" <<'PY' 2>/dev/null || true
import sys, yaml
prefix = sys.argv[1]
p = "/root/.dsh/cordis.patch.yml"
try:
    data = yaml.safe_load(open(p))
    cfg = data[0]["insert"][0]["config"]
    cfg.setdefault("env", {})
    cfg["env"]["REA_UNBLOB_COMMAND"] = f"{prefix}/unblob-26.6/bin/unblob"
    cfg["env"]["REA_WABT_BIN_DIRECTORY"] = f"{prefix}/wabt/bin"
    yaml.safe_dump(data, open(p, "w"), allow_unicode=True, sort_keys=False)
except Exception as e:
    print("patch cordis.patch.yml failed:", e)
PY
fi

# ---------- 6. 自检 ----------
log "安装完成，运行版本采集"
bash "$(dirname "$0")/scripts/collect-versions.sh" || true
