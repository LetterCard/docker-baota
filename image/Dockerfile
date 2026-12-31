# 单 Dockerfile：12.0 / 13.0 / pro 共用；差异全部由 build-arg 传入。
# 对齐官方 btpanel/btpanel：无 systemd、无 privileged，/www.tar.gz 由 make init 在宿主机导出到 ./data/www。
ARG BASE_IMAGE=debian:12
FROM ${BASE_IMAGE}

ARG INSTALL_URL=https://download.bt.cn/install/install_panel.sh
ARG IMAGE_VERSION=dev
ARG LINE=dev
ARG IMAGE_SOURCE=https://github.com/
ARG IMAGE_DESCRIPTION="宝塔 Linux 面板容器化（单 /www 持久化）"

LABEL org.opencontainers.image.title="Baota Panel" \
    org.opencontainers.image.description="${IMAGE_DESCRIPTION}" \
    org.opencontainers.image.source="${IMAGE_SOURCE}" \
    org.opencontainers.image.version="${IMAGE_VERSION}" \
    org.opencontainers.image.licenses="MIT" \
    org.opencontainers.image.ref.name="baota-${LINE}"

ENV DEBIAN_FRONTEND=noninteractive \
    TZ=Asia/Shanghai \
    LANG=en_US.UTF-8 \
    LC_ALL=en_US.UTF-8

RUN apt-get update && apt-get install -y --no-install-recommends \
        ca-certificates curl wget locales tzdata \
        procps psmisc lsof net-tools iproute2 iputils-ping dnsutils \
        tar gzip unzip rsync cron rsyslog openssh-server sudo dbus \
    && sed -i 's/^# *en_US.UTF-8/en_US.UTF-8/' /etc/locale.gen && locale-gen \
    && apt-get clean && rm -rf /var/lib/apt/lists/*

RUN wget -O /install.sh "${INSTALL_URL}" \
    && PANEL_CLOUD_URL=$(printf '%s' "${INSTALL_URL}" | awk -F/ '{print $1"//"$3}') \
    && sed -i "s|http://www.example.com|${PANEL_CLOUD_URL}|g" /install.sh \
    && bash /install.sh -y --ssl-disable \
    && rm -f /install.sh \
    && { bt 2 >/dev/null 2>&1 || true; sleep 3; } \
    && { tar -czf /www.tar.gz -C / www || [ "$?" -eq 1 ]; } \
    && tar -tzf /www.tar.gz >/dev/null 2>&1 \
    && rm -rf /www

COPY image/entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

EXPOSE 8888 888 80 443
VOLUME ["/www"]
ENTRYPOINT ["/bin/bash", "/entrypoint.sh"]
