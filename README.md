# DevOps 全内网环境自动化部署 (IaC)

## 架构设计理念

采用 **Ansible + Docker** 的 IaC 方案，实现全内网环境的 DevOps 工具链自动化部署。

### 组件清单

| 组件            | 容器名               | 端口          | 数据目录            | 用途             |
| --------------- | -------------------- | ------------- | ------------------- | ---------------- |
| GitLab          | `gitlab`           | 80, 443, 2222 | `/data/gitlab`    | 代码仓库 & CI    |
| SonarQube       | `devops-sonarqube` | 9000          | `/data/sonarqube` | 代码质量分析     |
| Jenkins         | `devops-jenkins`   | 8080, 50000   | `/data/jenkins`   | CI/CD 流水线     |
| Docker Registry | `devops-registry`  | 5000          | `/data/registry`  | 私有镜像仓库     |
| PostgreSQL      | `devops-postgres`  | 5432          | `/data/postgres`  | SonarQube 数据库 |

### 部署架构 — 双层编排

```
Layer 1: 系统基础层 (hosts: all)
├── 操作系统兼容性检查
├── Ansible 版本检查
├── 安装系统基础包 (curl/wget/git/...)
├── 创建数据根目录 /data
└── 配置 logrotate 容器日志清理

Layer 2: 服务专属层 (按机组独立部署)
├── 各服务部署前检查本节点资源是否满足需求
├── 创建本服务专属数据目录
├── 设置本服务所需的 sysctl 参数
├── 拉取镜像 → 启动容器
└── 健康检查验证
```

**核心原则：** 每个服务角色在部署前，先检查所在节点资源是否满足该服务的需求（差异化检查），而不是对所有节点一刀切。

### 差异化资源检查

| 服务            | CPU  | 内存   | 磁盘   |
| --------------- | ---- | ------ | ------ |
| GitLab          | 4核  | 8GB    | 100GB  |
| SonarQube       | 2核  | 4GB    | 20GB   |
| Jenkins         | 2核  | 4GB    | 50GB   |
| PostgreSQL      | 1核  | 2GB    | 20GB   |
| Docker Registry | 1核  | 1GB    | 50GB   |

### 部署流程

```
阶段 1/7: 系统基础层 → OS/Ansible 检查 + 系统包安装
阶段 2/7: Docker       → 安装 Docker 引擎 + 创建网络
阶段 3/7: PostgreSQL   → 部署数据库容器
阶段 4/7: GitLab       → 部署代码仓库容器
阶段 5/7: Registry     → 部署私有镜像仓库 + Docker 信任配置
阶段 6/7: SonarQube    → 部署代码质量平台
阶段 7/7: Jenkins      → 部署 CI/CD 平台
```

### 单机 vs 多机部署

**单机部署（默认）：** 所有服务部署在同一台机器上，修改 `inventory.yml` 中各组的主机即可。

**多机部署：** 各组可指向不同机器，实现服务分离部署。修改 `inventory.yml`：

```yaml
gitlab_group:
  hosts:
    gitlab-node:          # ← 改为 GitLab 专属服务器 IP
      ansible_host: 10.0.1.10
      ansible_connection: ssh
```

多机部署注意事项：
1. 如果 SonarQube 与 PostgreSQL 不在同一节点，需在 `group_vars/all.yml` 中设置 `postgres_host` 为 Postgres 节点的 IP 地址
2. 各节点需要配置 SSH 免密登录

### IaC 文件结构

```
ops_deploy/
├── ansible.cfg              # Ansible 配置
├── inventory.yml             # 主机清单（支持单机/多机）
├── site.yml                  # 主入口 playbook（双层编排）
├── Makefile                  # 常用命令入口
├── group_vars/
│   └── all.yml               # 全局配置（唯一配置源，含密码）
└── roles/
    ├── common/               # Layer 1: 系统基础（OS检查 + 系统包）
    │   └── tasks/main.yml
    ├── docker/               # Layer 1: Docker 引擎安装
    │   ├── tasks/main.yml
    │   └── handlers/main.yml
    ├── gitlab/               # Layer 2: GitLab（资源检查 + 部署 + 健康检查）
    │   └── tasks/main.yml
    ├── postgres/             # Layer 2: PostgreSQL（资源检查 + 部署 + 健康检查）
    │   └── tasks/main.yml
    ├── sonarqube/            # Layer 2: SonarQube（资源检查 + sysctl + 部署 + 健康检查）
    │   └── tasks/main.yml
    ├── jenkins/              # Layer 2: Jenkins（资源检查 + JCasC + 部署 + 健康检查）
    │   ├── tasks/main.yml
    │   └── templates/
    └── registry/             # Layer 2: Registry（资源检查 + 部署 + 信任配置 + 健康检查）
        └── tasks/main.yml
```

## 配置方式

所有配置集中在 `group_vars/all.yml` 中：

```yaml
# 修改密码直接在 all.yml 中对应字段修改
gitlab:
  root_password: "你的密码"
postgres:
  password: "你的密码"
sonarqube:
  admin_password: "你的密码"
jenkins:
  admin_password: "你的密码"
registry:
  http_secret: "随机字符串"
  auth_password: "你的密码"
```

> ⚠️ **安全提示**: `group_vars/all.yml` 包含密码，请确保该文件不被公开访问。
> 建议部署后限制文件权限: `chmod 600 group_vars/all.yml`

## 快速开始

```bash
# 1. 编辑配置
vi group_vars/all.yml   # 修改所有密码

# 2. 语法检查
make lint

# 3. 一键部署
make deploy

# 4. 分步部署（按需）
make deploy-postgres   # 只部署 PostgreSQL
make deploy-gitlab     # 只部署 GitLab
```

## 常用命令

| 命令            | 用途                                            |
| --------------- | ----------------------------------------------- |
| `make deploy` | 一键部署全部服务                                |
| `make lint`   | Ansible Playbook 语法检查                       |
| `make test`   | Dry-Run 测试                                    |
| `make deploy-docker` | 只部署 Docker 引擎                        |
| `make deploy-gitlab` | 只部署 GitLab                              |

## 版本信息

各组件镜像版本定义在 `group_vars/all.yml` 各组件配置段的 `image` 字段中。
