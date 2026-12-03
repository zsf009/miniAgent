# MS-1-01 miniShop-账号登录与角色首页 — 后端开发文档

> 需求文档：`01-doc/01-requirements/MS-1/MS-1-01 miniShop-账号登录与角色首页.md`
> 前端开发文档：`01-doc/02-developer/MS-1/MS-1-01 miniShop-账号登录与角色首页-前端.md`
> 迭代期汇总：`01-doc/02-developer/MS-1/MS-1 miniShop-后端改动汇总与待配合事项.md`（接口契约总表、`message` 全表、跨角色待配合清单）
> 代码根：`/Users/qianqianqian/myWork/java/minShop`，包根 `com.example.demo`
> 状态：**已落地**（2026-12-03）。接口契约与骨架完全一致，未做任何契约变更，前端无需调整。实测记录见第九章。

## 一、实现概述

新增账号登录和摊位信息两组能力。

基础设施不需要动：MS-1-00 已完成持久层接入（`mybatis-spring-boot-starter` 4.0.1 + Flyway + MySQL、数据源配置、`server.port=8080`、`UserMapper` 及 `V1`/`V2` 迁移脚本均已就位）。本期只是在已有骨架上加业务。

两个设计要点：

- 账号和密码作为迁移脚本的种子数据入库，不写在 Java 代码里
- 摊位记录由老板首次保存时创建。这样「摊位信息未填写的老板不出现在列表里」天然成立，列表查询不需要额外过滤

**落地结果：20 个新增文件，0 个已有文件被修改。** `pom.xml`、`application.properties`、`common/` 下三个类、`User` 相关代码全部未动。

## 二、改动文件清单

路径相对 `/Users/qianqianqian/myWork/java/minShop`。全部为新增，层级遵循现有分层，未新增架构概念。

| 文件路径 | 改动类型 | 说明 |
|----------|----------|------|
| `src/main/resources/db/migration/V3__create_account_and_stall_table.sql` | 新增 | 建 `account`、`stall` 两张表 |
| `src/main/resources/db/migration/V4__init_account_data.sql` | 新增 | 5 个固定账号种子数据（DDL 与初始化数据分脚本） |
| `src/main/java/com/example/demo/model/entity/Account.java` | 新增 | 账号实体，含 `ROLE_OWNER`/`ROLE_CUSTOMER` 常量与 `isOwner()` |
| `src/main/java/com/example/demo/model/entity/Stall.java` | 新增 | 摊位实体 |
| `src/main/java/com/example/demo/model/dto/LoginRequest.java` | 新增 | 登录入参 |
| `src/main/java/com/example/demo/model/dto/SessionDTO.java` | 新增 | 登录返回，不含密码 |
| `src/main/java/com/example/demo/model/dto/StallDTO.java` | 新增 | 摊位对外结构 |
| `src/main/java/com/example/demo/model/dto/StallSaveRequest.java` | 新增 | 保存摊位入参 |
| `src/main/java/com/example/demo/model/converter/AccountConverter.java` | 新增 | `Account` → `SessionDTO`，剔除密码。无 `toEntity`（账号是种子数据，无外部构造场景） |
| `src/main/java/com/example/demo/model/converter/StallConverter.java` | 新增 | `Stall` ↔ `StallDTO` |
| `src/main/java/com/example/demo/mapper/AccountMapper.java` | 新增 | `selectByAccountName` / `selectById` |
| `src/main/java/com/example/demo/mapper/StallMapper.java` | 新增 | `selectAllOrderByUpdatedAtDesc` / `selectByOwnerId` / `upsert` |
| `src/main/resources/mapper/AccountMapper.xml` | 新增 | SQL |
| `src/main/resources/mapper/StallMapper.xml` | 新增 | SQL |
| `src/main/java/com/example/demo/service/AuthService.java` | 新增 | 登录业务接口 |
| `src/main/java/com/example/demo/service/impl/AuthServiceImpl.java` | 新增 | 登录业务实现 |
| `src/main/java/com/example/demo/service/StallService.java` | 新增 | 摊位业务接口 |
| `src/main/java/com/example/demo/service/impl/StallServiceImpl.java` | 新增 | 摊位业务实现 |
| `src/main/java/com/example/demo/controller/SessionController.java` | 新增 | `POST /api/sessions` |
| `src/main/java/com/example/demo/controller/StallController.java` | 新增 | `/api/stalls` 与 `/api/owners/{ownerId}/stall` |
| `01-doc/02-developer/MS-1/sql/V3__*.sql`、`V4__*.sql` | 新增 | 评审稿副本，`diff -r` 确认与实际脚本逐字一致 |

**未改动**（与骨架约定一致）：`pom.xml`、`application.properties`、`common/` 下三个类、`User` 相关全部代码、`DemoApplicationTests`。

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

### 4.1 `account` 表（实际落地）

| 列 | 类型 | 约束 | 说明 |
|----|------|------|------|
| `id` | `BIGINT UNSIGNED` | PK, AUTO_INCREMENT | 账号 ID |
| `account_name` | `VARCHAR(50)` | NOT NULL, UNIQUE(`uk_account_name`) | 登录账号名 |
| `password` | `VARCHAR(100)` | NOT NULL | 本期明文，见第六章安全 |
| `role` | `VARCHAR(16)` | NOT NULL | `OWNER` / `CUSTOMER`，取值含义写进列 COMMENT |
| `created_at` | `DATETIME(3)` | NOT NULL DEFAULT CURRENT_TIMESTAMP(3) | |
| `updated_at` | `DATETIME(3)` | NOT NULL, ON UPDATE CURRENT_TIMESTAMP(3) | |

### 4.2 `stall` 表（实际落地）

| 列 | 类型 | 约束 | 说明 |
|----|------|------|------|
| `id` | `BIGINT UNSIGNED` | PK, AUTO_INCREMENT | 摊位 ID |
| `owner_id` | `BIGINT UNSIGNED` | NOT NULL, UNIQUE(`uk_stall_owner`) | 关联 `account.id`，唯一约束保证一个老板一个摊位 |
| `stall_name` | `VARCHAR(20)` | NOT NULL | 允许重复，不查重 |
| `main_business` | `VARCHAR(20)` | NOT NULL | |
| `created_at` | `DATETIME(3)` | NOT NULL DEFAULT CURRENT_TIMESTAMP(3) | |
| `updated_at` | `DATETIME(3)` | NOT NULL, ON UPDATE CURRENT_TIMESTAMP(3), KEY(`idx_stall_updated_at`) | 列表倒序依赖 |

两表均 `ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci`，表与列都有 COMMENT，不建物理外键。

`stall` 表初始无数据，记录在老板首次保存时创建，因此表中存在的摊位信息必然完整。

#### 三处实现决策（骨架把细节交由本 Agent 决定，这里记录依据）

**① 时间字段用 `DATETIME(3)` 而非 core 文档约定的 `DATETIME`**

摊位列表按 `updated_at` 倒序。秒级精度下，两次相邻的人工保存可能落在同一秒，排序会不稳定，而需求测试要点明确要求「先 boss1 保存、再 boss2 保存，boss2 排在前」。毫秒精度消除了这个 flaky 点。已回填 core 文档。

**② 列名 `account_name` 而 DTO 字段叫 `account`**

骨架定的对外字段名是 `account`，但在 `account` 表里再放一个 `account` 列读起来混乱。列名取 `account_name`，Entity 字段 `accountName`，由 `AccountConverter` 完成到 DTO 的 `account` 的映射 —— 这正是 Converter 该承担的职责。**对外契约不受影响。**

**③ 排序加次级键 `id DESC`**

`ORDER BY updated_at DESC, id DESC`。`DATETIME(3)` 仍可能在同一毫秒内重复，次级键保证顺序稳定。

### 4.3 DTO 字段（与前端逐字段一致）

| DTO | 字段 |
|-----|------|
| `LoginRequest` | `account`、`password`、`role` |
| `SessionDTO` | `accountId`、`account`、`role` |
| `StallSaveRequest` | `stallName`、`mainBusiness` |
| `StallDTO` | `id`、`ownerId`、`stallName`、`mainBusiness`、`updatedAt` |

> **`SessionDTO` 和 `StallDTO` 都不含密码字段。** 密码在 Converter 层就被剔除，不依赖序列化配置。已实测响应体中不出现 `password` 字段。

`updatedAt` 实测序列化为 ISO-8601 字符串（如 `"2026-12-03T09:33:27.507"`），与前端 `string` 类型声明一致。Spring Boot 4 默认即此格式，无需额外配置 Jackson。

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

以上三项落地时全部照此执行，未变更。`StallService.listAll()` 的 Javadoc 已写明不分页是刻意例外、不可沿用、以及后续改造时机。

## 八、实现要点

### 8.1 登录校验顺序（代码即此顺序，不可调换）

`AuthServiceImpl.login()` 中依次校验：账号非空 → 密码非空 → 角色非空 → 角色合法 → **账号密码匹配** → 角色匹配。

账号密码必须先于角色校验。颠倒后，用错密码配错角色时会提示「请切换角色」，等于告知该账号存在。

账号不存在与密码错误共用常量 `CREDENTIAL_ERROR = "账号或密码错误"`，由同一个 `if` 分支抛出，从代码结构上保证两种情况文案完全一致，而不是靠两处字符串写得一样。

日志只记 `account`，**密码不进任何级别的日志**。

### 8.2 摊位 upsert 的原子性

`StallMapper.upsert` 用单条 `INSERT ... ON DUPLICATE KEY UPDATE`，靠 `uk_stall_owner` 唯一约束兜住并发重复插入，避免「先查再写」两步操作的竞态。

```sql
INSERT INTO `stall` (owner_id, stall_name, main_business)
VALUES (#{ownerId}, #{stallName}, #{mainBusiness}) AS new
ON DUPLICATE KEY UPDATE
  stall_name = new.stall_name,
  main_business = new.main_business,
  updated_at = CURRENT_TIMESTAMP(3)
```

两个细节：

- **`AS new` 是 MySQL 8.0.19+ 的行别名语法**，替代已弃用的 `VALUES()` 函数。MySQL 8.4 下实测可用
- **`updated_at` 显式赋值**，不依赖列的 `ON UPDATE CURRENT_TIMESTAMP`。若只靠后者，保存与原值完全相同的内容时 MySQL 认为行未变化、不会刷新时间戳，而需求要求「每次保存都更新最近更新时间」。实测已验证相同内容重复保存也会刷新（见 9.4）

> ⚠️ **已知现象：`stall.id` 会跳号。** InnoDB 对 `ON DUPLICATE KEY UPDATE` 即使走更新分支也会预先分配自增值。实测 boss1 连续保存 3 次后，boss2 首次保存拿到的 `id` 是 4 而非 2。这是 MySQL 固有行为，不影响功能（`id` 仅作主键，对外展示与排序都不依赖它连续），记录在此以免后续被误判为 bug。

### 8.3 保存后重新读库

`save()` 在 `upsert` 之后重新 `selectByOwnerId` 并返回，不用入参拼对象。原因是 `updatedAt` 必须是数据库里的真实值，前端列表排序依赖它。

读不到时抛 `IllegalStateException`（而非 `BusinessException`）—— 刚写入却查不到属于不应发生的状态，应当作系统异常走 500 并记录堆栈，不该伪装成业务错误给用户看。

### 8.4 身份校验的能力边界

`StallServiceImpl.requireOwner()` 校验三件事：`ownerId` 合法、账号存在、角色是老板。

**它校验不了「请求者是不是这个账号」。** 本期身份完全由客户端在路径里传入，服务端无认证。这一限制在 `StallController` 类注释和 `requireOwner` 方法注释中都已写明。详见第六章安全表。

## 九、实测记录（2026-12-03）

### 9.1 构建与迁移

| 项 | 结果 |
|----|------|
| `./mvnw -q compile` | ✅ exit 0 |
| `./mvnw test` | ✅ `Tests run: 4, Failures: 0, Errors: 0`（MS-1-00 的 Web 层用例，未受影响） |
| Flyway 迁移 | ✅ `Migrating to version "3 - create account and stall table"` → `"4 - init account data"` → `Successfully applied 2 migrations, now at version v4` |
| 重启后 Flyway | ✅ `Successfully validated 4 migrations` + `Schema minishop is up to date. No migration necessary.` 不重复执行 |
| SQL 评审稿一致性 | ✅ `diff -r` 与 `db/migration/` 逐字一致 |
| 全程日志 ERROR 数 | ✅ 0 |

### 9.2 登录接口（`POST /api/sessions`）

| 场景 | 实际响应 |
|------|----------|
| boss1 + OWNER | `{"code":200,"data":{"accountId":1,"account":"boss1","role":"OWNER"}}` |
| user1 + CUSTOMER | `{"code":200,"data":{"accountId":4,"account":"user1","role":"CUSTOMER"}}` |
| 账号不存在 | `{"code":400,"message":"账号或密码错误"}` |
| 密码错误 | `{"code":400,"message":"账号或密码错误"}` ← **与上一行完全一致** |
| boss1 + CUSTOMER | `{"code":400,"message":"该账号是老板账号，请切换到老板登录"}` |
| user1 + OWNER | `{"code":400,"message":"该账号是消费者账号，请切换到消费者登录"}` |
| 账号空 / 纯空格 | `{"code":400,"message":"账号不能为空"}` |
| 密码空 | `{"code":400,"message":"密码不能为空"}` |
| 角色空 | `{"code":400,"message":"角色不能为空"}` |
| 角色传 `ADMIN` | `{"code":400,"message":"角色参数不合法"}` |
| 账号 `"  boss1  "` | ✅ 登录成功（去首尾空格生效） |
| 密码 `" 123456 "` | ✅ 登录失败（密码不去空格，符合需求） |
| 响应体含 `password` | ✅ 零次出现 |

### 9.3 摊位接口

| 场景 | 实际响应 |
|------|----------|
| `GET /api/stalls` 初始 | `{"code":200,"data":[]}` ← 空数组而非 null |
| `GET /api/owners/1/stall` 未填写 | `{"code":200,"data":null}` ← 200 而非 404 |
| 名称空 / 纯空格 | `{"code":400,"message":"请填写摊位名称"}` |
| 主营业务空 | `{"code":400,"message":"请填写主营业务"}` |
| 名称 21 字 | `{"code":400,"message":"摊位名称不能超过 20 个字"}` |
| 主营业务 21 字 | `{"code":400,"message":"主营业务不能超过 20 个字"}` |
| 名称 1 字 / 20 字 | ✅ 均保存成功（边界包含） |
| 保存 `"  老张煎饼  "` | ✅ 入库为 `老张煎饼`，去空格生效 |
| 消费者账号查 / 存摊位 | `{"code":400,"message":"该账号不是老板账号"}` |
| `ownerId=99`（不存在） | `{"code":404,"message":"账号不存在"}`，id 只进 `log.warn` |
| `ownerId=0` | `{"code":400,"message":"摊主 ID 不合法"}` |
| `ownerId=abc` | `{"code":400,"message":"请求参数格式不正确"}`（MS-1-00 的类型转换 handler 接住） |

### 9.4 需求关键行为

| 需求要点 | 验证结果 |
|----------|----------|
| 列表按更新时间倒序 | ✅ boss1 先存、boss2 后存 → boss2 在前；boss1 再改 → boss1 回到最前 |
| **每次保存都刷新更新时间** | ✅ 保存完全相同的内容，`updatedAt` 从 `09:33:26.338` 变为 `09:33:27.507` |
| 未填写的老板不进列表 | ✅ boss3 从未保存，列表只有 2 条，库中 `stall` 也只有 2 行 |
| 老板只能看到自己的摊位 | ✅ boss1→老张煎饼、boss2→李记麻辣烫、boss3→未填写 |
| 重复保存不产生重复摊位 | ✅ boss1 保存 5 次，`stall` 表始终 1 行（`uk_stall_owner` + upsert 生效） |
| 重启后数据不丢 | ✅ 重启后摊位 2 条仍在，登录仍可用 |
| `updatedAt` 序列化格式 | ✅ ISO-8601 字符串 `"2026-12-03T09:33:27.507"`，与前端 `string` 类型一致 |

### 9.5 验证后的数据状态

验证产生的摊位数据**已清空**（`DELETE FROM stall`），`account` 表 5 条种子数据保留。当前库状态等同于迁移刚完成，给测试留干净起点：

| 表 | 行数 |
|----|------|
| `account` | 5（boss1-3 / user1-2） |
| `stall` | 0 |

## 十、变更记录

| 日期 | 改动内容 |
|------|----------|
| 2026-12-02 | 初始版本，基于需求文档生成骨架 |
| 2026-12-03 | **落地完成**：20 个新增文件，0 个已有文件被修改，接口契约与骨架零偏差。回填实际表结构（时间字段用 `DATETIME(3)`、列名 `account_name`、排序加次级键 `id DESC` 三处决策及依据）、实现要点（登录校验顺序、upsert 原子性与 `AS new` 语法、`id` 跳号现象、保存后重读库、身份校验边界）、第九章完整实测记录 |
| 2026-12-03 | **删除脚手架遗留的 User 全链路**（用户授权，与本需求无直接关系但在同一轮完成）：`V5__drop_legacy_user_table.sql` + 后端 8 个文件（`UserController` / `UserService` / `UserServiceImpl` / `User` / `UserDTO` / `UserConverter` / `UserMapper` / `UserMapper.xml`）。`DemoApplicationTests` 从 `@WebMvcTest(UserController.class)` 迁移到 `@WebMvcTest({SessionController.class, StallController.class})`，用例 4 → 6，新增「空列表返回 `[]`」与「`data=null` 不是错误」两项断言。前端的 `src/services/user.ts`、`src/types/user.ts` **未处理**，需 `ms-developer-fe` 跟进 |
