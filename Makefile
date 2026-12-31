LINE ?= 12_version
IMAGE ?= $(or $(BAOTA_IMAGE),baota:dev)
SHELL := /bin/bash
LINE_ROW := $(shell awk -v q="$(LINE)" '/^\#  [0-9]+_version /{sub(/^\#  /,""); if ($$1==q || $$2==q) {print; exit}}' .github/workflows/build.yml)
LINE_URL := $(word 4,$(LINE_ROW))
LINE_BASE_IMAGE := $(word 7,$(LINE_ROW))
LINE_VER := $(shell v=$(word 3,$(LINE_ROW)); [ -n "$$v" ] && tr -d '[:space:]' < "$$v")
.PHONY: help init build up down logs ps exec

help: ## 显示帮助
	@echo 'baota-docker：make <目标> [LINE=12_version|13_version] [IMAGE=标签]'
	@awk 'BEGIN {FS = ":.*?## "} /^[a-zA-Z_-]+:.*?## / {printf "  %-8s %s\n", $$1, $$2}' $(MAKEFILE_LIST)

init: ## 首次初始化 ./data/www（从镜像导出 /www，仅需一次）
	@mkdir -p data/www
	@docker create --name baota-init-tmp "$(IMAGE)" >/dev/null
	@docker cp baota-init-tmp:/www.tar.gz .tmp-www.tar.gz
	@docker rm -f baota-init-tmp >/dev/null
	@tar -xzf .tmp-www.tar.gz -C data/www --strip-components=1
	@rm -f .tmp-www.tar.gz
	@echo '已初始化 data/www，现在可执行 make up'

build: ## 构建镜像
	@[ -n "$(LINE_ROW)" ] || { echo "未知线：$(LINE)"; exit 1; }
	docker build -f image/Dockerfile \
		--build-arg "BASE_IMAGE=$(LINE_BASE_IMAGE)" \
		--build-arg "INSTALL_URL=$(LINE_URL)" \
		--build-arg "LINE=$(LINE)" \
		--build-arg "IMAGE_VERSION=$(LINE_VER)" \
		-t "$(IMAGE)" .

up: ## 启动
	docker compose up -d
down: ## 停止并移除容器
	docker compose down
logs: ## 跟踪日志（首启凭据在这里）
	docker compose logs -f baota
ps: ## 查看状态
	docker compose ps
exec: ## 进入容器（make exec CMD="bt default"）
	docker compose exec baota $(or $(CMD),bash)
