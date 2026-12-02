---
name: ms-subagent-strategy
description: miniShop 项目 subagent 调度策略，包括 role 指定规则、并发上限、prompt_template 精简规则、校验 subagent 模板、卡死应对。当需要使用 subagent 进行并行分析或独立校验时激活。
---

## 为什么需要调度策略

subagent 之间不共享上下文。prompt 写不完整，subagent 就会因缺少信息产出低质量结果。校验类 subagent 若并发执行会失去"独立性"——无法确保每次校验基于最新修正后的版本。

## role 指定规则（必须）

所有 subagent 必须显式指定 `role`，使用与主 Agent 相同的角色。不指定 role 会退化为 `kiro_default`，缺少项目上下文，分析和校验质量严重下降。

| 主 Agent | subagent role |
|----------|---------------|
| 产品 / 需求设计 | `ms-product` |
| 前端开发 | `ms-developer-fe` |
| 后端开发 | `ms-developer-be` |
| 测试 | `ms-tester` |

跨角色协作场景（如前端需要确认后端接口）由主 Agent 直接读代码确认，不要跨角色派 subagent。

## 并发规则

- 单次最多 **2 个** subagent 并发（降低 orchestrator 碰撞概率）
- 可多次发起并发（前一批完成后再发下一批）
- 校验类 subagent 每次只发 **1 个**

## prompt_template 精简规则（硬限制）

- 不超过 **150 字**（中文）
- 只用纯文本，不用 markdown 格式（不用 `##`、`**`、代码块）
- 不在 prompt 里粘贴文件内容，只写文件路径
- 不用中文引号（用英文引号），不用 emoji，避免特殊字符
- 结构：`[任务动词] + [目标文件路径] + [2-3条要点] + [1条关键约束]`

## 模板

**分析类**：

```
分析后端分层结构,输出到 01-doc/00-ai-rules/core/.tmps/be-analysis.md。目标: /Users/qianqianqian/myWork/java/minShop/src/main/java。关注: 1)包结构 2)已有Bean 3)配置类。只读不改代码
```

**开发类**：

```
实现购物车列表组件。目标: /Users/qianqianqian/myWork/java/miniShop-web/src/pages/cart/index.tsx。1.列表渲染 2.调用getCartList 3.空态处理。禁止引入新依赖
```

**校验类**：

```
校验需求文档: 01-doc/01-requirements/MS-1/MS-1-01 miniShop-购物车结算.md。标准: 1)自包含 2)纯业务视角无技术术语 3)规则完整 4)覆盖异常场景 5)mermaid正确 6)结构完整。输出: 通过或未通过+问题清单
```

## Orchestrating 卡死应对

kiro TUI 在 Orchestrating 阶段会额外发一次 LLM 请求解析 subagent 参数，偶发返回格式异常导致卡死（kiro 自身 bug，间歇触发）。

日志特征：

```
[warning] [AgentExecution] Abort triggered, swallowing error Aborted
[error] Error classifying intent with LLM: Unexpected response format from model
```

应对三层：

1. 卡住就 Ctrl+C 重试，重试 1-2 次通常能过
2. 让 prompt_template 更短更干净，降低解析失败概率
3. 并发保持 2 个以内

**连续 3 次卡死就放弃 subagent，直接在当前会话手动执行**，不要无限重试。
