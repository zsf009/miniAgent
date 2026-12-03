# MS-1-01 miniShop-账号登录与角色首页 — 前端开发文档

> 需求文档：`01-doc/01-requirements/MS-1/MS-1-01 miniShop-账号登录与角色首页.md`
> 后端开发文档：`01-doc/02-developer/MS-1/MS-1-01 miniShop-账号登录与角色首页-后端.md`
> 代码根：`/Users/qianqianqian/myWork/java/miniShop-web`
> 状态：**骨架**。本文定文件清单、接口契约、页面职责和交互要点，**具体实现方式由 `ms-developer-fe` 决定**

## 一、实现概述

做三个页面（登录页、老板主页、摊位选择页）、路由配置和登录态管理。

**本期不需要任何新依赖**，所需基础设施在 MS-1-00 已全部就位：

| 能力 | 现状 |
|------|------|
| 请求层 | `src/services/http.ts` — 原生 fetch，解包 `Result<T>`，`ApiError` / `NetworkError` 分离 |
| `/api` 代理 | `vite.config.ts` → `localhost:8080` |
| 路由库 | `react-router` ^7.18.7 **已安装**，但还没有路由配置文件 |
| UI 组件库 | `antd-mobile` ^5.43.0 **已安装**（移动端组件库） |
| React 19 兼容层 | `src/compat/antdMobileReact19.ts`，已在 `main.tsx` 首行引入 |
| 主题 | `src/styles/theme.css`，B 站蓝 / 粉配色，已在 `main.tsx` 引入 |

本期是首个业务需求，要把 `App.tsx` 从**临时主题预览页**（文件注释已写明「首个业务需求落地时整体替换为真实页面」）替换成真实的路由骨架。

## 二、改动文件清单

路径相对 `/Users/qianqianqian/myWork/java/miniShop-web`。

| 文件路径 | 改动类型 | 说明 |
|----------|----------|------|
| `src/types/auth.ts` | 新增 | 角色、登录入参、登录态类型 |
| `src/types/stall.ts` | 新增 | 摊位类型 |
| `src/services/auth.ts` | 新增 | 登录接口函数 |
| `src/services/stall.ts` | 新增 | 摊位接口函数 |
| `src/utils/session.ts` | 新增 | 登录态读写，`src/utils/` 本期首次创建 |
| `src/router/` | 新增 | 路由配置 + 登录态守卫，本期首次创建 |
| `src/pages/login/` | 新增 | 登录页，`src/pages/` 本期首次创建 |
| `src/pages/owner/` | 新增 | 老板主页 |
| `src/pages/stalls/` | 新增 | 摊位选择页 |
| `src/App.tsx` | **重写** | 从主题预览页替换为挂载路由 |
| `src/App.css` | 修改或删除 | 现有内容是主题预览页样式，随 `App.tsx` 一并处理 |
| `src/assets/hero.png` | 待确认 | 主题预览页唯一引用的配图，`App.tsx` 替换后将不再被引用 |
| `src/assets/react.svg`、`vite.svg` | 待确认 | Vite 脚手架遗留，全仓库已无任何引用 |

不改动：`src/services/http.ts`、`src/types/api.ts`、`src/compat/`、`src/styles/theme.css`、`src/index.css`、`src/main.tsx`、`vite.config.ts`、`package.json`。

`src/services/user.ts`、`src/types/user.ts` 是 MS-1-00 产物，本期不用也不删。

## 三、页面与路由

### 3.1 路由设计

| 路径 | 页面 | 可访问条件 |
|------|------|-----------|
| `/login` | 登录页 | 未登录。已登录时访问要重定向到对应首页 |
| `/owner` | 老板主页 | 已登录且角色为 `OWNER` |
| `/stalls` | 摊位选择页 | 已登录且角色为 `CUSTOMER` |
| 其他路径 | — | 按登录态与角色重定向到上面三者之一 |

守卫规则（对应需求文档的异常场景）：

| 情况 | 结果 |
|------|------|
| 未登录访问 `/owner` 或 `/stalls` | 重定向 `/login` |
| 消费者访问 `/owner` | 重定向 `/stalls` |
| 老板访问 `/stalls` | 重定向 `/owner` |
| 已登录访问 `/login` | 重定向到自己角色的首页 |

- 登录态初始值从本地存储读取，保证刷新后仍停在当前页
- 退出登录后清除登录态并回到 `/login`，且**不能用后退键回到首页内容**（需求文档要求，用重定向而非 push 实现）

### 3.2 组件职责

| 位置 | 组件 | 职责 |
|------|------|------|
| `src/App.tsx` | `App` | 挂载路由 |
| `src/router/` | 路由配置 + 守卫 | 登录态与角色的访问控制、重定向 |
| `src/pages/login/` | `LoginPage` | 角色选择 + 账号密码表单 + 错误提示 |
| `src/pages/owner/` | `OwnerHomePage` | 加载并编辑自己的摊位信息 + 退出 |
| `src/pages/stalls/` | `StallListPage` | 摊位列表 + 空态 + 退出 |

一个文件一个组件。三个页面都不复杂，暂不抽公共组件；若退出按钮出现重复，再抽到 `src/components/`。

> **账号清单注释**：在登录页组件文件顶部用注释列出 5 个账号、密码和角色，方便开发和演示时查阅。只是注释，**不渲染到页面上**。

### 3.3 UI 实现约定

页面用 `antd-mobile` 组件搭，**不要手写一套平行的表单和列表样式**——那会和已有主题体系冲突。

| 页面元素 | 建议的 antd-mobile 能力 |
|----------|------------------------|
| 角色选择 | 分段控件或单选组（两个并列选项，当前选中要明显） |
| 账号密码表单 | 表单 + 输入框，密码框用密码类型 |
| 提交按钮 | 按钮的 loading / disabled 态 |
| 成功与错误提示 | 轻提示（命令式调用，兼容层已处理 React 19） |
| 摊位列表 | 列表组件 |
| 空态与加载失败 | 空状态组件 + 重试操作 |
| 加载中 | 骨架屏或加载指示 |

- 配色用 `src/styles/theme.css` 里已定义的 CSS 变量（`--ms-color-brand`、`--ms-color-page-bg` 等），**不要新写硬编码色值**
- 命令式组件（轻提示、对话框）可直接用，React 19 兼容层已在 `main.tsx` 首行引入
- 引入 CSS Module / Tailwind 前必须先问用户；普通 CSS 文件配合主题变量即可

### 3.4 登录态存储

`src/utils/session.ts` 提供读、写、清除三个能力。

- 用 `localStorage`（关标签页不丢，符合需求文档「关闭标签页后仍保持登录」）
- 读取时必须校验字段合法性，内容损坏返回「无登录态」而不是抛错
- **不存密码**

## 四、接口调用

> ⚠️ 本章与后端开发文档第三章**必须逐字段一致**。

| 方法 | 路径 | 请求 | 响应 `data` | service 函数 |
|------|------|------|------------|--------------|
| POST | `/api/sessions` | `{ account, password, role }` | `{ accountId, account, role }` | `login` |
| GET | `/api/owners/{ownerId}/stall` | — | `Stall` 或 `null` | `getMyStall` |
| PUT | `/api/owners/{ownerId}/stall` | `{ stallName, mainBusiness }` | `Stall` | `saveMyStall` |
| GET | `/api/stalls` | — | `Stall[]` | `getStallList` |

- 全部走 `http` 封装，返回已解包的 `data`，组件内不直接 `fetch`
- **`getMyStall` 返回 `null` 是正常情况**（摊位还没填写），不要在 service 层转成抛错

### 类型字段对应

`src/types/auth.ts`：

| 类型 | 字段 |
|------|------|
| `Role` | 字符串字面量联合：`'OWNER'` / `'CUSTOMER'`。**不能用 `enum`**（`erasableSyntaxOnly: true`） |
| `LoginRequest` | `account: string`、`password: string`、`role: Role` |
| `Session` | `accountId: number`、`account: string`、`role: Role` |

`src/types/stall.ts`：

| 类型 | 字段 |
|------|------|
| `Stall` | `id: number`、`ownerId: number`、`stallName: string`、`mainBusiness: string`、`updatedAt: string` |
| `StallSaveRequest` | `stallName: string`、`mainBusiness: string` |

> `updatedAt` 后端是时间类型，序列化成字符串。本期前端**不展示它**，但类型要声明成 `string` 而非 `Date`——JSON 里它就是字符串，声明成 `Date` 会在运行时骗过类型检查。

字段名与后端 DTO 一一对应，`camelCase`。类型导入一律 `import type`。

## 五、交互要点

完整交互规则、异常场景和校验文案见需求文档第三章，以下是容易做错的地方。

### 登录页

- 角色初始选中「消费者」，消费者不用手动点选就能直接登录
- **切换角色时清空账号、密码、所有错误提示**
- 登录按钮始终可点击，提交期间置 loading 防重复提交
- 本地校验：账号去空格后为空 → 提示「请输入账号」；密码为空 → 提示「请输入密码」；**两项都空时两条提示同时显示**，不发请求
- 提交时账号去首尾空格，**密码原样传不去空格**
- 业务错误（`ApiError`）直接展示后端文案，**所有登录失败统一清空密码框、保留账号框**。
  > ⚠️ **不要按 message 文本区分「密码错」和「角色选错」**（例如匹配「请切换到」字样）。两者都是 `code=400`，靠文案匹配会在后端改文案时静默失效。统一处理在体验上也没有损失：角色选错后用户必然要切换角色，而切换角色会清空全部输入
- 网络错误（`NetworkError`）提示网络或服务异常，**绝不能提示「账号或密码错误」**——那会让用户以为是自己填错了

> 后端的空值文案是「账号不能为空」「密码不能为空」，前端本地校验文案是「请输入账号」「请输入密码」。两者**刻意不同且都正确**：前端拦在发请求之前，用引导式语气；后端文案是兜底，正常流程下用户看不到。

### 老板主页

- 挂载时加载自己的摊位，加载期间显示加载中
- 摊位为 `null` → 输入框留空 + 引导文案（告诉老板填好后消费者才能看到）
- 摊位已有 → 输入框预填当前值
- 保存按钮始终可点击，提交期间置 loading
- 本地校验：去空格后为空 → 必填提示；长度 > 20 → 超长提示；**两项都为空时两条提示同时显示**（与登录页一致）
- 保存成功 → 用接口返回的最新值刷新显示 + 成功提示
- 保存失败 → **保留已填内容**，不清空，不显示成功提示
- 加载失败 → 给重试入口，**不要显示成「摊位未填写」**，那会让老板以为数据丢了

### 摊位选择页

- 加载期间显示加载中，**不显示空白也不显示空态**
- 列表项 `key` 用摊位 `id`，摊位名称比主营业务更醒目
- 空列表 → 空态文案并说明原因（还没有老板填写摊位信息）
- 加载失败 → 显示网络或服务异常 + 重试入口，**绝不降级成空态**。服务挂了显示「暂无摊位」会让人误判平台没有商家
- 摊位条目**不绑定点击事件**，不加点击反馈样式，更不要弹「功能开发中」

## 六、注意事项

### 安全

- 登录态里保存 `accountId`，调摊位接口时作为路径参数传给后端，**后端完全信任它**。改一下本地存储里的数字就能操作别人的摊位。详见后端文档第六章。本期代码不得部署到任何可被外部访问的环境
- 账号清单只写在登录页文件注释里，不渲染到页面
- 不把密码写进本地存储、不打印到控制台

### 代码约束（来自 skill `ms-coding-standards` 与现有 tsconfig）

- 函数组件 + hooks；React 19 下不用 `forwardRef`；禁止 `any`
- `noUnusedLocals` / `noUnusedParameters` 开启，未使用的变量直接构建失败
- `erasableSyntaxOnly: true`，**不能用 `enum`**
- 无路径别名，只能用相对路径
- 组件文件只导出组件（`react-refresh` 规则），常量和工具放单独文件
- 替换 `App.tsx` 后注意清理不再被引用的导入，否则构建会因未使用变量失败

### 校验命令（三个都要过）

```bash
cd /Users/qianqianqian/myWork/java/miniShop-web && npx tsc -b --noEmit
cd /Users/qianqianqian/myWork/java/miniShop-web && npm run lint
cd /Users/qianqianqian/myWork/java/miniShop-web && npm run build
```

### 联调前置

MySQL 已启动、后端已启动在 8080。后端未启动时前端应提示网络异常——这本身是需求文档的测试项，可顺便验证。

## 七、待确认事项

1. **资源清理**：`src/assets/hero.png` 在 `App.tsx` 替换后不再被引用；`react.svg`、`vite.svg` 已经零引用。三者是否一并删除
2. **`src/App.css` 的去留**：现有内容是主题预览页样式，是清空复用还是删除后各页面自带样式文件

## 八、变更记录

| 日期 | 改动内容 |
|------|----------|
| 2026-12-02 | 初始版本，基于需求文档生成骨架 |
