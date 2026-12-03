# miniShop - 数据模型与存储架构

> 文档性质：`[现状]` 部分来自代码与实际环境探测。
> 持久层已于 2026-12-02 落地（MySQL 8.4 + MyBatis 4.0.1 + Flyway）。2026-12-03 落地 MS-1-01 的账号与摊位模型，并删除了脚手架遗留的 `user` 表。

## 一、现有数据对象 [现状]

两个实体，对应两张业务表。

### Account（账号）— 表 `account`

| 字段 | Java 类型 | 数据库列 | 说明 |
|------|-----------|----------|------|
| `id` | `Long` | `id` BIGINT UNSIGNED AUTO_INCREMENT | 账号 ID |
| `accountName` | `String` | `account_name` VARCHAR(50) NOT NULL UNIQUE | 登录账号名 |
| `password` | `String` | `password` VARCHAR(100) NOT NULL | **本期明文**，上线前必须改加盐哈希 |
| `role` | `String` | `role` VARCHAR(16) NOT NULL | `OWNER` 老板 / `CUSTOMER` 消费者，一个账号只有一种角色 |
| `createdAt` | `LocalDateTime` | `created_at` DATETIME(3) | |
| `updatedAt` | `LocalDateTime` | `updated_at` DATETIME(3) | |

- 实体提供 `ROLE_OWNER` / `ROLE_CUSTOMER` 常量与 `isOwner()` 判定方法
- 账号是固定种子数据（V4 灌入 5 条），不提供增删改，`AccountMapper` 只有读方法

### Stall（摊位）— 表 `stall`

| 字段 | Java 类型 | 数据库列 | 说明 |
|------|-----------|----------|------|
| `id` | `Long` | `id` BIGINT UNSIGNED AUTO_INCREMENT | 摊位 ID |
| `ownerId` | `Long` | `owner_id` BIGINT UNSIGNED NOT NULL UNIQUE | 摊主的账号 ID |
| `stallName` | `String` | `stall_name` VARCHAR(20) NOT NULL | 允许重复，不查重 |
| `mainBusiness` | `String` | `main_business` VARCHAR(20) NOT NULL | |
| `createdAt` | `LocalDateTime` | `created_at` DATETIME(3) | |
| `updatedAt` | `LocalDateTime` | `updated_at` DATETIME(3)，有索引 | 摊位列表倒序依赖 |

- 记录在老板**首次保存摊位信息时创建**，因此表中存在的摊位信息必然完整，列表查询不需要完整性过滤
- 两表均无 ORM 注解，MyBatis 经无参构造 + setter 映射，列名靠全局 `map-underscore-to-camel-case` 转驼峰

### 关联关系

```
account (5 条种子数据: boss1/boss2/boss3/user1/user2)
   ↑
   │ stall.owner_id = account.id
   │ 逻辑关联，无物理外键，由 uk_stall_owner 唯一索引保证一对一
   │
stall
```

**整个库只有这一条关联关系。** 不建物理外键，关联约束由业务层保证（`StallServiceImpl.requireOwner()` 校验账号存在且角色为老板）。

### DTO

| DTO | 字段 | 说明 |
|-----|------|------|
| `LoginRequest` | `account` / `password` / `role` | 登录入参，`role` 用 String 而非枚举（枚举反序列化失败会被兜底成 500） |
| `SessionDTO` | `accountId` / `account` / `role` | **不含密码**，由 `AccountConverter` 剔除 |
| `StallSaveRequest` | `stallName` / `mainBusiness` | |
| `StallDTO` | `id` / `ownerId` / `stallName` / `mainBusiness` / `updatedAt` | `createdAt` 不对外暴露 |

> **列名 `account_name` 与 DTO 字段 `account` 刻意不同名**：在 `account` 表里再放一个 `account` 列读起来混乱，映射由 `AccountConverter` 承担。对外契约不受影响。

### 已删除：`user` 表与 User 全链路 [2026-12-03]

`user` 表（张三/李四/王五）是 MS-1-00 把 `UserServiceImpl` 的内存 mock 落库形成的脚手架示例，与 `account` 账号体系**没有任何关联**（无外键、代码零交叉引用），且表名与 `account` 中的 `user1`/`user2` 账号名撞车，持续造成「账号和用户是怎么关联的」这类误解。

经用户明确授权，于 `V5__drop_legacy_user_table.sql` 删表，同时删除后端 8 个文件（`UserController` / `UserService` / `UserServiceImpl` / `User` / `UserDTO` / `UserConverter` / `UserMapper` / `UserMapper.xml`）。`GET /api/users` 现返回 `code=404 请求的接口不存在`。

> ⚠️ 后续若需要「用户资料」（姓名、手机号、头像），应在 `account` 上加字段或新建 `account_profile` 一对一关联表，**不要重建 `user` 表** —— 它的字段是脚手架随手编的，不是业务设计结果。
>
> `V1`/`V2` 两个迁移脚本**仍保留在迁移链中且不可删除**（Flyway 会校验历史脚本校验和）。迁移链的最终状态是「建了 user 表 → 又删掉」，这是正常的演进记录。

## 二、持久层落地清单 [现状]

| 项 | 状态 |
|----|------|
| 数据库依赖（driver） | ✅ `com.mysql:mysql-connector-j`（runtime，26.10.0） |
| ORM 依赖 | ✅ `mybatis-spring-boot-starter:4.0.1` |
| 迁移工具依赖 | ✅ `spring-boot-flyway` + `flyway-core` + `flyway-mysql`（11.14.1） |
| `DataSource` 配置 | ✅ `application.properties`，Hikari 7.0.2 |
| Mapper 接口 | ✅ `mapper/AccountMapper.java`、`mapper/StallMapper.java`（`@Mapper`） |
| Mapper XML | ✅ `resources/mapper/AccountMapper.xml`、`StallMapper.xml` |
| 迁移脚本 | ✅ `resources/db/migration/` 下 V1–V5，全部已执行 |
| 事务注解 | ✅ Service 实现方法上标 `@Transactional`，只读查询加 `readOnly = true` |
| 内存 mock | ✅ 已彻底移除 |
| Mapper 层自动化测试 | ❌ 无，靠真实启动实测（后续待办：`minishop_test` 库 + 集成测试） |

## 三、数据库环境 [现状]

数据库**已就绪**（依据 skill `ms-coding-standards` 第二章，2026-12-02 实测）：

| 项 | 值 |
|----|----|
| 数据库 | MySQL 8.4.11（Oracle 官方 tar.gz，装在 `/usr/local/mysql`） |
| 端口 / socket | `3306` / `/tmp/mysql.sock` |
| 库名 | `minishop`，已创建 |
| 字符集 / 排序规则 | `utf8mb4` / `utf8mb4_0900_ai_ci` |
| 账号 | `root`，**空密码**（仅本机开发库） |
| 存储引擎 | InnoDB |
| 启动 | `/usr/local/mysql/bin/mysqld_safe --basedir=/usr/local/mysql --datadir=/usr/local/mysql/data &` |
| 停止 | `/usr/local/mysql/bin/mysqladmin -u root shutdown` |

实例在运行，**后端代码已连上并完成迁移**（2026-12-03 实测，当前版本 v5）。库中现有 `account`、`stall`、`flyway_schema_history` 三张表。

> ⚠️ root 空密码仅适用于本机开发库。这套配置**不能用于任何可被外部访问的环境**。

## 四、持久层方案 [现状：已落地]

**选型已定型并落地**，不再询问用户：

| 项 | 方案 |
|----|------|
| ORM | `mybatis-spring-boot-starter` **4.0.1** — 必须显式写版本（不在 Boot BOM 中），**绝不能用 3.x**（只支持 Boot 3，会启动失败） |
| 驱动 | `mysql-connector-j`，scope `runtime`，版本由 BOM 托管 |
| 迁移工具 | **`spring-boot-flyway`** + `flyway-core` + `flyway-mysql`（版本由 BOM 托管） |
| 迁移脚本位置 | `src/main/resources/db/migration/` |
| Mapper 接口 | `com.example.demo.mapper` 包下，`@Mapper` 标注 |
| Mapper XML | `src/main/resources/mapper/*.xml` |

> ⚠️ **`spring-boot-flyway` 不可省。** Spring Boot 4 把各集成的自动配置从 `spring-boot-autoconfigure` 拆成了独立模块，`FlywayAutoConfiguration` 位于 `org.springframework.boot:spring-boot-flyway`（包 `org.springframework.boot.flyway.autoconfigure`），`flyway-core` 不会传递带入它。
> 本文档此前只列了 `flyway-core` + `flyway-mysql`，实测该组合在 Boot 4 下**静默失效**：编译通过、依赖树正常、应用正常启动，但启动日志零条 Flyway 记录、表也没建。

实测依赖树：starter 4.0.1 带入 `spring-boot-starter-jdbc:4.0.10`、`mybatis:3.5.19`、`mybatis-spring:4.0.0`、`HikariCP:7.0.2`、`spring-jdbc:7.0.11`；`mysql-connector-j:26.10.0`；`spring-boot-flyway:4.0.10`；`flyway-core`/`flyway-mysql:11.14.1`。无冲突。

**不引入 JPA，不引入 MyBatis-Plus。**

> ⚠️ 工作空间 README 的「已知待决策项」仍把持久层写成未定，**该处已过期**，以本节为准。README 不在本 Agent 可写范围，需用户自行同步。

### 配置（入库的 `application.properties`，已落地）

```properties
spring.application.name=demo
server.port=8080
spring.datasource.url=jdbc:mysql://localhost:3306/minishop?useUnicode=true&characterEncoding=UTF-8&serverTimezone=Asia/Shanghai
spring.datasource.username=${DB_USER:root}
spring.datasource.password=${DB_PASSWORD:}
mybatis.mapper-locations=classpath:mapper/*.xml
mybatis.configuration.map-underscore-to-camel-case=true
spring.flyway.enabled=true
spring.flyway.locations=classpath:db/migration
```

> ⚠️ **`characterEncoding` 必须填 Java 字符集名 `UTF-8`，不能填 `utf8mb4`。** 本文档此前的模板写的是 `utf8mb4`，实测抛 `SQLException: Unsupported character encoding 'utf8mb4'`（根因 `UnsupportedEncodingException`）。该参数走 `Charset.forName()`，驱动会自行把 `UTF-8` 映射到服务端 `utf8mb4`。
> 坑点在于 Hikari 懒初始化：**启动阶段不报错，首次请求才抛 500**。中文落库已实测正确（`hex(left(name,1))` = `E5BCA0`）。

`server.port=8080` 显式固定：前端 `vite.config.ts` 的 `/api` 代理 target 依赖它。

凭据只能用 `${VAR:默认}` 占位；真实凭据放 `application-local.properties`（后端仓库 `.gitignore` 已忽略）。**任何情况下不把真实密码写进会入库的文件。**

### 验证要求（持久层改动必做）

`./mvnw -q compile` 只验证依赖解析，`./mvnw test` 的 `@WebMvcTest` 切片不加载 DataSource —— **两者全绿也不能证明数据库通了**。持久层改动必须真实启动一次：

```bash
./mvnw -q -DskipTests package
nohup java -jar target/litttle-0.0.1-SNAPSHOT.jar > /tmp/minishop-boot.log 2>&1 &
# 确认日志含 "Successfully applied N migrations"，curl 验完即 pkill
```

启动前确认 MySQL 在跑；不自行启停数据库服务。

### 职责边界（不可破）

- Mapper 只做数据存取，**不含业务逻辑、不做 DTO 转换**
- Mapper 方法返回 Entity 或基本类型，**不返回 DTO**
- Service 仍是唯一业务逻辑层，负责 Entity→DTO 转换和抛 `BusinessException`
- Controller **禁止直接注入 Mapper**，必须经 Service
- `@Transactional` 标在 Service 实现方法上，不标在 Controller 或 Mapper 上；只读查询加 `readOnly = true`
- 同类内部方法互调不走代理、事务不生效；需要事务的方法必须由外部调用

## 五、建表与迁移脚本约定 [现状]

- 脚本路径：`src/main/resources/db/migration/`
- 命名：`V<序号>__<蛇形描述>.sql`，序号递增且不重复
- **已执行过的脚本绝不修改**，修正一律新增版本号（Flyway 会校验历史脚本校验和，改了会启动失败）
- **禁止任何形式的自动建表**，表结构只由迁移脚本定义
- 一个脚本对应一次结构变更，不把不相关的改动塞在一起
- DDL 和初始化数据分开写在不同脚本
- 不在迁移脚本里写 `DROP TABLE` / `DELETE` 这类破坏性语句，除非用户明确要求
- **SQL 评审稿同时放 `01-doc/02-developer/MS-N/sql/`，内容必须与 `db/migration/` 下实际脚本逐字一致**

已执行的脚本（`flyway_schema_history` 中 `success=1`，**全部不可修改**）：

| 版本 | 脚本 | 内容 |
|------|------|------|
| V1 | `V1__create_user_table.sql` | 建 `user` 表（该表已由 V5 删除，脚本保留不可删） |
| V2 | `V2__init_user_data.sql` | 灌入 3 条示例用户数据（同上） |
| V3 | `V3__create_account_and_stall_table.sql` | 建 `account`、`stall` 两张表 |
| V4 | `V4__init_account_data.sql` | 灌入 5 条固定账号种子数据 |
| V5 | `V5__drop_legacy_user_table.sql` | 删除脚手架遗留的 `user` 表（经用户明确授权） |

> 迁移链呈现「建了 `user` 表 → 又删掉」，这是正常的演进记录。**已执行脚本绝不能为了让历史"干净"而删改** —— Flyway 校验历史校验和，改动会导致启动失败。

> Flyway 对 MySQL 8.4 会报一条 `WARN: Using MySQL 8.4 which is newer than the version Flyway has been verified with`，仅兼容性提示，迁移实际执行成功。

## 六、表设计约定 [现状：已在 `account` / `stall` 表上确立]

| 项 | 约定 |
|----|------|
| 表名 | 小写下划线、单数（`account`、`stall`、`pre_order_item`）。与 MySQL 关键字同名时 SQL 中统一加反引号 |
| 字段名 | 小写下划线（`created_at`、`order_no`、`main_business`） |
| 主键 | 每表必须有；`id`，`BIGINT UNSIGNED AUTO_INCREMENT` |
| 对外编号 | `xxx_no`，加唯一索引，不用主键对外暴露 |
| 字符串 | `VARCHAR(n)`，n 按业务实际长度给，不无脑 255 |
| 金额 | `DECIMAL(x,2)`，单位元保留两位小数。**禁止 `FLOAT` / `DOUBLE`** 【待首次出现】 |
| 状态 / 枚举 | 短 `VARCHAR` 或 `TINYINT`，取值含义必须写进字段 `COMMENT` 和需求文档（已落地：`account.role` 用 `VARCHAR(16)` 存 `OWNER` / `CUSTOMER`） |
| 时间 | `created_at` / `updated_at`，`DEFAULT CURRENT_TIMESTAMP` + `ON UPDATE CURRENT_TIMESTAMP` |
| 时间精度 | **参与排序的时间字段必须用 `DATETIME(3)`** —— 秒级精度下两次相邻的人工操作可能落在同一秒，排序会不稳定、测试会 flaky。`account` / `stall` 统一用 `DATETIME(3)`，避免同库两套精度 |
| 排序稳定性 | 按时间倒序的列表必须补次级键（已落地：`ORDER BY updated_at DESC, id DESC`），毫秒也可能撞 |
| 唯一索引 | 命名 `uk_<表名>_<列名>`（已落地：`uk_account_name`、`uk_stall_owner`） |
| 普通索引 | 命名 `idx_<表名>_<列名>`（已落地：`idx_stall_updated_at`） |
| 一对一关联 | 在从表的外键列上加唯一索引（已落地：`stall.owner_id`），用它兜住并发重复插入 |
| 逻辑删除 | 是否启用待决策；若启用统一用 `is_deleted TINYINT DEFAULT 0` 【待决策】 |
| 注释 | 表和字段都必须写 `COMMENT` |
| 建表语句 | 必须显式 `ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci` |
| 外键 | 不建物理外键，关联约束由业务层保证 |
| 列名映射 | 全局开启 `map-underscore-to-camel-case=true`，下划线列名自动映射驼峰字段；不写 `<resultMap>` |

> ⚠️ 时间字段的**数据库列名用 `created_at` / `updated_at`**（下划线），映射到 Java 侧为 `createdAt` / `updatedAt`。业务术语表里的「时间字段统一 `xxxTime`」指的是业务语义字段（如 `openTime` 营业时段），两者不冲突但不要混用。

## 七、Entity / DTO 分层约定 [现状]

| 层 | 用途 | 规则 |
|----|------|------|
| Entity | 对应数据库表结构 | 只在 Service 及以下层使用，不作为接口返回值 |
| DTO | 对外传输 | Controller 入参和返回值只用 DTO |
| Converter | 两者转换 | `model.converter` 下静态工具类，构造器私有，含 null 判空 |

以上三层在 `Account` / `SessionDTO` / `AccountConverter` 与 `Stall` / `StallDTO` / `StallConverter` 上已落地。

`toDTO` / `toEntity` **成对提供不是硬性要求**：`AccountConverter` 只有 `toSessionDTO`，因为账号是固定种子数据，不存在由外部入参构造账号实体的场景；硬凑一个 `toEntity` 反而给密码字段开了个写入口。

字段裁剪与脱敏在 Converter 里做，不在 Controller 里改。现有案例：

| 案例 | 裁剪内容 | 目的 |
|------|----------|------|
| `Account` → `SessionDTO` | **剔除 `password`** | 密码在 Converter 层就不参与转换，不依赖序列化配置，不可能随响应泄露 |
| `Stall` → `StallDTO` | 剔除 `createdAt` | 对外只需要 `updatedAt`（列表排序依赖） |

## 八、变更记录

| 日期 | 改动内容 | 来源 |
|------|----------|------|
| 2026-12-02 | 初始版本，基于 minShop 代码分析与本机数据库环境探测生成 | 代码分析 |
| 2026-12-02 | 持久层由「待裁决」改为「已定型」，补全实测依赖树、配置模板、职责边界与测试处理要求；数据库环境改为 `[现状]`（库已建、root 空密码）；表设计约定对齐 skill | skill `ms-coding-standards` |
| 2026-12-02 | **持久层落地，全文由【待落地】改为 `[现状]`**：`user` 表建成、`UserMapper` 接入、内存 mock 移除；修正两处会导致运行时失败的错误 —— 依赖清单补 `spring-boot-flyway`（Boot 4 自动配置拆模块，漏了会静默失效）、`characterEncoding` 由 `utf8mb4` 改为 `UTF-8`（前者直接连不上）；新增「验证要求」强调编译与单测全绿不能证明数据库通了 | MS-1-00 后端落地实测 |
| 2026-12-03 | **MS-1-01 账号与摊位模型落地**：第一章改写为 `Account` / `Stall` 两实体 + 关联关系图（全库唯一一条：`stall.owner_id → account.id`，逻辑关联无物理外键）；表设计约定补「时间精度用 `DATETIME(3)`」「排序稳定性补次级键」「普通索引命名」「一对一靠唯一索引」四条；第七章补 `Account→SessionDTO` 剔除密码的裁剪案例，并说明 `toDTO`/`toEntity` 成对不是硬性要求 | MS-1-01 后端落地 |
| 2026-12-03 | **删除脚手架遗留的 `user` 表与 User 全链路**（经用户明确授权）：新增 `V5__drop_legacy_user_table.sql`，后端删 8 个文件。原因是它与 `account` 账号体系零关联、表名与 `user1`/`user2` 账号名撞车，持续造成「账号和用户如何关联」的误解。迁移脚本清单补 V1–V5 全量并注明 V1/V2 保留不可删 | 用户授权 |
