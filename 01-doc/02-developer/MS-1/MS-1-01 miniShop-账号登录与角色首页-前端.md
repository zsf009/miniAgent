# MS-1-01 miniShop-账号登录与角色首页 — 前端开发文档

> 需求文档：`01-doc/01-requirements/MS-1/MS-1-01 miniShop-账号登录与角色首页.md`
> 后端开发文档：`01-doc/02-developer/MS-1/MS-1-01 miniShop-账号登录与角色首页-后端.md`
> 代码根：`/Users/qianqianqian/myWork/java/miniShop-web`
> 状态：**已实现**。接口契约与后端文档第三章逐字段核对一致

## 一、实现概述

三个页面（登录页、老板主页、摊位选择页）+ 路由守卫 + 登录态本地持久化。零新增依赖，全部基于 MS-1-00 已就位的基础设施（fetch 请求层、`/api` 代理、antd-mobile、React 19 兼容层、主题变量）。

`App.tsx` 从临时主题预览页替换为路由挂载，预览页样式 `App.css` 已删除。

## 二、改动文件清单

路径相对 `/Users/qianqianqian/myWork/java/miniShop-web`。

| 文件路径 | 改动类型 | 说明 |
|----------|----------|------|
| `src/types/auth.ts` | 新增 | `Role`、`LoginRequest`、`Session` |
| `src/types/stall.ts` | 新增 | `Stall`、`StallSaveRequest` |
| `src/services/auth.ts` | 新增 | `login()` |
| `src/services/stall.ts` | 新增 | `getMyStall()`、`saveMyStall()`、`getStallList()` |
| `src/utils/session.ts` | 新增 | 登录态读写清除 + `homePathOf()`，`src/utils/` 本期首建 |
| `src/router/AppRouter.tsx` | 新增 | 路由表 |
| `src/router/RequireRole.tsx` | 新增 | 角色守卫 |
| `src/router/GuestOnly.tsx` | 新增 | 已登录拦截（`/login`） |
| `src/router/RootRedirect.tsx` | 新增 | 未知路径兜底 |
| `src/pages/login/LoginPage.tsx` + `.css` | 新增 | 登录页 |
| `src/pages/owner/OwnerHomePage.tsx` + `.css` | 新增 | 老板主页 |
| `src/pages/stalls/StallListPage.tsx` + `.css` | 新增 | 摊位选择页 |
| `src/App.tsx` | 重写 | 仅挂载 `<AppRouter />` |
| `src/App.css` | **删除** | 主题预览页样式，随预览页一并移除 |

**2026-12-03 JWT 接入追加改动**（后端 MS-1-00 文档第七章，破坏性契约变更）：

| 文件路径 | 改动 |
|----------|------|
| `src/types/auth.ts` | `Session` 加 `token: string` |
| `src/utils/session.ts` | 持久化 token；新增 `readToken()`、`setLogoutReason()`、`readLogoutReason()`、`clearLogoutReason()`；删除已过期的「后端完全信任 accountId」安全警告 |
| `src/services/http.ts` | 统一附带 `Authorization: Bearer <token>`；401 统一清登录态 + 跳登录页；新增 `UnauthorizedError`。**此文件原标注「不改动」，本轮必须改** |
| `src/services/stall.ts` | 路径改 `/api/stalls/mine`，`getMyStall` / `saveMyStall` 去掉 `ownerId` 参数 |
| `src/pages/owner/OwnerHomePage.tsx` | 不再读 `readSession()`、不再传 `accountId` |
| `src/pages/login/LoginPage.tsx` | 挂载时把登录态失效原因作为初始错误提示显示 |
| `src/types/stall.ts` | 注释里的旧路径更新 |

未改动：`src/services/http.ts`、`src/types/api.ts`、`src/compat/`、`src/styles/theme.css`、`src/index.css`、`src/main.tsx`、`vite.config.ts`。

**本期未新增任何依赖**（`package.json` 里的 antd-mobile、react-router 是 MS-1-00 引入的；`name` 改为 `minishop-web` 属上一轮脚手架清理）。

MS-1-00 产物 `src/services/user.ts`、`src/types/user.ts` **已于 2026-12-03 删除**：后端 User 全链路（含 `/api/users`）已按用户授权移除，这两个文件成为指向已删接口的死代码。详见 `MS-1 miniShop-后端改动汇总与待配合事项.md` 第四章 P0-1。

**骨架文档第七章的两个待确认项已落地**：`src/assets/`（`hero.png`、`react.svg`、`vite.svg`）与 `public/icons.svg` 已删除（用户指示清理无关代码），`App.css` 选择删除而非清空复用，各页面自带样式文件。

## 三、页面与路由

### 3.1 路由表

| 路径 | 页面 | 守卫 |
|------|------|------|
| `/login` | `LoginPage` | `GuestOnly` — 已登录则重定向到自己角色首页 |
| `/owner` | `OwnerHomePage` | `RequireRole role="OWNER"` |
| `/stalls` | `StallListPage` | `RequireRole role="CUSTOMER"` |
| `*` | — | `RootRedirect` — 按登录态导向首页或 `/login` |

守卫全部用 `<Navigate replace>`，不用 push —— 需求要求退出登录后按浏览器后退键不能回到首页内容。

从 `react-router` 导入（v7 起单包，不再用 `react-router-dom`）。

### 3.2 登录态方案

**不引入 Context 和状态管理库**，`localStorage` 作为单一数据源，守卫和页面各自调 `readSession()`。

理由：本期登录态只在导航时需要被读取（登录成功后跳转、退出后跳转、守卫判定），不存在"同一页面内登录态变化要驱动局部 UI 更新"的场景。加 Context 会多出 Provider、hook、Context 三个文件却没有收益。后续如果出现页头显示用户名之类的需求，再抽 Context。

`src/utils/session.ts`：

| 导出 | 作用 |
|------|------|
| `readSession()` | 读取，内容缺失或损坏返回 `null` 而不抛错 |
| `writeSession(session)` | 写入 |
| `clearSession()` | 清除（退出登录） |
| `homePathOf(role)` | 角色 → 首页路径 |

- 存储键 `minishop.session`，用 `localStorage`（需求要求关标签页后仍保持登录，且不设有效期）
- 读取时逐字段校验：`accountId` 正整数、`account` 非空字符串、`role` 为 `OWNER`/`CUSTOMER` 之一、`token` 非空字符串，任一不合法返回 `null`
- **缺 `token` 的旧数据（JWT 接入前写入的）会被判为无效**，这些用户需重新登录
- `localStorage` 访问全部包 try/catch（隐私模式下可能不可用），写入失败不阻断登录流程
- **不存密码**

## 四、接口调用

与后端文档第三章逐字段一致。

| 方法 | 路径 | 请求 | 响应 `data` | service 函数 |
|------|------|------|------------|--------------|
| POST | `/api/sessions` | `{ account, password, role }` | `Session`（含 `token`） | `login()` |
| GET | `/api/stalls/mine` | — | `Stall \| null` | `getMyStall()` |
| PUT | `/api/stalls/mine` | `{ stallName, mainBusiness }` | `Stall` | `saveMyStall()` |
| GET | `/api/stalls` | — | `Stall[]` | `getStallList()` |

- 全部走 `http` 封装，返回已解包的 `data`，组件内不直接 `fetch`
- 账号与摊位字段的 `trim()` 在 service 层统一处理；**密码原样传，不 trim**
- `getMyStall` 的 `null` 原样返回，不在 service 层转成抛错 —— 它表示"摊位还没填写"，是正常状态
- **受保护接口的身份取自 `Authorization: Bearer <token>`**，不再从路径传 `ownerId`。`getMyStall` / `saveMyStall` 没有 `ownerId` 参数
- `/api/sessions` 与 `/api/stalls` 在后端白名单内，免 token；其余 `/api/**` 必须带 token

### 类型定义

| 类型 | 文件 | 字段 |
|------|------|------|
| `Role` | `types/auth.ts` | `'OWNER' \| 'CUSTOMER'`（字面量联合，不能用 `enum`） |
| `LoginRequest` | `types/auth.ts` | `account: string`、`password: string`、`role: Role` |
| `Session` | `types/auth.ts` | `accountId: number`、`account: string`、`role: Role`、`token: string` |
| `Stall` | `types/stall.ts` | `id: number`、`ownerId: number`、`stallName: string`、`mainBusiness: string`、`updatedAt: string` |
| `StallSaveRequest` | `types/stall.ts` | `stallName: string`、`mainBusiness: string` |

`updatedAt` 声明为 `string`：后端实测序列化为 ISO-8601 字符串（如 `"2026-12-03T09:33:27.507"`）。本期页面不展示它，排序由后端完成。

## 五、交互实现

### 5.1 登录页

- 角色用 antd-mobile `Selector`（`columns={2}`），选项顺序「我是消费者」在前并默认选中
- `Selector` 允许点击已选项取消选中，代码里拦掉空选择保持必选
- 切换角色时清空账号、密码、字段错误、表单错误
- 校验手写而非用 `Form` 的 rules：需求要求"两条提示同时显示"且"按钮始终可点击"，手写状态的时序更可控
- 错误分两层：`fieldErrors`（账号/密码各自的必填提示，可同时显示两条）、`formError`（接口返回的错误，显示在按钮上方）
- 提交期间 `loading` + `disabled` 防重复提交
- `ApiError` → 展示后端文案 + 清空密码框 + 保留账号框；`NetworkError` → 提示网络异常且**不清密码**（用户可直接重试，不必重输）

> **没有按 message 文本区分"密码错"和"角色选错"**。两者都是 `code=400`，靠文案匹配会在后端改文案时静默失效。统一处理在体验上无损失：角色选错后用户必然要切换角色，而切换会清空全部输入。

- 账号清单写在组件文件顶部注释里，**不渲染到页面**（已实测页面上无账号信息）

### 5.2 老板主页

- `useEffect` 挂载时加载，带 `AbortController`，卸载时 abort，`signal.aborted` 时跳过 setState
- 三态 `loading` / `ready` / `error` 显式区分
- `stall === null` → 输入框留空 + 蓝色引导文案；有值 → 预填
- 加载失败 → `ErrorBlock` + 重试按钮（`reloadKey` 自增触发重新加载），**不显示成"摊位未填写"**
- 长度上限 20，用 `String.length`（UTF-16 码元数）与后端 Java `String.length()` 一致
- 校验顺序：先判空、再判超长；两项都空时两条提示同时显示
- 保存成功 → 用接口返回值回填输入框 + `Toast` 成功提示；失败 → `Toast` 提示错误并**保留已填内容**
- 退出登录 → `clearSession()` + `navigate('/login', { replace: true })`

### 5.3 摊位选择页

- 同样三态 + `AbortController`
- 加载失败 → `ErrorBlock` + 重试，**绝不降级成空态**（服务挂了显示"暂无摊位"会让人误判平台没有商家）
- 空列表 → `Empty` 组件，文案说明原因
- 列表 `key` 用 `stall.id`；摊位名称 16px/600 比主营业务 13px 醒目
- `List.Item` **不传 `onClick`**，antd-mobile 因此不会加 `adm-list-item-clickable` 类，无点击态也无跳转
- 不前端排序，后端已按更新时间倒序返回

### 5.4 登录态失效（401）的统一处理

后端两种 401 message：「请先登录」（缺头 / 格式错 / 签名无效 / 结构损坏）、「登录已过期，请重新登录」（token 过期）。

处理放在**请求层**而不是各个页面：`http.ts` 收到 `code === 401` 时

1. `clearSession()` 清本地登录态
2. `setLogoutReason(message)` 把原因写进 `sessionStorage`
3. `window.location.replace('/login')` 整页跳转（已在 `/login` 则不跳，避免循环）
4. 抛 `UnauthorizedError`（继承 `ApiError`）中断调用方的后续逻辑

用 `location.replace` 而非 react-router 的 `navigate`：请求层在组件外，拿不到 router 实例；`replace` 不留历史记录，后退键回不到失效后的页面；整页刷新顺带清掉所有残留组件状态，这正是登录态失效时想要的。

> 📌 2026-12-09 订正：本文原先写的理由是「路由是声明式 `BrowserRouter`」，路由已于 2026-12-09 改为对象写法（`createBrowserRouter`，见架构文档 11.6），router 实例技术上可以导出给请求层用。但第三条理由（整页刷新清掉残留状态）依然成立且是刻意要的效果，所以 `location.replace` 保留不改。

登录页用 `useState(() => readLogoutReason() ?? '')` 作初始值显示提示，再用 effect 清除存储。
**读取函数刻意设计为纯读、清除分开**：`StrictMode` 会双调用 `useState` 的 initializer，"消费即清除"的读法会让第二次拿不到值；而在 effect 里同步 `setState` 会被 React 19 的 `react-hooks` 规则判为级联渲染错误（实际 lint 报错过）。

**守卫不需要改**：401 后 `localStorage` 已被清空，守卫下次读到 `null` 自然跳 `/login`。前端**不解析 token 的 `exp` 做提前判断** —— 前端解析出的过期时间不可信（真正校验在后端），为省一次失败请求而引入 JWT 解析代码不值得。

## 六、验证记录

`npx tsc -b --noEmit`、`yarn lint`、`yarn build` 三项全过（build 产物 JS 389 kB / gzip 127 kB）。

浏览器实测用 playwright，移动端视口 390×844。**后端当时未启动**，成功路径用一个严格按后端契约应答的本地 mock 验证（mock 为临时测试工具，已删除，不在仓库内）。

| # | 场景 | 结果 |
|---|------|------|
| 1 | 登录页默认选中「我是消费者」 | ✅ |
| 2 | 页面上不出现账号清单 | ✅ |
| 3 | 账号密码都空提交 | ✅ 两条提示同时显示，不发请求 |
| 4 | 后端未启动时登录 | ✅ 提示「网络或服务异常…」，**不是**「账号或密码错误」；账号密码都保留 |
| 5 | 未登录访问 `/owner` | ✅ 重定向 `/login` |
| 6 | 消费者入口登录老板账号 | ✅ 提示「该账号是老板账号，请切换到老板登录」，账号保留、密码清空 |
| 7 | 切换角色 | ✅ 账号、密码、错误提示全部清空 |
| 8 | 账号带首尾空格 `"  boss1  "` | ✅ 登录成功 |
| 9 | 老板首次进入主页 | ✅ 输入框空 + 引导文案 |
| 10 | 摊位两项都空就保存 | ✅ 两条提示同时显示 |
| 11 | 摊位名称 21 字 | ✅ 提示「摊位名称不能超过 20 个字」 |
| 12 | 摊位名称只输空格 | ✅ 判为必填未填 |
| 13 | 正常保存 | ✅ Toast「保存成功」+ 输入框回填最新值 + 引导文案消失 |
| 14 | 老板访问 `/stalls` | ✅ 跳回 `/owner` |
| 15 | 刷新页面 | ✅ 仍在 `/owner`，摊位数据回填 |
| 16 | 退出登录 + 浏览器后退键 | ✅ 回到 `/login`，后退后仍在 `/login` |
| 17 | 消费者登录 | ✅ 进 `/stalls`，看到 boss1 保存的摊位 |
| 18 | 列表条目点击 | ✅ 无 `clickable` 类，无点击态、无跳转、无弹窗 |
| 19 | 消费者访问 `/owner` | ✅ 跳回 `/stalls` |
| 20 | 已登录访问 `/login` | ✅ 被重定向到自己角色首页 |
| 21 | 排序：boss2 后保存 | ✅ 「李记麻辣烫」排在「老张煎饼」前 |
| 22 | 未填写摊位的 boss3 | ✅ 不出现在列表 |
| 23 | 列表加载失败（杀掉服务） | ✅ 显示「加载失败 / 网络或服务异常」+ 重试按钮，**未降级成空态** |
| 24 | 空列表 | ✅ 显示空态文案，未误显示错误态 |

### JWT 接入轮次（2026-12-03）

`npx tsc -b --noEmit`、`yarn lint`、`yarn build` 三项全过。

**⚠️ 未能联调，原因是后端 8080 跑的是 JWT 改动之前的旧构建。** 用 curl 核对 8080 实测结果：

| 核对项 | 期望（后端文档第七章） | 8080 实际响应 |
|--------|----------------------|--------------|
| 登录响应字段 | 含 `token` | 只有 `accountId` / `account` / `role`，**无 token** |
| `GET /api/stalls/mine` | 200 + `Stall \| null` | `{"code":404,"message":"请求的接口不存在"}` |
| 不带 token 访问受保护接口 | `{"code":401,"message":"请先登录"}` | 404（鉴权未生效） |
| 篡改 token | 401 | 404 |
| 旧路径 `/api/owners/1/stall` | 应已移除 | **仍返回 200 + 数据** |

后端源码侧已确认 JWT 实现到位：`security/`（`JwtService` / `JwtAuthInterceptor` / `AccountPrincipal`）、`config/WebMvcConfig`、`StallController` 的 `@RequestMapping("/api/stalls")` + `/mine` 的 GET/PUT、`SessionDTO.token`、`pom.xml` 的 jjwt 0.13.0 均在，且 `target/classes` 的 class 文件比源码新（已编译）。**是 8080 的 JVM 进程启动于改动之前，加载的仍是旧 class。**

前端代码按后端文档第七章的新契约实现。**需用户重启 8080 后端进程后才能联调**，重启前前端调 `/api/stalls/mine` 会收到 404。

待联调验证的项：登录拿到 token 并持久化、带 token 查存摊位、token 过期跳登录并显示「登录已过期，请重新登录」、缺 token 跳登录并显示「请先登录」、摊位列表免 token 仍可访问。

**MS-1-01 原轮次未验证项**：与真实后端 + MySQL 的联调（后端服务当时未启动）。需求测试要点里「保存后重启后端服务数据仍存在」「老板 A 看不到老板 B 的摊位」属于后端持久化与权限行为，需真实后端才能验证。

## 七、已知事项

### 开发期现象（非缺陷）

- **每个 GET 接口在开发模式下会发两次**：第一次 `net::ERR_ABORTED` 第二次成功。这是 React `StrictMode` 双挂载叠加 `AbortController` 清理的正常结果，生产构建不会重复。说明清理逻辑是生效的
- **playwright 的合成点击偶发不触发 antd-mobile `Button` 的 `onClick`**（元素可点、无遮挡、无 console 报错，但事件未派发；用 `element.click()` 直接派发则正常）。已排查确认：`document.body` 下无残留覆盖层，兼容层创建的 Toast 容器会被正常移除，按钮命中栈顶就是按钮本身。属测试工具与组件库交互问题，不是产品缺陷。写 E2E 脚本时注意这点

### 安全（与后端文档第六章一致）

- ~~登录态里的 `accountId` 直接作为路径参数传给摊位接口，后端完全信任它~~ —— **该缺口已由 JWT 修复（2026-12-03）**。身份放在服务端签名的 token 里，改 token 内容会导致签名校验失败返回 401（后端已实测：把 `sub` 从 1 改成 2 被拒绝）
- token 有效期 3 天，到期后受保护接口返回 401，请求层统一清登录态并跳登录页
- **「退出登录」只是客户端丢掉 token，服务端这枚 token 到期前仍有效** —— 无状态方案的固有限制，本期不做黑名单。这与需求文档「登录状态只有主动退出或清除浏览器数据两种失效途径」不一致，是经用户确认的技术方案
- token 的 payload 只是 Base64 编码，任何人都能解开读取，所以后端只放了 accountId / account / role 三项，无敏感信息
- 固定账号密码公开可查，**本期代码不得部署到任何可被外部访问的环境**
- 账号清单只存在于登录页文件注释，不渲染、不打印
- 真实上线前必须替换为正式账号体系；角色选错的明确提示也必须改回统一的「账号或密码错误」

### 后续需求要动的地方

- 摊位列表本期全量展示无分页，做「附近发现」时必须补分页或按距离截断
- 本期消费者强制登录是临时取舍，做「附近发现」时要回到免登录浏览
- 摊位条目的点击行为留给摊位详情需求

## 八、变更记录

| 日期 | 改动内容 |
|------|----------|
| 2026-12-02 | 初始版本，基于需求文档生成骨架 |
| 2026-12-03 | 实现完成：三个页面 + 路由守卫 + 登录态持久化；回填实际文件清单、登录态方案与 24 项实测记录；落实骨架第七章的资源清理与 `App.css` 去留 |
| 2026-12-03 | 按后端汇总文档第四章配合事项清理：删除 `services/user.ts`、`types/user.ts` 两个死文件（P0-1），补齐 `types/api.ts` 的 code 语义表含 405 与 404 扩展语义（P0-2） |
| 2026-12-03 | **接入 JWT**（后端 MS-1-00 文档第七章）：`Session` 加 token、请求层统一带 `Authorization` 头并处理 401、摊位接口路径改 `/api/stalls/mine` 并去掉 `ownerId`、登录页显示失效原因；安全章节里「后端完全信任 accountId」的缺口标记为已修复。**未联调**：8080 后端为改动前的旧构建，需重启 |
