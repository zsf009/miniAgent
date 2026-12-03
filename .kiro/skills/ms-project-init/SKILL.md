---
name: ms-project-init
description: miniShop 项目知识库初始化流程。通过 subagent 并行分析前后端代码结构、分层与编码模式，生成 core 架构文档和业务规范文档，并经连续 3 次独立校验。当用户输入 init、要求初始化项目知识库、要求了解或分析项目整体架构、或发现 01-doc/00-ai-rules/core 下架构文档缺失时激活。
---

## 触发条件

- 用户明确输入 `init` 或类似初始化指令
- 任何 agent 要生成需求/开发/测试文档，但 `01-doc/00-ai-rules/core/` 下架构文档不存在时自动触发
- 前后端代码发生结构性变化（新增分层、引入关键依赖）后，用户要求刷新知识库

## 前提：项目处于早期阶段

当前两个仓库的实际状态：

- 后端 `minShop`：完整分层骨架（controller / service+impl / mapper / model{entity,dto,converter} / common{Result,BusinessException,GlobalExceptionHandler}）+ 持久层已接通（MySQL + MyBatis + Flyway，`account` / `stall` 两表）
- 前端 `miniShop-web`：仅 Vite + React 19 脚手架，无路由、无状态管理、无请求层

因此 init 产出的文档必须**区分「现状」与「约定」**：

- 现状部分：严格来自代码，可验证
- 约定部分：标注 `【待落地】`，说明这是目标约定而非已有实现，首个需求落地后回填为现状

**禁止把约定写成现状。** 文档里出现代码中不存在的类名、目录、依赖，都是高严重度问题。

## 阶段 1：并行信息收集

使用 subagent（单批最多 2 个，分两批）输出到 `01-doc/00-ai-rules/core/.tmps/`：

**第一批**

- Subagent 1 — 后端结构分析 → `.tmps/be-structure.md`
  - 扫描 `/Users/qianqianqian/myWork/java/minShop/src/main/java`，列出包结构与每个类的职责
  - 读 `pom.xml` 确认 Spring Boot 版本、Java 版本、已引入的 starter
  - 提取真实编码模式：注入方式、响应包装、异常处理、Entity/DTO 转换
- Subagent 2 — 前端结构分析 → `.tmps/fe-structure.md`
  - 扫描 `/Users/qianqianqian/myWork/java/miniShop-web/src`，列出现有文件与职责
  - 读 `package.json`、`vite.config.ts`、`tsconfig*.json`、`eslint.config.js` 确认技术栈、严格度、构建配置
  - 明确列出**尚不存在**的能力（路由、请求层、状态管理、UI 库）

**第二批**

- Subagent 3 — 接口与数据契约分析 → `.tmps/api-contract.md`
  - 列出后端现有全部路由（方法、路径、请求参数、响应结构）
  - 列出 Entity / DTO 字段
  - 标注前端目前是否有任何接口调用（当前应为无）
- Subagent 4 — 业务语义分析 → `.tmps/biz-semantics.md`
  - 从代码与命名推断已覆盖的业务对象（如 User）
  - 明确列出一个 miniShop 应有但代码中尚无的业务域（商品、购物车、订单、支付等），标注为待建设

## 阶段 2：文档生成

主 Agent 综合 subagent 产出，生成 4 个 core 文档：

**`core/miniShop-后端架构与编码规范约束.md`**
技术栈与版本、包结构与分层职责、统一响应 `Result<T>` 约定、`BusinessException` + `GlobalExceptionHandler` 异常链路、构造器注入约定、现有 Controller 清单与路由、Entity/DTO/Converter 约定、新增接口完整步骤与代码模板、持久层方案（MySQL + MyBatis 4.0.1 + Flyway，代码侧待接入，标 `【待落地】`）

**`core/miniShop-前端架构与编码规范约束.md`**
技术栈与版本、现有文件清单、构建与类型检查命令、目录结构约定（标注待落地）、组件与 hooks 写法、请求层封装方案（解包 `Result<T>`）、`/api` 代理配置方案、依赖引入需用户确认的硬性规则

**`core/miniShop-业务知识与产品规则.md`**
产品定位、已实现业务对象、规划中的业务域清单及其边界、术语表（中英文对照，供前后端字段命名统一）

**`core/miniShop-数据模型与存储架构.md`**
现有实体与字段、代码侧尚未接入持久层的事实、已就绪的数据库环境（MySQL 8.4.11 / 库 `minishop` / utf8mb4）、已定型的持久层方案（MyBatis 4.0.1 + Flyway）、建表与迁移脚本管理约定（`db/migration/V<N>__<描述>.sql`）

所有文档末尾带「变更记录」表格。

## 阶段 3：交叉验证（连续 3 次通过）

> 📌 校验迭代规则参见 skill: ms-validation-loop

每次 1 个 subagent，校验内容：

- 文档中提到的每个类名、包路径、文件路径、依赖是否在代码中真实存在（逐项核对）
- 「现状」与「【待落地】」是否区分清楚，有无把约定写成现状
- 分层描述是否与实际包结构一致
- 接口清单是否完整覆盖现有路由，字段是否与 DTO 一致
- 文档是否简洁无重复、无空洞描述
- mermaid 语法是否正确

## 阶段 4：清理与汇报

```bash
rm -rf 01-doc/00-ai-rules/core/.tmps/*
```

输出摘要：生成了哪些文档、各文档覆盖什么、哪些部分标注为待落地、建议的下一步（如确认持久层与前端技术选型）。
