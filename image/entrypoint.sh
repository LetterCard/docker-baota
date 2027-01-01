#!/bin/bash
# 对齐官方 bt.sh 的最小入口：兜底恢复 /www + 补权限 + 随机凭据 + 启服。
set -euo pipefail
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:~/bin

PANEL_DIR=/www/server/panel
PY="${PANEL_DIR}/pyenv/bin/python3"
MARKER="${PANEL_DIR}/data/.baota-init"

log() { echo "[baota] $*"; }

# 1) 首启从镜像 /www.tar.gz 恢复 /www（与官方 bt.sh 一致）
# --no-same-permissions：virtiofs 下 0700 目录会导致 root 解压中途失败
if ! ls "${PANEL_DIR}"/BT-P* >/dev/null 2>&1 && [ -f /www.tar.gz ]; then
    tar -xzf /www.tar.gz -C / --skip-old-files --no-same-permissions \
        || { echo "[baota] 解压 /www.tar.gz 失败；macOS 请先执行 make init 初始化 ./data/www" >&2; exit 1; }
    rm -f /www.tar.gz
fi

# 2) 宝塔把面板目录设为 0600/0700；macOS virtiofs 下 root 可能不是属主，补齐读/执行位
chmod -R a+rX "${PANEL_DIR}" 2>/dev/null || true
chmod 755 "${PANEL_DIR}/data" "${PANEL_DIR}/vhost" 2>/dev/null || true
chmod -R u+X /www/wwwroot /www/backup /www/server/data 2>/dev/null || true
chmod 600 "${PANEL_DIR}/default.pl" 2>/dev/null || true   # 面板口令文件，留在 a+rX 之后收紧
# Debian 12 无 /usr/bin/python，/etc/init.d/bt 会调用它
ln -sf "${PY}" /usr/bin/python

# 3) 首启随机凭据（仅首次；root 密码见下方 ROOT_PASSWORD）
if [ ! -e "${MARKER}" ]; then
    hex() { od -An -tx1 -N "$1" /dev/urandom | tr -d ' \n'; }
    pass="${PANEL_PASSWORD:-$(hex 6)}"
    safe="/${PANEL_SAFE_PATH:-$(hex 4)}"; safe="/${safe#/}"
    [[ "${safe}" =~ ^/[A-Za-z0-9_-]+$ ]] \
        || { log "PANEL_SAFE_PATH 不合法（仅字母数字/_/-），已改用随机入口"; safe="/$(hex 4)"; }
    port=8888

    echo "${port}" > "${PANEL_DIR}/data/port.pl"
    echo "${safe}" > "${PANEL_DIR}/data/admin_path.pl"
    ( cd "${PANEL_DIR}" && "${PY}" tools.py panel "${pass}" ) >/dev/null 2>&1 \
        || log "面板口令初始化失败，请启动后用 bt 5 重置"

    # 面板拒绝 admin/root 且要求用户名 ≥5 位，非法值保留镜像内置随机用户名
    user="${PANEL_USER:-baota}"
    if ! [[ "${user}" =~ ^[A-Za-z0-9_.-]{5,32}$ ]] || [ "${user}" = admin ] || [ "${user}" = root ]; then
        log "PANEL_USER=${user} 不合法（5-32 位字母数字且不能用 admin/root），保留现有用户名"
    else
        ( cd "${PANEL_DIR}" && "${PY}" -c "import tools;tools.set_panel_username('${user}')" ) >/dev/null 2>&1 || true
    fi
    user=$( cd "${PANEL_DIR}" && "${PY}" -c "import sys;sys.path.insert(0,'${PANEL_DIR}/class');import public;print(public.M('users').where('id=?',(1,)).getField('username'))" 2>/dev/null || true )
    [ -n "${user}" ] || user='未知（用 bt 14 查看）'

    printf '%s\n' "${pass}" > "${PANEL_DIR}/default.pl"
    chmod 600 "${PANEL_DIR}/default.pl"
    date '+%Y-%m-%d %H:%M:%S' > "${MARKER}"

    log "面板地址：http://<宿主机IP>:${port}${safe}  用户名：${user}  口令：${pass}"
    log "以上凭据只在首次启动时打印，请登录后立即修改"
fi

# 3.5) root 密码（每次启动生效；留空则保持镜像默认锁定，SSH 默认不映射）
if [ -n "${ROOT_PASSWORD:-}" ]; then
    echo "root:${ROOT_PASSWORD}" | chpasswd >/dev/null 2>&1 \
        || log "root 口令设置失败（请检查容器环境）"
fi

# 4) 启动已安装服务（对齐官方 bt.sh 的 /etc/init.d 启服逻辑）
for s in /etc/init.d/*; do
    [ -x "$s" ] || continue
    case "$(basename "$s")" in bt|mysqld|nginx|httpd|crond) continue ;; esac
    "$s" start >/dev/null 2>&1 || true
done
[ -x /etc/init.d/mysqld ] && /etc/init.d/mysqld start >/dev/null 2>&1 || true
[ -x /etc/init.d/nginx ] && /etc/init.d/nginx start >/dev/null 2>&1 || true
[ -x /etc/init.d/httpd ] && /etc/init.d/httpd start >/dev/null 2>&1 || true
/etc/init.d/bt start >/dev/null 2>&1 || true
exec /etc/init.d/bt log
