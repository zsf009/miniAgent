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

两个代码仓库目前的状态：

- 前端：仅 `src/main.tsx`、`src/App.tsx`、`src/App.css`，无路由、无状态管理、无请求层
- 后端：有完整分层骨架（controller / service+impl / model{entity,dto,converter} / common{Result,BusinessException,GlobalExceptionHandler}），但**代码里还没接持久层**——`pom.xml` 只有 `spring-boot-starter-webmvc`，`UserServiceImpl` 用内存 `List.of(...)` mock 数据
- 数据库本身**已就绪**（MySQL 8.4.11 运行中，`minishop` 库已建），缺的是后端代码侧的 MyBatis + Flyway 接入

因此：
- `core/` 下的架构文档尚未生成，**首次开发前应由 `ms-product` 执行 `init`**；在真实代码落地前，init 产出的是「目标架构约定」而非「现状描述」，文档需明确标注这一点
- 首个需求落地时，开发 agent 需要同时搭建基础设施（前端路由与请求层、后端 MyBatis + Flyway 接入），这属于预期内工作，但必须先在开发文档中写明骨架设计再动手
- 后端接入持久层时，`UserServiceImpl` 的 mock 数据应一并替换为 Mapper 真实存取，不要让两套数据源共存
- 持久层选型已定（MySQL + MyBatis 4.0.1 + Flyway），**不要再询问用户选型**
