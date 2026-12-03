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
- 读取时逐字段校验：`accountId` 必须是正整数、`account` 非空字符串、`role` 必须是 `OWNER`/`CUSTOMER` 之一，任一不合法返回 `null`
- `localStorage` 访问全部包 try/catch（隐私模式下可能不可用），写入失败不阻断登录流程
- **不存密码**

## 四、接口调用

与后端文档第三章逐字段一致。

| 方法 | 路径 | 请求 | 响应 `data` | service 函数 |
|------|------|------|------------|--------------|
| POST | `/api/sessions` | `{ account, password, role }` | `Session` | `login()` |
| GET | `/api/owners/{ownerId}/stall` | — | `Stall \| null` | `getMyStall()` |
| PUT | `/api/owners/{ownerId}/stall` | `{ stallName, mainBusiness }` | `Stall` | `saveMyStall()` |
| GET | `/api/stalls` | — | `Stall[]` | `getStallList()` |

- 全部走 `http` 封装，返回已解包的 `data`，组件内不直接 `fetch`
- 账号与摊位字段的 `trim()` 在 service 层统一处理；**密码原样传，不 trim**
- `getMyStall` 的 `null` 原样返回，不在 service 层转成抛错 —— 它表示"摊位还没填写"，是正常状态
- `ownerId` 取登录态里的 `accountId`

### 类型定义

| 类型 | 文件 | 字段 |
|------|------|------|
| `Role` | `types/auth.ts` | `'OWNER' \| 'CUSTOMER'`（字面量联合，不能用 `enum`） |
| `LoginRequest` | `types/auth.ts` | `account: string`、`password: string`、`role: Role` |
| `Session` | `types/auth.ts` | `accountId: number`、`account: string`、`role: Role` |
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

**未验证**：与真实后端 + MySQL 的联调（后端服务当时未启动）。需求测试要点里「保存后重启后端服务数据仍存在」「老板 A 看不到老板 B 的摊位」属于后端持久化与权限行为，需真实后端才能验证。

## 七、已知事项

### 开发期现象（非缺陷）

- **每个 GET 接口在开发模式下会发两次**：第一次 `net::ERR_ABORTED` 第二次成功。这是 React `StrictMode` 双挂载叠加 `AbortController` 清理的正常结果，生产构建不会重复。说明清理逻辑是生效的
- **playwright 的合成点击偶发不触发 antd-mobile `Button` 的 `onClick`**（元素可点、无遮挡、无 console 报错，但事件未派发；用 `element.click()` 直接派发则正常）。已排查确认：`document.body` 下无残留覆盖层，兼容层创建的 Toast 容器会被正常移除，按钮命中栈顶就是按钮本身。属测试工具与组件库交互问题，不是产品缺陷。写 E2E 脚本时注意这点

### 安全（与后端文档第六章一致）

- 登录态里的 `accountId` 直接作为路径参数传给摊位接口，**后端完全信任它**。改一下 `localStorage` 里的数字就能读写别人的摊位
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
