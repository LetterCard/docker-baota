# 宝塔 Linux 面板容器化（只做持久化）

对齐宝塔官方镜像 [btpanel/btpanel](https://cnb.cool/btpanel/btpanel) 的形态：**无 systemd、无 privileged、无 overlay、无 shim**，只做好一件事——用单目录 `- ./data/www:/www` 持久化，删除容器 / 换镜像 / 重装都不丢面板配置、站点、数据库、插件与已装组件。

## 快速开始

```bash
BAOTA_IMAGE=bugseeker/baota:12.0.0 make init        # 首次从镜像导出 /www 到 ./data/www（仅需一次）
docker compose up -d                               # 默认使用 bugseeker/baota:12.0.0
docker compose logs -f baota                       # 首次启动打印面板地址、账号与随机口令
```

本地构建后用 `BAOTA_IMAGE=baota:dev make init && BAOTA_IMAGE=baota:dev docker compose up -d`。数据目录：`./data/www`（对应容器 `/www`）。换盘改 `docker-compose.yml` 的 `./data/www` 为绝对路径即可；迁移直接打包整个 `data/www`。

> macOS / virtiofs 下宝塔会把 `/www/server/panel/data`、`vhost` 设为 `0600`（无执行位），容器内解压会失败；`make init` 在宿主机侧解压，文件属主为宿主用户，`entrypoint.sh` 首启再补齐执行位，无需手动处理。

## 三条线

| 线 | 安装脚本 | 标签 | 适合 |
|---|---|---|---|
| `12.0` | `installStable_12.sh` | `12.0.0` | 稳定生产 |
| `13.0` | `install_panel.sh` | `13.2.0` + `latest` | 最新正式版 |
| `pro` | Actions 变量 `vars.PRO_INSTALL_URL` | 固定 `:pro` | 专业版（不写版本号） |

12/13 的差异在 `.github/workflows/build.yml` 头部的线声明表；pro 不进声明表，通过 GitHub Actions 勾选 `pro` 输入构建，不回写 `VERSION`。

## 升级语义（与官方镜像一致）

- **换镜像只升级底座与运行脚本**；面板代码、配置、已装组件都在 `/www`，不会被覆盖。
- **面板升级走面板内「更新」**，与官方镜像一致。
- 换 `12.0` / `13.0` / `pro` 镜像不会丢数据，也不会自动改面板版本。

## 安全

- 首启随机生成面板口令、安全入口并覆盖构建期占位值，凭据只在首次启动日志打印一次。
- 默认只映射面板 `8888`、phpMyAdmin `888`、站点 `8880/8443`；SSH/MySQL/FTP 默认不开放。
- `ROOT_PASSWORD` 留空时 root 保持锁定；设置后每次启动按变量重设（不落 `/www`，因此重建容器仍生效）。SSH `22` 默认不映射，建议仅在调试时开放。
- 保留 `mem_limit` 与 Docker 日志轮转；健康检查用 `BT-P*` glob 与 `curl -sf`，不出现面板进程名字面量。

## 构建与发布

GitHub Actions「📦 发布：构建并发布镜像」提供可视化输入（`line` / `force_update` / `pro` / `base_image`），构建①本地加载 → **推送前冒烟**（首启、HTTP 就绪、删除容器重建后数据一致）→ 构建②按 digest 推送 → 合并标签。`pro` 需要仓库 Actions 变量 `PRO_INSTALL_URL`。

本地构建：`make build LINE=12_version IMAGE=baota:dev`（或 `13_version`）；再 `BAOTA_IMAGE=baota:dev make init && BAOTA_IMAGE=baota:dev docker compose up -d`，日志用 `make logs`。
