---
name: ms-workspace-convention
description: miniShop 项目工作空间目录结构约定、代码仓库路径、文档命名规则、.tmps 临时目录规则、迭代期编号格式。当涉及文档读写、目录结构、文件命名、迭代编号、查找前后端代码位置时激活。
---

## 代码仓库路径（绝对路径，不在工作空间内）

| 角色 | 路径 | 技术栈 |
|------|------|--------|
| 前端 | `/Users/qianqianqian/myWork/java/miniShop-web` | Vite + React 19 + TypeScript |
| 后端 | `/Users/qianqianqian/myWork/java/minShop` | Spring Boot 4.0.10 + Java 17 + Maven + MyBatis + MySQL 8.4 |

> ⚠️ 后端目录名是 `minShop`（单个 i），不是 `miniShop`。写路径时不要拼错。

数据库：MySQL 8.4.11 本机运行（`/usr/local/mysql`，3306，库 `minishop`，root 空密码）。启停命令见 skill `ms-coding-standards` 第二章。

本工作空间（`/Users/qianqianqian/myWork/java/shopAngent`）只放文档、agent 配置和测试脚本，**不放业务代码**。

## 工作空间目录结构

```
01-doc/
├── 00-ai-rules/
│   ├── core/                  # 核心框架文档（严格管控，不随意新增）
│   │   ├── miniShop-前端架构与编码规范约束.md
│   │   ├── miniShop-后端架构与编码规范约束.md
│   │   ├── miniShop-业务知识与产品规则.md
│   │   ├── miniShop-数据模型与存储架构.md
│   │   └── .tmps/             # subagent 临时产物
│   ├── biz/                   # 业务模块文档（按需加载）
│   │   ├── miniShop-<模块名>模块.md
│   │   └── .tmps/
│   └── rule/                  # 索引文档（按需引用）
│       ├── miniShop-api索引.md
│       ├── miniShop-后端调用链索引.md
│       ├── miniShop-前端页面索引.md
│       └── miniShop-前端组件索引.md
├── 01-requirements/MS-N/      # 需求文档（按迭代期分目录）
│   └── <需求编号> miniShop-<主题>.md
├── 02-developer/MS-N/         # 开发文档（前后端分文件）
│   ├── <需求编号> miniShop-<主题>-前端.md
│   ├── <需求编号> miniShop-<主题>-后端.md
│   └── sql/                   # 建表/变更 SQL 评审稿（真实迁移脚本在后端仓库 db/migration/）
└── 03-test/MS-N/              # 测试用例文档
    └── <需求编号> miniShop-<主题>.md

99-source-doc/01-requirements/MS-N/   # 用户提供的原始需求文件（不入库）
tests/                                 # Playwright E2E 脚本
```

## 迭代期与文档命名规则

- 迭代期格式：`MS-N`（如 `MS-1`、`MS-2`），N 为迭代序号
- 需求编号格式：`MS-N-NN`（如 `MS-1-01` 表示第 1 期第 1 个需求）
- 文档命名：`<需求编号> miniShop-<主题>.md`（如 `MS-1-01 miniShop-购物车结算.md`）
- 需求文档 / 开发文档 / 测试文档**同名**，分别放在 `01-requirements/MS-N/`、`02-developer/MS-N/`、`03-test/MS-N/` 下
- 开发文档区分前后端：前端加 `-前端.md` 后缀，后端加 `-后端.md` 后缀
- 用户提供需求时应告知需求编号和迭代期；未告知则主动询问，不自行编号

## `.tmps/` 临时目录规则

- `core/.tmps/` 和 `biz/.tmps/` 下的内容均为过程中的中间产物
- **读取 `core/`、`biz/`、`rule/` 下的文档时，必须排除 `.tmps/` 目录及其子内容**
- `.tmps/` 仅在 subagent 分析阶段使用，流程结束后清理

## 快速定位速查表

| 要找什么 | 去哪里 |
|----------|--------|
| 前端/后端架构规范 | `01-doc/00-ai-rules/core/` |
| 某个业务模块的页面和交互 | `01-doc/00-ai-rules/biz/` |
| 接口路由、组件、调用链 | `01-doc/00-ai-rules/rule/` |
| 某个需求的需求文档 | `01-doc/01-requirements/MS-N/` |
| 某个需求的开发文档 | `01-doc/02-developer/MS-N/` |
| 某个需求的测试用例 | `01-doc/03-test/MS-N/` |
| 用户提供的原始需求文件 | `99-source-doc/01-requirements/MS-N/` |
| 前端业务代码 | `/Users/qianqianqian/myWork/java/miniShop-web/src/` |
| 后端业务代码 | `/Users/qianqianqian/myWork/java/minShop/src/main/java/` |
| subagent 临时产物 | `01-doc/00-ai-rules/core/.tmps/` 或 `biz/.tmps/` |

## 当前项目状态（重要）

> ⚠️ 本节描述的是**会随开发推进而变化的现状**。每次结构性变更（接入数据库、引入路由库等）完成后，必须按 skill `ms-knowledge-feedback` 回填本节和 core 架构文档，不要让它过期。

两个代码仓库目前的状态（截至 2026-12-02，MS-1-00 前后端对接基础设施落地后）：

- 前端：已有请求层与类型（`src/services/http.ts` 封装 `fetch` + `Result` 解包、`src/types/api.ts`），`vite.config.ts` 配了 `/api` → `localhost:8080` 代理。`react-router` 与 `antd-mobile` 已安装，MS-1-01 的页面与路由正在落地中
- 后端：分层骨架 + **持久层已接通**（MySQL 8.4.11 / MyBatis 4.0.1 / Flyway）。业务模型为 `account`（5 个固定账号，角色 `OWNER`/`CUSTOMER`）与 `stall`（摊位，`owner_id` 一对一关联账号），对应 `AccountMapper` / `StallMapper`。接口：`POST /api/sessions` 登录、`GET /api/stalls` 摊位列表、`GET`/`PUT /api/owners/{ownerId}/stall` 老板自己的摊位。`GlobalExceptionHandler` 已覆盖框架级 404 / 405 / 400。端口显式固定 8080
- 脚手架遗留的 `user` 表与 User 全链路**已于 2026-12-03 删除**（经用户授权，`V5__drop_legacy_user_table.sql`）。它与 `account` 零关联，留着会造成「账号和用户怎么关联」的混淆。**不要重建**；后续需要用户资料应在 `account` 上加字段或新建 `account_profile` 一对一表
- `core/` 下四份架构文档已生成并已回填为现状
- 前后端联调链路已实测打通（经 Vite 代理访问后端取到数据库数据）

因此：
- 新需求可以直接基于现有分层与请求层开发，**不需要再搭基础设施**
- 前端首次用到状态管理 / 新 UI 库时仍需向用户确认选型
- 持久层选型已定并落地（MySQL + MyBatis 4.0.1 + Flyway），**不要再询问用户选型**；新增表一律走 Flyway 新版本脚本，**已执行的脚本不可修改**
- **后端持久层改动必须真实启动验证**：`./mvnw -q compile` 只验证依赖解析，`@WebMvcTest` 切片不加载 DataSource，两者全绿也不能证明数据库通了。**删过源文件时还要加 `clean`**，否则 `target/classes` 的残留产物会导致启动失败
- 后端**无身份认证**：`/api/owners/{ownerId}/stall` 的 `ownerId` 来自客户端，改 URL 就能读写别人的摊位，密码也是明文存库。**这套代码不得部署到任何可被外部访问的环境**
