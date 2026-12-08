# Snipe-IT 资产管理平台容器化部署实践

技术栈： Ubuntu、Docker Compose、Nginx、MariaDB、K3s、Kubernetes

基于 Docker Compose 部署开源资产管理平台 Snipe-IT，完成应用与 MariaDB 服务编排、数据库连接配置及数据持久化。

配置 Nginx 访问入口，实现平台 Web 页面访问与基础运行验证。

尝试将原有 Compose 部署架构迁移至 K3s，编写 Kubernetes 部署及服务配置，实践容器编排与应用迁移。

针对 Kubernetes 环境下数据库 Pod 启动异常及应用访问 404 问题开展排障，目前 K8s 应用层已成功运行，数据库暂保留在 Docker Compose 中（详见下方说明及 [CHANGELOG.md](./CHANGELOG.md)）。

---

## 📁 项目结构

```
snipeit-devops/
├── compose/snipe-it/          # Docker Compose 部署
│   ├── .env                   # 环境变量（未入库，含敏感信息）
│   ├── docker-compose.yml     # Compose 编排（app + nginx + db）
│   └── nginx/conf/nginx.conf  # Nginx 反向代理配置
├── k8s/base/                  # Kubernetes 部署（k3s）
│   ├── configmap.yaml         # 应用配置（ConfigMap）
│   ├── snipeit-app.yaml       # Snipe-IT 应用 Deployment + Service
│   └── mariadb.yaml           # MariaDB StatefulSet（当前暂未启用，见说明）
├── scripts/                   # 辅助脚本
│   ├── backup-db.sh           # 数据库备份脚本
│   └── compose-check.sh       # Compose 健康检查脚本
├── .github/workflows/ci.yml   # CI 校验工作流
├── CHANGELOG.md               # 变更与问题排查记录
└── .gitignore
```

## 🏗️ 当前架构

```
                192.168.80.130（主机）
                       │
    ┌──────────────────┼──────────────────┐
    │ :80              │ :3307            │
    ▼                  ▼                  ▼
┌─────────┐     ┌─────────────┐    ┌──────────┐
│ K8s     │────▶│  Docker     │    │ Traefik  │
│ snipeit │     │  Compose DB │    │(NodePort)│
│ Pod     │     │  MariaDB    │    └──────────┘
│hostNet  │     │  13.0.2     │
└─────────┘     └─────────────┘
```

- **应用层**：Snipe-IT 运行在 K8s Deployment 中，采用 `hostNetwork` 模式直接监听主机 80 端口
- **数据层**：MariaDB 暂保留在 Docker Compose 中运行（原因见 [CHANGELOG.md](./CHANGELOG.md)）
- **数据持久化**：
  - 应用文件：K8s PVC（local-path provisioner）
  - 数据库：Docker named volume

## 🚀 部署步骤

### 前置条件

- Docker + Docker Compose
- k3s（或其他 Kubernetes 集群）
- `kubectl` 已配置访问集群

### 1. Docker Compose 部署（含数据库）

```bash
cd compose/snipe-it

# 复制并编辑环境变量
cp .env.example .env  # 根据实际配置修改

# 启动
docker compose up -d

# 验证
docker compose ps
```

### 2. Kubernetes 部署（应用层）

```bash
# 创建命名空间
kubectl create namespace snipeit

# 创建 Secrets（APP_KEY 和数据库密码）
kubectl create secret generic snipeit-app-secret \
  -n snipeit \
  --from-literal=APP_KEY=$(openssl rand -hex 32)

kubectl create secret generic snipeit-db-secret \
  -n snipeit \
  --from-literal=DB_PASSWORD=your_db_password \
  --from-literal=MYSQL_ROOT_PASSWORD=your_root_password

# 部署
kubectl apply -f k8s/base/configmap.yaml
kubectl apply -f k8s/base/snipeit-app.yaml

# 验证
kubectl get pods -n snipeit -w
```

### 3. 访问

部署完成后访问：`http://<主机IP>/`

## ⚠️ 重要说明

### DB 当前在 Docker Compose 中运行

由于 k3s containerd 环境下 `mariadb` 官方镜像的 entrypoint 在 `gosu` 切换用户时会卡住（详见 [CHANGELOG.md](./CHANGELOG.md#问题-3mariadb-初始化卡死)），当前数据库仍由 Docker Compose 管理。

K8s 应用通过 `hostNetwork` + `DB_HOST=127.0.0.1` + `DB_PORT=3307` 连接到主机上的 Docker DB。

如需将 DB 也迁移到 K8s，参见 `k8s/base/mariadb.yaml` 中的注释说明。

### 环境变量 IP 需根据实际主机修改

`snipeit-app.yaml` 中的 `APP_URL` 和 `compose/snipe-it/.env` 中的 `APP_URL` 需根据部署主机的实际 IP 修改。

## 📝 变更记录

详细变更和问题排查记录见 [CHANGELOG.md](./CHANGELOG.md)。
