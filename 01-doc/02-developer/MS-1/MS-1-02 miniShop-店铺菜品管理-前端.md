# MS-1-02 miniShop-店铺菜品管理 — 前端开发文档

> 需求来源：**用户口述（2026-12-07）**，需求文档尚未生成，待 `ms-product` 补 `01-doc/01-requirements/MS-1/MS-1-02 miniShop-店铺菜品管理.md`
> 后端：三个接口尚不存在，**由用户自行编写**（2026-12-07 指示），前端依赖的契约见本文第六章
> 代码根：`/Users/qianqianqian/myWork/java/miniShop-web`
> 状态：**前端已实现**（2026-12-08）。代码已落地，通过 `tsc -b`、`yarn lint`、`yarn build` 与 Playwright 实测；**后端三个接口仍待实现**，契约见第六章，前端代码已按该契约直接对接（仓库内零 mock）

## 一、实现概述

在店铺详情页 `/stallDetails` 上实现菜品浏览与菜品维护：按 `stallId` 查出摊位基本信息 + 菜品分组 + 分组下的菜品，一页两态 —— **摊位的老板本人进来可以新增分组和菜品，其他人（消费者、别的老板）只能浏览**。

### 1.1 口述需求要点（实现依据）

| # | 用户原话要点 | 本文的落地方式 |
|---|-------------|---------------|
| 1 | 店铺详情页面新增菜品 | `/stallDetails` 页内新增，不另开页面 |
| 2 | 包含菜品分组 | 分组与菜品两级结构，分组可单独新增 |
| 3 | 具体菜品的保存与查询 | 查询一个接口拿全量详情；保存为「单条新增」两个接口 |
| 4 | 查询用 `/stalls/Details` | 原样采用（含大写 `D`，见 6.4 的偏离说明） |
| 5 | 保存按之前的成例设计 | 对齐 `PUT /stalls/mine`：身份取 token、返回库里最新值、校验放后端 |
| 6 | 一页两态（用户选 B） | 任意已登录角色可进，编辑能力按「是否本人摊位」判定 |
| 7 | 按 `stallId` 查（用户选定） | 路由带 `?stallId=`，入口页负责传 |

### 1.2 本期范围与非范围

做：分组新增、菜品新增、详情查询、两态渲染、入口跳转。

不做（已与用户确认）：菜品图片与描述（要上传链路，可能引新依赖）、菜品编辑与删除、分组排序拖拽。

**超出口述需求、待你定夺的一项**：「是否可售 `available`」。口述需求没提它，是我按业务术语基线（`core/miniShop-业务知识与产品规则.md` 4.2 把 `available` 列为摊位商品域字段）顺手纳入的。本文的处理是「新增菜品时可设置，列表只展示售完标记，**不提供列表上的切换开关**」。若本期不要，删掉 `ProductFormPopup` 的 `Switch`、3.8 的售完展示、以及类型与契约里的 `available` 字段即可，其余设计不受影响（见第七章第 5 项）。

**本期不新增任何依赖。**

## 二、改动文件清单

路径相对 `/Users/qianqianqian/myWork/java/miniShop-web`。以下为**实际落地**的改动。

页面目录采用「组件名文件夹 + `index.tsx` + `index.less`」的成对结构（2026-12-08 用户定下的约定）：`pages/<页面>/` 只放路由级页面本体，子组件下沉到 `components/<组件名>/`，每个组件的样式与自身同目录。

```
src/pages/stallDetails/
├── index.tsx                          页面本体（路由级）
├── index.less                         页面级样式
└── components/
    ├── CategorySection/{index.tsx,index.less}
    ├── ProductItem/{index.tsx,index.less}
    ├── CategoryFormPopup/{index.tsx,index.less}
    └── ProductFormPopup/{index.tsx,index.less}
```

| 文件路径 | 改动类型 | 说明 |
|----------|----------|------|
| `src/types/product.ts` | 新增 | `Product`、`ProductCategory`、`ProductCategorySummary`、`StallDetails`、两个请求类型 |
| `src/services/product.ts` | 新增 | `createCategory()`、`createProduct()` |
| `src/services/stall.ts` | 修改 | 追加 `getStallDetails(stallId, signal?)` |
| `src/router/RequireLogin.tsx` | 新增 | 任意已登录角色可通过的守卫（19 行） |
| `src/router/AppRouter.tsx` | 修改 | `/stallDetails` 守卫改 `RequireLogin`，页面改为 `pages/stallDetails` |
| `src/pages/stallDetails/index.tsx` | 重写 | 页面主体，取代原草稿内容 |
| `src/pages/stallDetails/index.less` | 重写 | 页面级样式，取代原草稿空规则 |
| `src/pages/stallDetails/components/CategorySection/index.tsx` + `.less` | 新增 | 单个分组区块 |
| `src/pages/stallDetails/components/ProductItem/index.tsx` + `.less` | 新增 | 单条菜品 |
| `src/pages/stallDetails/components/CategoryFormPopup/index.tsx` + `.less` | 新增 | 新增分组弹层 |
| `src/pages/stallDetails/components/ProductFormPopup/index.tsx` + `.less` | 新增 | 新增菜品弹层 |
| `src/pages/stalls/StallListPage.tsx` | 修改 | 条目点击带 `?stallId=`、去掉 `replace`、`clickable`、删过期注释 |
| `src/pages/owner/OwnerHomePage.tsx` | 修改 | 摊位已填写时显示「管理菜品」入口 |

未改动：`src/services/http.ts`、`src/types/api.ts`、`src/utils/session.ts`、`src/router/RequireRole.tsx`、`GuestOnly.tsx`、`RootRedirect.tsx`、`main.tsx`、`src/compat/`、`vite.config.ts`、**`package.json`（零新增依赖）**、`src/pages/owner/OwnerHomePage.css`（`owner-card` 的 `gap: 18px` 已提供按钮间距，无需加样式）。

### 2.1 两处对既有约定的覆盖

1. **页面目录结构定为「组件名文件夹 + `index.tsx` + `index.less`」**：架构文档第五章原先写的是「页面目录内的组件文件名用 PascalCase 与组件同名，不用 `index.tsx`」。实现过程中用户明确定下相反的约定：`pages/` 下只放路由级页面，子组件各自一个以组件名命名的文件夹，`index.tsx` 与 `index.less` 成对且视为一体。本期按用户约定落地，架构文档第五章需同步修正（见第八章回填项）。草稿里的组件名 `stallsDetail` 小写开头不符合组件命名规范，已改为 `StallDetailsPage`；草稿的 `index.less` 空规则已被真实样式取代。
2. **摊位列表条目的跳转补全参数**：`MS-1-01` 前端文档 5.3 定的是「`List.Item` 不传 `onClick`，无点击态也无跳转」，该约定已被草稿改动打破 —— `StallListPage.tsx` 当时已有 `handleStallDetails`，跳 `navigate('/stallDetails', { replace: true })`，**没带 `stallId`，且 `replace` 用错**（详情页按返回键回不到列表），文件里那句「条目本期不绑定点击事件」的注释也已与代码不符。本期把它补成带 `stallId` 的 push 跳转、加 `clickable` 点击态并删掉过期注释。

## 三、前端实现

### 3.1 页面与路由

| 路径 | 页面 | 守卫 | 参数 |
|------|------|------|------|
| `/stallDetails?stallId=<正整数>` | `StallDetailsPage` | `RequireLogin`（已登录即可，不限角色） | `stallId` 必填，查询参数 |

用查询参数而不是路径参数（`/stallDetails/:stallId`）：路由字符串不变，入口页只需在跳转时拼上参数，改动面最小。

`RequireLogin` 的行为：`readSession()` 为 `null` → `<Navigate to="/login" replace />`，否则渲染 children。不复用 `RequireRole` 是因为它的 `role` 是单值且会把角色不符的人重定向回自己首页，加 `roles?: Role[]` 需要改已验证过的守卫逻辑；新建一个 12 行的组件更安全。

**入口**：

| 来源 | 触发 | 跳转 |
|------|------|------|
| `StallListPage`（消费者） | 点击摊位条目 | `navigate(\`/stallDetails?stallId=${stall.id}\`)`，**push 不 replace**，否则详情页返回键回不到列表 |
| `OwnerHomePage`（老板） | 点击「管理菜品」 | `navigate(\`/stallDetails?stallId=${stall.id}\`)`，仅在 `stall !== null` 时显示该按钮（摊位没填就没有 id） |

`NavBar` 用 `back` + `onBack={() => navigate(-1)}`，标题在数据就绪后显示摊位名称，加载中显示「小店详情」。

### 3.2 两态判定（本页核心逻辑）

```ts
const session = readSession()
const canEdit =
  details !== null &&
  session !== null &&
  session.role === 'OWNER' &&
  session.accountId === details.stall.ownerId
```

`details !== null` 必须放在最前：`canEdit` 是渲染期派生值（不单独存 state），而加载中 / 错误态时 `details` 为 `null`，少了这层判断在 TS 下直接报错、运行时会抛 TypeError。

**`role === 'OWNER'` 和 `accountId === ownerId` 两个条件必须同时满足，只看角色是错的** —— 那样老板 A 打开老板 B 的摊位详情也会看到新增按钮，点下去后端按 token 把菜品加到 A 自己的摊位上，表现为「加了却不出现在当前页面」。

| 访问者 | 看到 |
|--------|------|
| 摊位的老板本人 | 菜品列表 + 「添加分组」+ 每个分组的「添加菜品」 |
| 消费者 | 菜品列表，无任何新增入口 |
| 其他老板 | 同消费者，只读 |

**前端判定只决定 UI 可见性，不是权限控制**；真正的归属校验必须在后端按 token 做（见 6.3）。

### 3.3 组件结构

```
StallDetailsPage                 数据加载、三态、canEdit 派生、弹层开关、新增后的本地插入
├── NavBar                       标题 = 摊位名称，返回上一页
├── 摊位信息卡                   stallName + mainBusiness（直接读 details.stall）
├── CategorySection  (×N)        分组标题 + 其下菜品 + 老板的「添加菜品」按钮
│   └── ProductItem  (×M)        单条菜品：名称、价格、售完标记
├── Empty                        categories 为空时；老板态文案带引导
├── Button「添加分组」           canEdit 才渲染
├── CategoryFormPopup            新增分组弹层
└── ProductFormPopup             新增菜品弹层
```

props 签名（全部 `export interface`，类型用 `import type` 导入）：

```ts
// CategorySection.tsx
export interface CategorySectionProps {
  category: ProductCategory
  canEdit: boolean
  /** 点「添加菜品」时回传本分组，由页面决定打开哪个弹层 */
  onAddProduct: (category: ProductCategory) => void
}

// ProductItem.tsx
export interface ProductItemProps {
  product: Product
}

// CategoryFormPopup.tsx
export interface CategoryFormPopupProps {
  visible: boolean
  onClose: () => void
  onCreated: (category: ProductCategorySummary) => void
}

// ProductFormPopup.tsx
export interface ProductFormPopupProps {
  /** 非 null 即展开，同时就是目标分组；与页面的 productPopupTarget 一一对应 */
  target: ProductCategorySummary | null
  onClose: () => void
  onCreated: (product: Product) => void
}
```

`CategorySection` 回传的是 `ProductCategory`（含 `products`），赋给 `ProductCategorySummary` 类型的 state 是合法的（结构化类型，多出的属性只在对象字面量处报错）。`ProductFormPopup` 内部用 `visible={target !== null}`，不额外传 `visible`，避免「visible 为 true 但 target 为 null」这种不可能却要处理的组合。

**职责划分**（照此实现无需再推断）：

| 谁 | 做什么 |
|----|--------|
| 弹层 | 自己持有表单 state、做 3.7 的校验、调用 `createCategory` / `createProduct`、维护提交中的 `loading`、成功时 `Toast.show` 成功提示、失败时 `Toast` 提示且**不关闭不清空** |
| 弹层成功后 | 依次调 `onCreated(entity)` → `onClose()`，把新建实体交给页面 |
| 页面 | 在 `onCreated` 里把实体插入 `details`（分组补 `products: []` 追加到末尾；菜品追加到对应分组的 `products` 末尾），并控制 `categoryPopupVisible` / `productPopupTarget` |

`Popup` 传 `destroyOnClose`，表单 state 随卸载自然重置，不用手写清空逻辑。

一个文件一个组件，props 用 `interface` 定义并 `export`，类型导入写 `import type`（`verbatimModuleSyntax` 已开）。

子组件放在 `src/pages/stallDetails/components/` 下而不是全局 `src/components/`：只此页使用，架构文档第五章要求「跨页面复用才抽到 components/，出现重复再抽」。每个子组件自己一个文件夹，`index.tsx` 与 `index.less` 成对。

**弹层用 `Popup` 的 JSX 声明式用法（`visible` + children），不用 `Dialog.confirm` / `Modal.show` 这类命令式 API**。antd-mobile v5 的命令式组件在 React 19 下靠 `src/compat/antdMobileReact19.ts` 兼容层才能工作（见架构文档 11.1），`Toast` 已在 MS-1-01 实测通过。声明式用法不走 `renderToBody`，理论上不受该缺陷影响，**但架构文档 11.1 第 4 条把 `Popup` 列进了需实测清单，所以本期仍必须起 dev server 用 playwright 实际点开弹层验证一次，不以「它是声明式的」为由跳过**。

具体用到的 antd-mobile 组件：分组内的菜品用 `List` + `List.Item` 承载（`ProductItem` 渲染 `List.Item` 的内容），加载态用 `DotLoading`，与 `StallListPage` 的写法一致。

### 3.4 接口调用

浏览器实际请求路径 = `REL_PATH`（`/api/minishop`）+ 下表 path。后端 `context-path=/api`，Controller 前缀 `/minishop/stalls`。

| 方法 | service 传入 path | 完整路径 | 请求 | 响应 `data` | service 函数 |
|------|------------------|----------|------|------------|--------------|
| GET | `/stalls/Details` | `/api/minishop/stalls/Details` | query `stallId` | `StallDetails` | `getStallDetails(stallId, signal?)` |
| POST | `/stalls/categories` | `/api/minishop/stalls/categories` | `{ name }` | `ProductCategorySummary` | `createCategory(params, signal?)` |
| POST | `/stalls/products` | `/api/minishop/stalls/products` | `{ categoryId, name, price, available }` | `Product` | `createProduct(params, signal?)` |

函数签名：

```ts
// services/stall.ts 追加
export function getStallDetails(stallId: number, signal?: AbortSignal): Promise<StallDetails>

// services/product.ts 新增
export function createCategory(params: CategorySaveRequest, signal?: AbortSignal): Promise<ProductCategorySummary>
export function createProduct(params: ProductSaveRequest, signal?: AbortSignal): Promise<Product>
```

`signal` 可选参数与 `getMyStall` / `saveMyStall` / `getStallList` 保持同一形态：查询接口必须传（页面卸载要 abort），两个新增接口的 `signal` 本期不传（提交过程中弹层不会卸载），留参数是为了签名一致。

- 全部走 `http` 封装（`src/services/http.ts`），拿到的是已解包的 `data`，组件内不直接 `fetch`
- 两个 POST 的请求体**不带 `stallId` 和 `ownerId`**：老板只能维护自己的摊位，归属由后端从 `Authorization: Bearer <token>` 推出。这是 `PUT /stalls/mine` 定下的成例，前端传了也只会被忽略，不如不传
- `name` 的 `trim()` 在 service 层统一做，与 `saveMyStall()` 一致；`price` 原样传字符串，不做数值转换
- 三个接口都需要 token。查询接口**不进后端白名单**（`WebMvcConfig` 当前放行 `/test/**`、`/minishop/sessions`、`/minishop/stalls`）；若后续「附近摊位发现」要免登录看详情，再调整
- `getStallDetails` 放 `services/stall.ts`（它查的是摊位），两个新增放 `services/product.ts`（资源是菜品与分组），遵循「按资源拆文件」

### 3.5 类型定义

`src/types/product.ts`：

| 类型 | 字段 |
|------|------|
| `Product` | `id: number`、`stallId: number`、`categoryId: number`、`name: string`、`price: string`、`available: boolean` |
| `ProductCategory` | `id: number`、`stallId: number`、`name: string`、`sort: number`、`products: Product[]` |
| `ProductCategorySummary` | `Omit<ProductCategory, 'products'>` —— 新增分组的响应，后端不返回下级菜品 |
| `StallDetails` | `stall: Stall`（复用 `types/stall.ts`）、`categories: ProductCategory[]` |
| `CategorySaveRequest` | `name: string` |
| `ProductSaveRequest` | `categoryId: number`、`name: string`、`price: string`、`available: boolean` |

**`price` 声明为 `string`（如 `"12.50"`），不是 `number`**：金额两位小数，JSON 浮点数会在后续做订单合计时出现精度误差，前端规范也禁止浮点直接运算。本期只展示不计算，但类型一旦定成 `number`，后面所有价格展示和计算都得跟着改。需要计算时按「分」转成整数算。

`available` 用布尔，对应术语基线里的「是否可售」，不引入状态枚举（`erasableSyntaxOnly` 已禁用 TS `enum`）。

`sort` 前端只用于理解后端排序依据，不参与渲染逻辑 —— 后端返回的顺序即展示顺序，前端不重排。

### 3.6 交互与状态

状态全部放 `StallDetailsPage` 的 `useState`，不引入 Context 或状态库（与 MS-1-01 的判断一致，数据只在本页内使用）。

| state | 类型 | 用途 |
|-------|------|------|
| `status` | `'loading' \| 'ready' \| 'error'` | 三态显式区分 |
| `details` | `StallDetails \| null` | 详情数据 |
| `loadError` | `string` | 错误态文案 |
| `reloadKey` | `number` | 自增触发重新加载，用于重试 |
| `categoryPopupVisible` | `boolean` | 新增分组弹层 |
| `productPopupTarget` | `ProductCategorySummary \| null` | 新增菜品弹层，非 null 即打开，同时携带目标分组 |

**加载**：`useEffect` + `AbortController`，卸载时 `abort()`，`signal.aborted` 时跳过 `setState`，与 `OwnerHomePage` / `StallListPage` 同一写法。

**`stallId` 的解析**：`useSearchParams()` 取值，用 `Number()` + `Number.isInteger` + `> 0` 校验。非法或缺失时**不发请求**，直接进错误态，文案「缺少摊位参数，请从摊位列表重新进入」。

**错误态**：`ErrorBlock` + 重试按钮（`reloadKey` 自增）。`NetworkError` → 「网络或服务异常，请确认后端服务已启动」；`ApiError` → 直接展示后端 `message`（后端 404 的「摊位不存在」文案可直接给用户看）；401 不用管，请求层已统一处理。**加载失败绝不降级成「暂无菜品」**。

**空态**：`categories` 为空 → `Empty`。只读态文案「老板还没上架菜品」；老板本人态文案「还没有菜品，先添加一个分组吧」。分组存在但其下无菜品 → 分组标题下显示一行浅色「该分组还没有菜品」。

**新增分组**：弹层输入名称 → 校验 → `createCategory({ name })` → 成功后 `Toast` 提示 + 关闭弹层 + 把返回实体补上 `products: []` 追加到 `categories` 末尾。

**新增菜品**：弹层输入名称、价格、是否可售（`Switch` 默认开）→ 校验 → `createProduct({...})` → 成功后 `Toast` + 关闭 + 追加到对应分组的 `products` 末尾。

**新增成功后做本地插入而不是重新拉取详情**：两个接口都返回新建实体的最新值（成例同 `saveMyStall`），插到末尾与后端排序一致（分组 `sort` 取当前最大值 +1，菜品按 `id` 升序），省一次全量请求也避免列表闪烁。代价是如果别的端同时改了数据，本页看不到 —— 单人维护自己摊位的场景下可接受，用户可下拉/重进刷新。

**提交期间** `loading` + `disabled` 防重复提交；失败时 `Toast` 提示并**保留已填内容、不关闭弹层**，用户可直接改后重试。

### 3.7 前端校验规则

提交前校验，与后端规则一致（后端必须独立再校验一遍，前端校验只为快速反馈）。多个字段同时不合法时**多条提示同时显示**，与登录页、老板主页一致。

| 字段 | 规则 | 提示文案 |
|------|------|----------|
| 分组名称 | `trim()` 后非空 | 请填写分组名称 |
| 分组名称 | `trim().length <= 10` | 分组名称不能超过 10 个字 |
| 菜品名称 | `trim()` 后非空 | 请填写菜品名称 |
| 菜品名称 | `trim().length <= 20` | 菜品名称不能超过 20 个字 |
| 价格 | 匹配 `/^(0|[1-9]\d{0,3})(\.\d{1,2})?$/` **且含非零数字位** | 请输入 0.01 ~ 9999.99 之间的价格，最多两位小数 |

长度用 `String.length`（UTF-16 码元数），与后端 Java `String.length()` 口径一致，中文一个字算 1。

价格**用正则校验字符串，不用 `parseFloat` 比较大小** —— 转成浮点再比较会把 `"0.005"` 这类输入判成合法后再被后端拒绝，且与「不碰浮点」的规范冲突。

```ts
const PRICE_PATTERN = /^(0|[1-9]\d{0,3})(\.\d{1,2})?$/
const isValidPrice = (value: string) => PRICE_PATTERN.test(value) && /[1-9]/.test(value)
```

第二个条件是**排零**：上面的正则会放行 `"0"`、`"0.0"`、`"0.00"`，而最小价格是 `0.01`。判定方式是「字符串里存在非零数字」，不转数值，所以不引入浮点。价格输入框不用 `Stepper`（小数步长控制困难），用 `Input` + `inputMode="decimal"` 唤起数字键盘 —— **实现时核实 antd-mobile v5 的 `Input` 是否透传 `inputMode`**，不支持则退回不设该属性，不改用 `Stepper`。

### 3.8 价格与售完的展示

`¥` + `product.price` 原样输出，**不做 `toFixed`**（那会把字符串转成浮点）。前提是后端固定序列化成两位小数字符串，见 6.2 表格里的 `price` 序列化一行。

售完（`available === false`）的菜品**不隐藏**：名称加删除线（样式类控制），名称后跟一个 antd-mobile `<Tag color="default">售完</Tag>`。

### 3.9 样式类清单

样式按组件分域：每个组件的类名写在自己目录下的 `index.less`，并由该组件 `import './index.less'`。各域用独立前缀，彼此不重叠，也不与 `login-*` / `owner-*` / `stalls-*` 三页冲突。less 用嵌套语法把子类包在根类作用域内，避免泄漏。

**`pages/stallDetails/index.less`**（页面级）

| 类名 | 用途 |
|------|------|
| `stall-details-page` | 页面根容器 |
| `stall-details-nav` | NavBar（品牌粉底） |
| `stall-details-loading` | 加载态 |
| `stall-details-empty` | 空态 |
| `stall-details-card` | 摊位信息卡 |
| `stall-details-name` / `-business` | 摊位名称 / 主营业务 |
| `stall-details-actions` | 底部「添加分组」操作区 |

**`components/CategorySection/index.less`**：`category-section`、`-header`、`-name`、`-blank`

**`components/ProductItem/index.less`**：`product-item`、`-name`、`-name-sold-out`、`-tag`、`-price`

**`components/CategoryFormPopup/index.less`**：`category-form-popup`、`-title`、`-field`、`-label`、`-error`

**`components/ProductFormPopup/index.less`**：`product-form-popup`、`-title`、`-sub`、`-field`、`-label`、`-switch`、`-error`

两个弹层各自定义同类功能的样式（容器内边距、字段块、错误文字），没有抽公共类 —— 组件自包含优先，代价是几条规则重复，CSS 产物因此从 24.87 kB 增至 25.83 kB（gzip 5.27 → 5.33 kB）。

弹层 less 里各有一条 `.adm-input` 选择器，覆写 antd-mobile `Input` 的内部类，嵌套在各自弹层根类作用域内。这不是本项目写的 `className`，是第三方组件渲染出的真实类名。

**色值一律用 `styles/theme.css` 的变量**，无裸色值：价格用 `--ms-color-price`（pink-7 `#f8205e`），错误文字用 `--ms-pink-8`（白底 4.51:1 达 WCAG AA），NavBar 用 `--ms-color-brand`。

### 3.10 文案与组件细节

渲染边界：`CategorySection` 渲染分组标题行 + `<List>` 外壳，`ProductItem` 渲染 `<List.Item>` 本体（`key` 用 `product.id`）。**价格放在 `List.Item` 的 `extra` 槽位**，两端对齐由 antd-mobile 自带布局完成，不自己写 flex。售完的 `Tag` 跟在名称后面（`List.Item` 的 children 内）。

两个弹层统一用 `<Popup visible={...} position="bottom" closeOnMaskClick destroyOnClose onMaskClick={onClose}>`，内部套 `stall-details-popup` 容器（圆角与内边距写在 CSS 里，不用内联 `bodyStyle`）。

点遮罩关闭时弹层会被 `destroyOnClose` 卸载，若此时有在途的新增请求，`Toast` 与 `onCreated` 回调会落在已卸载的组件上。处理方式：**提交期间把 `closeOnMaskClick` 置为 `false`**（`closeOnMaskClick={!loading}`，`loading` 即 3.3 职责表里弹层自己维护的提交中标志），请求结束前关不掉，避免在卸载组件上 setState 的告警和「加了却没出现在列表里」的错觉。

价格与售完的样式值由本页自定，写在 `stall-details-price` / `stall-details-product-sold-out` 两个类里：价格用主色变量 `--adm-color-primary` 强调并略大于正文（antd-mobile 基准字号 13px，见架构文档 11.2 的变量表），售完菜品名用删除线 + 次级文字色，不改背景。

| 位置 | 文案 |
|------|------|
| NavBar 标题 | `ready` 显示 `details.stall.stallName`；`loading` / `error` 显示「小店详情」 |
| 「添加分组」按钮 | 添加分组（`color="primary"` `fill="outline"` `block`） |
| 分组行「添加菜品」 | 添加菜品（`size="mini"` `color="primary"` `fill="none"`） |
| 分组弹层标题 / label / placeholder / 提交 | 添加分组 / 分组名称 / 例如：主食 / 保存 |
| 菜品弹层标题 | 添加菜品 |
| 菜品弹层字段 | 菜品名称（placeholder「例如：鸡蛋灌饼」）、价格（placeholder「例如：8.00」）、是否可售（`Switch` 右侧文字「可售」，默认开） |
| 菜品弹层提交 | 保存 |
| 新增成功 Toast | 分组「分组已添加」；菜品「菜品已添加」（`icon: 'success'`，与 `OwnerHomePage` 的「保存成功」同一形态） |
| 新增失败 Toast | 沿用 `OwnerHomePage` 的三分支：`NetworkError`→「网络或服务异常，内容已保留，请重试」；`ApiError`→后端 `message`；其他→「保存失败，请重试」 |
| 老板主页入口按钮 | 管理菜品（`fill="outline"` `block`，放在「保存」按钮下方，`stall !== null` 才渲染） |



## 四、依赖与选型

**本期零新增依赖**，全部基于已有的 react 19、react-router 7、antd-mobile 5。

用到的 antd-mobile 组件：`NavBar`、`List`、`Button`、`Input`、`Switch`、`Popup`、`Toast`、`Empty`、`ErrorBlock`、`DotLoading`、`Tag`。其中只有 `Toast` 是命令式组件，MS-1-01 已实测可用。

`Button` 的 `onClick` 签名比原生 DOM 严格，异步提交要写成 `onClick={() => { void handleSubmit() }}`（架构文档 11.4）。

`src/pages/stallDetails/index.less` 删除后，仓库里不再有 `.less` 文件。`package.json` 的 `less@^4.9.1` 成为未使用的 devDependency —— **本文不改 `package.json`**，是否移除由用户决定（样式方案仍未定稿，见架构文档第十章）。

## 五、注意事项

- **老板必须先填写摊位才能管理菜品**：摊位没填就没有 `stall.id`，`OwnerHomePage` 的入口按钮在 `stall === null` 时不渲染
- 「其他老板只读」是前端 UI 判定，拦得住误操作，拦不住恶意请求，后端必须自己校验归属
- 分组与菜品都只有新增，**没有编辑和删除**，本期填错了只能在数据库侧人工修正。这是明确的本期限制，下一个菜品需求要补
- 本页按 `stallId` 查任意摊位，意味着老板可以看到别人的菜单。业务上摊位信息对消费者公开，这不算泄露；若后续要对同行屏蔽，需要后端加规则
- 菜品数量没有分页，全量返回。单摊位菜品量级小，暂不处理；超过百条需要后端按分组懒加载
- 开发模式下每个 GET 会发两次（`StrictMode` 双挂载 + `AbortController` 清理），第一次 `ERR_ABORTED` 属正常现象，不是缺陷
- 后端三个接口上线前，本页在真实环境只会进错误态（查询返回 `code=404`「请求的接口不存在」）。这是**接口未实现的临时表现**，与 6.1 里业务含义的 404「摊位不存在」不是一回事，两者都靠后端 message 区分。前端联调需要后端先实现，或临时 mock

## 六、前端依赖的接口契约（后端待实现）

三个接口后端**完全不存在**（`StallController` 现有 `GET /minishop/stalls`、`GET|PUT /minishop/stalls/mine`）。

> **后端代码由用户自行编写**（2026-12-07 明确指示），本章只给前端依赖的对外契约：路径、方法、请求/响应字段、状态码与排序约定。表结构、SQL、Java 实现方式不在本文范围内，也不由前端 agent 决定。字段名以本表为准，有异议**先同步再改**，不要单方面调整。

### 6.1 `GET /api/minishop/stalls/Details`

查询参数 `stallId`（正整数，必填）。需登录。

响应 `data`：

```json
{
  "stall": { "id": 1, "ownerId": 1, "stallName": "老张煎饼", "mainBusiness": "煎饼果子", "updatedAt": "2026-12-07T10:00:00" },
  "categories": [
    {
      "id": 10, "stallId": 1, "name": "主食", "sort": 1,
      "products": [
        { "id": 100, "stallId": 1, "categoryId": 10, "name": "鸡蛋灌饼", "price": "8.00", "available": true }
      ]
    }
  ]
}
```

| 约定 | 要求 |
|------|------|
| 无分组 | `categories` 返回 `[]`，**不是 `null`**（前端直接 `.map()`） |
| 分组无菜品 | `products` 返回 `[]`，同上 |
| 排序 | `categories` 按 `sort` 升序、同 `sort` 按 `id` 升序；`products` 按 `id` 升序。**前端不重排，返回顺序即展示顺序** |
| `stallId` 不存在 | `code=404` + message「摊位不存在」 |
| `stallId` 非正整数 | `code=400` + 明确文案 |
| `stall` 字段 | 与现有 `StallDTO` 完全一致，前端复用 `Stall` 类型 |

### 6.2 两个新增接口

**`POST /api/minishop/stalls/categories`** — body `{ "name": "主食" }`，响应 `data` 为新建分组（`id`、`stallId`、`name`、`sort`，**不含 `products`**）。

**`POST /api/minishop/stalls/products`** — body `{ "categoryId": 10, "name": "鸡蛋灌饼", "price": "8.00", "available": true }`，响应 `data` 为新建菜品（`Product` 全字段）。

| 约定 | 要求 |
|------|------|
| 归属 | 从 token 的 `accountId` 查出该老板的摊位，**body 不传 `stallId`**（对齐 `PUT /stalls/mine`） |
| 老板未填摊位 | `code=400` + message「请先填写摊位信息」 |
| 非老板角色调用 | 拒绝。**状态码由后端定**，建议用业务基线内的 `400`；基线状态码集合是 200/400/404/405/500（鉴权另有 401），**没有 403**，要用得先由 `ms-product` 补进基线。前端只展示 message |
| `categoryId` 不属于当前老板的摊位 | 必须拒绝，`code=400/404`，message 不要暴露该分组属于谁 |
| `sort` | 由后端生成（当前摊位最大 `sort` + 1），**前端不传** |
| `name` 校验 | 分组 ≤10 字、菜品 ≤20 字，`trim` 后非空；超长 / 空都给明确文案 |
| `price` 校验 | 值域 `0.01 ~ 9999.99`，最多两位小数。**存储类型由后端自行决定**，这里只要求不产生浮点精度误差（业务基线：金额单位元、两位小数、禁浮点类型） |
| `price` 序列化 | **必须是固定两位小数的字符串**（`"8.00"` 而非 `8` 或 `8.0`）。前端原样展示不做格式化，返回 `8.5` 会显示成「¥8.5」 |
| `available` | 布尔，缺省视为 `true` |
| 同摊位重名 | 分组 / 菜品是否允许重名**未定**，后端定下后写进后端文档并告知前端 |

### 6.3 安全要求

写接口的身份一律取自 token，**不接受前端传入的 `stallId` / `ownerId`**。前端的 `canEdit` 只控制按钮显隐，直接构造请求绕过它是必然能做到的，因此「只能改自己摊位的菜品」这条必须由后端保证。`categoryId` 的归属校验同理，否则存在往别人分组里塞菜品的越权写入。

### 6.4 一处偏离命名约定（已知）

路径里的 `Details` 首字母大写，与项目约定（`/api/<小写资源复数>`，如 `/stalls`、`/stalls/mine`）不一致。**按用户 2026-12-07 的明确指定保留大写**。改成 `/stalls/details` 的话，前端只需改 `services/stall.ts` 里的一个字符串常量。

## 七、已确认的决策（2026-12-08）

| # | 事项 | 结论 |
|---|------|------|
| 1 | 页面与子组件的文件组织 | **用户定稿**：`pages/<页面>/index.tsx` + `index.less` 为路由级页面；子组件放 `components/<组件名>/`，同样 `index.tsx` + `index.less` 成对，两者视为一体 |
| 2 | 分组 / 菜品是否允许同摊位重名 | **仍未定**。前端不做重名校验，后端定下后把文案写进后端文档。前端已能展示后端返回的任意 `message` |
| 3 | 未使用的 `less` devDependency 是否移除 | **保留且已启用** —— 本期样式改用 `.less`，`less@^4.9.1` 成为实际使用的依赖，不再是死依赖 |
| 4 | 消费者看详情最终是否要免登录 | 仍未定。当前为「需登录」，与「附近摊位发现」需求一起定更合适 |
| 5 | 「是否可售 `available`」本期是否要 | **用户确认：要**。新增菜品时可设置（`Switch` 默认开），列表对售完项加删除线 + 「售完」`Tag`，不提供列表上的切换开关 |
| 6 | 校验阈值 | **用户确认按默认**：分组名 ≤10 字、菜品名 ≤20 字、价格 `0.01 ~ 9999.99` 最多两位小数。前后端必须同口径 |
| 7 | `price` 的 JSON 类型 | **用户确认：字符串**。前提是「金额计算全部由后端负责，前端只展示」。详见 7.2 |

### 7.2 `price` 用字符串的决策依据

前提：**金额计算一律在后端做，前端不参与任何计算**。在这个前提下仍选字符串而非数字，理由有三条：

1. **类型本身在执行「前端不计算」这条规则**。`price: string` 时谁写 `p1 + p2` 得到 `"8.0012.00"`，一眼就错，review 和自测都能拦住；`price: number` 时 `p1 + p2` 算出 `20.000000000000004`，类型检查过、lint 过、页面还能显示个数字，要等对账才发现。规则靠编译器保证比靠人记住可靠。
2. **前端是哑终端，就该零加工**。后端返回 `"8.00"`，前端原样贴到页面，连 `toFixed` 都不需要。若用数字，`JSON.parse` 会把 `8.00` 解析成 JS 的 `8`（JS number 是双精度浮点，不存在尾随零），展示成「¥8」，必须补 `toFixed(2)` —— 那等于在「不做计算」的架构里留了一处浮点转换。
3. **以后的金额字段能统一口径**。订单总额、小计、优惠金额都有同样问题，现在定下「金额一律字符串」，后端加字段照着做。

**后端侧的配合方式**（成本是一处配置）：数据库列 `DECIMAL(10,2)`、Java 字段 `BigDecimal` 都不变，只需让 Jackson 把 `BigDecimal` 统一序列化成字符串。建议用全局配置而不是逐字段加 `@JsonSerialize`，避免漏加：

```java
@Bean
Jackson2ObjectMapperBuilderCustomizer bigDecimalAsString() {
    return builder -> builder.serializerByType(BigDecimal.class, ToStringSerializer.instance);
}
```

请求方向不用改：前端提交 `"8.00"`，Jackson 能正常反序列化成 `BigDecimal`，后端的校验、比较、入库全走 `BigDecimal`。

已排除的方案：后端存整数「分」、JSON 传 `800`。精度最干净，但前端每处展示都要做「除 100 + 补两位」的格式化，与「前端零加工」相悖，本期场景收益不值这个麻烦。

### 7.1 本文包含的两处衍生改动（非口述需求直接要求）

| 改动 | 原因 | 不做的后果 |
|------|------|-----------|
| `OwnerHomePage` 加「管理菜品」入口 + `.css` 间距 | 老板需要有路进详情页，否则一页两态的编辑态无法到达 | 老板只能手敲 URL |
| `StallListPage` 去掉 `replace: true`、补 `stallId`、删过期注释 | `stallId` 是本期查询的必需参数；`replace` 会让详情页返回键回不到列表，是 `MS-1-01` 之后草稿改动留下的问题 | 从列表进详情拿不到参数，直接进错误态 |

## 八、验证记录（2026-12-08）

### 8.1 命令结果

| 命令 | 结果 |
|------|------|
| `npx tsc -b --noEmit` | exit 0，无输出 |
| `yarn lint` | exit 0，无 error 无 warning |
| `yarn build` | 成功。`index.js` 423.48 kB（gzip 137.70 kB）、`index.css` 25.83 kB（gzip 5.33 kB） |

过程中 lint 拦下一个真实问题并已修复：参数校验原先写在 `useEffect` 里同步 `setState`，触发 `react-hooks/set-state-in-effect`。改为渲染期派生 `stallId` / `paramError`，effect 只负责发请求。

### 8.2 Playwright 实测

后端三个接口尚不存在，用 Playwright 的请求拦截喂契约数据验证（**mock 只存在于测试过程，仓库代码零 mock，service 直接调真实路径**）。

| 场景 | 结果 |
|------|------|
| 老板本人编辑态 | NavBar 显示摊位名；「添加分组」1 个、「添加菜品」每组 1 个 |
| 消费者只读 | 菜品可见，新增入口 0 个 |
| **其他老板只读**（`accountId=2` 看 `ownerId=1` 的摊位） | 菜品可见，新增入口 0 个 ✅ 关键安全判定 |
| 价格展示 | `¥8.00`、`¥12.50` —— 两位小数原样保留，无 `toFixed` |
| 售完菜品 | 删除线（`line-through`）+ 「售完」Tag，不隐藏 |
| `Popup` 在 React 19 下 | **真实渲染**，声明式用法不受兼容层缺陷影响（架构文档 11.1 第 4 条实测项结清） |
| 分组名校验 | 空 →「请填写分组名称」；11 字 →「分组名称不能超过 10 个字」；10 字放行 |
| 菜品空提交 | 名称与价格两条提示同时显示 |
| 价格非法输入 | `0`、`0.00`、`0.0`、`8.555`、`10000`、`-5`、`abc`、`8.`、`.5`、空格 **全部被拒**（10/10） |
| **实际请求体** | `{"categoryId":11,"name":"豆浆","price":"3.00","available":true}` + `Authorization: Bearer <token>`。`price` 是字符串、无 `stallId` / `ownerId` ✅ |
| 新增后本地插入 | 分组追加到末尾；菜品追加到对应分组，该组的「还没有菜品」提示消失 |
| Toast | 「分组已添加」/「菜品已添加」，弹层随后关闭 |
| 空态 | 老板「还没有菜品，先添加一个分组吧」+ 有入口；消费者「老板还没上架菜品」+ 无入口 |
| 参数非法 | 缺参数、`abc`、`0`、`-1`、`1.5`、空串 → 全部「缺少摊位参数，请从摊位列表重新进入」，**不给重试按钮** |
| 后端 404 | 展示后端 message「摊位不存在」+ 重试按钮 |
| 网络不可达 | 「网络或服务异常，请确认后端服务已启动」+ 重试按钮 |
| 未登录 | 被 `RequireLogin` 重定向到 `/login` |
| 列表入口 | 点条目 → `/stallDetails?stallId=8`；**按返回键能回到列表**（push 生效） |
| 老板主页入口 | 「管理菜品」→ `/stallDetails?stallId=7`；摊位未填写时该按钮不渲染 |
| console | 零真实 error（唯一一条是刻意 mock 的 `connectionrefused`） |

样式计算值实测：价格 `#f8205e` / 15px / 600，错误文字 `#eb0748`，弹层内边距 20px —— less 嵌套作用域生效。

### 8.3 校验

按 skill `ms-validation-loop` 完成连续 3 次独立 subagent 校验（结构调整后计数器归零重跑，共执行 6 次，最后连续 3 次全通过）。

### 8.4 仍待办

1. **后端三个接口待实现**，契约见第六章。前端代码已直接对接，接口上线前本页在真实环境只会进错误态
2. 后端需加 `BigDecimal` → 字符串的 Jackson 配置（见 7.2）
3. 按 skill `ms-knowledge-feedback` 回填 `core/miniShop-前端架构与编码规范约束.md`（已随本次完成，见该文档变更记录）
4. 请 `ms-product` 补需求文档 `MS-1-02`；把「摊位商品」业务域在 `core/miniShop-业务知识与产品规则.md` 第三章的状态从【待建设】改为部分落地；术语表补「菜品分组 / ProductCategory」一行
5. 分组 / 菜品重名规则待后端定

## 九、变更记录

| 日期 | 改动内容 |
|------|----------|
| 2026-12-07 | 初始版本（骨架）。基于用户口述需求生成：一页两态（用户选 B）、按 `stallId` 查、查询用 `/stalls/Details`、保存按 `PUT /stalls/mine` 成例设计为两个单条新增接口 |
| 2026-12-07 | 校验后补齐：组件 props 签名与弹层职责划分、service 的 `signal` 参数、价格排零的无浮点判定、售完用 `Tag`、样式类清单、`canEdit` 的 null 保护；订正摊位列表现状描述与后端白名单；按用户指示把第六章收窄为纯接口契约（后端由用户自行编写），移除存储类型与基线外的 403 |
| 2026-12-07 | 校验收尾：补 3.10「文案与组件细节」（渲染边界、Popup 属性、全部 UI 文案、Toast 文案、入口按钮位置）；删掉一处虚构的架构文档引用（11.2 并无 18px/加粗规范）；修正 11.1 章节号与 3.8 交叉引用；把超出口述需求的 `available` 与自定校验阈值移入第七章待确认；新增 7.1 标注两处衍生改动的来源 |
| 2026-12-08 | **前端实现完成**。用户确认：`available` 要、校验阈值按默认、`price` 用字符串（前提是计算全交后端，依据见 7.2）。落地 13 个文件，零新增依赖。第二章改为实际清单；第七章由「待确认」改为「已确认决策」并补 7.2 价格类型决策；第八章由「待回填」改为验证记录（命令结果 + 20 项 Playwright 实测 + 校验情况）|
| 2026-12-08 | 按用户要求重组目录结构两次：先把子组件下沉到 `components/`，再改为「组件名文件夹 + `index.tsx` + `index.less`」成对。样式随之按组件分域拆成 5 个 `index.less`，类名改为各自前缀（`category-section-*`、`product-item-*`、`category-form-popup-*`、`product-form-popup-*`）。同步更新 2.1、3.3、3.9。重组后 tsc / lint / build / Playwright 全部重新验证通过，校验计数器归零重跑 3 次 |
