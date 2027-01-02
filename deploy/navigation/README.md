# navigation 预构建包部署教程

兼容 LXC 小鸡，但不是 LXC 专用：KVM、普通 VPS、Docker 容器终端都能用同一条安装指令。
GitHub Actions 预构建发行包发布到 Release，机器下载直接运行，不在本机构建。
Docker 镜像部署（GHCR / Render）是另一条路线，不受影响，见根 README。

## 四种部署方式

### 1. Docker 镜像部署
```bash
docker run -d --name nav-item -p 3000:3000 \
  -v $(pwd)/database:/app/database \
  -e ADMIN_USERNAME=admin -e ADMIN_PASSWORD='你的密码' \
  ghcr.io/kystor/navtest:latest
```
持久卷只挂 `/app/database` 一个（内含 `nav.db` 与 `uploads/`）。

### 2. LXC / KVM 部署（预构建包）
```bash
curl -fsSL https://github.com/kystor/navtest/releases/download/navigation-latest/install.sh | sudo sh
```
终端里运行会弹出交互菜单：选域名方式（不用域名 / CF 橙云代理 / 直连 HTTPS 自动下载 Caddy / CF 隧道自动下载 cloudflared）、
填域名与隧道 Token、自定义端口、管理员账号密码，汇总确认后安装。
也可以传参数跳过菜单：`PORT=3000 DOMAIN=nav.example.com DOMAIN_MODE=cloudflare` 放在 `sudo` 后、`sh` 前。
首次生成的管理员密码只在安装输出显示一次。

### 3. Docker 容器终端命令行部署
进容器终端（Debian/Ubuntu 镜像）跑同一条安装指令。没有 systemd 会自动用内置守护模式。
注意把 `/opt/navigation` 挂持久卷，否则容器重建数据丢失：
```bash
docker run -d --name navigation-box -p 3000:3000 -v navigation-data:/opt/navigation debian:12 sleep infinity
docker exec -it navigation-box sh -c 'apt-get update && apt-get install -y curl ca-certificates && curl -fsSL https://github.com/kystor/navtest/releases/download/navigation-latest/install.sh | sh'
```

### 4. 更新
```bash
sudo navigation update --check   # 查新版
sudo navigation update           # 更新：备份数据库→切换→健康检查，成功删旧版，失败回滚
sudo navigation update --version v1.2.3
```
也可以在后台管理页面「系统设置 → 版本升级」里检查并一键升级，不用进终端。
数据同步（GitHub 存储库 / R2）在安装菜单里可选配，也可在后台「系统设置 → 数据同步」里填改，保存后自动重启生效；密钥留空表示不改。

## 单文件夹布局
所有文件都在 `/opt/navigation` 一个目录：
```
releases/<版本>/  程序（更新成功后旧版自动删除）
current           当前版本软链接
database/         nav.db + uploads/（与 Docker 版 /app/database 内部结构一致，可整体互拷迁移）
config/           navigation.env 配置与密钥（600，更新不覆盖）
backups/          数据库备份（留最近 3 份）
logs/  run/  bin/ 日志、PID、管理命令
```

## 进程管理
有 systemd 注册 `navigation.service`；没有（部分容器）自动用内置守护（崩溃自动重启，
开机自启尝试 cron @reboot）。命令统一：
`navigation start|stop|restart|status|logs|backup|version|uninstall [--purge]`

## 域名
安装时 `DOMAIN=域名 DOMAIN_MODE=模式`，不填用 IP:端口：
- `cloudflare`（NAT/直连不通推荐）：CF 橙云代理指向映射端口，机器零新增进程。
- `direct`（公网直连）：DNS 指向本机并放行 80/443，脚本按需下载 Caddy 做自动 HTTPS。
- `tunnel`（CF 隧道）：需 `CF_TUNNEL_TOKEN`，只有选了才下载 cloudflared，不选零占用；
  之后 `navigation tunnel on|off [--purge]` 启停，`--purge` 删二进制释放磁盘。

## 说明
- 内存约 90MB，190MB 内存机器可跑；磁盘是瓶颈，安装需剩余 ≥180MB，更新需 ≥100MB，不足中止。
- 发行包为 Debian/Ubuntu glibc（x64/arm64），Alpine musl 暂不支持；Node 20 缺失时自动安装。
- 下载 GitHub 不通时可设 `https_proxy` 或 `NAVIGATION_BASE_URL` 镜像地址再装/更新。
- R2 / Git 同步默认关，在 `config/navigation.env` 填好后 `navigation restart`。
