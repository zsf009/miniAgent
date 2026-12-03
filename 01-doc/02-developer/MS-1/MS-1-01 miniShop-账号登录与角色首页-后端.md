# MS-1-01 miniShop-账号登录与角色首页 — 后端开发文档

> 需求文档：`01-doc/01-requirements/MS-1/MS-1-01 miniShop-账号登录与角色首页.md`
> 代码根：`/Users/qianqianqian/myWork/java/minShop`，包根 `com.example.demo`
> 状态：**骨架**。本文定接口契约、文件清单、数据模型字段和业务规则，**具体实现方式由 `ms-developer-be` 决定**

## 一、实现概述

新增账号登录和摊位信息两组能力。

基础设施不需要动：MS-1-00 已完成持久层接入（`mybatis-spring-boot-starter` 4.0.1 + Flyway + MySQL、数据源配置、`server.port=8080`、`UserMapper` 及 `V1`/`V2` 迁移脚本均已就位）。本期只是在已有骨架上加业务。

两个设计要点：

- 账号和密码作为迁移脚本的种子数据入库，不写在 Java 代码里
- 摊位记录由老板首次保存时创建。这样「摊位信息未填写的老板不出现在列表里」天然成立，列表查询不需要额外过滤

## 二、改动文件清单

路径相对 `/Users/qianqianqian/myWork/java/minShop`。层级遵循现有分层，不新增架构概念。

| 文件路径 | 改动类型 | 说明 |
|----------|----------|------|
| `src/main/resources/db/migration/V3__*.sql` | 新增 | 建 `account`、`stall` 两张表。**`V1`/`V2` 已被 user 表占用，本期从 `V3` 起** |
| `src/main/resources/db/migration/V4__*.sql` | 新增 | 5 个固定账号种子数据（DDL 与初始化数据分脚本） |
| `src/main/java/com/example/demo/model/entity/Account.java` | 新增 | 账号实体 |
| `src/main/java/com/example/demo/model/entity/Stall.java` | 新增 | 摊位实体 |
| `src/main/java/com/example/demo/model/dto/LoginRequest.java` | 新增 | 登录入参 |
| `src/main/java/com/example/demo/model/dto/SessionDTO.java` | 新增 | 登录返回，**不含密码** |
| `src/main/java/com/example/demo/model/dto/StallDTO.java` | 新增 | 摊位对外结构 |
| `src/main/java/com/example/demo/model/dto/StallSaveRequest.java` | 新增 | 保存摊位入参 |
| `src/main/java/com/example/demo/model/converter/AccountConverter.java` | 新增 | `Account` → `SessionDTO`，负责剔除密码 |
| `src/main/java/com/example/demo/model/converter/StallConverter.java` | 新增 | `Stall` ↔ `StallDTO` |
| `src/main/java/com/example/demo/mapper/AccountMapper.java` | 新增 | 账号存取 |
| `src/main/java/com/example/demo/mapper/StallMapper.java` | 新增 | 摊位存取 |
| `src/main/resources/mapper/AccountMapper.xml` | 新增 | SQL |
| `src/main/resources/mapper/StallMapper.xml` | 新增 | SQL |
| `src/main/java/com/example/demo/service/AuthService.java` + `impl/AuthServiceImpl.java` | 新增 | 登录业务 |
| `src/main/java/com/example/demo/service/StallService.java` + `impl/StallServiceImpl.java` | 新增 | 摊位业务 |
| `src/main/java/com/example/demo/controller/SessionController.java` | 新增 | `POST /api/sessions` |
| `src/main/java/com/example/demo/controller/StallController.java` | 新增 | 摊位相关路径 |
| `01-doc/02-developer/MS-1/sql/` | 新增 | 迁移脚本写完后，评审稿副本同步到此处（内容与实际脚本逐字一致） |

不改动：`pom.xml`、`application.properties`、`common/` 下三个类、`User` 相关代码。

## 三、接口契约

> ⚠️ 本章与前端开发文档的「接口调用」章节**必须逐字段一致**，改任一处都要同步另一处。
> 全局约定：HTTP 状态码恒为 200，业务结果由 `Result.code` 表达。

### 3.1 登录

`POST /api/sessions`

请求体：

| 字段 | 类型 | 必填 | 说明 |
|------|------|------|------|
| `account` | string | 是 | 登录账号，**去首尾空格**后校验 |
| `password` | string | 是 | **原样校验，不去空格** |
| `role` | string | 是 | 用户在登录页选的角色，取值 `OWNER` / `CUSTOMER` |

响应 `data`：

| 字段 | 类型 | 说明 |
|------|------|------|
| `accountId` | number | 账号主键，前端保存后用于摊位接口 |
| `account` | string | 账号名 |
| `role` | string | `OWNER` / `CUSTOMER` |

错误码：

| code | message | 触发条件 |
|------|---------|----------|
| 400 | `账号不能为空` | `account` 为 null 或去空格后为空 |
| 400 | `密码不能为空` | `password` 为 null 或空 |
| 400 | `角色不能为空` | `role` 为 null 或空 |
| 400 | `角色参数不合法` | `role` 不是 `OWNER` / `CUSTOMER` |
| 400 | `账号或密码错误` | 账号不存在**或**密码不匹配（两种情况同一文案） |
| 400 | `该账号是老板账号，请切换到老板登录` | 账号密码正确，但传了 `CUSTOMER` 而实际是 `OWNER` |
| 400 | `该账号是消费者账号，请切换到消费者登录` | 账号密码正确，但传了 `OWNER` 而实际是 `CUSTOMER` |
| 500 | `系统内部错误，请联系管理员` | 未预期异常 |

> 多项为空时，按「账号」→「密码」→「角色」顺序校验，**只返回第一个错误**，不拼接多条。需求文档要求的「账号密码都空时同时提示两条」由前端本地校验负责，正常流程下用户看不到后端这几条文案。

### 3.2 查询某老板的摊位

`GET /api/owners/{ownerId}/stall`

- 路径参数 `ownerId`：Long，即登录返回的 `accountId`
- 响应 `data`：`StallDTO`，**摊位尚未填写时为 `null`**

| code | message | 触发条件 |
|------|---------|----------|
| 400 | `摊主 ID 不合法` | `ownerId` 为 null 或 ≤ 0 |
| 400 | `该账号不是老板账号` | 账号角色不是 `OWNER` |
| 404 | `账号不存在` | 查不到账号。**id 只进 `log.warn`，不进 message** |

> 「摊位还没填写」**不是错误**，返回 `code=200` + `data=null`。不要用 404 表达——404 的含义是账号不存在。

### 3.3 保存某老板的摊位

`PUT /api/owners/{ownerId}/stall`

请求体：

| 字段 | 类型 | 必填 | 约束 |
|------|------|------|------|
| `stallName` | string | 是 | 去首尾空格后 1–20 字 |
| `mainBusiness` | string | 是 | 去首尾空格后 1–20 字 |

响应 `data`：`StallDTO`，**保存后从库里重新读出的最新值**（含真实的 `updatedAt`，前端排序依赖它）

| code | message | 触发条件 |
|------|---------|----------|
| 400 | `摊主 ID 不合法` | `ownerId` 为 null 或 ≤ 0 |
| 400 | `请填写摊位名称` | 去空格后为空 |
| 400 | `请填写主营业务` | 去空格后为空 |
| 400 | `摊位名称不能超过 20 个字` | 去空格后长度 > 20 |
| 400 | `主营业务不能超过 20 个字` | 去空格后长度 > 20 |
| 400 | `该账号不是老板账号` | 账号角色不是 `OWNER` |
| 404 | `账号不存在` | 查不到账号。**id 只进 `log.warn`，不进 message** |

> 两项都为空时，按「摊位名称」→「主营业务」顺序校验，**只返回第一个错误**，不拼接多条。需求文档要求的「两项都空时同时提示两条」由前端本地校验负责，正常流程下用户看不到后端这条文案。

### 3.4 摊位列表

`GET /api/stalls`

- 无请求参数
- 响应 `data`：`StallDTO[]`，按更新时间倒序
- 空列表返回 `code=200` + `data=[]`，不是 404

## 四、数据模型

### 4.1 `account` 表字段

| 字段 | 业务含义 | 约束 |
|------|----------|------|
| 主键 | 账号唯一标识 | — |
| 账号名 | 登录用账号 | **唯一** |
| 密码 | 登录密码 | 本期明文，见第六章安全 |
| 角色 | `OWNER` / `CUSTOMER` | 非空 |
| 创建时间 / 更新时间 | — | — |

### 4.2 `stall` 表字段

| 字段 | 业务含义 | 约束 |
|------|----------|------|
| 主键 | 摊位唯一标识 | — |
| 摊主 ID | 关联 `account` 主键 | **唯一**（一个老板只能有一个摊位，靠唯一约束兜住并发重复插入） |
| 摊位名称 | 消费者看到的招牌名 | 1–20 字，**允许重复**，不查重 |
| 主营业务 | 摊位卖什么 | 1–20 字 |
| 创建时间 / 更新时间 | — | 更新时间支撑列表倒序，建议加索引 |

- 列名用下划线，靠全局 `map-underscore-to-camel-case` 映射到驼峰字段
- `stall` 表初始无数据
- 不建物理外键，关联由业务层保证
- 字段类型、索引、建表语句细节由 `ms-developer-be` 按 core 文档的表设计约定决定

### 4.3 DTO 字段

| DTO | 字段 |
|-----|------|
| `LoginRequest` | `account`、`password`、`role` |
| `SessionDTO` | `accountId`、`account`、`role` |
| `StallSaveRequest` | `stallName`、`mainBusiness` |
| `StallDTO` | `id`、`ownerId`、`stallName`、`mainBusiness`、`updatedAt` |

> **`SessionDTO` 和 `StallDTO` 都不含密码字段。** 密码在 Converter 层就被剔除，不依赖序列化配置。

## 五、业务规则要点

实现方式自定，但以下规则不能变：

**登录**

- **校验顺序：先验账号密码，再验角色。** 顺序颠倒会导致用错密码配错角色时提示「请切换角色」，等于泄露了账号存在性
- 账号不存在和密码错误必须返回**完全相同**的文案
- 密码不进日志，连错误日志也不行

**错误文案**

- `message` 必须是可直接展示给用户的文案，**不得拼接内部入参**（如 `: id=123`）。需要排查的上下文放 `log.warn` 的占位参数里。现有 `UserServiceImpl` 已是这个写法（`log.warn("用户不存在, id={}", id)` + `BusinessException(404, "用户不存在")`），沿用即可

**保存摊位**

- 「查不到则新建、查到则更新」是两步操作，需要保证原子性
- 长度限制按**去首尾空格后**的字符数算
- 返回值必须是从库里重新读出的记录，不能用入参拼对象返回——否则更新时间不是数据库里的真实值，前端排序会对不上
- 创建/更新时间建议由数据库生成，避免应用与数据库时区不一致

**摊位列表**

- 空结果返回空集合，不返回 null
- **本期不分页。** skill `ms-coding-standards` 规定「列表查询必须分页」，这是刻意例外（固定账号最多 3 条）。必须在 Service 的 Javadoc 里注明「进入附近发现需求时改为分页」，不要让这个例外被当成可沿用的先例

## 六、注意事项

### 安全（必须在代码注释中标明替换点）

| 项 | 本期做法 | 风险 | 上线前改成 |
|----|----------|------|-----------|
| 密码存储 | 明文入库 | 库被读到即全部泄露 | 加盐哈希 |
| 身份识别 | 前端保存 `accountId`，调摊位接口时放在路径里 | **改 URL 里的数字就能读写别人的摊位**（`PUT` 是越权写，危害大；`GET` 是越权读，因摊位信息本就对消费者公开，危害较低） | 服务端会话或签名令牌，身份由服务端解析，不信任客户端传的 ID |
| 账号来源 | 固定种子数据 | 账号密码公开 | 真实注册流程 |
| 角色选错提示 | 明确提示「这是老板账号」 | 泄露账号存在性 | 统一回「账号或密码错误」 |

> ⚠️ **第二项是本期最大的安全缺口。** `PUT /api/owners/{ownerId}/stall` 完全信任路径里的 `ownerId`，没有服务端身份校验。**必须在 `StallController` 类注释里写清楚**，并作为下一个涉及登录态需求的首要改造项。本期代码不得部署到任何可被外部访问的环境。

### 其他

- 复用 `Result`、`BusinessException`、`GlobalExceptionHandler`，不新增异常类型
- Controller 不写 try-catch、禁止注入 Mapper、不返回 Entity
- `StallController` 同时承载 `/api/stalls` 和 `/api/owners/{ownerId}/stall`——后者是「摊主的摊位」这个从属关系的自然表达，不拆第三个 Controller
- 迁移脚本写完后把评审稿副本同步到 `01-doc/02-developer/MS-1/sql/`
- 已执行过的 Flyway 脚本不能改，修正一律新增版本号

## 七、本期选型表态

| 事项 | 本期决定 | 说明 |
|------|----------|------|
| 参数校验方式 | **沿用 Service 层手写 if 校验，不引入 `spring-boot-starter-validation`** | core 后端文档把 validation starter 列为需先问用户的决策点。本期校验逻辑简单（非空、长度、角色枚举），手写与现有 `UserServiceImpl` 一致；引入 starter 属新依赖且会带来注解与手写两套校验风格并存。等入参复杂度上来再提请引入 |
| 列表分页 | **不分页**（刻意例外） | 固定账号最多 3 条，须在 Service Javadoc 注明后续改分页 |
| 密码取值 | `123456` | 已在需求文档确定 |

以上三项如有异议请在开发前提出。

## 八、变更记录

| 日期 | 改动内容 |
|------|----------|
| 2026-12-02 | 初始版本，基于需求文档生成骨架 |
