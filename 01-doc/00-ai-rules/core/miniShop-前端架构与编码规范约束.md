# miniShop - 前端架构与编码规范约束

> 代码仓库：`/Users/qianqianqian/myWork/java/miniShop-web`
> 文档性质：`[现状]` 部分严格来自代码；`【待落地】` 部分是目标约定，代码中尚不存在，首个需求落地后由 `ms-developer-fe` 回填。
> **整体结论：对接基础设施（`/api` 代理 + `Result` 解包请求层 + 类型定义）已落地（MS-1-00）；移动端 UI 库 antd-mobile 与 react-router 已装入并实测可用（含必需的 React 19 兼容层）；页面、路由配置、移动端样式基座仍为空白。**

## 一、技术栈与版本 [现状]

| 项 | package.json 声明 | 实际安装 |
|----|------------------|---------|
| 构建工具 | Vite `^8.0.12` | 8.4.0 |
| 框架 | React `^19.2.6` + react-dom `^19.2.6` | 19.3.1 |
| 语言 | TypeScript `~6.0.2` | 6.0.3 |
| UI 组件库 | antd-mobile `^5.43.0` | 5.43.0 |
| 路由 | react-router `^7.18.7` | 7.18.7 |
| 模块类型 | ESM（`package.json` 中 `"type": "module"`） | — |
| Lint | ESLint `^10.3.0`（Flat Config） | — |
| package name | `my-app`（脚手架默认，未改为业务名） | — |

**形态**：移动端 H5（竖屏为主），不是桌面 Web。

**包管理器：yarn 1.22.22（classic）**，用户已明确。⚠️ 仓库里 `package-lock.json` 仍在，需删除以免解析漂移（`yarn add` 每次都会警告）。

> ⚠️ yarn 1 classic **不强制** `peerDependencies`，不兼容的依赖也会放行只给警告。引入依赖前必须手动核对 `npm view <包> peerDependencies engines`，不能指望安装器拦截。

### 运行环境约束（踩过坑，务必先看）

| 项 | 值 | 影响 |
|----|----|------|
| 本机 Node | **20.20.2** | 卡住了一部分新版依赖 |
| Vite 8.4.0 要求 | `^20.19.0 \|\| >=22.12.0` | 当前 20.20.2 刚好满足，几乎在下限 |
| react-router 8.5.3 要求 | `node >=22.22.0` | **装不上**，`yarn add` 直接报 `incompatible module` 失败 |
| react-router 7.18.7 要求 | `node >=20.0.0` | 因此只能用 7.x |

升级到 react-router 8.x 的前提是先把 Node 升到 22.22+，属环境级改动，需用户决定。

生产依赖：`react`、`react-dom`、`antd-mobile`、`react-router`。

开发依赖：`vite`、`@vitejs/plugin-react` `^6.0.1`、`typescript`、`@types/node`、`@types/react`、`@types/react-dom`、`eslint`、`@eslint/js`、`typescript-eslint`、`eslint-plugin-react-hooks`、`eslint-plugin-react-refresh`、`globals`。

## 二、现有文件清单 [现状]

| 文件 | 职责 |
|------|------|
| `src/main.tsx` | 入口，`createRoot` 挂载 `#root`，`<StrictMode>` 包裹 `<App />`，引入 `index.css` 与 `styles/theme.css`；**第一行引入 antd-mobile 的 React 19 兼容层** |
| `src/App.tsx` | 仅挂载 `<AppRouter />` |
| `src/compat/antdMobileReact19.ts` | antd-mobile v5 + React 19 兼容层（见第十一章），副作用模块 |
| `src/router/AppRouter.tsx` | 路由表：`/login`、`/owner`、`/stalls`、`/stallDetails`、`*`。**对象写法 `createBrowserRouter` + `RouterProvider`，见 11.6** |
| `src/router/RequireRole.tsx` | 角色守卫，未登录或角色不符则 `<Navigate replace>` |
| `src/router/RequireLogin.tsx` | 登录守卫，任意已登录角色可通过（`/stallDetails` 用，消费者与老板都要能进） |
| `src/router/GuestOnly.tsx` | 已登录访问 `/login` 时重定向到对应首页 |
| `src/router/RootRedirect.tsx` | 未知路径按登录态兜底重定向 |
| `src/pages/login/LoginPage.tsx` + `.css` | 登录页（角色选择 + 账号密码表单） |
| `src/pages/owner/OwnerHomePage.tsx` + `.css` | 老板主页（摊位信息编辑 + 「管理菜品」入口） |
| `src/pages/stalls/StallListPage.tsx` + `.css` | 摊位选择页（列表 / 空态 / 错误态，条目点击进详情） |
| `src/pages/stallDetails/` | 店铺详情页（菜品浏览 + 老板本人可新增分组与菜品），一页两态。目录结构见 5.1 |
| `src/services/http.ts` | 请求层：`request` / `http`、`ApiError`、`NetworkError`（见第七章） |
| `src/services/auth.ts` | `login()` |
| `src/services/stall.ts` | `getMyStall()` / `saveMyStall()` / `getStallList()` / `getStallDetails()` |
| `src/services/product.ts` | `createCategory()` / `createProduct()` |
| `src/types/api.ts` | `Result<T>` 类型 + code 语义表 |
| `src/types/auth.ts` | `Role` / `LoginRequest` / `Session` |
| `src/types/stall.ts` | `Stall` / `StallSaveRequest` |
| `src/types/product.ts` | `Product` / `ProductCategory` / `ProductCategorySummary` / `StallDetails` / 两个请求类型。**`price` 是 `string`，见 6.1** |
| `src/utils/session.ts` | 登录态（含 JWT token）读写清除 + `readToken()` + 登录失效原因的读写 + `homePathOf()`，基于 `localStorage` / `sessionStorage` |
| `src/styles/theme.css` | B 站蓝/粉主题变量（见第十一章） |
| `src/vite-env.d.ts` | `vite/client` 引用 + `VITE_API_BASE_URL` 类型声明 |
| `src/index.css` | 移动端全局基座 |
| `index.html` | HTML 模板，title 为 `miniShop`，含移动端 viewport 与 `theme-color` |
| `public/` | `favicon.svg`（脚手架自带，待换成业务 logo） |

`src` 下**不存在**：`components/`、`store/`、`hooks/`。页面都不复杂暂未抽公共组件；登录态用 `localStorage` 直读，未引入全局状态方案。

> 已删除的文件：`src/services/user.ts`、`src/types/user.ts`（后端 User 全链路已删，`/api/users` 现返回 `code=404`）；`src/App.css`、`src/assets/`、`public/icons.svg`（主题预览页与 Vite 脚手架遗留）。

## 三、构建与检查命令 [现状]

包管理器为 **yarn 1.22.22**。

| 命令 | 作用 |
|------|------|
| `yarn dev` | `vite` — 启动开发服务器 |
| `yarn build` | `tsc -b && vite build` — 先类型检查（Project References），再打包 |
| `yarn lint` | `eslint .` — 全量 Lint |
| `yarn preview` | 预览生产构建产物 |

**改完代码必须跑 `yarn build` 和 `yarn lint`**，两者都通过才算完成。`build` 包含 `tsc -b`，类型错误会直接导致构建失败。单独跑类型检查用 `npx tsc -b --noEmit`。

> ⚠️ 类型检查和 lint **发现不了** antd-mobile 命令式组件在 React 19 下静默失效的问题（见 11.1）。涉及 Toast / Dialog 这类组件时必须起 dev server 用 playwright 实际点开验证。

⚠️ `package-lock.json` 仍在仓库中，与 `yarn.lock` 并存，`yarn add` 每次都会警告解析不一致。已定用 yarn，需删除 `package-lock.json`（lock 文件在 `ms-developer-fe` 禁改范围内，由用户执行）。

## 四、TypeScript 与 Lint 约束 [现状]

`tsconfig.json` 采用 Project References 模式（`files: []` + `references`），拆为：

- `tsconfig.app.json` — 应用源码 `src`
- `tsconfig.node.json` — 构建脚本 `vite.config.ts`

关键编译选项：

| 选项 | 值 | 对写法的影响 |
|------|----|-------------|
| `target` | es2023 | — |
| `module` / `moduleResolution` | esnext / bundler | 走打包器解析规则 |
| `allowImportingTsExtensions` | true | **允许 import 带 `.ts` / `.tsx` 扩展名**，`main.tsx` 现状就写的是 `import App from './App.tsx'` |
| `verbatimModuleSyntax` | true | **类型导入必须写 `import type { Foo } from '...'`**，否则报错 |
| `moduleDetection` | force | 每个文件都是模块 |
| `noEmit` | true | 类型检查不产出文件，产物由 Vite 打包 |
| `skipLibCheck` | true | 不检查依赖的声明文件 |
| `noUnusedLocals` / `noUnusedParameters` | true | 未使用的变量和参数会构建失败 |
| `erasableSyntaxOnly` | true | 禁用 enum、构造器参数属性等需要运行时代码的 TS 语法 |
| `noFallthroughCasesInSwitch` | true | switch 必须 break / return |
| `paths` | 未配置 | **当前没有 `@/` 别名**，只能用相对路径 |

两个 tsconfig 的差异：

| 选项 | `tsconfig.app.json` | `tsconfig.node.json` |
|------|---------------------|----------------------|
| `include` | `["src"]` | `["vite.config.ts"]` |
| `lib` | `["ES2023", "DOM"]` | `["ES2023"]` |
| `types` | `["vite/client"]` | `["node"]` |
| `jsx` | `react-jsx`（不需手动 `import React`） | 未配置 |

其余编译选项两者一致（`tsBuildInfoFile` 各自独立指向不同缓存文件）。

> ⚠️ 现有两个源文件代码风格不一致：`main.tsx` 用单引号、无行尾分号；`App.tsx` 用双引号、带分号。仓库没有 Prettier 配置，ESLint 也未开风格规则。新增代码的引号与分号风格需用户确认后统一，或引入 Prettier 统一处理。

ESLint 为 Flat Config（`defineConfig` + `globalIgnores(['dist'])`），作用于 `**/*.{ts,tsx}`，扩展 `js.recommended`、`typescript-eslint.recommended`、`react-hooks.flat.recommended`、`react-refresh.vite`，globals 为 `globals.browser`。

`react-refresh.vite` 规则要求：组件文件只导出组件，常量和工具函数放单独文件，否则 HMR 规则告警。

## 五、目录结构 [现状]

```
src/
├── pages/          ✅ 一个目录一个页面（login / owner / stalls），各自带 .tsx + .css
├── router/         ✅ 路由表 AppRouter + 三个守卫组件
├── services/       ✅ 请求层与接口函数，按资源拆文件（http.ts、auth.ts、stall.ts）
├── types/          ✅ 与后端对应的类型定义（api.ts、auth.ts、stall.ts）
├── utils/          ✅ 纯函数工具（session.ts）
├── styles/         ✅ 主题变量（theme.css）
├── compat/         ✅ 第三方库兼容层（antdMobileReact19.ts），副作用模块
├── components/     ❌ 待建 — 跨页面复用组件，出现重复再抽
├── hooks/          ❌ 待建 — 自定义 hooks
├── vite-env.d.ts   ✅ 环境变量类型声明
├── App.tsx         ✅ 仅挂载路由
└── main.tsx        ✅ 入口
```

> ⚠️ 接口函数目录最终定为 `services/`（本文初版写的 `api/` 作废），与 `ms-developer-fe` 规范一致。
> `compat/` 放"为绕开第三方库缺陷而存在"的代码，每个文件必须注明问题、方案和**移除条件**，避免长期沉淀为无人敢删的黑魔法。

### 5.1 页面与组件的文件组织 [现状 · 2026-12-08 用户定稿]

**`pages/` 下只放路由级页面，子组件下沉到页面目录内的 `components/`。每个页面和每个组件都是一个以其名字命名的文件夹，内含 `index.tsx` + `index.less`，两者视为一体。**

```
src/pages/stallDetails/
├── index.tsx                          路由级页面本体
├── index.less                         页面级样式
└── components/
    ├── CategorySection/{index.tsx,index.less}
    ├── ProductItem/{index.tsx,index.less}
    ├── CategoryFormPopup/{index.tsx,index.less}
    └── ProductFormPopup/{index.tsx,index.less}
```

配套约定：

| 项 | 约定 |
|----|------|
| 引用方式 | `import CategorySection from './components/CategorySection'`，解析到文件夹下的 `index.tsx` |
| 样式归属 | 每个 `index.tsx` 引入**自己目录下**的 `index.less`，组件样式不写在页面级文件里 |
| 类名前缀 | 每个组件用自己的前缀（如 `category-section-*`），less 用嵌套语法包在根类作用域内，不与别处冲突 |
| 何时抽到全局 `src/components/` | 跨页面复用才抽，出现重复再抽；只一个页面用就留在该页面的 `components/` 下 |

⚠️ 本文此前（2026-12-02 初版）写的是「页面目录内的组件文件名用 PascalCase 与组件同名，不用 `index.tsx`」，该约定已于 2026-12-08 由用户推翻，以上为现行约定。`login` / `owner` / `stalls` 三页仍是 `XxxPage.tsx` + `XxxPage.css` 的旧形态，**未迁移**，下次改动这些页面时再对齐。

## 六、组件与 hooks 写法约定 [现状]

- 函数组件 + hooks，不写 class 组件
- props 用 `interface` 定义并显式导出类型，类型导入写 `import type`
- 一个文件一个组件，文件名与组件名一致（PascalCase）
- **React 19 下不用 `forwardRef`**（ref 已可直接作为 prop）
- **开启 strict，禁止 `any`**
- hooks 文件名 `useXxx.ts`，只在组件顶层或其他 hook 中调用
- 组件内不直接写 fetch，接口调用统一走 `src/services/` 下的函数
- 列表渲染的 `key` 用业务唯一标识，不用数组下标
- 异步状态三件套（loading / error / data）显式处理，列表需处理空态
- 样式用 `.less`（Vite 内置支持，`less` 已在 devDependencies）；**引入 CSS Module / Tailwind 前必须先问用户**
- 金额不用浮点直接运算，以「分」为整数单位计算（需要 `big.js` 这类库要先问用户）

### 6.1 金额字段的类型约定 [现状 · 2026-12-08]

**前提：金额计算一律由后端负责，前端只展示。**

| 项 | 约定 |
|----|------|
| 前端类型 | **`string`**，如 `"8.00"`。不用 `number` |
| 展示 | 原样输出（`¥{price}`），**不做 `toFixed`** —— 那会先把字符串转成浮点 |
| 提交 | 原样传字符串，不做数值转换 |
| 后端配合 | `BigDecimal` 字段经 Jackson 统一序列化为字符串（全局 `serializerByType(BigDecimal.class, ToStringSerializer.instance)`），保证固定两位小数 |
| 校验 | 用正则校验字符串，**不用 `parseFloat` 比较大小**。参考 `ProductFormPopup` 的 `PRICE_PATTERN` + 排零判定 |

为什么不用 `number`：`JSON.parse` 会把 JSON 数字 `8.00` 解析成 JS 的 `8`（双精度浮点不存在尾随零），展示成「¥8」；更重要的是 `string` 类型让「前端不做金额计算」这条规则由编译器保证 —— 写 `p1 + p2` 得到 `"8.0012.00"` 一眼就错，而 `number` 会静默算出 `20.000000000000004`。完整决策依据见 `01-doc/02-developer/MS-1/MS-1-02 miniShop-店铺菜品管理-前端.md` 7.2。

## 七、请求层封装 [现状]

> 落地于 MS-1-00，文件 `src/services/http.ts`、`src/types/api.ts`。开发文档：`01-doc/02-developer/MS-1/MS-1-00 miniShop-前后端对接基础设施-前端.md`

后端全部接口返回 `Result<T>`（`{ code, message, data }`），且异常情况下 HTTP 状态码仍是 200，业务结果由 `code` 表达。请求层按 `code` 判断成败，不看 HTTP 状态。

**请求库：原生 `fetch`**，零新依赖。若后续改用 axios，只需重写 `http.ts`，service 层与调用方不受影响。

`src/types/api.ts`：

```ts
export interface Result<T> {
  code: number
  message: string
  data: T
}
```

`src/services/http.ts` 对外导出：

| 导出 | 形态 | 说明 |
|------|------|------|
| `request<T>(method, path, options?)` | 函数 | 核心实现，返回已解包的 `data` |
| `http` | 对象 | `get` / `post` / `put` / `del` 四个薄封装 |
| `ApiError` | class | `code !== 200`，带 `code` 与后端 `message` |
| `UnauthorizedError` | class | `code === 401`，继承 `ApiError`。登录态失效 |
| `NetworkError` | class | 请求未到达、超时、响应非 `Result` 结构 |
| `RequestOptions` | interface | `params?` / `body?` / `signal?` / `timeout?` |

行为约定：

1. `code === 200` → 返回 `data`；否则抛 `ApiError(code, message)`
2. 业务失败与网络失败用两个错误类型区分，上层分别提示：400 / 404 展示后端 `message`，500 展示通用失败提示，`NetworkError` 展示网络异常
3. 默认超时 10s（`AbortSignal.timeout`），调用方 `signal` 用 `AbortSignal.any` 与超时信号合并；主动取消时原生 `AbortError` 原样抛出
4. 基地址 `import.meta.env.VITE_API_BASE_URL ?? ''`，开发期为空走代理
5. `params` 中 `null` / `undefined` 的键自动忽略
6. 接口函数按资源拆到 `src/services/<资源>.ts`，返回明确 TS 类型；组件内禁止直接 `fetch`
7. **所有请求统一附带 `Authorization: Bearer <token>`**（token 取自 `utils/session.ts`）。白名单路径带了也无害，逐个判断要不要带反而容易漏
8. **`code === 401` 由请求层统一处理**：清本地登录态 + 把失效原因写入 `sessionStorage` + `location.replace('/login')` + 抛 `UnauthorizedError`。页面不各自处理 401

## 八、`/api` 代理配置 [现状 · 2026-12-08 订正]

后端跑在 **`localhost:90`**（`server.port=90`），context-path 为 `/api`，Controller 前缀为 `/minishop`，且**后端没有 CORS 配置**，开发期必须走代理。

> ⚠️ 本文此前写的 target `8080` 与路径示例 `/api/stalls/...` 都已过期。实际前缀是 **`/api/minishop`**（见 `http.ts` 的 `REL_PATH` 常量），完整路径形如 `/api/minishop/stalls`。

`vite.config.ts` 现状：

```ts
export default defineConfig({
  plugins: [react()],
  server: {
    proxy: {
      '/api': {
        target: 'http://localhost:90',
        changeOrigin: true,
      },
    },
  },
})
```

约束：前端代码只写相对路径，**不得出现 `http://localhost:90` 这类硬编码地址**。service 层传给 `http` 的 path 不含前缀（如 `'/stalls/mine'`），`REL_PATH` 由 `http.ts` 统一拼。

> `/api/users`、`/api/users/{id}`、`/hello` 均已随后端 User 全链路删除而移除，不要再作为示例引用。

后端未启动时代理返回 502，请求层抛 `NetworkError`。

生产环境的接口地址策略（同域部署还是走 `VITE_API_BASE_URL`）待部署方案确定后补充；`paths` 别名仍未配置，只能用相对路径。

## 九、能力现状

| 能力 | 现状 | 落地前需确认 |
|------|------|-------------|
| 请求层 | ✅ `src/services/http.ts`，原生 fetch + `Result` 解包 | 是否改用 axios（替换面仅 `http.ts`） |
| `/api` 代理 | ✅ `vite.config.ts` → `localhost:8080` | — |
| API 类型定义 | ✅ `src/types/api.ts`（含 code 语义表）、`auth.ts`、`stall.ts`、`product.ts` | — |
| 环境变量 | ✅ `VITE_API_BASE_URL`（类型已声明，暂无 `.env` 文件） | 生产接口地址策略 |
| UI 组件库 | ✅ antd-mobile 5.43.0 + React 19 兼容层（第十一章） | 主色与是否保留暗色模式 |
| 路由库 | ✅ react-router 7.18.7，`src/router/` 已建（路由表 + 3 个守卫 + 1 个兜底重定向） | — |
| 移动端样式基座 | ❌ 仍是桌面脚手架（`#root` 固定 1126px） | 主色定稿后重写，见 11.5 |
| 状态管理 | ❌ 仅组件内 `useState`（四个页面都够用） | 是否需要全局状态方案 |
| 路径别名 | ❌ `paths` 未配置 | 是否加 `@/` |
| 鉴权 | ✅ JWT，请求层统一带 token 并处理 401（见第十二章） | — |
| 全局错误提示 | ❌ 由调用方 catch（401 已统一处理） | 是否用 antd-mobile `Toast` 统一封装 |
| 测试框架 | ❌ 无 Vitest / Testing Library（目前靠 Playwright 手测） | — |
| 自定义样式方案 | ✅ **`.less`**（Vite 内置支持，`less@^4.9.1` 已装）。按组件分域，见 5.1 | — |

## 十、依赖引入的硬性规则

**引入任何新依赖前必须先与用户确认，不自行决定。** 脚手架阶段每一个新依赖都会定下长期技术选型，不能在实现某个需求时顺手定下。

当前选型状态：

| 选型 | 状态 |
|------|------|
| 包管理器 | ✅ 已定：**yarn 1.22.22**，用 `yarn add`，不要混用 npm |
| 请求库 | ✅ 已定：原生 `fetch`（MS-1-00 落地，零新依赖） |
| UI 组件库 | ✅ 已定：**antd-mobile 5.43.0**（移动端 H5，含必需的 React 19 兼容层） |
| 路由库 | ✅ 已定：**react-router 7.18.7**（受 Node 20 限制，8.x 需 Node ≥22.22） |
| 状态管理 | ❌ 未定（当前仅组件内 `useState`，四个页面都够用） |
| 样式方案 | ✅ 已定：**`.less`**（Vite 内置支持，`less` 已在 devDependencies，零新增依赖）。按组件分域，见 5.1 |
| 路径别名 `@/` | ❌ 未定 |

UI 库选型时的候选对比（实测自 npm registry，2026-12-02）：

| 库 | 版本 | React 19 peerDeps | 最近发布 | 结论 |
|----|------|-------------------|---------|------|
| antd-mobile | 5.43.0 | 显式 `^19.0.0` | 2026-09-14 | **选用**（运行时仍需兼容层，见 11.1） |
| zarm | 3.4.2 | 显式 `^19.0.0` | 2026-07-18 | 备选，生态与文档较弱 |
| @arco-design/mobile-react | 2.39.1 | 仅 `>=16.9.0` | 2026-06-03 | 未显式支持 19 |
| @nutui/nutui-react | 4.0.0 | 仅到 `^18.0.0` | 2026-12-02 | 排除，npm 侧装不上 |
| react-vant | 3.3.5 | `>=16.14.0` | 2024-05 | 排除，两年半未更新 |

> ⚠️ **`peerDependencies` 声明支持不等于运行时可用** —— antd-mobile 就是反例（见 11.1）。引入 UI 类依赖后必须起 dev server 实测核心交互，不能只看"装得上、编译过"。
> ⚠️ yarn 1 classic 不强制 `peerDependencies`，不兼容依赖也会放行。引入前手动核对 `npm view <包> peerDependencies engines`。

同时不得绕过锁文件手工改 `package.json` 版本号。`package-lock.json` 需删除（已定用 yarn），lock 文件由用户执行删除。

## 十一、移动端 H5 与 antd-mobile 约定 [现状]

### 11.1 ⚠️ antd-mobile v5 + React 19 兼容层（必读）

**问题**：antd-mobile 5.43.0 的 `peerDependencies` 声明支持 `react@^19`，**但运行时并不真正支持**。它的命令式组件（`Toast`、`Dialog`、`Modal`、`ActionSheet` 等走 `renderToBody` 挂到 `document.body` 的那一类）默认渲染实现是 rc-util 的 `ReactDOM.render`，而该 API 在 React 19 已移除。

**实测表现**（React 19.3.1 + playwright 验证）：点击触发 `Toast.show` 后组件**完全不渲染**，控制台只打印一条
`[Compatible] antd-mobile v5 support React is 16 ~ 18.`
非命令式组件（Button、List、Stepper、SwipeAction、SafeArea）不受影响，正常渲染。

**方案**：`src/compat/antdMobileReact19.ts` 用 antd-mobile 官方逃生舱 `unstableSetRender` 注入基于 `createRoot` 的渲染实现，零新增依赖（不需要 `@ant-design/v5-patch-for-react-19`）。同一 container 复用同一个 `Root`，卸载前让出一个微任务。

**硬性要求**：

1. `main.tsx` **第一行**引入该兼容层，必须在任何命令式调用之前
2. 不要删除该文件，否则 Toast / Dialog 静默失效，**不报错、不崩溃**，极难排查
3. `unstableSetRender` 被官方标为 `@deprecated`，下个大版本会移除。**移除条件**：antd-mobile 发布原生支持 React 19 的版本后删掉本文件并回归实测
4. 新用到其它命令式组件（`ActionSheet`、`ImageViewer` 等）时，必须实际点开验证一次，不要假定兼容层覆盖所有场景

**已实测结清的组件**：

| 组件 | 用法 | 结论 | 实测于 |
|------|------|------|--------|
| `Toast` | 命令式 `Toast.show` | ✅ 兼容层生效，正常渲染 | MS-1-01 |
| `Popup` | **声明式**（`visible` + children） | ✅ 正常渲染。声明式不走 `renderToBody`，不受该缺陷影响 | MS-1-02 |

`Dialog` / `Modal` / `ActionSheet` 的命令式用法仍未实测。

**验证方式**（改动兼容层或升级 antd-mobile 后必跑）：起 dev server，用 playwright 点击触发 Toast 和 Dialog，确认 DOM 中出现内容且 console 零 error。仅跑 `tsc` 和 `lint` **发现不了**这个问题。

### 11.2 主题定制

antd-mobile 主题走 CSS 变量，覆盖变量即可，不改组件代码、不需要 less 编译：

| 变量 | 默认值 |
|------|--------|
| `--adm-color-primary` | `#1677ff` |
| `--adm-color-text` | `#333333` |
| `--adm-border-color` | `#eeeeee` |
| `--adm-font-size-main` | `13px` |

（以上为实测 computed style 值。）项目主色方案见第九章「待决策」，定稿后在全局样式里统一覆盖。

### 11.3 按需加载与体积

antd-mobile 的 `module` 指向 `es/index.js` 且 `sideEffects` 配置完整，**从主入口 `import { Button } from 'antd-mobile'` 即可 tree-shaking**，不需要配 babel-plugin-import。组件 CSS 由 ESM 构建自动引入，无需手动 import 样式文件。

实测：仅引入兼容层（未使用任何组件）时，`yarn build` 产物中零 antd-mobile 组件代码，构建报告 JS 232.80 kB（gzip 72.62 kB）、CSS 6.36 kB（gzip 2.17 kB）。该基线含 react + react-dom + react-router。

### 11.4 写法约束

- **`Button` 的 `onClick` 签名是 `(e) => void | Promise<void>`**，比原生 DOM 更严格。`onClick={() => Toast.show(...)}` 会类型报错（`Toast.show` 返回 `ToastHandler`），必须用花括号包住：`onClick={() => { Toast.show(...) }}`；`Dialog.confirm` 返回 `Promise<boolean>`，用 `void` 操作符或 `await`
- 路由用 `react-router` 7，**从 `react-router` 导入，不是 `react-router-dom`**（v7 起单包）
- 移动端适配：px 直出 + flex / 响应式，不引入 vw 等比缩放插件
- 刘海屏安全区用 antd-mobile 的 `<SafeArea position="top" | "bottom" />` 组件，不手写 `env(safe-area-inset-*)`

### 11.6 路由写法：对象写法（data mode）[现状 · 2026-12-09]

**路由表用 `createBrowserRouter` + `<RouterProvider>` 的对象写法，不用 `<BrowserRouter>` + `<Routes>` 的标签写法。**

react-router 7 的这两种写法对应官方两种 mode，能力不同：

| 能力 | 标签写法（declarative） | 对象写法（data） |
|------|------------------------|-----------------|
| 路由匹配 / `useNavigate` / `Navigate` / `useSearchParams` | ✅ | ✅ |
| `loader` / `action` | ❌ 不生效 | ✅ |
| `errorElement` 路由级错误边界 | ❌ | ✅ |
| `lazy` 按路由分包 | ❌ | ✅ |
| 组件外获取 router 实例 | ❌ | ✅ |

选对象写法的理由是不把 data 能力挡在门外。**但它有实测代价**：仅切换写法（不使用任何 data API）就让主 bundle 从 423.48 kB 增到 476.60 kB，**+53.12 kB（gzip +16.32 kB，约 +12%）**，因为 data router 的 loader/action/fetcher/revalidation/路由级错误边界机制会整套打进产物。

| 项 | 当前状态 |
|----|---------|
| `loader` / `action` | **未使用**。数据加载仍在各页面自己的 `useEffect` + `AbortController` 里 |
| `errorElement` | **未使用**。错误态由各页面自己的 `ErrorBlock` 分支处理 |
| `lazy` | **未使用**。全部路由打进单一 chunk |
| 守卫 | 仍是渲染期返回 `<Navigate replace>` 的包裹组件（`RequireRole` / `RequireLogin` / `GuestOnly`），**不是** loader 里 `redirect()` |

⚠️ **这 53 kB 目前是净成本**。要把它赚回来，得真正用上 data 能力，优先级从高到低：

1. `lazy` 按路由分包 —— 直接压首屏体积，能抵掉这次增长还有余
2. `loader` 收敛数据加载 —— `OwnerHomePage` / `StallListPage` / `stallDetails` 三个页面各写了一遍几乎相同的 `useEffect` + `AbortController` + `status/data/error/reloadKey` 样板
3. 守卫改用 loader 里 `redirect()` —— 消掉「先渲染守卫再跳转」那一帧
4. `errorElement` 统一错误态

若长期不用这些，应该回退到标签写法把 53 kB 省下来。

`router` 实例刻意不从 `AppRouter.tsx` 导出：组件文件导出非组件会触发 `react-refresh/only-export-components`。将来请求层要在组件外调用 `router.navigate()` 时，把实例挪到单独的 `router.tsx`，`AppRouter.tsx` 只留 `RouterProvider`。

### 11.5 【待落地】移动端样式基座

当前 `index.html` 和 `index.css` 仍是**桌面脚手架**，移动端会错乱，待主色定稿后统一重写：

| 项 | 现状 | 待改 |
|----|------|------|
| viewport | `width=device-width, initial-scale=1.0` | 补 `viewport-fit=cover`（安全区）与缩放控制 |
| `#root` | `width: 1126px`、`border-inline`、`text-align: center` | 移动端全宽布局 |
| 根字号 | 18px（`@media max-width:1024px` 降 16px） | 对齐 antd-mobile 的 13px 体系 |
| 暗色模式 | `index.css` 带脚手架 `prefers-color-scheme` 暗色变量 | 确认是否保留 |
| `<title>` | `my-app` | H5 中用户可见，待确认改名 |

## 十二、鉴权方案 [现状 · 2026-12-03]

后端采用 **JWT（jjwt 0.13.0，不引入 Spring Security）**，有效期 **3 天**，服务端不保存会话状态。完整契约见 `01-doc/02-developer/MS-1/MS-1-00 miniShop-前后端对接基础设施-后端.md` 第七章。

前端侧要点：

| 项 | 做法 |
|----|------|
| token 存储 | `localStorage`，与登录态同一条记录（`minishop.session`） |
| 携带方式 | 请求层统一加 `Authorization: Bearer <token>` |
| 免 token 路径 | `/api/sessions`（登录本身）、`/api/stalls`（摊位列表对消费者公开） |
| 401 处理 | 请求层统一清登录态 + 跳 `/login` + 显示失效原因 |
| 过期判断 | **不在前端解析 token 的 `exp`** —— 前端解析结果不可信，真正校验在后端 |

三个固有限制（无状态方案的代价，与需求文档有差异但经用户确认）：

1. token 无法主动吊销，"退出登录"只是客户端丢掉 token，服务端这枚 token 到期前仍有效
2. 改密码 / 改角色不会使已签发的 token 失效（token 里的 role 是签发时快照）
3. 密钥泄露即全面失守；默认密钥仅供本机开发，任何对外环境必须用 `JWT_SECRET` 覆盖

> 身份不再由前端传递。MS-1-01 初版把 `accountId` 放在 URL 路径里由后端信任（改个数字就能操作别人的摊位），该缺口已由 JWT 修复。

## 十三、变更记录

| 日期 | 改动内容 |
|------|----------|
| 2026-12-02 | 初始版本，基于 miniShop-web 代码分析生成 |
| 2026-12-02 | MS-1-00 回填：第二章文件清单补 services/types/vite-env；第五章目录结构（`api/` 改为 `services/`）、第七章请求层、第八章代理、第九章能力表由「待落地」改为现状 |
| 2026-12-03 | **接入 JWT**：第七章请求层补 `UnauthorizedError`、统一带 `Authorization` 头与 401 统一处理两条约定；第二章 `session.ts` 职责更新；新增第十二章「鉴权方案」（原十二章变更记录顺延为十三）；第九章能力表补鉴权一行 |
| 2026-12-03 | MS-1-01 落地后回填：第二章文件清单、第五章目录结构改为现状（pages/router/utils/styles 已建）；第八章示例路径不再用已删除的 `/api/users`；第九章能力表更新类型定义文件 |
| 2026-12-02 | 移动端 UI 基建：确认形态为移动端 H5、包管理器 yarn 1；装入 antd-mobile 5.43.0 + react-router 7.18.7；新增第十一章（含 React 19 兼容层实测结论、主题变量、按需加载、写法约束、待重写的样式基座）；补 Node 20.20.2 的环境约束 |
| 2026-12-02 | 第六章补齐 skill `ms-coding-standards` 中的约定：React 19 不用 `forwardRef`、禁止 `any`、样式方案需确认、金额不用浮点；第十章改为选型状态表（请求库已定为原生 fetch，路由库仍未定） |
| 2026-12-08 | MS-1-02 落地后回填：**新增 5.1「页面与组件的文件组织」**（用户定稿的「组件名文件夹 + `index.tsx` + `index.less`」成对结构，推翻初版的 PascalCase 文件名约定）；**新增 6.1「金额字段的类型约定」**（`price` 用 `string`，前端零加工，后端 Jackson 全局序列化为字符串）；第六章由【待落地】改为[现状]；第二章文件清单补 `RequireLogin.tsx` / `product.ts` ×2 / `stallDetails` 页面；样式方案定为 `.less` 并更新第九、十章；11.1 补「已实测结清的组件」表（`Popup` 声明式用法在 React 19 下确认可用）|
| 2026-12-08 | 订正第八章两处过期描述：代理 target 实际是 `http://localhost:90`（原写 8080）；接口前缀实际是 `/api/minishop`（原示例写 `/api/stalls`，是加 `/minishop` 之前的旧值）|
| 2026-12-09 | **路由改为对象写法**（`createBrowserRouter` + `RouterProvider`，官方 data mode），取代 `<BrowserRouter>` + `<Routes>`。只换写法，行为等价，`loader` / `errorElement` / `lazy` 均未使用。新增 11.6 记录两种写法的能力差异、**实测体积代价 +53.12 kB（gzip +16.32 kB）** 及把成本赚回来的优先级清单；第二章 `AppRouter.tsx` 一行同步更新 |
