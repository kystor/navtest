#!/bin/sh
# navigation 安装脚本（兼容 LXC/KVM/Docker容器终端）：下载 GitHub Release 预构建发行包直接运行，不在 VPS 上构建。
# 用法：curl -fsSL https://github.com/kystor/navtest/releases/download/navigation-latest/install.sh | sudo sh
# 可选环境变量：PORT / HOST / ADMIN_USERNAME / ADMIN_PASSWORD / SITE_TITLE
#               DOMAIN / DOMAIN_MODE=none|cloudflare|direct|tunnel / CF_TUNNEL_TOKEN（仅 tunnel 模式）
#               NAVIGATION_RELEASE_TAG（默认 navigation-latest）
set -eu
umask 022

RELEASE_TAG="${NAVIGATION_RELEASE_TAG:-navigation-latest}"
INSTALL_ROOT="${NAVIGATION_INSTALL_ROOT:-/opt/navigation}"
DATA_DIR="$INSTALL_ROOT"
CONFIG_DIR="$INSTALL_ROOT/config"
SERVICE_USER="${NAVIGATION_SERVICE_USER:-navigation}"
SKIP_SERVICE="${NAVIGATION_SKIP_SERVICE:-0}"
ENV_FILE="$CONFIG_DIR/navigation.env"
GENERATED_PASSWORD=""

log() { printf '[navigation] %s\n' "$*"; }
die() { printf '[navigation] 错误：%s\n' "$*" >&2; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }


# 交互菜单：终端里跑且没传 DOMAIN_MODE 时弹出（curl 管道也能交互，读 /dev/tty）
if [ -z "${DOMAIN_MODE:-}" ] && [ -r /dev/tty ] && [ "$SKIP_SERVICE" != "1" ]; then
  {
    printf '\n请选择域名方式：\n'
    printf ' 1) 不用域名，IP:端口访问\n'
    printf ' 2) Cloudflare 橙云代理（NAT 推荐，零新增进程）\n'
    printf ' 3) 域名直连 HTTPS（自动下载 Caddy）\n'
    printf ' 4) Cloudflare 隧道（自动下载 cloudflared）\n'
    printf '请输入选项 [1-4，回车默认 1]：'
  } > /dev/tty
  read -r choice < /dev/tty || choice=1
  case "$choice" in
    2) DOMAIN_MODE=cloudflare ;;
    3) DOMAIN_MODE=direct ;;
    4) DOMAIN_MODE=tunnel ;;
    *) DOMAIN_MODE=none ;;
  esac
  if [ "$DOMAIN_MODE" != "none" ] && [ -z "${DOMAIN:-}" ]; then
    printf '请输入域名（如 nav.example.com）：' > /dev/tty
    read -r DOMAIN < /dev/tty || DOMAIN=""
  fi
  if [ "$DOMAIN_MODE" = "tunnel" ] && [ -z "${CF_TUNNEL_TOKEN:-}" ]; then
    printf '请输入 Cloudflare 隧道 Token：' > /dev/tty
    read -r CF_TUNNEL_TOKEN < /dev/tty || CF_TUNNEL_TOKEN=""
  fi
  if [ -z "${PORT:-}" ]; then
    printf '请输入自定义端口（回车默认 3000）：' > /dev/tty
    read -r PORT < /dev/tty || PORT=""
    [ -n "$PORT" ] || PORT=3000
  fi
  if [ -z "${ADMIN_USERNAME:-}" ]; then
    printf '管理员用户名（回车默认 admin）：' > /dev/tty
    read -r ADMIN_USERNAME < /dev/tty || ADMIN_USERNAME=""
    [ -n "$ADMIN_USERNAME" ] || ADMIN_USERNAME=admin
  fi
  if [ -z "${ADMIN_PASSWORD:-}" ]; then
    printf '管理员密码（回车自动生成）：' > /dev/tty
    read -r ADMIN_PASSWORD < /dev/tty || ADMIN_PASSWORD=""
  fi
  SYNC_MODE=none
  if [ -z "${GITHUB_TOKEN:-}" ] && [ -z "${R2_ACCOUNT_ID:-}" ]; then
    {
      printf '\n是否配置数据同步？\n'
      printf ' 1) GitHub 存储库同步（数据库）\n'
      printf ' 2) R2 同步（壁纸/上传文件）\n'
      printf ' 3) 两个都配\n'
      printf '请输入选项 [1-3，回车跳过]：'
    } > /dev/tty
    read -r sync_choice < /dev/tty || sync_choice=""
    case "$sync_choice" in
      1) SYNC_MODE=git ;;
      2) SYNC_MODE=r2 ;;
      3) SYNC_MODE=both ;;
      *) SYNC_MODE=none ;;
    esac
    if [ "$SYNC_MODE" = "git" ] || [ "$SYNC_MODE" = "both" ]; then
      printf '备份仓库地址（如 https://github.com/用户/nav-backup）：' > /dev/tty
      read -r BACKUP_REPO_URL < /dev/tty || BACKUP_REPO_URL=""
      printf 'GitHub Token：' > /dev/tty
      read -r GITHUB_TOKEN < /dev/tty || GITHUB_TOKEN=""
    fi
    if [ "$SYNC_MODE" = "r2" ] || [ "$SYNC_MODE" = "both" ]; then
      printf 'R2 Account ID：' > /dev/tty; read -r R2_ACCOUNT_ID < /dev/tty || R2_ACCOUNT_ID=""
      printf 'R2 Access Key ID：' > /dev/tty; read -r R2_ACCESS_KEY_ID < /dev/tty || R2_ACCESS_KEY_ID=""
      printf 'R2 Secret Access Key：' > /dev/tty; read -r R2_SECRET_ACCESS_KEY < /dev/tty || R2_SECRET_ACCESS_KEY=""
      printf 'R2 Bucket 名称：' > /dev/tty; read -r R2_BUCKET_NAME < /dev/tty || R2_BUCKET_NAME=""
      printf 'R2 公网域名（如 https://r2.example.com）：' > /dev/tty; read -r R2_PUBLIC_DOMAIN < /dev/tty || R2_PUBLIC_DOMAIN=""
    fi
  fi
  {
    printf '\n安装汇总：域名方式=%s 域名=%s 端口=%s 管理员=%s 同步=%s\n' "$DOMAIN_MODE" "${DOMAIN:-无}" "$PORT" "$ADMIN_USERNAME" "$SYNC_MODE"
    printf '确认安装？[Y/n]：'
  } > /dev/tty
  read -r confirm < /dev/tty || confirm=y
  case "$confirm" in n|N) die "已取消安装" ;; esac
  export DOMAIN_MODE DOMAIN CF_TUNNEL_TOKEN PORT ADMIN_USERNAME ADMIN_PASSWORD BACKUP_REPO_URL GITHUB_TOKEN R2_ACCOUNT_ID R2_ACCESS_KEY_ID R2_SECRET_ACCESS_KEY R2_BUCKET_NAME R2_PUBLIC_DOMAIN
fi

if [ "$(id -u)" -ne 0 ] && [ "$SKIP_SERVICE" != "1" ]; then
  die "请用 root 运行（sudo sh install.sh）"
fi

case "$(uname -m)" in
  x86_64|amd64) ARCH=x64 ;;
  aarch64|arm64) ARCH=arm64 ;;
  *) die "不支持的架构：$(uname -m)（仅 x86_64 / aarch64）" ;;
esac

# 磁盘检查：发行包解压约 40MB + Node 运行时，剩余太少就别硬装。
free_mb() {
  df -Pm "$1" 2>/dev/null | awk 'NR==2 {print $4}'
}
FREE_MB=$(free_mb "$INSTALL_ROOT")
case "$FREE_MB" in ''|*[!0-9]*) FREE_MB=$(free_mb /) ;; esac
case "$FREE_MB" in ''|*[!0-9]*) FREE_MB=0 ;; esac
[ "$FREE_MB" -ge 180 ] || die "剩余磁盘只有 ${FREE_MB}MB，至少需要 180MB，请先清理"
log "架构 $ARCH，剩余磁盘 ${FREE_MB}MB"

# 复用机器上已有的 Node（如 /opt/node），省磁盘不 apt 装
if ! have node; then
  for d in /opt/node/bin /usr/local/node/bin; do
    [ -x "$d/node" ] && PATH="$d:$PATH" && break
  done
fi

node_ok() {
  have node || return 1
  node -e 'const [a,b]=process.versions.node.split(".").map(Number); process.exit(a>20 || (a===20 && b>=19) ? 0 : 1)' 2>/dev/null
}

install_base_packages() {
  # 只装运行必需品，不装编译工具链，省磁盘。
  missing=""
  for pkg_cmd in curl:curl sqlite3:sqlite3 tar:tar sha256sum:coreutils; do
    cmd=${pkg_cmd%%:*}; pkg=${pkg_cmd##*:}
    have "$cmd" || missing="$missing $pkg"
  done
  # 证书包只在文件缺失时才装：小鸡上 ca-certificates 半配置时 apt 会卡死，
  # 工具齐全且证书文件在就整段跳过 apt。
  [ -n "${GITHUB_TOKEN:-}" ] && ! have git && missing="$missing git"
  [ -s /etc/ssl/certs/ca-certificates.crt ] || missing="$missing ca-certificates"
  if [ -n "$missing" ]; then
    apt-get update
    # shellcheck disable=SC2086
    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends $missing
  fi
}

install_node() {
  if node_ok; then
    log "Node.js $(node -v) 已满足要求"
    return
  fi
  log "安装 Node.js 20（NodeSource 官方源）..."
  apt-get update
  DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends ca-certificates curl gnupg
  mkdir -p /etc/apt/keyrings
  curl -fsSL https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key \
    | gpg --dearmor --yes -o /etc/apt/keyrings/nodesource.gpg
  printf 'deb [signed-by=/etc/apt/keyrings/nodesource.gpg] https://deb.nodesource.com/node_20.x nodistro main\n' \
    > /etc/apt/sources.list.d/nodesource.list
  apt-get update
  DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends nodejs
  node_ok || die "Node.js 安装后仍不满足 >=20.19：$(node -v 2>/dev/null || echo 未安装)"
}

if [ "$SKIP_SERVICE" != "1" ]; then
  have apt-get || die "目前仅支持 Debian/Ubuntu（apt）。其他系统请手动装 Node>=20.19 后设 NAVIGATION_SKIP_SERVICE=1"
  install_base_packages
  install_node
  apt-get clean >/dev/null 2>&1 || true
else
  node_ok || die "需要 Node.js >= 20.19"
  have curl || die "需要 curl"
fi
NODE_BIN=$(command -v node)

# 用户与目录
if [ "$SKIP_SERVICE" != "1" ] && ! id "$SERVICE_USER" >/dev/null 2>&1; then
  useradd --system --home-dir "$DATA_DIR" --shell /usr/sbin/nologin "$SERVICE_USER" 2>/dev/null \
    || useradd --system --home-dir "$DATA_DIR" --shell /bin/false "$SERVICE_USER"
fi
if [ "$SKIP_SERVICE" != "1" ]; then
  chown root:"$SERVICE_USER" "$INSTALL_ROOT" 2>/dev/null || true
  chmod 2775 "$INSTALL_ROOT" 2>/dev/null || true
  [ -e "$INSTALL_ROOT/.gitconfig" ] || : > "$INSTALL_ROOT/.gitconfig" 2>/dev/null || true
  chown "$SERVICE_USER:$SERVICE_USER" "$INSTALL_ROOT/.gitconfig" 2>/dev/null || true
fi
mkdir -p "$INSTALL_ROOT/releases" "$INSTALL_ROOT/database/uploads" "$INSTALL_ROOT/nav-backup-repo" "$INSTALL_ROOT/config" "$INSTALL_ROOT/backups" "$INSTALL_ROOT/logs" "$INSTALL_ROOT/run" "$INSTALL_ROOT/bin"
if [ "$SKIP_SERVICE" != "1" ]; then
  chown -R "$SERVICE_USER:$SERVICE_USER" "$INSTALL_ROOT/database" "$INSTALL_ROOT/nav-backup-repo" "$INSTALL_ROOT/backups" "$INSTALL_ROOT/logs" "$INSTALL_ROOT/run"
  chmod 750 "$INSTALL_ROOT/database" "$INSTALL_ROOT/database/uploads" "$INSTALL_ROOT/nav-backup-repo"
fi

# 配置：只生成一次，更新不覆盖
random_hex() {
  if have openssl; then openssl rand -hex "$1"; else head -c "$1" /dev/urandom | od -An -tx1 | tr -d ' \n'; fi
}
quote_env() {
  printf '"%s"' "$(printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g; s/\$/\\$/g; s/`/\\`/g')"
}
if [ ! -f "$ENV_FILE" ]; then
  PORT_VALUE="${PORT:-3000}"
  case "$PORT_VALUE" in ''|*[!0-9]*) die "PORT 必须是数字" ;; esac
  if [ -n "${ADMIN_PASSWORD:-}" ]; then
    ADMIN_PASSWORD_VALUE="$ADMIN_PASSWORD"
  else
    ADMIN_PASSWORD_VALUE=$(random_hex 10)
    GENERATED_PASSWORD="$ADMIN_PASSWORD_VALUE"
  fi
  {
    printf 'NODE_ENV=production\n'
    printf 'HOST=%s\n' "$(quote_env "${HOST:-0.0.0.0}")"
    printf 'PORT=%s\n' "$PORT_VALUE"
    printf 'SITE_TITLE=%s\n' "$(quote_env "${SITE_TITLE:-我的导航}")"
    printf 'ADMIN_USERNAME=%s\n' "$(quote_env "${ADMIN_USERNAME:-admin}")"
    printf 'ADMIN_PASSWORD=%s\n' "$(quote_env "$ADMIN_PASSWORD_VALUE")"
    printf 'JWT_SECRET=%s\n' "$(quote_env "${JWT_SECRET:-$(random_hex 32)}")"
    printf 'HOME=%s\n' "$(quote_env "$INSTALL_ROOT")"
    printf 'DB_PATH=%s\n' "$(quote_env "$INSTALL_ROOT/database/nav.db")"
    printf 'UPLOAD_DIR=%s\n' "$(quote_env "$INSTALL_ROOT/database/uploads")"
    printf 'NAV_BACKUP_DIR=%s\n' "$(quote_env "$INSTALL_ROOT/nav-backup-repo")"
    printf 'DOMAIN=%s\n' "$(quote_env "${DOMAIN:-}")"
    printf 'DOMAIN_MODE=%s\n' "$(quote_env "${DOMAIN_MODE:-none}")"
    printf 'CF_TUNNEL_TOKEN=%s\n' "$(quote_env "${CF_TUNNEL_TOKEN:-}")"
    printf 'NAVIGATION_MANAGED=1\n'
    printf 'NAVIGATION_ROOT=%s\n' "$(quote_env "$INSTALL_ROOT")"
    printf 'NODE_OPTIONS=--max-old-space-size=128\n'
    printf '# 数据同步（后台系统设置里也可改）\n'
    printf 'BACKUP_REPO_URL=%s\n' "$(quote_env "${BACKUP_REPO_URL:-}")"
    printf 'GITHUB_TOKEN=%s\n' "$(quote_env "${GITHUB_TOKEN:-}")"
    printf 'R2_ACCOUNT_ID=%s\n' "$(quote_env "${R2_ACCOUNT_ID:-}")"
    printf 'R2_ACCESS_KEY_ID=%s\n' "$(quote_env "${R2_ACCESS_KEY_ID:-}")"
    printf 'R2_SECRET_ACCESS_KEY=%s\n' "$(quote_env "${R2_SECRET_ACCESS_KEY:-}")"
    printf 'R2_BUCKET_NAME=%s\n' "$(quote_env "${R2_BUCKET_NAME:-}")"
    printf 'R2_PUBLIC_DOMAIN=%s\n' "$(quote_env "${R2_PUBLIC_DOMAIN:-}")"
  } > "$ENV_FILE"
  chmod 600 "$ENV_FILE"
  log "已生成配置 $ENV_FILE"
else
  chmod 600 "$ENV_FILE" || true
  log "保留已有配置 $ENV_FILE"
fi
read_env_value() {
  sed -n "s/^$1=//p" "$ENV_FILE" | tail -n 1 | sed 's/^"//; s/"$//'
}
APP_PORT=$(read_env_value PORT); [ -n "$APP_PORT" ] || APP_PORT=3000

# 下载发行包（临时目录，装完即删）
BASE_URL="${NAVIGATION_BASE_URL:-https://github.com/kystor/navtest/releases/download/$RELEASE_TAG}"
TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT INT TERM

log "下载 $RELEASE_TAG 发行包清单..."
curl -fsSL "$BASE_URL/manifest.json" -o "$TMP_DIR/manifest.json" \
  || die "下载 manifest.json 失败，检查网络（56IDC 直连不通时需代理）"

FIELDS=$(node - "$TMP_DIR/manifest.json" "$ARCH" <<'NODE'
const fs = require('fs');
const m = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'));
const a = (m.assets || []).find(e => e.arch === process.argv[3]);
if (!m.version || !a || !a.name || !a.sha256) throw new Error('invalid manifest');
process.stdout.write(m.version + '\n' + a.name + '\n' + a.sha256 + '\n');
NODE
) || die "manifest 无效或没有 $ARCH 包"
VERSION=$(printf '%s\n' "$FIELDS" | sed -n '1p')
ASSET=$(printf '%s\n' "$FIELDS" | sed -n '2p')
EXPECTED_SHA=$(printf '%s\n' "$FIELDS" | sed -n '3p')
case "$VERSION" in *[!A-Za-z0-9._+-]*|'') die "版本号异常：$VERSION" ;; esac
case "$ASSET" in */*|.*|'') die "包名异常：$ASSET" ;; esac

log "下载 $ASSET（版本 $VERSION）..."
curl -fL "$BASE_URL/$ASSET" -o "$TMP_DIR/$ASSET" || die "下载发行包失败"
ACTUAL_SHA=$(sha256sum "$TMP_DIR/$ASSET" | awk '{print $1}')
[ "$ACTUAL_SHA" = "$EXPECTED_SHA" ] || die "SHA256 校验失败，已中止"

RELEASE_DIR="$INSTALL_ROOT/releases/$VERSION"
if [ -e "$RELEASE_DIR" ]; then
  case "$RELEASE_DIR" in "$INSTALL_ROOT"/releases/*) rm -rf "$RELEASE_DIR" ;; *) die "路径异常" ;; esac
fi
mkdir -p "$RELEASE_DIR"
tar -xzf "$TMP_DIR/$ASSET" -C "$RELEASE_DIR" || die "解压失败"
[ -f "$RELEASE_DIR/app.js" ] || die "发行包不完整（缺 app.js）"
[ -f "$RELEASE_DIR/VERSION" ] || printf '%s\n' "$VERSION" > "$RELEASE_DIR/VERSION"
if [ "$SKIP_SERVICE" != "1" ]; then
  chown -R "root:$SERVICE_USER" "$RELEASE_DIR"
  chmod -R a+rX,go-w "$RELEASE_DIR"
fi
ln -sfn "$RELEASE_DIR" "$INSTALL_ROOT/current"

# 服务与命令：有 systemd 用服务，没有用内置守护（容器常见）
escape_sed() { printf '%s' "$1" | sed 's/[\\\/&|]/\\&/g'; }
mkdir -p "$INSTALL_ROOT/bin"
install -m 755 "$RELEASE_DIR/deploy/navigation/navigation.sh" "$INSTALL_ROOT/bin/navigation"
if [ "$SKIP_SERVICE" != "1" ]; then
  ln -sfn "$INSTALL_ROOT/bin/navigation" /usr/local/bin/navigation 2>/dev/null || true
  if [ -d /run/systemd/system ] && have systemctl; then
    sed -e "s|__NODE_BIN__|$(escape_sed "$NODE_BIN")|g" \
        -e "s|__INSTALL_ROOT__|$(escape_sed "$INSTALL_ROOT")|g" \
        -e "s|__DATA_DIR__|$(escape_sed "$INSTALL_ROOT")|g" \
        -e "s|__ENV_FILE__|$(escape_sed "$ENV_FILE")|g" \
        -e "s|__SERVICE_USER__|$SERVICE_USER|g" \
        "$RELEASE_DIR/deploy/navigation/navigation.service" > /etc/systemd/system/navigation.service
    systemctl daemon-reload
    systemctl enable navigation >/dev/null 2>&1 || true
    # 后台页面升级：只允许服务用户免密执行 update 这一条命令
    if [ -d /etc/sudoers.d ]; then
      printf '%s ALL=(root) NOPASSWD: %s/bin/navigation update, %s/bin/navigation restart\n' "$SERVICE_USER" "$INSTALL_ROOT" "$INSTALL_ROOT" > /etc/sudoers.d/navigation
      printf 'Defaults:%s !use_pty\n' "$SERVICE_USER" >> /etc/sudoers.d/navigation
      chmod 440 /etc/sudoers.d/navigation
    fi
  else
    log "未检测到 systemd，使用内置守护模式"
    if have crontab; then
      (crontab -l 2>/dev/null | grep -v 'navigation start' || true; printf '@reboot %s/bin/navigation start\n' "$INSTALL_ROOT") | crontab - 2>/dev/null || true
    fi
  fi
  NAVIGATION_ROOT="$INSTALL_ROOT" "$INSTALL_ROOT/bin/navigation" restart || die "服务启动失败，看 navigation logs"
  i=0; healthy=0
  while [ "$i" -lt 30 ]; do
    if curl -fsS --max-time 2 "http://127.0.0.1:$APP_PORT/healthz" >/dev/null 2>&1; then healthy=1; break; fi
    i=$((i + 1)); sleep 1
  done
  [ "$healthy" -eq 1 ] || die "健康检查失败，看 navigation logs"
  # 域名模式：只有选了才下载对应组件，不选零占用
  case "${DOMAIN_MODE:-none}" in
    tunnel) NAVIGATION_ROOT="$INSTALL_ROOT" "$INSTALL_ROOT/bin/navigation" tunnel on || die "CF 隧道启用失败" ;;
    direct) NAVIGATION_ROOT="$INSTALL_ROOT" "$INSTALL_ROOT/bin/navigation" proxy on || die "直连 HTTPS 反代启用失败" ;;
    cloudflare) log "域名走 CF 橙云代理：请在 Cloudflare 把域名指向本机映射端口 $APP_PORT 并开启代理" ;;
    none|'') ;;
    *) die "DOMAIN_MODE 只能是 none|cloudflare|direct|tunnel" ;;
  esac
fi

log "安装完成，版本 $VERSION"
printf '访问：http://<VPS-IP>:%s/  后台：http://<VPS-IP>:%s/admin\n' "$APP_PORT" "$APP_PORT"
printf '目录：%s  配置：%s\n' "$INSTALL_ROOT" "$ENV_FILE"
if [ -n "$GENERATED_PASSWORD" ]; then
  printf '首次管理员：%s / %s（只显示这一次，请保存）\n' "${ADMIN_USERNAME:-admin}" "$GENERATED_PASSWORD"
fi
printf '更新：navigation update    查新版：navigation update --check\n'
