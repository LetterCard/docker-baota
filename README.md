# 宝塔 Linux 面板容器化（只做持久化）

对齐宝塔官方镜像 [btpanel/btpanel](https://cnb.cool/btpanel/btpanel) 的形态：**无 systemd、无 privileged、无 overlay、无 shim**，只做好一件事——用单目录 `- ./data/www:/www` 持久化，删除容器 / 换镜像 / 重装都不丢面板配置、站点、数据库、插件与已装组件。

## 部署教程

### 1. 准备
- 已安装 Docker + Docker Compose；默认数据目录 `./data/www`（对应容器 `/www`），换盘改 `docker-compose.yml` 的挂载路径为绝对路径。
- 默认端口：面板 `8888`、phpMyAdmin `888`、站点 `8880/8443`（飞牛占用 80/443）；SSH/MySQL/FTP 默认不开放。

### 2. 首次部署（Linux / 飞牛 SSH）

```bash
BAOTA_IMAGE=bugseeker/baota:12.0.0 make init   # 仅首次：从镜像导出 /www 到 ./data/www
docker compose up -d
docker compose logs -f baota                    # 首启打印面板地址、账号与随机口令
```

飞牛 Docker UI：新建项目 → 粘贴 `docker-compose.yml` → 环境变量设 `BAOTA_IMAGE=bugseeker/baota:12.0.0` → 首次先执行一次 `make init`（或手动从镜像 `/www.tar.gz` 解压到项目 `data/www`）→ 启动。

> macOS / virtiofs 下宝塔把 `panel/data`、`vhost` 设为 `0600`（无执行位），容器内解压会失败；`make init` 在宿主机侧解压，首启 `entrypoint.sh` 再补执行位。

### 3. 切换 12.0 / 13.2

`./data/www` 已初始化后，只需改 `BAOTA_IMAGE` 并重建容器，**不要重复 `make init`**：

```bash
BAOTA_IMAGE=bugseeker/baota:13.2.0 docker compose up -d
BAOTA_IMAGE=bugseeker/baota:12.0.0 docker compose up -d
```

飞牛 UI：改项目环境变量 `BAOTA_IMAGE` 后重新构建/启动。

### 4. 备份与迁移

停容器后打包 `data/www`；迁移到新机器解压到同路径再 `docker compose up -d`。面板配置、SQLite、站点、数据库、插件、已装组件都在该目录。

本地构建后运行：`make build LINE=12_version IMAGE=baota:dev`（或 `13_version`），再 `BAOTA_IMAGE=baota:dev make init && BAOTA_IMAGE=baota:dev docker compose up -d`。

## 发布线

| 线 | 安装脚本 | 标签 | 适合 |
|---|---|---|---|
| `12.0` | `installStable_12.sh` | `12.0.0` | 稳定生产 |
| `13.0` | `install_panel.sh` | `13.2.0` + `latest` | 最新正式版 |

12/13 的差异在 `.github/workflows/build.yml` 头部的线声明表。

## 升级语义（与官方镜像一致）

- **换镜像只升级底座与运行脚本**；面板代码、配置、已装组件都在 `/www`，不会被覆盖。
- **面板升级走面板内「更新」**，与官方镜像一致。
- 换 `12.0` / `13.0` 镜像不会丢数据，也不会自动改面板版本。

## 安全

- 首启随机生成面板口令、安全入口并覆盖构建期占位值，凭据只在首次启动日志打印一次；用户名/口令/入口可在 `docker-compose.yml` 里用 `PANEL_USER`（≥5 位且不能是 `admin`/`root`）、`PANEL_PASSWORD`、`PANEL_SAFE_PATH` 指定，仅首启生效。
- 默认只映射面板 `8888`、phpMyAdmin `888`、站点 `8880/8443`；SSH/MySQL/FTP 默认不开放。
- `ROOT_PASSWORD` 留空时 root 保持锁定；设置后每次启动按变量重设（不落 `/www`，因此重建容器仍生效）。SSH `22` 默认不映射，建议仅在调试时开放。
- 保留 `mem_limit` 与 Docker 日志轮转；健康检查用 `BT-P*` glob + 浏览器 UA 请求 `http://127.0.0.1:<端口><入口>`，只认 `200/302`（面板 WAF 会拒绝 `curl` 默认 UA），不出现面板进程名字面量。

## 构建与发布

GitHub Actions「📦 发布：构建并发布镜像」提供可视化输入，构建①本地加载 → **推送前冒烟**（首启、HTTP 就绪、删除容器重建后数据一致）→ 构建②按 digest 推送 → 合并标签。

本地构建与首次运行见上方「部署教程」，日志用 `make logs`。
