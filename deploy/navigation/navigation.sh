#!/bin/sh
# navigation 管理命令：start/stop/restart/status/logs/update/backup/tunnel/proxy/uninstall
# update 成功后删除旧版；失败自动切回旧版并删除新版。
set -eu

# node 可能装在 /opt/node 等非 PATH 目录，自动探测
if ! command -v node >/dev/null 2>&1; then
  for node_dir in /opt/node/bin /usr/local/node/bin; do
    [ -x "$node_dir/node" ] && PATH="$node_dir:$PATH" && break
  done
  export PATH
fi

INSTALL_ROOT="${NAVIGATION_ROOT:-${NAVIGATION_INSTALL_ROOT:-/opt/navigation}}"
DATA_DIR="$INSTALL_ROOT"
CONFIG_DIR="$INSTALL_ROOT/config"
ENV_FILE="$CONFIG_DIR/navigation.env"
BACKUP_DIR="$INSTALL_ROOT/backups"
DEFAULT_TAG="${NAVIGATION_RELEASE_TAG:-navigation-latest}"
SKIP_SERVICE="${NAVIGATION_SKIP_SERVICE:-0}"

die() { printf '[navigation] 错误：%s\n' "$*" >&2; exit 1; }
log() { printf '[navigation] %s\n' "$*"; }
[ "$(id -u)" -eq 0 ] || [ "${NAVIGATION_SKIP_SERVICE:-0}" = "1" ] || die "请用 root 运行（sudo navigation ...）"

read_env_value() {
  value=$(sed -n "s/^$1=//p" "$ENV_FILE" 2>/dev/null | tail -n 1 | sed 's/^"//; s/"$//')
  [ -n "$value" ] || value="$2"
  printf '%s' "$value"
}
current_version() {
  if [ -f "$INSTALL_ROOT/current/VERSION" ]; then cat "$INSTALL_ROOT/current/VERSION"; else printf 'unknown'; fi
}
has_systemd() {
  [ "$SKIP_SERVICE" != "1" ] && [ -d /run/systemd/system ] && command -v systemctl >/dev/null 2>&1
}
pid_alive() {
  [ -f "$1" ] || return 1
  pid=$(cat "$1" 2>/dev/null) || return 1
  case "$pid" in ''|*[!0-9]*) return 1 ;; esac
  kill -0 "$pid" 2>/dev/null
}
daemon_loop() {
  mkdir -p "$INSTALL_ROOT/logs" "$INSTALL_ROOT/run"
  trap 'kill "$app_pid" 2>/dev/null; exit 0' TERM INT
  while true; do
    set -a; [ -f "$ENV_FILE" ] && . "$ENV_FILE"; set +a
    cd "$INSTALL_ROOT/current" || exit 1
    node app.js >> "$INSTALL_ROOT/logs/navigation.log" 2>&1 &
    app_pid=$!
    printf '%s\n' "$app_pid" > "$INSTALL_ROOT/run/app.pid"
    wait "$app_pid" || true
    sleep 3
  done
}
start_service() {
  if has_systemd; then systemctl start navigation; return; fi
  if pid_alive "$INSTALL_ROOT/run/daemon.pid"; then log "已在运行"; return 0; fi
  mkdir -p "$INSTALL_ROOT/logs" "$INSTALL_ROOT/run"
  nohup "$0" _daemon >> "$INSTALL_ROOT/logs/daemon.log" 2>&1 &
  printf '%s\n' "$!" > "$INSTALL_ROOT/run/daemon.pid"
}
stop_service() {
  if has_systemd; then systemctl stop navigation; return; fi
  for f in daemon app cloudflared caddy; do
    pf="$INSTALL_ROOT/run/$f.pid"
    if pid_alive "$pf"; then kill "$(cat "$pf")" 2>/dev/null || true; fi
    rm -f "$pf"
  done
  sleep 1
}
restart_service() {
  if has_systemd; then systemctl restart navigation; ensure_tunnel; return; fi
  # 守护模式：只重启 app，daemon 会自动拉起；daemon 不在则整体启动
  if pid_alive "$INSTALL_ROOT/run/daemon.pid"; then
    if pid_alive "$INSTALL_ROOT/run/app.pid"; then kill "$(cat "$INSTALL_ROOT/run/app.pid")" 2>/dev/null || true; fi
    sleep 4
  else
    start_service
  fi
  ensure_tunnel
}
health_check() {
  port=$(read_env_value PORT 3000)
  i=0
  while [ "$i" -lt 30 ]; do
    curl -fsS --max-time 2 "http://127.0.0.1:$port/healthz" >/dev/null 2>&1 && return 0
    i=$((i + 1)); sleep 1
  done
  return 1
}
safe_release_path() {
  case "$1" in
    "$INSTALL_ROOT"/releases/*) ;;
    *) die "拒绝操作异常路径：$1" ;;
  esac
  case "$1" in *"/../"*|*/..) die "拒绝操作异常路径：$1" ;; esac
}
backup_db() {
  db_path=$(read_env_value DB_PATH "$DATA_DIR/database/nav.db")
  [ -f "$db_path" ] || return 0
  command -v sqlite3 >/dev/null 2>&1 || die "需要 sqlite3 做在线备份"
  mkdir -p "$BACKUP_DIR"
  stamp=$(date '+%Y%m%d-%H%M%S')
  out="$BACKUP_DIR/nav.db.$stamp.bak"
  sqlite3 "$db_path" ".backup '$out'" || die "数据库备份失败"
  chmod 600 "$out"
  # 只留最近 3 份
  ls -1t "$BACKUP_DIR"/nav.db.*.bak 2>/dev/null | tail -n +4 | while IFS= read -r old; do rm -f "$old"; done
  log "数据库已备份：$out"
}


ensure_managed() {
  # 老安装补齐后台升级所需：env 标记 + 受限 sudo 规则
  [ "$(id -u)" -eq 0 ] || return 0
  if [ -f "$ENV_FILE" ] && ! grep -q '^NAVIGATION_MANAGED=' "$ENV_FILE"; then
    printf 'NAVIGATION_MANAGED=1\nNAVIGATION_ROOT="%s"\n' "$INSTALL_ROOT" >> "$ENV_FILE"
  fi
  if [ -d /etc/sudoers.d ] && id navigation >/dev/null 2>&1; then
    printf 'navigation ALL=(root) NOPASSWD: %s/bin/navigation update, %s/bin/navigation restart\n' "$INSTALL_ROOT" "$INSTALL_ROOT" > /etc/sudoers.d/navigation
    printf 'Defaults:navigation !use_pty\n' >> /etc/sudoers.d/navigation
    chmod 440 /etc/sudoers.d/navigation
  fi
  # 后台升级靠 sudo：NoNewPrivileges 会让 sudo 失效，TasksMax 太小 fork 不出子进程
  if [ -f /etc/systemd/system/navigation.service ]; then
    sed -i '/^NoNewPrivileges=/d' /etc/systemd/system/navigation.service 2>/dev/null || true
    grep -q '^TasksMax=' /etc/systemd/system/navigation.service 2>/dev/null || \
      sed -i '/^RestartSec=/a TasksMax=64' /etc/systemd/system/navigation.service 2>/dev/null || true
    systemctl daemon-reload 2>/dev/null || true
  fi
  # git 同步以 navigation 用户写 $HOME/.gitconfig，保证可写
  if id navigation >/dev/null 2>&1; then
    chown root:navigation "$INSTALL_ROOT" 2>/dev/null || true
    chmod 2775 "$INSTALL_ROOT" 2>/dev/null || true
    [ -e "$INSTALL_ROOT/.gitconfig" ] || : > "$INSTALL_ROOT/.gitconfig" 2>/dev/null || true
    chown navigation:navigation "$INSTALL_ROOT/.gitconfig" 2>/dev/null || true
  fi
}

do_update() {
  ensure_managed
  check_only=0
  tag="$DEFAULT_TAG"
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --check) check_only=1 ;;
      --version) [ "$#" -ge 2 ] || die "--version 需要标签名"; tag="$2"; shift ;;
      *) die "未知参数：$1（用法：navigation update [--check] [--version <tag>]）" ;;
    esac
    shift
  done

  case "$(uname -m)" in
    x86_64|amd64) arch=x64 ;;
    aarch64|arm64) arch=arm64 ;;
    *) die "不支持的架构：$(uname -m)" ;;
  esac

  free_mb=$(df -Pm "$INSTALL_ROOT" 2>/dev/null | awk 'NR==2 {print $4}')
  case "$free_mb" in ''|*[!0-9]*) free_mb=0 ;; esac
  [ "$free_mb" -ge 100 ] || die "剩余磁盘只有 ${free_mb}MB，更新至少需要 100MB，请先清理"

  base="${NAVIGATION_BASE_URL:-https://github.com/kystor/navtest/releases/download/$tag}"
  tmp=$(mktemp -d)
  trap 'rm -rf "$tmp"' EXIT INT TERM
  curl -fsSL --connect-timeout 10 --max-time 60 "$base/manifest.json" -o "$tmp/manifest.json" \
    || die "下载 manifest 失败，检查网络（直连不通时需代理）"
  # 不用 node 解析 manifest：小机器进程数紧，node 建线程会挂死
  manifest_info=$(LC_ALL=C awk -v arch="$arch" '
    function field(s, key,    re, val) {
      re = "\"" key "\"[[:space:]]*:[[:space:]]*\"[^\"]*\""
      if (!match(s, re)) return ""
      val = substr(s, RSTART, RLENGTH)
      sub(/^[^:]*:[[:space:]]*"/, "", val); sub(/"$/, "", val)
      return val
    }
    { json = json $0 " " }
    END {
      version = field(json, "version")
      if (version !~ /^[A-Za-z0-9._+-]+$/) exit 1
      if (!match(json, /"assets"[[:space:]]*:[[:space:]]*\[[^]]*\]/)) exit 1
      assets = substr(json, RSTART, RLENGTH)
      while (match(assets, /\{[^{}]*\}/)) {
        obj = substr(assets, RSTART, RLENGTH)
        assets = substr(assets, RSTART + RLENGTH)
        if (field(obj, "arch") != arch) continue
        if (++found > 1) exit 1
        name = field(obj, "name"); sha = field(obj, "sha256")
        if (name !~ /^[A-Za-z0-9][A-Za-z0-9._+-]*$/) exit 1
        if (length(sha) != 64 || sha !~ /^[0-9a-fA-F]+$/) exit 1
      }
      if (found != 1) exit 1
      print version, name, tolower(sha)
    }' "$tmp/manifest.json") || die "manifest 无效或没有 $arch 包"
  new_version=$(printf '%s' "$manifest_info" | cut -d' ' -f1)
  asset=$(printf '%s' "$manifest_info" | cut -d' ' -f2)
  expected_sha=$(printf '%s' "$manifest_info" | cut -d' ' -f3)
  case "$new_version" in *[!A-Za-z0-9._+-]*|'') die "版本号异常" ;; esac
  case "$asset" in */*|.*|'') die "包名异常" ;; esac

  old_version=$(current_version)
  if [ "$old_version" = "$new_version" ]; then
    log "已是最新版（$old_version）"
    return 0
  fi
  log "发现新版 $new_version（当前 $old_version）"
  [ "$check_only" -eq 0 ] || return 0

  log "下载 $asset..."
  curl -fL "$base/$asset" -o "$tmp/$asset" || die "下载发行包失败"
  actual_sha=$(sha256sum "$tmp/$asset" | awk '{print $1}')
  [ "$actual_sha" = "$expected_sha" ] || die "SHA256 校验失败，已中止（旧版未动）"

  new_dir="$INSTALL_ROOT/releases/$new_version"
  safe_release_path "$new_dir"
  [ ! -e "$new_dir" ] || rm -rf "$new_dir"
  mkdir -p "$new_dir"
  tar -xzf "$tmp/$asset" -C "$new_dir" || { rm -rf "$new_dir"; die "解压失败（旧版未动）"; }
  [ -f "$new_dir/app.js" ] || { rm -rf "$new_dir"; die "发行包不完整（旧版未动）"; }
  [ -f "$new_dir/VERSION" ] || printf '%s\n' "$new_version" > "$new_dir/VERSION"
  chown -R root:navigation "$new_dir" 2>/dev/null || chown -R root:root "$new_dir"
  chmod -R a+rX,go-w "$new_dir"

  backup_db
  ensure_managed

  old_target=""
  [ -L "$INSTALL_ROOT/current" ] && old_target=$(readlink "$INSTALL_ROOT/current")
  ln -sfn "$new_dir" "$INSTALL_ROOT/current"
  # 同步更新管理命令本身
  if [ -f "$new_dir/deploy/navigation/navigation.sh" ]; then
    mkdir -p "$INSTALL_ROOT/bin"
    install -m 755 "$new_dir/deploy/navigation/navigation.sh" "$INSTALL_ROOT/bin/navigation" || true
    ln -sfn "$INSTALL_ROOT/bin/navigation" /usr/local/bin/navigation 2>/dev/null || true
  fi

  if restart_service && health_check; then
    log "更新成功：$old_version -> $new_version"
    # 成功后删除旧版，省磁盘
    if [ -n "$old_target" ] && [ "$old_target" != "$new_dir" ]; then
      case "$old_target" in
        "$INSTALL_ROOT"/releases/*) rm -rf "$old_target"; log "已删除旧版 $old_version" ;;
      esac
    fi
  else
    printf '[navigation] 新版健康检查失败，回滚旧版...\n' >&2
    if [ -n "$old_target" ]; then
      ln -sfn "$old_target" "$INSTALL_ROOT/current"
      restart_service || true
    fi
    rm -rf "$new_dir"
    die "更新失败，已恢复旧版 $old_version（看 navigation logs）"
  fi
}

do_backup() {
  backup_db
  upload_dir=$(read_env_value UPLOAD_DIR "$DATA_DIR/database/uploads")
  if [ -d "$upload_dir" ]; then
    mkdir -p "$BACKUP_DIR"
    stamp=$(date '+%Y%m%d-%H%M%S')
    out="$BACKUP_DIR/uploads.$stamp.tar.gz"
    tar -czf "$out" -C "$upload_dir" . || die "uploads 打包失败"
    chmod 600 "$out"
    ls -1t "$BACKUP_DIR"/uploads.*.tar.gz 2>/dev/null | tail -n +4 | while IFS= read -r old; do rm -f "$old"; done
    log "uploads 已备份：$out"
  fi
}

ensure_cloudflared() {
  bin="$INSTALL_ROOT/bin/cloudflared"
  [ -x "$bin" ] && return 0
  case "$(uname -m)" in
    x86_64|amd64) cf_arch=amd64 ;;
    aarch64|arm64) cf_arch=arm64 ;;
    *) log "不支持的架构，无法下载 cloudflared"; return 1 ;;
  esac
  log "下载 cloudflared（仅隧道模式需要）..."
  mkdir -p "$INSTALL_ROOT/bin"
  curl -fL "https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-$cf_arch" -o "$bin.tmp" || return 1
  chmod 755 "$bin.tmp"; mv "$bin.tmp" "$bin"
}

ensure_tunnel() {
  # DOMAIN_MODE=tunnel 时确保隧道在跑：systemd 注册自启服务，否则 nohup 拉起
  [ "$(read_env_value DOMAIN_MODE none)" = "tunnel" ] || return 0
  token=$(read_env_value CF_TUNNEL_TOKEN "")
  [ -n "$token" ] || return 0
  ensure_cloudflared || { log "cloudflared 不可用，隧道未启动"; return 0; }
  bin="$INSTALL_ROOT/bin/cloudflared"
  if has_systemd; then
    if systemctl is-active --quiet navigation-tunnel 2>/dev/null; then
      systemctl enable navigation-tunnel >/dev/null 2>&1 || true
      return 0
    fi
    cat > /etc/systemd/system/navigation-tunnel.service <<UNIT
[Unit]
Description=Navigation Cloudflare Tunnel
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=navigation
EnvironmentFile=$ENV_FILE
ExecStart=$bin tunnel --no-autoupdate run --token \${CF_TUNNEL_TOKEN}
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
UNIT
    systemctl daemon-reload 2>/dev/null || true
    # 清掉旧 nohup 隧道避免重复
    pf="$INSTALL_ROOT/run/cloudflared.pid"
    if pid_alive "$pf"; then kill "$(cat "$pf")" 2>/dev/null || true; rm -f "$pf"; fi
    if systemctl enable --now navigation-tunnel >/dev/null 2>&1; then
      log "CF 隧道已启动（systemd 自启）"
    else
      log "CF 隧道启动失败，看 journalctl -u navigation-tunnel"
    fi
    return 0
  fi
  pf="$INSTALL_ROOT/run/cloudflared.pid"
  pid_alive "$pf" && return 0
  mkdir -p "$INSTALL_ROOT/logs" "$INSTALL_ROOT/run"
  nohup "$bin" tunnel --no-autoupdate run --token "$token" >> "$INSTALL_ROOT/logs/cloudflared.log" 2>&1 &
  printf '%s
' "$!" > "$pf"
  log "CF 隧道已启动"
}

do_tunnel() {
  action="${1:-}"
  case "$action" in
    on)
      token=$(read_env_value CF_TUNNEL_TOKEN "")
      [ -n "$token" ] || die "先在 $ENV_FILE 填 CF_TUNNEL_TOKEN"
      ensure_tunnel
      ;;
    off)
      if has_systemd; then
        systemctl disable --now navigation-tunnel >/dev/null 2>&1 || true
        rm -f /etc/systemd/system/navigation-tunnel.service
        systemctl daemon-reload 2>/dev/null || true
      fi
      pf="$INSTALL_ROOT/run/cloudflared.pid"
      if pid_alive "$pf"; then kill "$(cat "$pf")" 2>/dev/null || true; fi
      rm -f "$pf"
      if [ "${2:-}" = "--purge" ]; then rm -f "$INSTALL_ROOT/bin/cloudflared"; log "隧道已停，二进制已删除"; else log "隧道已停"; fi
      ;;
    *) die "用法：navigation tunnel on|off [--purge]" ;;
  esac
}

do_proxy() {
  action="${1:-}"
  case "$action" in
    on)
      domain=$(read_env_value DOMAIN "")
      [ -n "$domain" ] || die "先在 $ENV_FILE 填 DOMAIN"
      port=$(read_env_value PORT 3000)
      bin="$INSTALL_ROOT/bin/caddy"
      if [ ! -x "$bin" ]; then
        case "$(uname -m)" in
          x86_64|amd64) caddy_arch=amd64 ;;
          aarch64|arm64) caddy_arch=arm64 ;;
          *) die "不支持的架构" ;;
        esac
        log "下载 Caddy（仅直连 HTTPS 模式需要）..."
        tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT INT TERM
        curl -fL "https://caddyserver.com/api/download?os=linux&arch=$caddy_arch" -o "$tmp/caddy" || die "Caddy 下载失败"
        mkdir -p "$INSTALL_ROOT/bin"; install -m 755 "$tmp/caddy" "$bin"
      fi
      mkdir -p "$INSTALL_ROOT/config" "$INSTALL_ROOT/logs" "$INSTALL_ROOT/run"
      printf '%s {\n\treverse_proxy 127.0.0.1:%s\n}\n' "$domain" "$port" > "$INSTALL_ROOT/config/Caddyfile"
      if pid_alive "$INSTALL_ROOT/run/caddy.pid"; then kill "$(cat "$INSTALL_ROOT/run/caddy.pid")" 2>/dev/null || true; sleep 1; fi
      HOME="$INSTALL_ROOT" nohup "$bin" run --config "$INSTALL_ROOT/config/Caddyfile" --adapter caddyfile >> "$INSTALL_ROOT/logs/caddy.log" 2>&1 &
      printf '%s\n' "$!" > "$INSTALL_ROOT/run/caddy.pid"
      log "直连 HTTPS 反代已启动：https://$domain"
      ;;
    off)
      pf="$INSTALL_ROOT/run/caddy.pid"
      if pid_alive "$pf"; then kill "$(cat "$pf")" 2>/dev/null || true; fi
      rm -f "$pf"
      if [ "${2:-}" = "--purge" ]; then rm -f "$INSTALL_ROOT/bin/caddy"; log "反代已停，二进制已删除"; else log "反代已停"; fi
      ;;
    *) die "用法：navigation proxy on|off [--purge]" ;;
  esac
}

do_uninstall() {
  purge=0
  [ "${1:-}" = "--purge" ] && purge=1
  stop_service || true
  if has_systemd; then
    systemctl disable navigation >/dev/null 2>&1 || true
    rm -f /etc/systemd/system/navigation.service
    systemctl daemon-reload >/dev/null 2>&1 || true
  fi
  rm -f /usr/local/bin/navigation
  if command -v crontab >/dev/null 2>&1; then
    (crontab -l 2>/dev/null | grep -v 'navigation start' || true) | crontab - 2>/dev/null || true
  fi
  case "$INSTALL_ROOT" in /*/navigation|/opt/*) ;; *) die "路径异常：$INSTALL_ROOT" ;; esac
  if [ "$purge" -eq 1 ]; then
    rm -rf "$INSTALL_ROOT"
    log "已卸载，全部文件已删除"
  else
    rm -rf "$INSTALL_ROOT/releases" "$INSTALL_ROOT/current" "$INSTALL_ROOT/bin" "$INSTALL_ROOT/run" "$INSTALL_ROOT/logs"
    log "已卸载程序，数据保留在 $INSTALL_ROOT/database，配置保留在 $INSTALL_ROOT/config"
  fi
}

cmd="${1:-}"
[ -n "$cmd" ] || die "用法：navigation {start|stop|restart|status|logs|update|backup|tunnel|proxy|uninstall|version}"
shift
case "$cmd" in
  _daemon) daemon_loop ;;
  start) start_service && health_check && log "已启动且健康" || die "启动后健康检查失败，看 navigation logs" ;;
  stop) stop_service; log "已停止" ;;
  update) do_update "$@" ;;
  status)
    if has_systemd; then systemctl status navigation --no-pager;
    elif pid_alive "$INSTALL_ROOT/run/app.pid"; then log "运行中（守护模式，版本 $(current_version)）";
    else log "未运行"; exit 3; fi ;;
  logs)
    if has_systemd; then journalctl -u navigation -n 100 --no-pager;
    else tail -n 100 "$INSTALL_ROOT/logs/navigation.log" 2>/dev/null || log "暂无日志"; fi ;;
  restart) restart_service && health_check && log "已重启且健康" || die "重启后健康检查失败" ;;
  backup) do_backup ;;
  tunnel) do_tunnel "$@" ;;
  proxy) do_proxy "$@" ;;
  uninstall) do_uninstall "$@" ;;
  version) current_version; echo ;;
  *) die "未知命令：$cmd" ;;
esac
