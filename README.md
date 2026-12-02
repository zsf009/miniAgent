# miniShop AI 工作空间

miniShop 项目的 kiro 工作空间，承载需求 / 开发 / 测试文档和四个角色 agent。**本目录不放业务代码。**

## 代码仓库

| 角色 | 路径 | 技术栈 |
|------|------|--------|
| 前端 | `/Users/qianqianqian/myWork/java/miniShop-web` | Vite 8 + React 19 + TypeScript 6 |
| 后端 | `/Users/qianqianqian/myWork/java/minShop` | Spring Boot 4.0.10 + Java 17 + Maven |

> ⚠️ 后端目录名是 `minShop`（单个 i），不是 `miniShop`。

## 四个角色 agent

| Agent | 角色 | 职责 | 可写范围 |
|-------|------|------|----------|
| `ms-product` | 产品 | `init` 建知识库；产出纯业务视角需求文档；生成前后端开发文档骨架 | `01-doc/`、`99-source-doc/` |
| `ms-developer-be` | 后端 | 基于文档写 Spring Boot 代码、改 Bug | `minShop/src`、`pom.xml`、`01-doc/02-developer/` |
| `ms-developer-fe` | 前端 | 基于文档写 React 代码、改 Bug、搭前端基础设施 | `miniShop-web`（除 lock 文件）、`01-doc/02-developer/` |
| `ms-tester` | 测试 | 生成测试用例、接口测试、Playwright E2E、回归测试 | `01-doc/03-test/`、`tests/` |

切换：`/agent ms-product`，或启动时 `kiro-cli chat --agent ms-product`。

## 协作流程

```
需求输入
   ↓
ms-product        → 01-doc/01-requirements/MS-N/<编号> miniShop-<主题>.md
   ↓ 自动生成骨架
                  → 01-doc/02-developer/MS-N/<编号> ...-前端.md / -后端.md
   ↓
ms-developer-be   → 写后端代码 + 回填 -后端.md
ms-developer-fe   → 写前端代码 + 回填 -前端.md
   ↓
ms-tester         → 01-doc/03-test/MS-N/<编号> ...md + tests/test-<编号>.mjs
```

## 目录结构

```
01-doc/
├── 00-ai-rules/
│   ├── core/          # 架构、业务规则、数据模型（init 产出，严格管控）
│   ├── biz/           # 业务模块文档（按需加载）
│   └── rule/          # api / 调用链 / 页面 / 组件索引
├── 01-requirements/MS-N/
├── 02-developer/MS-N/
└── 03-test/MS-N/
99-source-doc/01-requirements/MS-N/   # 原始需求附件（不入库）
tests/                                 # Playwright E2E 脚本
.kiro/
├── agents/            # 四个 agent 的 json + prompt.md
├── skills/            # 7 个 ms-* 通用 skill
└── steering/          # 全局约定（语言等）
```

## 命名约定

- 迭代期：`MS-N`（如 `MS-1`）
- 需求编号：`MS-N-NN`（如 `MS-1-01`）
- 文档名：`<需求编号> miniShop-<主题>.md`，开发文档加 `-前端` / `-后端` 后缀
- 需求 / 开发 / 测试三份文档同名，分别落在三个目录下

## 共用机制（skill）

| Skill | 作用 |
|-------|------|
| `ms-workspace-convention` | 目录结构、代码路径、命名规则、`.tmps` 规则 |
| `ms-coding-standards` | 前后端编码约定速查（后端提取自真实代码） |
| `ms-project-init` | `init` 流程：并行分析 → 生成 core 文档 → 交叉验证 |
| `ms-validation-loop` | 连续 3 次独立校验机制（文档/代码改动后强制触发） |
| `ms-doc-loading` | core / biz / rule 文档按需加载策略 |
| `ms-subagent-strategy` | subagent role 指定、并发上限、prompt 精简规则 |
| `ms-knowledge-feedback` | 发现知识缺口时回填文档的流程与规范 |

## 首次使用

```bash
cd /Users/qianqianqian/myWork/java/shopAngent
kiro-cli chat --agent ms-product
# 输入 init，生成 01-doc/00-ai-rules/core/ 下的基础文档
```

当前两个仓库都处于早期阶段（后端有分层骨架但无持久层，前端是纯脚手架），所以 `init` 产出的文档会把尚未落地的部分标注为 `【待落地】`，首个需求实现后由开发 agent 回填为现状。

## 已知待决策项

开发 agent 遇到这些选型时会主动询问，不会自行决定：

- 后端持久层：JPA 还是 MyBatis，配什么数据库
- 后端是否引入 Lombok、validation starter、接口文档工具
- 前端路由库、状态管理、UI 组件库、请求库选型
- 后端包名 `com.example.demo` 与 Maven artifactId `litttle` 是否改名
