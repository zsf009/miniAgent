# miniShop - 数据模型与存储架构

> 文档性质：`[现状]` 部分来自代码与实际环境探测。
> **核心事实：持久层已于 2026-12-02 落地（MySQL 8.4 + MyBatis 4.0.1 + Flyway），`user` 表已建、数据已迁入，内存 mock 已全部移除。** 详见 `01-doc/02-developer/MS-1/MS-1-00 miniShop-前后端对接基础设施-后端.md`。

## 一、现有数据对象 [现状]

只有一个实体，定义在后端 `model/entity/User.java`，对应数据库表 `user`：

### User（Entity）

| 字段 | Java 类型 | 数据库列 | 说明 |
|------|-----------|----------|------|
| `id` | `Long` | `id` BIGINT UNSIGNED AUTO_INCREMENT | 用户唯一标识 |
| `name` | `String` | `name` VARCHAR(50) NOT NULL | 用户名 |
| `email` | `String` | `email` VARCHAR(100) NOT NULL UNIQUE | 邮箱 |
| `createdAt` | `LocalDateTime` | `created_at` DATETIME | 创建时间，数据库默认值维护 |
| `updatedAt` | `LocalDateTime` | `updated_at` DATETIME | 更新时间，`ON UPDATE CURRENT_TIMESTAMP` |

- 纯 POJO：无参构造 + `User(Long, String, String)` 业务字段构造 + 全字段 getter/setter
- **无 ORM 注解**，MyBatis 经无参构造 + setter 映射，列名靠全局 `map-underscore-to-camel-case=true` 转驼峰
- 时间字段只读，不进 DTO

### UserDTO

对外传输对象，字段为 `id` / `name` / `email`。**不含 `createdAt` / `updatedAt`** —— 这是目前唯一的 Entity→DTO 字段裁剪案例。转换由 `model/converter/UserConverter` 的静态方法完成。

### 数据来源

`UserMapper`（`com.example.demo.mapper`）经 `resources/mapper/UserMapper.xml` 读 `user` 表。初始数据由 Flyway `V2__init_user_data.sql` 灌入，内容与改造前的内存 mock 一致：

| id | name | email |
|----|------|-------|
| 1 | 张三 | zhangsan@example.com |
| 2 | 李四 | lisi@example.com |
| 3 | 王五 | wangwu@example.com |

当前仍只有读路径（`selectList` / `selectById`），无写接口。

## 二、持久层落地清单 [现状]

| 项 | 状态 |
|----|------|
| 数据库依赖（driver） | ✅ `com.mysql:mysql-connector-j`（runtime，26.10.0） |
| ORM 依赖 | ✅ `mybatis-spring-boot-starter:4.0.1` |
| 迁移工具依赖 | ✅ `spring-boot-flyway` + `flyway-core` + `flyway-mysql`（11.14.1） |
| `DataSource` 配置 | ✅ `application.properties`，Hikari 7.0.2 |
| Mapper 接口 | ✅ `mapper/UserMapper.java`（`@Mapper`） |
| Mapper XML | ✅ `resources/mapper/UserMapper.xml` |
| 迁移脚本 | ✅ `resources/db/migration/V1__create_user_table.sql`、`V2__init_user_data.sql` |
| 事务注解 | ✅ `UserServiceImpl` 两个查询方法标 `@Transactional(readOnly = true)` |
| 内存 mock | ✅ 已删除，无两套数据源 |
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

实例在运行，**后端代码已连上并完成迁移**（2026-12-02 18:40 实测：`Successfully applied 2 migrations to schema minishop, now at version v2`）。库中现有 `user` 和 `flyway_schema_history` 两张表。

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

已执行的脚本（`flyway_schema_history` 中 `success=1`，**不可修改**）：

| 版本 | 脚本 | 内容 |
|------|------|------|
| V1 | `V1__create_user_table.sql` | 建 `user` 表 |
| V2 | `V2__init_user_data.sql` | 灌入 3 条初始用户数据 |

> Flyway 对 MySQL 8.4 会报一条 `WARN: Using MySQL 8.4 which is newer than the version Flyway has been verified with`，仅兼容性提示，迁移实际执行成功。

## 六、表设计约定 [现状：已在 `user` 表上确立]

| 项 | 约定 |
|----|------|
| 表名 | 小写下划线、单数（`user`、`stall`、`pre_order_item`）。与 MySQL 关键字同名时（如 `user`）SQL 中统一加反引号 |
| 字段名 | 小写下划线（`created_at`、`order_no`、`main_business`） |
| 主键 | 每表必须有；`id`，`BIGINT UNSIGNED AUTO_INCREMENT` |
| 对外编号 | `xxx_no`，加唯一索引，不用主键对外暴露 |
| 字符串 | `VARCHAR(n)`，n 按业务实际长度给，不无脑 255 |
| 金额 | `DECIMAL(x,2)`，单位元保留两位小数。**禁止 `FLOAT` / `DOUBLE`** 【待首次出现】 |
| 状态 | `TINYINT` 或短 `VARCHAR`，取值含义必须写进字段 `COMMENT` 和需求文档 【待首次出现】 |
| 时间 | `created_at` / `updated_at`，类型 `DATETIME`，`DEFAULT CURRENT_TIMESTAMP` + `ON UPDATE CURRENT_TIMESTAMP` |
| 唯一索引 | 命名 `uk_<表名>_<列名>`（已落地：`uk_user_email`） |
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
| Converter | 两者转换 | `model.converter` 下静态工具类，构造器私有，`toDTO` / `toEntity` 成对提供并含 null 判空 |

以上三层在 `User` / `UserDTO` / `UserConverter` 上已落地。

字段裁剪或脱敏在 Converter 里做，不在 Controller 里改。**现有唯一的裁剪案例**：`User` 的 `createdAt` / `updatedAt` 不进 `UserDTO`，前端拿不到时间字段。涉及密码等敏感字段的域落地时需确保敏感字段不进 DTO 【待落地】。

## 八、变更记录

| 日期 | 改动内容 | 来源 |
|------|----------|------|
| 2026-12-02 | 初始版本，基于 minShop 代码分析与本机数据库环境探测生成 | 代码分析 |
| 2026-12-02 | 持久层由「待裁决」改为「已定型」，补全实测依赖树、配置模板、职责边界与测试处理要求；数据库环境改为 `[现状]`（库已建、root 空密码）；表设计约定对齐 skill | skill `ms-coding-standards` |
| 2026-12-02 | **持久层落地，全文由【待落地】改为 `[现状]`**：`user` 表建成、`UserMapper` 接入、内存 mock 移除、`User` 增 `createdAt`/`updatedAt`；修正两处会导致运行时失败的错误 —— 依赖清单补 `spring-boot-flyway`（Boot 4 自动配置拆模块，漏了会静默失效）、`characterEncoding` 由 `utf8mb4` 改为 `UTF-8`（前者直接连不上）；新增「验证要求」强调编译与单测全绿不能证明数据库通了 | MS-1-00 后端落地实测 |
