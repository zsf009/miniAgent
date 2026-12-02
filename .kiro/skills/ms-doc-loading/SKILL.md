---
name: ms-doc-loading
description: miniShop 项目文档按需加载策略。当需要理解某个业务模块细节、查找接口定义、确认组件或调用链时激活，用于决定加载 01-doc/00-ai-rules 下哪些 biz / rule 文档。
---

## core 文档（需要时整体加载）

| 文档 | 何时读 |
|------|--------|
| `core/miniShop-前端架构与编码规范约束.md` | 前端开发必读 |
| `core/miniShop-后端架构与编码规范约束.md` | 后端开发必读 |
| `core/miniShop-业务知识与产品规则.md` | 需求设计必读，开发/测试按需 |
| `core/miniShop-数据模型与存储架构.md` | 涉及数据表、实体、持久层时必读 |

## biz 业务模块文档按需加载

`biz/` 下按业务模块分文件，命名 `miniShop-<模块名>模块.md`。根据需求涉及的模块加载对应文件，不要一次性全读。

典型模块（随产品演进增补）：

- 商品 → `biz/miniShop-商品模块.md`
- 购物车 → `biz/miniShop-购物车模块.md`
- 订单 → `biz/miniShop-订单模块.md`
- 用户与登录 → `biz/miniShop-用户模块.md`
- 支付 → `biz/miniShop-支付模块.md`
- 后台管理 → `biz/miniShop-管理模块.md`

加载前先 `ls 01-doc/00-ai-rules/biz/` 看实际有哪些文件，不要假设文件存在。

## rule 索引文档按需加载

| 任务 | 加载 |
|------|------|
| 设计/核对接口路由与参数 | `rule/miniShop-api索引.md` |
| 追踪后端 Controller→Service→Repository 链路 | `rule/miniShop-后端调用链索引.md` |
| 查找前端页面路由 | `rule/miniShop-前端页面索引.md` |
| 查找/复用前端组件 | `rule/miniShop-前端组件索引.md` |

## 加载原则

- 只加载与当前任务相关的文档，不要一次性全量加载
- 读取 `core/`、`biz/`、`rule/` 时**必须排除 `.tmps/` 目录**
- 索引文档只是速查入口，关键结论必须回到代码确认
- 文档缺失时不要猜测内容，直接读代码，并按 skill `ms-knowledge-feedback` 补齐文档
