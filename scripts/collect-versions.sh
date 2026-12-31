#!/usr/bin/env bash
# 采集本机 App 逆向工具链版本快照
set -u
out="${1:-$(dirname "$0")/../reports/versions.txt}"
pyver() { python3 - "$1" <<'EOF'
import importlib,sys
try:
    m=importlib.import_module(sys.argv[1]); print(getattr(m,"__version__","installed"))
except Exception as e:
    print("not-installed")
EOF
}
pypi() { pip3 show "$1" 2>/dev/null | awk '/^Version:/{print $2}'; }
{
echo "# 版本快照 $(date -Iseconds)"
echo
echo "## 基础环境"
echo "kernel: $(uname -r)  arch: $(uname -m)"
echo "os: $(. /etc/os-release; echo "$PRETTY_NAME")"
echo "python: $(python3 -V 2>&1)"
echo "pip: $(pip3 -V 2>&1 | cut -d' ' -f1-2)"
echo "node: $(node -v 2>/dev/null)  npm: $(npm -v 2>/dev/null)"
echo "java: $(java -version 2>&1 | head -1)"
echo "gcc: $(gcc --version 2>/dev/null | head -1)"
echo "gdb: $(gdb --version 2>/dev/null | head -1)"
echo
echo "## 静态分析"
echo "apktool: $(apktool --version 2>&1 | tail -1)"
echo "jadx: $(jadx --version 2>&1 | tail -1)"
echo "smali: $(smali --version 2>&1 | head -1)"
echo "baksmali: $(baksmali --version 2>&1 | head -1)"
echo "dex2jar: $(d2j-dex2jar --help 2>&1 | head -1)"
echo "androguard: $(pyver androguard)"
echo "apkid: $(pyver apkid)"
echo "apkutils: $(pyver apkutils)"
echo "apkleaks: $(pypi apkleaks)"
echo "apkInspector: $(pypi apkInspector)"
echo "quark-engine: $(pypi quark-engine)"
echo "uber-apk-signer: $(java -jar /opt/re-tools/uber-apk-signer/uber-apk-signer.jar --version 2>&1 | head -2 | tail -1)"
echo "apksigner: $(apksigner version 2>&1 | tail -1)"
echo "jadx-mcp-server: $(jadx-mcp-server --help 2>&1 | head -1 >/dev/null && echo installed-from-source)"
echo
echo "## 动态分析"
echo "frida: $(frida --version 2>&1)"
echo "frida-tools: $(pypi frida-tools)"
echo "frida-server android-arm64: /opt/re-tools/frida/frida-server-17.32.3-android-arm64"
echo "frida-server linux-arm64: /opt/re-tools/frida/frida-server-17.32.3-linux-arm64"
echo "frida-gadget android-arm64: /opt/re-tools/frida/frida-gadget-17.32.3-android-arm64.so"
echo "objection: $(pypi objection)"
echo "frida-dexdump: $(pypi frida-dexdump)"
echo "mitmproxy: $(mitmdump --version 2>&1 | head -1)"
echo "apk-mitm: $(node -p "require('/usr/local/lib/node_modules/apk-mitm/package.json').version" 2>/dev/null)"
echo
echo "## 原生逆向与二进制"
echo "ghidra: 12.2 (/opt/re-tools/ghidra/ghidra_12.2_PUBLIC)"
echo "rizin: $(rizin -v 2>&1 | head -1)"
echo "lief: $(pyver lief)"
echo "unicorn: $(pyver unicorn)"
echo "keystone: $(pyver keystone)"
echo "capstone: $(pyver capstone)"
echo "angr: $(pyver angr)"
echo "qiling: $(pyver qiling)"
echo "r2pipe: $(pypi r2pipe)"
echo "upx: $(upx --version 2>&1 | head -1)"
echo "yara: $(yara --version 2>&1 | head -1)"
echo "patchelf: $(patchelf --version 2>&1 | head -1)"
echo "binwalk: $(binwalk --help 2>&1 | grep -m1 -oE 'Binwalk v[0-9.]+')"
echo
echo "## REA 对齐"
echo "rea-agents: $(rea --version 2>/dev/null || echo not-installed)"
echo "tshark: $(tshark --version 2>/dev/null | head -1)"
echo "capinfos: $(capinfos --version 2>/dev/null | head -1)"
echo "unblob: $(unblob --version 2>/dev/null | head -1)"
echo "wabt: $(wasm2wat --version 2>/dev/null | head -1)"
echo "sigrok-cli: $(sigrok-cli --version 2>/dev/null | head -1)"
echo "rea doctor(dsh): $(rea doctor --client dsh --skill 2>/dev/null | grep -m1 '^healthy')"

} > "$out"
echo "written: $out"
