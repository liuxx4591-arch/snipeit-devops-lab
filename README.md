Snipe-IT 资产管理平台容器化部署实践

技术栈： Ubuntu、Docker Compose、Nginx、MariaDB、K3s、Kubernetes

基于 Docker Compose 部署开源资产管理平台 Snipe-IT，完成应用与 MariaDB 服务编排、数据库连接配置及数据持久化。

配置 Nginx 访问入口，实现平台 Web 页面访问与基础运行验证。

尝试将原有 Compose 部署架构迁移至 K3s，编写 Kubernetes 部署及服务配置，实践容器编排与应用迁移。

针对 Kubernetes 环境下数据库 Pod 启动异常及应用访问 404 问题开展排障，目前迁移过程仍在完善中。
