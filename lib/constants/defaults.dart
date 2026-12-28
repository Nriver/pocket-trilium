import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:xterm/xterm.dart';

class StatusBarMode {
  static const String system = "system";
  static const String light = "light";
  static const String dark = "dark";
  static const String custom = "custom";
}

//default values
class D {

  static const String triliumPackage = "trilium.tar.xz";

  // Trilium 可选版本列表
  static const List<Map<String, dynamic>> triliumVersions = [
    {
      'name': '0.109.0',
      'suffix': '(GitHub)',
      'url': 'https://github.com/TriliumNext/Trilium/releases/download/v0.109.0/TriliumNotes-Server-v0.109.0-linux-arm64.tar.xz',
      'lang': 'multi',
    },
    {
      'name': '0.109.0',
      'suffix': '(Gitee)',
      'url': 'https://gitee.com/nriver/pocket-trilium/releases/download/v1/TriliumNotes-Server-v0.109.0-linux-arm64.tar.xz',
      'lang': 'multi',
    },
    {
      'name': '0.64.3 Plus',
      'suffix': '(Gitee)',
      'url': 'https://gitee.com/nriver/pocket-trilium/releases/download/v1/trilium-linux-arm64-server-0.64.3-cn.tar.xz',
      'lang': 'zh-only',
    },
    {
      'name': '0.64.3 Plus',
      'suffix': '(Github)',
      'url': 'https://github.com/Nriver/trilium-plus/releases/download/v0.64.3/trilium-linux-arm64-server-0.64.3.tar.xz',
      'lang': 'en-only',
    },
  ];

  // Trilium 历史版本列表
  // 记录之前提供过的旧版本，按从新到旧排列，供需要时选择安装
  static const List<Map<String, dynamic>> triliumHistoricalVersions = [
    {
      'name': '0.108.1',
      'suffix': '(GitHub)',
      'url': 'https://github.com/TriliumNext/Trilium/releases/download/v0.108.1/TriliumNotes-Server-v0.108.1-linux-arm64.tar.xz',
      'lang': 'multi',
    },
    {
      'name': '0.108.1',
      'suffix': '(Gitee)',
      'url': 'https://gitee.com/nriver/pocket-trilium/releases/download/v1/TriliumNotes-Server-v0.108.1-linux-arm64.tar.xz',
      'lang': 'multi',
    },
    {
      'name': '0.108.0',
      'suffix': '(GitHub)',
      'url': 'https://github.com/TriliumNext/Trilium/releases/download/v0.108.0/TriliumNotes-Server-v0.108.0-linux-arm64.tar.xz',
      'lang': 'multi',
    },
    {
      'name': '0.108.0',
      'suffix': '(Gitee)',
      'url': 'https://gitee.com/nriver/pocket-trilium/releases/download/v1/TriliumNotes-Server-v0.108.0-linux-arm64.tar.xz',
      'lang': 'multi',
    },
    {
      'name': '0.107.0',
      'suffix': '(GitHub)',
      'url': 'https://github.com/TriliumNext/Trilium/releases/download/v0.107.0/TriliumNotes-Server-v0.107.0-linux-arm64.tar.xz',
      'lang': 'multi',
    },
    {
      'name': '0.107.0',
      'suffix': '(Gitee)',
      'url': 'https://gitee.com/nriver/pocket-trilium/releases/download/v1/TriliumNotes-Server-v0.107.0-linux-arm64.tar.xz',
      'lang': 'multi',
    },
    {
      'name': '0.106.1',
      'suffix': '(GitHub)',
      'url': 'https://github.com/TriliumNext/Trilium/releases/download/v0.106.1/TriliumNotes-Server-v0.106.1-linux-arm64.tar.xz',
      'lang': 'multi',
    },
    {
      'name': '0.106.0',
      'suffix': '(GitHub)',
      'url': 'https://github.com/TriliumNext/Trilium/releases/download/v0.106.0/TriliumNotes-Server-v0.106.0-linux-arm64.tar.xz',
      'lang': 'multi',
    },
    {
      'name': '0.105.0',
      'suffix': '(GitHub)',
      'url': 'https://github.com/TriliumNext/Trilium/releases/download/v0.105.0/TriliumNotes-Server-v0.105.0-linux-arm64.tar.xz',
      'lang': 'multi',
    },
    {
      'name': '0.104.1',
      'suffix': '(GitHub)',
      'url': 'https://github.com/TriliumNext/Trilium/releases/download/v0.104.1/TriliumNotes-Server-v0.104.1-linux-arm64.tar.xz',
      'lang': 'multi',
    },
    {
      'name': '0.104.0',
      'suffix': '(GitHub)',
      'url': 'https://github.com/TriliumNext/Trilium/releases/download/v0.104.0/TriliumNotes-Server-v0.104.0-linux-arm64.tar.xz',
      'lang': 'multi',
    },
    {
      'name': '0.103.0',
      'suffix': '(GitHub)',
      'url': 'https://github.com/TriliumNext/Trilium/releases/download/v0.103.0/TriliumNotes-Server-v0.103.0-linux-arm64.tar.xz',
      'lang': 'multi',
    },
    {
      'name': '0.102.2',
      'suffix': '(GitHub)',
      'url': 'https://github.com/TriliumNext/Trilium/releases/download/v0.102.2/TriliumNotes-Server-v0.102.2-linux-arm64.tar.xz',
      'lang': 'multi',
    },
    {
      'name': '0.102.1',
      'suffix': '(GitHub)',
      'url': 'https://github.com/TriliumNext/Trilium/releases/download/v0.102.1/TriliumNotes-Server-v0.102.1-linux-arm64.tar.xz',
      'lang': 'multi',
    },
    {
      'name': '0.102.0',
      'suffix': '(GitHub)',
      'url': 'https://github.com/TriliumNext/Trilium/releases/download/v0.102.0/TriliumNotes-Server-v0.102.0-linux-arm64.tar.xz',
      'lang': 'multi',
    },
    {
      'name': '0.101.3',
      'suffix': '(GitHub)',
      'url': 'https://github.com/TriliumNext/Trilium/releases/download/v0.101.3/TriliumNotes-Server-v0.101.3-linux-arm64.tar.xz',
      'lang': 'multi',
    },
    {
      'name': '0.64.2 Plus',
      'suffix': '(Gitee)',
      'url': 'https://gitee.com/nriver/pocket-trilium/releases/download/v1/trilium-linux-arm64-server-0.64.2-cn.tar.xz',
      'lang': 'zh-only',
    },
    {
      'name': '0.64.2 Plus',
      'suffix': '(Github)',
      'url': 'https://github.com/Nriver/trilium-plus/releases/download/v0.64.2/trilium-linux-arm64-server-0.64.2.tar.xz',
      'lang': 'en-only',
    },
    {
      'name': '0.64.1 Plus',
      'suffix': '(Github)',
      'url': 'https://github.com/Nriver/trilium-plus/releases/download/v0.64.1/trilium-linux-arm64-server-0.64.1.tar.xz',
      'lang': 'en-only',
    },
    {
      'name': '0.63.7',
      'suffix': '(GitHub)',
      'url': 'https://github.com/Nriver/pocket-trilium-resources/releases/download/v1/trilium-0.63.7.tar.xz',
      'lang': 'en-only',
    },
    {
      'name': '0.63.7',
      'suffix': '(Gitee)',
      'url': 'https://gitee.com/nriver/pocket-trilium/releases/download/v1/trilium-0.63.7.tar.xz',
      'lang': 'en-only',
    },
  ];

  static const String containerName = "Pocket Trilium by Nriver";

  // 启动前先杀掉旧的trilium进程, 防止快速多次关闭启动app时旧的进程没有退出导致的问题
  // 判断挂载到手机内部存储的默认数据路径如果无法写入，则写入到app内部目录
  // 实际使用的端口会记录到 /home/pocket/.trilium_port, 供app读取
  static const String triliumStartCommand = r"""
#pkill -9 node 

export TRILIUM_PORT=8080

# Delete the port record left by the previous startup,
# so the app won't read a stale port and open the wrong page
rm -f /home/pocket/.trilium_port

cd /home/pocket/trilium

if [ -d "/home/pocket/trilium-data" ] && [ -w "/home/pocket/trilium-data" ]; then
    export TRILIUM_DATA_DIR="/home/pocket/trilium-data"
    echo "Data dir: /home/pocket/trilium-data"
else
    export TRILIUM_DATA_DIR="/home/pocket/.local/share/trilium-data"
    echo "Data dir: /home/pocket/.local/share/trilium-data"
    mkdir -p /home/pocket/.local/share/trilium-data
fi

# use tcmalloc
#export LD_PRELOAD=/usr/lib/aarch64-linux-gnu/libtcmalloc_minimal.so.4
# use jemalloc
export LD_PRELOAD=/usr/lib/aarch64-linux-gnu/libjemalloc.so.2

# trilium 0.104.0 above need this for backend scripting, uncomment if you need it
#export TRILIUM_SECURITY_BACKEND_SCRIPTING_ENABLED=true

echo "$TRILIUM_PORT" > /home/pocket/.trilium_port

LOG=/tmp/trilium.log
for i in {1..10}; do
    : > "$LOG"
    echo "Starting trilium..."
    ./trilium.sh 2>&1 | tee "$LOG"
    if grep -q "double free or corruption" "$LOG"; then
        echo "Retrying due to 'double free or corruption' ($i/10)"
    else
        exit
    fi
done

sleep 10
""";

  // 端口自动顺延模板: 从8080开始, 如果端口被占用则自动尝试下一个端口
  // 实际使用的端口会记录到 /home/pocket/.trilium_port, 供app读取
  static const String triliumStartCommandAutoPort = r"""
#pkill -9 node 

# Auto port switching config: if PORT_START is occupied,
# the next port is tried until PORT_END is reached.
# Change these two values to adjust the port range.
PORT_START=8080
PORT_END=8180

# Delete the port record left by the previous startup,
# so the app won't read a stale port and open the wrong page
rm -f /home/pocket/.trilium_port

cd /home/pocket/trilium

if [ -d "/home/pocket/trilium-data" ] && [ -w "/home/pocket/trilium-data" ]; then
    export TRILIUM_DATA_DIR="/home/pocket/trilium-data"
    echo "Data dir: /home/pocket/trilium-data"
else
    export TRILIUM_DATA_DIR="/home/pocket/.local/share/trilium-data"
    echo "Data dir: /home/pocket/.local/share/trilium-data"
    mkdir -p /home/pocket/.local/share/trilium-data
fi

# use tcmalloc
#export LD_PRELOAD=/usr/lib/aarch64-linux-gnu/libtcmalloc_minimal.so.4
# use jemalloc
export LD_PRELOAD=/usr/lib/aarch64-linux-gnu/libjemalloc.so.2

# trilium 0.104.0 above need this for backend scripting, uncomment if you need it
#export TRILIUM_SECURITY_BACKEND_SCRIPTING_ENABLED=true

# Auto port switching: try connecting to the port via /dev/tcp.
# /proc/net/tcp is not readable by apps on Android 10+, so a real
# connection attempt is the most reliable way to test.
port_in_use() {
    if (exec 3<>"/dev/tcp/127.0.0.1/$1") 2>/dev/null; then
        return 0
    fi
    return 1
}

PORT=$PORT_START
while [ "$PORT" -lt "$PORT_END" ] && port_in_use "$PORT"; do
    echo "Port $PORT is in use, trying next port..."
    PORT=$((PORT + 1))
done

export TRILIUM_PORT=$PORT
echo "Using TRILIUM_PORT=$TRILIUM_PORT"

# Save the actual port in use so the app can detect it
# and open the page at the matching address
echo "$PORT" > /home/pocket/.trilium_port

LOG=/tmp/trilium.log
for i in {1..10}; do
    : > "$LOG"
    echo "Starting trilium..."
    ./trilium.sh 2>&1 | tee "$LOG"
    if grep -q "double free or corruption" "$LOG"; then
        echo "Retrying due to 'double free or corruption' ($i/10)"
    else
        exit
    fi
done

sleep 10
""";

  static const String webUrl = "http://127.0.0.1:8080";

  //常用链接
  static const links = [
    {"name": "projectUrl", "value": "https://github.com/Nriver/pocket-trilium"},
    {"name": "issueUrl", "value": "https://github.com/Nriver/pocket-trilium/issues"},
    {"name": "discussionUrl", "value": "https://github.com/Nriver/pocket-trilium/discussions"},
  ];

  //默认小键盘
  static const termCommands = [
    {"name": "Esc", "key": TerminalKey.escape},
    {"name": "Tab", "key": TerminalKey.tab},
    {"name": "↑", "key": TerminalKey.arrowUp},
    {"name": "↓", "key": TerminalKey.arrowDown},
    {"name": "←", "key": TerminalKey.arrowLeft},
    {"name": "→", "key": TerminalKey.arrowRight},
    {"name": "Del", "key": TerminalKey.delete},
    {"name": "PgUp", "key": TerminalKey.pageUp},
    {"name": "PgDn", "key": TerminalKey.pageDown},
    {"name": "Home", "key": TerminalKey.home},
    {"name": "End", "key": TerminalKey.end},
    {"name": "F1", "key": TerminalKey.f1},
    {"name": "F2", "key": TerminalKey.f2},
    {"name": "F3", "key": TerminalKey.f3},
    {"name": "F4", "key": TerminalKey.f4},
    {"name": "F5", "key": TerminalKey.f5},
    {"name": "F6", "key": TerminalKey.f6},
    {"name": "F7", "key": TerminalKey.f7},
    {"name": "F8", "key": TerminalKey.f8},
    {"name": "F9", "key": TerminalKey.f9},
    {"name": "F10", "key": TerminalKey.f10},
    {"name": "F11", "key": TerminalKey.f11},
    {"name": "F12", "key": TerminalKey.f12},
  ];

  static const String boot = "\$DATA_DIR/bin/proot -H --change-id=1000:1000 --pwd=/home/pocket --rootfs=\$CONTAINER_DIR --mount=/system --mount=/apex --mount=/sys --mount=/data --kill-on-exit --mount=/storage --sysvipc -L --link2symlink --mount=/proc --mount=/dev --mount=\$CONTAINER_DIR/tmp:/dev/shm --mount=/dev/urandom:/dev/random --mount=/proc/self/fd:/dev/fd --mount=/proc/self/fd/0:/dev/stdin --mount=/proc/self/fd/1:/dev/stdout --mount=/proc/self/fd/2:/dev/stderr --mount=/dev/null:/dev/tty0 --mount=/dev/null:/proc/sys/kernel/cap_last_cap --mount=\$DATA_DIR/trilium:/home/pocket/trilium \$EXTRA_MOUNT /usr/bin/env -i HOSTNAME=POCKET HOME=/home/pocket USER=pocket TERM=xterm-256color TMPDIR=/tmp LANG=zh_CN.UTF-8 SHELL=/bin/bash PATH=/usr/local/sbin:/usr/local/bin:/bin:/usr/bin:/sbin:/usr/sbin:/usr/games:/usr/local/games /bin/bash -l";

  static final ButtonStyle controlButtonStyle = OutlinedButton.styleFrom(
      foregroundColor: Colors.white,
      backgroundColor: Colors.white10,
      textStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
      side: BorderSide(color: Colors.white.withOpacity(0.2)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      minimumSize: const Size(0, 0),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6)
  );

  static final ButtonStyle activeControlButtonStyle = OutlinedButton.styleFrom(
      foregroundColor: Colors.black,
      backgroundColor: Colors.white,
      textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
      side: const BorderSide(color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      minimumSize: const Size(0, 0),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6)
  );

  static const terminalTheme = TerminalTheme(
    cursor: Colors.white,
    selection: Color(0xAAFFFFFF),
    foreground: Color(0xFFCCCCCC),
    background: Color(0xFF1E1E1E),
    black: Color(0xFF000000),
    red: Color(0xFFCD3131),
    green: Color(0xFF0DBC79),
    yellow: Color(0xFFE5E510),
    blue: Color(0xFF2472C8),
    magenta: Color(0xFFBC3FBC),
    cyan: Color(0xFF11A8CD),
    white: Color(0xFFE5E5E5),
    brightBlack: Color(0xFF666666),
    brightRed: Color(0xFFF14C4C),
    brightGreen: Color(0xFF23D18B),
    brightYellow: Color(0xFFF5F543),
    brightBlue: Color(0xFF3B8EEA),
    brightMagenta: Color(0xFFD670D6),
    brightCyan: Color(0xFF29B8DB),
    brightWhite: Color(0xFFE5E5E5),
    searchHitBackground: Color(0xFFFFFFFF),
    searchHitBackgroundCurrent: Color(0xFFFFFFFF),
    searchHitForeground: Color(0xFF000000),
  );

  static const MethodChannel androidChannel = MethodChannel("android");

}