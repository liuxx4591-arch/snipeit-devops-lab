# 变更记录 (Changelog)

## 2026-12-07 — 修复 K8s 部署失败问题

### 背景

项目最初完成了 Docker Compose + Nginx 的部署，Snipe-IT 平台可正常访问。在将数据迁移到 K8s（k3s）时出现 Pod 加载问题，导致页面变为 404，排查后定位到多个问题，本批次提交全部修复。

---

### 问题 1：镜像拉取失败 ImagePullBackOff

**现象**

```
Failed to pull image "snipe/snipe-it:6.1.2":
unexpected status from HEAD request to
https://docker.m.daocloud.io/v2/snipe/snipe-it/manifests/6.1.2: 403 Forbidden
```

**根因**

k3s 配置了 DaoCloud 镜像加速器（`/etc/rancher/k3s/registries.yaml`），但该加速器对 `snipe/snipe-it` 镜像的特定 tag 返回 403 Forbidden。

**修复**

- 将 Deployment 中的镜像从 `snipe/snipe-it:6.1.2` 改为 `snipe/snipe-it:latest`
- 添加 `imagePullPolicy: IfNotPresent`，优先使用本机已存在的镜像
- 建议在 `registries.yaml` 中配置多个备选加速器

---

### 问题 2：MariaDB 数据损坏 (Data structure corruption)

**现象**

```
[ERROR] InnoDB: The data file './ibdata1' has the wrong space ID.
[ERROR] InnoDB: Plugin initialization aborted with error Data structure corruption
[ERROR] Unknown/unsupported storage engine: InnoDB
```

**根因**

K8s StatefulSet 使用 `mariadb:10.11`，而 Docker Compose 使用 `mariadb:13.0.2`。两个版本创建的 InnoDB 数据文件不兼容，用 10.11 去读 13.0.2 的数据会报数据结构损坏。

**修复**

- 将 StatefulSet 镜像版本对齐为 `mariadb:13.0.2`
- 删除损坏的 PVC，重新初始化
- 后续避免跨大版本读写同一数据卷

---

### 问题 3：MariaDB 初始化卡死

**现象**

MariaDB 容器启动后日志卡在：

```
[Note] [Entrypoint]: Switching to dedicated user 'mysql'
```

之后无任何输出，`mariadb-install-db --bootstrap` 进程一直挂起。

**根因**

k3s containerd 运行时环境下，MariaDB 官方镜像 entrypoint 脚本中的 `gosu mysql` 切换用户机制无法正常工作。相同镜像在 Docker 引擎下运行完全正常（已验证），但在 containerd 下会卡死。

**当前方案（绕过）**

将数据库暂保留在 Docker Compose 中运行，K8s 应用通过 `hostNetwork` 直接连接主机上的 Docker DB：

```yaml
# snipeit-app.yaml
spec:
  hostNetwork: true
  containers:
    - env:
        - name: DB_HOST
          value: "127.0.0.1"
        - name: DB_PORT
          value: "3307"
```

Docker Compose 中 DB 暴露端口：

```yaml
# compose/snipe-it/docker-compose.yml
db:
  image: mariadb:13.0.2
  ports:
    - "3307:3306"
```

**后续可探索的彻底迁移方案**

1. 自定义 MariaDB entrypoint 绕过 `gosu`
2. 让 MariaDB 容器也使用 `hostNetwork` 模式
3. 升级 containerd 或切换到其他运行时

---

### 问题 4：svclb-traefik 抢占 80 端口导致 404

**现象**

K8s 应用 Pod 启动后，访问 `http://主机IP/` 返回 Traefik 的 404 页面，而非 Snipe-IT 页面。

**根因**

k3s 默认安装 Traefik 并使用 LoadBalancer Service 类型，会自动创建 `svclb-traefik` DaemonSet，将主机的 80/443 端口绑定到 Traefik。导致 Snipe-IT 的 Apache 无法绑定 80 端口。

**修复**

将 Traefik Service 从 LoadBalancer 改为 NodePort，释放主机 80 端口：

```bash
kubectl patch svc traefik -n kube-system -p '{"spec":{"type":"NodePort"}}'
kubectl delete daemonset svclb-traefik -n kube-system
```

如需恢复 LoadBalancer：

```bash
kubectl patch svc traefik -n kube-system -p '{"spec":{"type":"LoadBalancer"}}'
```

---

### 问题 5：Docker Compose Nginx 容器挂掉

**现象**

访问平台返回 404，`docker ps` 显示 `snipe-it-nginx-1` 容器状态为 `Exited (255)`。

**修复**

K8s 应用接管 80 端口后，不再需要 Docker Compose 的 Nginx。Nginx 容器可保持停止状态。

---

### 问题 6：400 Bad Request（APP_URL 不匹配）

**现象**

Pod Running 且 DB 连接正常，但访问页面返回 Laravel 的 400 Bad Request。

**根因**

`APP_URL` 环境变量配置为旧 IP `http://192.168.123.103`，但当前主机 IP 为 `192.168.80.130`。Laravel 会严格校验请求 Host 与 `APP_URL` 是否匹配，不匹配则返回 400。

**修复**

更新 `snipeit-app.yaml` 中的 `APP_URL` 为当前主机 IP：

```yaml
env:
  - name: APP_URL
    value: "http://192.168.80.130"
```

---

### 问题 7：ConfigMap 文件格式错误

**现象**

原始 `k8s/base/configmap.yaml` 内容是一段 shell 命令脚本，不是有效的 K8s ConfigMap YAML，导致 `kubectl apply` 无法正确创建。

**修复**

重写为标准 ConfigMap YAML，补全应用所需的完整配置项（文件存储、缓存、会话、数据库 charset 等）。

---

## 文件变更清单

| 文件 | 变更类型 | 说明 |
|------|----------|------|
| `k8s/base/snipeit-app.yaml` | 修改 | hostNetwork 模式、latest 镜像、DB 指向 127.0.0.1:3307、正确 APP_URL |
| `k8s/base/configmap.yaml` | 新增 | 重写为标准 ConfigMap YAML，补全配置项 |
| `k8s/base/mariadb.yaml` | 修改 | 标注为暂不启用，添加注释说明当前 DB 架构 |
| `compose/snipe-it/docker-compose.yml` | 修改 | DB 新增端口映射 `3307:3306` |
| `README.md` | 新增 | 项目说明文档 |
| `CHANGELOG.md` | 新增 | 本次变更记录 |
| `.gitignore` | 修改 | 新增 `*.bak`、`*.tmp`、`*.log` 忽略规则 |

## 验证结果

修复后验证通过：

- ✅ Snipe-IT Pod `Ready=True`，无重启
- ✅ `http://192.168.80.130/login` 返回 HTTP 200
- ✅ `http://192.168.80.130/` 返回 HTTP 302（重定向到登录页）
- ✅ 数据库连接正常，历史数据完整（站点名 "Snipe-IT test" 可读）
- ✅ Laravel `artisan migrate:status` 显示所有迁移已执行
