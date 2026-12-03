# MS-1-00 miniShop-前后端对接基础设施 — 前端开发文档

> 需求来源：用户口述「先做好跟后端对接的准备，后端目前本地运行」，无正式需求文档
> 后端文档：暂无（接口契约直接核对 `minShop` 源码，见第 3.3 节）
> 关联 core 文档：`01-doc/00-ai-rules/core/miniShop-前端架构与编码规范约束.md` 第五 / 七 / 八章
>
> 📌 **后端（`ms-developer-be`）请直接看第四章「对后端的对接要求」**，其余章节为前端实现记录。

## 一、实现概述

搭建前端与本地 Spring Boot 后端联调所需的最小基础设施：Vite `/api` 代理、基于原生 `fetch` 的 `Result<T>` 解包请求层、与后端 `UserDTO` 对齐的类型与 service 函数。不含路由、状态管理、UI 组件库和任何新 npm 依赖。

## 二、改动文件清单

| 文件路径 | 改动类型 | 说明 |
|----------|----------|------|
| `vite.config.ts` | 修改 | 新增 `server.proxy`，`/api` → `http://localhost:8080` |
| `src/types/api.ts` | 新增 | `Result<T>` 类型，对应后端 `common/Result.java` |
| `src/types/user.ts` | 新增 | `User` 类型，对应后端 `model/dto/UserDTO.java` |
| `src/services/http.ts` | 新增 | 请求层：`request` / `http`、`ApiError`、`NetworkError` |
| `src/services/user.ts` | 新增 | `getUserList()`、`getUserById(id)` |
| `src/vite-env.d.ts` | 新增 | 声明 `VITE_API_BASE_URL` 环境变量类型 |

（路径相对 `/Users/qianqianqian/myWork/java/miniShop-web`）

未改动：`src/App.tsx`、`src/main.tsx`、`package.json`、`package-lock.json`、`yarn.lock`。

> ⚠️ **本章是 MS-1-00 当时的实现记录。`src/types/user.ts` 与 `src/services/user.ts` 已于 2026-12-03 删除** —— 后端 User 全链路（含 `/api/users`、`/api/users/{id}`）已按用户授权移除，这两个文件成为指向已删接口的死代码。本文下方涉及 `User` 类型和 `getUserList` / `getUserById` 的内容同样已失效，保留仅为追溯当时的对接方式。请求层 `http.ts`、`Result<T>` 类型和 `/api` 代理不受影响，仍是现行基础设施。

## 三、前端实现

### 3.1 页面与路由

本次不涉及。路由库未选型，`App.tsx` 仍是脚手架欢迎页。

### 3.2 组件结构

本次不涉及组件。

### 3.3 接口调用

后端契约逐字段核对自源码（`UserController`、`UserDTO`、`Result`）：

| 方法 | 路径 | 请求字段 | 响应 data 结构 | service 函数 |
|------|------|----------|----------------|--------------|
| GET | `/api/users` | — | `User[]` | `getUserList()` |
| GET | `/api/users/{id}` | 路径参数 `id: number` | `User` | `getUserById(id)` |

字段映射：

| 后端 `UserDTO` | Java 类型 | 前端 `User` | TS 类型 |
|----------------|-----------|-------------|---------|
| `id` | `Long` | `id` | `number` |
| `name` | `String` | `name` | `string` |
| `email` | `String` | `email` | `string` |

> `GET /hello`（健康检查）不在 `/api` 前缀下，不走代理，未封装 service 函数。

### 3.4 交互与状态

本次无 UI，只定义请求层行为：

**解包规则**　`request()` 返回 `Result.data`，调用方不接触 `code` / `message`。

**错误分流**（后端异常时 HTTP 仍为 200，故不依赖 HTTP 状态判断成败）

| 情况 | 抛出 | 调用方处理建议 |
|------|------|----------------|
| `code !== 200` | `ApiError(code, message)` | 400 / 404 直接展示 `message`；500 展示通用失败提示 |
| 请求未到达、超时（默认 10s） | `NetworkError` | 展示网络异常提示，可重试 |
| 响应非 JSON 或无 `code` 字段 | `NetworkError` | 视为服务异常 |
| 调用方 `signal` 主动取消 | 原生 `AbortError` 原样抛出 | 组件卸载时忽略 |

**超时与取消**　内部 `AbortSignal.timeout(10000)`，调用方传入的 `signal` 通过 `AbortSignal.any` 与超时信号合并。

**基地址**　`import.meta.env.VITE_API_BASE_URL ?? ''`，开发期为空字符串走相对路径 + Vite 代理，代码中无硬编码后端地址。

### 3.5 类型定义

| 类型 | 文件 | 字段 |
|------|------|------|
| `Result<T>` | `src/types/api.ts` | `code: number`、`message: string`、`data: T` |
| `User` | `src/types/user.ts` | `id: number`、`name: string`、`email: string` |
| `RequestOptions` | `src/services/http.ts` | `params?`、`body?`、`signal?`、`timeout?` |
| `QueryValue` | `src/services/http.ts` | `string \| number \| boolean \| null \| undefined` |
| `ApiError` | `src/services/http.ts` | `code: number`、`message: string`（class） |
| `NetworkError` | `src/services/http.ts` | `message: string`、`cause?: unknown`（class） |

### 3.6 调用示例

```ts
import { getMyStall } from '../services/stall'
import { ApiError, NetworkError } from '../services/http'

try {
  const stall = await getMyStall(1)   // stall: Stall | null，已解包
} catch (error) {
  if (error instanceof ApiError) {
    // error.code / error.message 可直接展示
  } else if (error instanceof NetworkError) {
    // 网络或服务异常
  }
}
```

---

## 四、对后端的对接要求

> **读者：`ms-developer-be`**
>
> **立场声明**
>
> 1. 本章是前端对后端的**诉求清单，不是前端的实现计划**。清单中每一项都需要在 `minShop` 仓库落地，**前端不会代为实现，也不会修改后端仓库的任何文件**。
> 2. 前端不做"替后端兜底"的适配层。例如不会在前端把后端漏返回的字段补默认值、不会把 `null` 列表悄悄转成 `[]`、不会猜测缺失的 `code` 含义。这类处理会掩盖后端缺陷，让问题延迟暴露。
> 3. 前端只做**自保式防御**：响应结构不符合 `Result` 时抛 `NetworkError` 并带上上下文，让问题在联调期立刻可见。这是报错，不是兜底。
> 4. 本章任何一项的落地与排期由**用户推动**，前端不直接驱动后端 agent，也不替用户决定优先级。
> 5. 接口契约以后端实际代码为准。若本章与后端实现冲突，前端会向用户指出差异，**不自行改前端去迁就**，也不要求后端必须迁就前端。

### 4.1 P0 — 当前就会导致联调失败

| # | 要求 | 现状（核对自 `minShop` 源码） | 不做的后果（前端侧） |
|---|------|------------------------------|---------------------|
| P0-1 | **所有 `/api/**` 响应必须是 `Result` 结构**，含异常路径。不得裸返回 DTO、`String`、Spring 默认错误体 | `UserController`、`HelloController` 都返回 `Result`，`GlobalExceptionHandler` 覆盖 `BusinessException` 与 `Exception` | 响应无 `code` 字段 → 请求层抛 `NetworkError`「响应结构不符合 Result」，页面只能显示通用服务异常 |
| P0-2 | **路径不存在 / 方法不匹配时也要返回 `Result`**。Spring 默认的 404、405 错误体不经 `@RestControllerAdvice`，形如 `{timestamp, status, error, path}`，没有 `code` | 未处理。无 `ErrorController` 实现、无 `NoHandlerFoundException` 处理 | 前端拼错路径或后端改路由后，报错信息是「响应结构不符合 Result」而非「接口不存在」，排查成本高<br>✅ **已由后端实测确认并处理**（2026-12-03）：`GET /api/not-exist` 返回 `{"code":404,"message":"请求的接口不存在"}`，HTTP 状态仍为 200，已纳入 `Result` 结构。另新增 405「请求方法不支持」 |
| P0-3 | **端口固定 8080**，若变更需提前告知 | `application.properties` 只有 `spring.application.name=demo`，端口为默认 8080 | `vite.config.ts` 的代理 target 失效，所有请求 502 |
| P0-4 | **列表接口无数据返回 `[]`，不要返回 `null`** | `getAllUsers()` 返回 `new ArrayList<>()`，符合要求；后续新接口需保持 | `data` 为 `null` 时前端 `.map()` 直接崩溃。前端不会加 `?? []` 掩盖 |

### 4.2 P1 — 首个业务接口（写操作 / 列表页）落地前必须定

| # | 要求 | 现状 | 前端依赖它做什么 |
|---|------|------|-----------------|
| P1-1 | **`code` 语义清单由后端维护并同步**。新增业务码（如 409 冲突、401 未登录）必须先告知前端 | 现有 200 / 400 / 404 / 500，语义见后端 core 文档第三章 | 前端按 `code` 分流提示；未知 `code` 会走通用失败分支 |
| P1-2 | **`message` 必须是可直接展示给终端用户的文案**，技术细节（SQL、堆栈、入参值、内部 ID）放日志，不要放 `message` | 现状 `BusinessException(404, "用户不存在: id=" + id)` 把入参 id 拼进了 message | 前端对 400 / 404 直接展示 `message`。若含技术细节，要么泄露给用户，要么前端得逐条改写文案——前端不做这件事 |
| P1-3 | **分页响应结构统一并由后端先定**（字段名、是否含 `total` / `page` / `size` / `list`、页码从 0 还是 1 开始） | 无分页，`getAllUsers` 返回全量 | 前端照后端结构建 TS 类型。前端不先发明一套再要求后端对齐 |
| P1-4 | **写接口（POST / PUT / DELETE）接收 JSON 请求体**，`Content-Type: application/json`，用 `@RequestBody` | 后端目前只有 GET，无 `@RequestBody` | 前端请求层对非 GET 请求固定发 JSON 体，不发 form-data |
| P1-5 | **入参校验在后端完成**，失败返回 `code=400` + 可展示的 `message` | 无 `spring-boot-starter-validation`，仅 Service 内手写 if | 前端只做体验层校验（必填、格式提示），**不替代后端校验**。后端不校验就是安全缺口，前端校验可被绕过 |
| P1-6 | **金额字段的传输类型和单位由后端明确**：建议 `BigDecimal` 序列化为**字符串**，或统一用「分」为单位的整数。不要用 JSON 浮点数 | 无金额字段 | 前端规范禁止浮点直接运算。类型定错会在对账时出现精度误差，且后期改动波及所有价格展示与计算 |
| P1-7 | **时间字段格式固定为 ISO-8601 字符串**（如 `2026-12-02T18:00:00`），并明确是否带时区 | 无时间字段 | 前端按字符串解析。若序列化成数组或时间戳，解析逻辑全不同 |
| P1-8 | **超长整型 ID 序列化为字符串**。若接入雪花算法等 19 位 ID，JSON number 超过 `2^53` 在 JS 中会丢精度 | 现为 `Long`，mock 值 1 / 2 / 3，暂无风险 | 持久层接入后若 ID 变大，前端拿到的 id 会与后端不一致，且这类 bug 极难发现。届时前端 `User.id` 需从 `number` 改为 `string` |
| P1-9 | **布尔字段的 JSON 字段名明确**。Java `isXxx` 形式的 getter 序列化后字段名可能变（`isActive` → `active`） | 无布尔字段 | 前端类型按实际 JSON 字段名定义，需要后端给准确名字而非 Java 属性名 |

### 4.3 P2 — 后续 / 生产前

| # | 要求 | 现状 | 说明 |
|---|------|------|------|
| P2-1 | **CORS**：开发期不需要，前端已走 Vite 代理 | 后端无 CORS 配置 | 仅当生产环境前后端非同域部署时才需要后端放开，届时由用户决定方案 |
| P2-2 | **登录 / 鉴权方案**（Cookie-Session 还是 Token + Header）由后端先定 | 无 Spring Security、无登录接口 | 方案决定前端请求层是否要带 Authorization 头、是否要 401 统一跳登录。前端不自行假设 |
| P2-3 | **接口文档工具**（SpringDoc / Swagger）可选 | 无 | 有了前端可对照字段，但不是必需；前端目前靠核对源码 + `-后端.md` |
| P2-4 | 后端包名 `com.example.demo`、artifactId `litttle` 改名 | 待决策 | 不影响前端，纯后端事项，列此仅为记录 |

### 4.4 接口变更的通知机制

后端改动以下任一项时，需在对应 `01-doc/02-developer/MS-N/<需求编号> ...-后端.md` 更新并告知用户，由用户通知前端：

- 路由路径、HTTP 方法
- DTO 字段的增 / 删 / 改名 / 类型变更
- `code` 取值或语义
- `message` 文案（前端直接展示的那些）
- 端口、context-path

**前端不会轮询后端代码变化**。前端类型以后端 DTO 为准，发现不一致时会向用户报告差异，等用户确认哪边改。

## 五、注意事项

- **联调前置**：后端需在本机 8080 启动（`minShop` 的 `DemoApplication`），前端 `npm run dev`。后端未启动时代理返回 502，请求层会抛 `NetworkError`。
- 后端无 CORS 配置，**必须经 Vite 代理访问**，不要在代码里写 `http://localhost:8080`。
- 新增接口时：先在 `src/types/` 按后端 DTO 定义类型，再在 `src/services/<资源>.ts` 加函数，组件内不直接 `fetch`。
- 生产环境接口地址策略未定（同域部署 or `VITE_API_BASE_URL`），部署方案确定后补充 `.env` 文件。
- 仓库同时存在 `package-lock.json` 与 `yarn.lock`，包管理器不唯一，建议用户确认后删除其一。
- `src/api/` 与 `src/services/` 命名：core 文档第五章原写 `api/`，实际按 agent 规范落地为 `services/`，已同步回填 core 文档。

## 六、已知限制与待决策

| 项 | 现状 | 待决策 |
|----|------|--------|
| 请求库 | 原生 `fetch`（零依赖） | 是否换 axios；替换只需改 `src/services/http.ts`，service 层不受影响 |
| 路由 | 无 | 路由库选型 |
| 状态管理 | 无 | 是否需要全局方案 |
| UI 组件库 | 无 | 选型 |
| 路径别名 | 无，用相对路径 | 是否加 `@/` |
| 统一错误提示 | 无，由调用方 catch | 是否加全局 toast |
| `strict` 模式 | `tsconfig.app.json` 未开启 | 实测开启后存量代码 0 报错，建议尽早打开 |

## 七、验证记录

| 项 | 结果 |
|----|------|
| `npx tsc -b --noEmit` | 通过（exit 0） |
| `npm run lint` | 通过（exit 0） |
| Vite 代理链路 | 临时 mock 占位 8080，经 `localhost:5173/api/users` 取到 `{code:200,...}`；`code:404` 场景 HTTP 仍为 200，验证了「只能按 code 判断成败」 |
| 真实后端联调 | ⏳ 未执行，后端服务当时未在 8080 运行 |
| 第四章 P0-2（接口路径不存在的响应形态） | ✅ 后端已实测并处理：返回 `{"code":404,"message":"请求的接口不存在"}`，HTTP 200 |

## 八、变更记录

| 日期 | 改动内容 |
|------|----------|
| 2026-12-02 | 初始版本：Vite `/api` 代理、fetch 请求层、user 类型与 service |
| 2026-12-02 | 校验修复：`http.ts` 读取响应体阶段也走 `toFailure` 归类，避免超时 / 主动取消被误报为「响应解析失败」 |
| 2026-12-02 | 新增第四章「对后端的对接要求」（含立场声明与 P0/P1/P2 清单、变更通知机制），原四～七章顺延为五～八章 |
| 2026-12-03 | 按后端汇总文档同步：`user.ts` / `types/user.ts` 已删除（后端 User 全链路移除），调用示例改用 `getMyStall`；第四章 P0-2 由「未实测」更新为后端已实测处理 |
