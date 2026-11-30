```
# Snipe-IT DevOps Lab
> 基于 Docker + K3s 部署 Snipe-IT 资产运维平台实战项目

## 📌 项目简介
Snipe-IT 是开源 IT 资产管理系统，用于公司设备、电脑、配件、员工资产领用归还管理。
本项目使用 Docker Compose、K3s(Kubernetes) 两种方式部署，配套 CI 自动校验、数据库备份方案。

## 🧱 架构
- Snipe-IT Web 服务
- MySQL 数据库
- Redis 缓存
- Nginx 反向代理
- K3s 轻量 Kubernetes
- 定时备份脚本

## 📂 目录结构
```

├── docker-compose.yml    # compose 部署清单
├── k8s/                  # k3s yaml 资源
├── .env                  # 环境变量配置
├── backup/               # 数据库备份脚本
└── .github/workflows/    # CI 流水线
