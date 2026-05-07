# ==================================================================
# Makefile — DevOps Stack IaC 管理
# 用法: make <target>
# 所有配置均在 group_vars/all.yml 中，直接修改即可
#
# 🚀 多机支持说明:
#   Makefile 中的管理命令已改为通过 Ansible 代理执行，
#   自动适配 inventory.yml 中的主机分组配置。
#   - 单机部署（默认 ansible_connection: local）: 行为不变
#   - 多机部署: 自动通过 SSH 操作对应分组上的节点
#
# 🗺️ Inventory 分组与服务对照:
#   gitlab_group    → GitLab        (容器: gitlab)
#   postgres_group  → PostgreSQL    (容器: devops-postgres)
#   sonarqube_group → SonarQube     (容器: devops-sonarqube)
#   jenkins_group   → Jenkins       (容器: devops-jenkins)
#   registry_group  → Registry      (容器: devops-registry)
# ==================================================================

.PHONY: help lint test deploy deploy-%

PLAYBOOK  := site.yml
INVENTORY := inventory.yml

# ==================================================================
# 📋 帮助
# ==================================================================

help: ## 显示帮助信息
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | sort | \
		awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-20s\033[0m %s\n", $$1, $$2}'

# ==================================================================
# 📋 检查/测试
# ==================================================================

lint: ## 语法检查
	@ansible-playbook $(PLAYBOOK) --syntax-check -i $(INVENTORY)

test: lint ## Dry-Run 测试
	@ansible-playbook $(PLAYBOOK) --check --diff -i $(INVENTORY)

# ==================================================================
# 🚀 部署
# ==================================================================

deploy: ## 一键部署全部服务
	@ansible-playbook $(PLAYBOOK) -i $(INVENTORY)

deploy-%: ## 按标签部署 (e.g., make deploy-docker, make deploy-gitlab)
	@ansible-playbook $(PLAYBOOK) -i $(INVENTORY) --tags $*
