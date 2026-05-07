# 部署行为对系统的影响清单

> **用途**：本文档列出了 `ansible-playbook site.yml` 执行后对目标系统产生的**全部影响**，包括文件变更、网络变化、安全影响等。
> **修改剧本时请参考此文档**，确保了解每一次变更对系统的影响范围。

---

## 目录

- [1. 系统软件包安装（APT）](#1-系统软件包安装apt)
- [2. Python 包安装（pip）](#2-python-包安装pip)
- [3. 系统文件创建/修改](#3-系统文件创建修改)
- [4. 数据目录创建](#4-数据目录创建)
- [5. 系统内核参数修改（sysctl）](#5-系统内核参数修改sysctl)
- [6. Docker 变更](#6-docker-变更)
- [7. 占用的端口](#7-占用的端口)
- [8. 特殊文件映射（Docker Volume 挂载）](#8-特殊文件映射docker-volume-挂载)
- [9. 安全影响](#9-安全影响)
- [10. 服务重启影响](#10-服务重启影响)
- [11. 配置文件写入（模板生成）](#11-配置文件写入模板生成)
- [12. 网络影响](#12-网络影响)
- [13. 生命周期与清理](#13-生命周期与清理)
- [14. 影响总览表](#14-影响总览表)

---

## 1. 系统软件包安装（APT）

> 来源角色：`common` + `docker`

### 基础工具包（common 角色）

| 包名 | 安装条件 | 说明 |
|------|---------|------|
| `curl` | 未安装时 | HTTP 请求工具 |
| `wget` | 未安装时 | 文件下载工具 |
| `git` | 未安装时 | 版本控制 |
| `vim` | 未安装时 | 文本编辑器 |
| `jq` | 未安装时 | JSON 命令行处理 |
| `ca-certificates` | 未安装时 | CA 证书 |
| `gnupg` | 未安装时 | GPG 密钥管理 |
| `lsb-release` | 未安装时 | 发行版信息查询 |
| `net-tools` | 未安装时 | 网络工具（ifconfig 等） |
| `logrotate` | 未安装时 | 日志轮转工具 |
| `python3-pip` | 未安装时 | Python 包管理器 |
| `python3-venv` | 未安装时 | Python 虚拟环境 |

### Docker 相关包（docker 角色）

| 包名 | 安装条件 | 说明 |
|------|---------|------|
| `apt-transport-https` | 未安装时 | 允许 APT 使用 HTTPS 源 |
| `docker-ce` | 未安装或版本 < 24.0 | Docker 引擎 |
| `docker-ce-cli` | 同上 | Docker 命令行工具 |
| `containerd.io` | 同上 | 容器运行时 |
| `docker-buildx-plugin` | 同上 | 多架构构建插件 |
| `docker-compose-plugin` | 同上 | Docker Compose v2 |

### 卸载的旧包（docker 角色）

以下包在安装 Docker CE 前**无条件卸载**：

- `docker` (旧版)
- `docker-engine`
- `docker.io`
- `containerd`
- `runc`

---

## 2. Python 包安装（pip）

> 来源角色：`docker`

| 包名 | 版本要求 | 说明 |
|------|---------|------|
| `docker` | `>=7.0.0` | Ansible Docker 模块依赖 |
| `PyYAML` | `>=5.4` | YAML 解析 |

---

## 3. 系统文件创建/修改

| # | 文件路径 | 角色 | 操作 | 内容 | 备注 |
|---|---------|------|------|------|------|
| 1 | `/etc/docker/daemon.json` | docker | **创建**（首次） | 日志驱动 json-file，max-size=10m，max-file=3 | registry 角色会**覆写此文件**添加 insecure-registries |
| 2 | `/etc/docker/daemon.json` | registry | **覆写** | 合并原有配置 + insecure-registries + 日志配置 | ⚠️ 会触发 Docker 重启 |
| 3 | `/etc/logrotate.d/docker-containers` | common | **创建** | 容器日志轮转规则，保留 `{{ logrotate_days }}` 天（默认30天） | 清理 `/var/lib/docker/containers/*/*.log` |
| 4 | `/etc/apt/keyrings/docker.asc` | docker | **创建** | Docker 官方 GPG 公钥 | 权限 0644 |
| 5 | `/etc/apt/sources.list.d/`（新增 docker 源） | docker | **创建** | Docker CE APT 仓库源 | 使用 signed-by 方式 |
| 6 | `/tmp/ansible_cache/` | common | **创建目录** | Ansible fact 缓存 | 权限 0755 |

---

## 4. 数据目录创建

> 所有目录创建在 `{{ data_root }}`（默认 `/data`）下，权限均为 `0755`。

### common 角色

| 路径 | 说明 |
|------|------|
| `{{ data_root }}` (默认 `/data`) | 数据根目录 |

### gitlab 角色

| 路径 | 说明 |
|------|------|
| `{{ data_root }}/gitlab/config` | GitLab 配置（含 gitlab.rb） |
| `{{ data_root }}/gitlab/logs` | GitLab 日志 |
| `{{ data_root }}/gitlab/data` | GitLab 数据（仓库、数据库等） |

### postgres 角色

| 路径 | 说明 |
|------|------|
| `{{ data_root }}/postgres` | PostgreSQL 数据文件 |

### sonarqube 角色

| 路径 | 说明 |
|------|------|
| `{{ data_root }}/sonarqube` | SonarQube 根目录 |
| `{{ data_root }}/sonarqube/extensions` | SonarQube 插件 |

### jenkins 角色

| 路径 | 说明 |
|------|------|
| `{{ data_root }}/jenkins` | Jenkins 家目录（作业、配置等） |
| `{{ data_root }}/jenkins/casc_configs` | JCasC 配置目录 |
| `{{ data_root }}/jenkins/init.groovy.d` | 初始化 Groovy 脚本目录 |

### registry 角色

| 路径 | 说明 |
|------|------|
| `{{ data_root }}/registry` | Registry 根目录 |
| `{{ data_root }}/registry/auth` | 认证文件（htpasswd） |
| `{{ data_root }}/registry/data` | 镜像存储 |

---

## 5. 系统内核参数修改（sysctl）

> 来源角色：`sonarqube`
>
> **影响范围**：所有 sysctl 参数修改后立即生效（`reload: yes`），并持久化到 `/etc/sysctl.conf`。

| 参数 | 默认值 | 修改值 | 用途 | 影响 |
|------|--------|--------|------|------|
| `vm.max_map_count` | 65530 | **262144** | Elasticsearch 内存映射区域上限 | SonarQube 搜索引擎必需 |
| `net.core.somaxconn` | 128 (常见) | **1024** | socket 监听队列上限 | 高并发连接场景 |
| `fs.file-max` | 取决于内存 | **65536** | 系统级文件描述符上限 | 防止打开文件数不足 |

> **注意**：这些修改在删除 SonarQube 后**不会自动恢复**，需手动重置。

---

## 6. Docker 变更

### 6.1 服务变更

| 操作 | 角色 | 说明 |
|------|------|------|
| 启用 `docker.service` 开机自启 | docker | `systemctl enable docker` |
| 确保 `docker.service` 运行中 | docker | `systemctl start docker` 或 restart |
| 重启 Docker 守护进程 | docker + registry | 见第 10 节 |

### 6.2 网络创建

| 操作 | 值 | 说明 |
|------|-----|------|
| 创建 Docker 网络 | `devops_network` | bridge 驱动 |
| 子网 | `172.20.0.0/16` | 所有容器加入此网络实现互联 |

### 6.3 启动的 Docker 容器

| # | 容器名 | 镜像 | 角色 | 重启策略 | 优先级 |
|---|--------|------|------|---------|--------|
| 1 | `gitlab` | `gitlab/gitlab-ce:17.3.0-ce.0` | gitlab | always | 阶段 4 |
| 2 | `devops-postgres` | `postgres:15-alpine` | postgres | always | 阶段 3 |
| 3 | `devops-sonarqube` | `sonarqube:10.6.0-community` | sonarqube | always | 阶段 6 |
| 4 | `devops-jenkins` | `jenkins/jenkins:2.479.1-lts-jdk17` | jenkins | always | 阶段 7 |
| 5 | `devops-registry` | `registry:2.8` | registry | always | 阶段 5 |

### 6.4 临时容器

| 镜像 | 角色 | 用途 | 生命周期 |
|------|------|------|---------|
| `httpd:alpine` | registry | 运行 `htpasswd` 命令生成认证文件 | 运行即销毁（`--rm`） |

---

## 7. 占用的端口

> 以下端口在宿主机上监听，与部署的容器一一对应。

| 端口 | 服务 | 容器名称 | 协议 | 说明 |
|------|------|---------|------|------|
| **80** | GitLab HTTP | `gitlab` | TCP | 网页访问 |
| **443** | GitLab HTTPS | `gitlab` | TCP | 加密访问 |
| **2222** | GitLab SSH | `gitlab` | TCP | Git over SSH |
| **5432** | PostgreSQL | `devops-postgres` | TCP | 数据库连接 |
| **9000** | SonarQube | `devops-sonarqube` | TCP | Web 界面 |
| **8080** | Jenkins Web | `devops-jenkins` | TCP | Web 界面 |
| **50000** | Jenkins Agent | `devops-jenkins` | TCP | Agent 连接 |
| **5000** | Docker Registry | `devops-registry` | TCP | 镜像推拉 |

> 端口被占用时会**部署失败**，需手动处理后再部署。

---

## 8. 特殊文件映射（Docker Volume 挂载）

### Jenkins — Docker-in-Docker 映射

| 宿主机路径 | 容器内路径 | 模式 | 说明 | 安全影响 |
|-----------|-----------|------|------|---------|
| `/var/run/docker.sock` | `/var/run/docker.sock` | 读写 | Jenkins 通过 Unix socket 直接调用宿主机 Docker 守护进程 | ⚠️ 容器获得宿主机 Docker 控制权 |
| `/usr/bin/docker` | `/usr/bin/docker` | **只读** | 宿主机 Docker CLI 挂入容器供 pipeline 使用 | — |
| Jenkins 容器加入 docker 组 | — | — | 容器进程 GID 匹配宿主机 docker 组的 GID | 必要的权限配置 |

### 各容器数据卷映射

| 容器 | 宿主机目录 | 容器内目录 | 数据类型 |
|------|-----------|-----------|---------|
| `gitlab` | `{{ data_root }}/gitlab/config` | `/etc/gitlab` | 配置文件（gitlab.rb） |
| `gitlab` | `{{ data_root }}/gitlab/logs` | `/var/log/gitlab` | 日志 |
| `gitlab` | `{{ data_root }}/gitlab/data` | `/var/opt/gitlab` | 仓库数据、DB |
| `devops-postgres` | `{{ data_root }}/postgres` | `/var/lib/postgresql/data` | 数据库文件 |
| `devops-sonarqube` | `{{ data_root }}/sonarqube/data` | `/opt/sonarqube/data` | 配置 |
| `devops-sonarqube` | `{{ data_root }}/sonarqube/extensions` | `/opt/sonarqube/extensions` | 插件 |
| `devops-sonarqube` | `{{ data_root }}/sonarqube/logs` | `/opt/sonarqube/logs` | 日志 |
| `devops-jenkins` | `{{ data_root }}/jenkins` | `/var/jenkins_home` | 所有 Jenkins 数据 |
| `devops-registry` | `{{ data_root }}/registry/data` | `/data` | 镜像存储 |
| `devops-registry` | `{{ data_root }}/registry/auth` | `/auth` | 认证 htpasswd 文件 |

---

## 9. 安全影响

| # | 影响点 | 角色 | 说明 | 风险等级 | 缓解措施 |
|---|--------|------|------|---------|---------|
| 1 | Docker socket 暴露给 Jenkins | jenkins | Jenkins 容器内的 pipeline 可任意操控宿主机 Docker 守护进程 | 🔴 **高** | 仅限可信 pipeline；或改用 Docker-in-Docker 架构 |
| 2 | 密码明文存储在 `group_vars/all.yml` | all | 所有密码（GitLab/PostgreSQL/SonarQube/Jenkins/Registry）以明文形式存在于配置文件中 | 🟡 **中** | 部署后 `chmod 600 group_vars/all.yml`；考虑 Ansible Vault |
| 3 | 密码通过环境变量传入容器 | all | `docker inspect` 或 `docker exec` 可看到初始密码 | 🟢 **低** | 容器启动后建议手动修改密码 |
| 4 | Registry insecure-registries | registry | Docker 配置跳过 TLS 验证，允许 HTTP 协议通信 | 🟡 **中** | 仅在受控内网使用；外网环境需配置 TLS 证书 |
| 5 | Registry HTTP Secret 明文 | registry | `REGISTRY_HTTP_SECRET` 用于签发认证 Token | 🟡 **中** | 需确保 all.yml 文件访问受限 |
| 6 | SonarQube 禁用 ES 启动检查 | sonarqube | `SONAR_ES_BOOTSTRAP_CHECKS_DISABLE: "true"` 关闭了 Elasticsearch 的启动安全检查 | 🟡 **中** | 内网环境可接受；生产环境建议开启 |
| 7 | 日志含敏感信息 | all | 容器日志和 logrotate 清理前可能包含密码、Token 等 | 🟢 **低** | 日志默认 30 天后清理 |
| 8 | Jenkins 关闭 Setup Wizard | jenkins | `-Djenkins.install.runSetupWizard=false` | 🟢 **低** | 通过 JCasC 取代，功能等价 |
| 9 | 容器 `restart_policy: always` | all | 宿主机重启后所有容器自动启动 | ✅ **安全** | 无需人工介入 |
| 10 | GitLab 禁用 Prometheus 监控 | gitlab | `prometheus_monitoring['enable'] = false` | ✅ **可控** | 节省资源，不影响核心功能 |

---

## 10. 服务重启影响

| 触发条件 | 角色 | 影响范围 | 影响说明 |
|---------|------|---------|---------|
| Docker CE 首次安装 | docker | 系统 | Docker 服务启动 |
| `daemon.json` 被 docker 角色写入且配置变更 | docker | **本节点所有容器** | Docker 守护进程重启，所有运行容器中断 |
| `daemon.json` 被 registry 角色覆写（添加 insecure-registries） | registry | **本节点所有容器** | ⚠️ 所有容器短暂中断，依赖 `restart_policy: always` 自动恢复 |
| sysctl 参数设置 | sonarqube | 系统内核 | 立即生效，无需重启 |

> **⚠️ 关键风险**：registry 角色在阶段 5 执行。如果单机部署，此时 GitLab（阶段 4）和 PostgreSQL（阶段 3）等容器已在运行。Docker 重启会导致它们全部中断数秒至数十秒。

---

## 11. 配置文件写入（模板生成）

> 由 Ansible 模板引擎渲染，写入到宿主机或挂载卷路径。

| 目标文件 | 来源模板 | 角色 | 说明 |
|---------|---------|------|------|
| `{{ jenkins.volume }}/casc_configs/jenkins-casc.yml` | `jenkins-casc.yml.j2` | jenkins | Jenkins 配置即代码：管理员账号、Git/Docker 工具配置、SonarQube 连接、Registry 凭据 |
| `{{ jenkins.volume }}/init.groovy.d/plugins.groovy` | `plugins.groovy.j2` | jenkins | 插件安装脚本（Git/Workflow/Docker/Sonar/K8s/BlueOcean等） |
| `{{ registry.volume }}/auth/htpasswd` | 命令生成 | registry | 使用 `httpd:alpine` 镜像的 `htpasswd` 命令生成 Bcrypt 加密的认证文件 |

### Jenkins JCasC 配置包含的内容

- 系统消息："DevOps CI/CD Pipeline - Managed by Ansible IaC"
- 全局安全配置（本地认证、crumb 防跨站）
- 管理员账号（从环境变量读取）
- Git/Docker 工具配置
- 凭据管理（Registry 用户名密码 + Registry URL）
- 构建保留策略（30 天）

### 插件安装清单

```yaml
plugins_default:
  - git
  - workflow-aggregator
  - docker-workflow
  - sonar
  - kubernetes
  - blueocean
  - credentials-binding
  - configuration-as-code
```

---

## 12. 网络影响

### 12.1 Docker 网络

| 项目 | 详情 |
|------|------|
| 网络名 | `devops_network` |
| 驱动 | bridge |
| 子网 | `172.20.0.0/16` |
| 连接容器 | `gitlab`, `devops-postgres`, `devops-sonarqube`, `devops-jenkins`, `devops-registry` |

所有容器通过容器名互相访问（例如 SonarQube 访问 PostgreSQL 使用 `devops-postgres:5432`）。

### 12.2 主机端口映射

全部 8 个端口映射至宿主机 `0.0.0.0` 监听。

### 12.3 Docker 信任配置

Registry 角色在 `/etc/docker/daemon.json` 中添加以下 insecure-registries：

```json
{
  "insecure-registries": [
    "127.0.0.1:5000",
    "localhost:5000",
    "<节点IP>:5000"
  ]
}
```

---

## 13. 生命周期与清理

### 13.1 自动清理机制

| 清理项 | 触发机制 | 保留期 | 来源角色 |
|--------|---------|--------|---------|
| 容器标准输出日志 | logrotate 定时任务 | `{{ logrotate_days }}` 天（默认30天） | common |
| GitLab 内部日志 | GitLab 内置 logrotate | `{{ logrotate_days }}` 天 | gitlab |
| Jenkins 构建记录 | JCasC 策略配置 | 30 天 | jenkins |

### 13.2 容器生命周期

- **重启策略**：所有服务容器均为 `restart_policy: always`，宿主机重启后自动拉起来
- **删除容器**：停止容器不会自动删除数据目录中的数据（守护数据持久性）

### 13.3 宿主机重启后的自动恢复

1. Docker 服务开机自启 → Docker 守护进程启动
2. `restart_policy: always` → 全部 5 个容器自动启动
3. 容器内部服务自检 → 各服务恢复可用
4. 无需人工介入

---

## 14. 影响总览表

| 类别 | 影响项数 | 关键风险 |
|------|---------|---------|
| APT 包安装 | 20+ 个包安装，5 个旧包卸载 | 旧 Docker 包被无条件卸载 |
| pip 包安装 | 2 个 | — |
| 系统文件写入 | 6 处（含创建/覆写） | `daemon.json` 被两个角色先后覆写 |
| 数据目录创建 | 12+ 个目录 | 全部在 `/data` 下 |
| 内核参数修改 | 3 个 sysctl 参数 | 持久化，删除服务后不自动恢复 |
| Docker 容器 | 5 个长期运行 + 1 个临时 | 全部 auto-restart |
| 端口占用 | 8 个 TCP 端口 | 冲突导致部署失败 |
| Docker socket 暴露 | 1 处 | Jenkins 可操控宿主机 Docker（最高风险） |
| 网络创建 | 1 个 bridge 网络 | 子网 172.20.0.0/16 |
| 安全配置变更 | 10+ 项 | 密码明文、insecure-registry 为最主要风险 |
| 服务中断 | Docker 重启 1~2 次 | 所有容器短暂中断 |

### 最重要的注意事项

1. **Registry 角色触发 Docker 重启** — 此操作中断同一节点上的所有运行容器
2. **`daemon.json` 被两个角色修改** — docker 角色创建，registry 角色覆写；修改顺序敏感
3. **安全风险** — 最高风险是 Docker.sock 暴露给 Jenkins，其次是密码明文存储
4. **端口冲突** — 8 个端口均为常用端口，易与其他服务冲突
5. **sysctl 修改不可逆** — `vm.max_map_count` 等参数在 SonarQube 卸载后不会自动恢复
6. **多机部署适配** — 配置文件通过 `{{ postgres_host | default(postgres.container_name) }}` 同时支持单机和多机模式

---

> 最后更新：2026-05-08
> 本文档基于 `ops_deploy` 仓库的 `site.yml` 及所有角色 task 文件分析生成。
> 当修改任何剧本时，请同步更新本文档。
