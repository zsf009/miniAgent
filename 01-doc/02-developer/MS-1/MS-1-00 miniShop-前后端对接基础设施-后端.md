# MS-1-00 miniShop-前后端对接基础设施 — 后端开发文档

> 需求来源：用户口述「先不做需求，完成与前端的链接、生成文档，以及数据库的打通」，无正式需求文档
> 前端文档：`01-doc/02-developer/MS-1/MS-1-00 miniShop-前后端对接基础设施-前端.md`（第四章为前端对后端的诉求清单，本文逐项回应）
> 迭代期汇总：`01-doc/02-developer/MS-1/MS-1 miniShop-后端改动汇总与待配合事项.md`（**接口契约现状以汇总文档为准**）
> 关联 core 文档：`core/miniShop-后端架构与编码规范约束.md`、`core/miniShop-数据模型与存储架构.md`
>
> ⚠️ **本文描述的 `user` 表与 User 全链路已于 2026-12-03 删除**（经用户授权，见第十章变更记录与 `core/miniShop-数据模型与存储架构.md` 第一章末）。下文保留当时的实现记录，**不改写历史**；但其中关于 `user` 表、`UserMapper`、`GET /api/users` 的描述已不是现状。本期真正长期生效的产出是：持久层接入（MyBatis + Flyway + MySQL）、端口固定 8080、框架级错误的 `Result` 包装。

## 一、实现概述

两件事：

1. **数据库打通** — 接入 MySQL 8.4 + MyBatis 4.0.1 + Flyway，建 `user` 表并迁移原有 3 条内存 mock 数据，`UserServiceImpl` 改为经 Mapper 真实读库，不留两套数据源。
2. **前后端链路打通** — 落实前端文档第四章的 P0 项：固定端口 8080、补齐「路径不存在 / 方法不匹配 / 路径参数类型错」三类框架级错误的 `Result` 包装，并清理 `message` 中的技术细节。

**不做**：不改任何接口路径与响应 `data` 结构（前端零改动）、不加 CORS（开发期走 Vite 代理）、不做分页接口、不引入 validation / Lombok / Swagger / Spring Security。

## 二、改动文件清单

| 文件路径 | 改动类型 | 说明 |
|----------|----------|------|
| `pom.xml` | 修改 | 新增 MyBatis starter 4.0.1、mysql-connector-j、spring-boot-flyway、flyway-core、flyway-mysql |
| `src/main/resources/application.properties` | 修改 | 显式 `server.port=8080`；数据源、MyBatis、Flyway 配置 |
| `src/main/resources/db/migration/V1__create_user_table.sql` | 新增 | 建 `user` 表 |
| `src/main/resources/db/migration/V2__init_user_data.sql` | 新增 | 迁入原 mock 的 3 条用户数据 |
| `src/main/java/com/example/demo/mapper/UserMapper.java` | 新增 | `@Mapper` 接口，2 个方法 |
| `src/main/resources/mapper/UserMapper.xml` | 新增 | SQL 定义 |
| `src/main/java/com/example/demo/model/entity/User.java` | 修改 | 新增 `createdAt` / `updatedAt` 字段（仅 getter/setter，构造器不变） |
| `src/main/java/com/example/demo/service/impl/UserServiceImpl.java` | 修改 | 删除内存 mock，构造器注入 `UserMapper`，加 `@Transactional(readOnly = true)` 与日志 |
| `src/main/java/com/example/demo/common/GlobalExceptionHandler.java` | 修改 | 新增 404 / 405 / 400 三个框架异常 handler |
| `src/test/java/com/example/demo/DemoApplicationTests.java` | 修改 | `@SpringBootTest` → `@WebMvcTest` + `@MockitoBean`，避免连库 |

（路径相对 `/Users/qianqianqian/myWork/java/minShop`）

**未改动**：`UserController`、`UserService`、`UserDTO`、`UserConverter`、`Result`、`BusinessException`、`HelloController`、`DemoApplication`。接口契约与前端类型完全不变。

## 三、后端实现

### 3.1 接口设计

路径、请求参数、响应 `data` 结构**全部未变**，仅数据来源由内存改为数据库，部分错误码语义收紧。

| 方法 | 路径 | 请求参数 | 响应 data 结构 | 错误码 |
|------|------|----------|----------------|--------|
| GET | `/hello` | — | `String`（`"Hello Spring Boot!"`） | — |
| GET | `/api/users` | — | `UserDTO[]`，无数据时 `[]` | 500 系统异常 |
| GET | `/api/users/{id}` | `id`（path，Long，必填） | `UserDTO{id,name,email}` | 400 id 不合法 / 404 用户不存在 / 500 |

`UserDTO` 字段仍为 `id` / `name` / `email`，与前端 `src/types/user.ts` 的 `User` 一致。表上新增的 `created_at` / `updated_at` **只进 Entity，不进 DTO**，不对外暴露。

#### 错误码清单（前端文档 P1-1：后端维护并同步）

| code | 含义 | 触发场景 | message 示例 |
|------|------|----------|--------------|
| 200 | 成功 | — | `success` |
| 400 | 入参不合法 | `BusinessException` 单参构造；路径参数类型转换失败 | `用户 ID 不合法` / `请求参数格式不正确` |
| **404** | 资源不存在 / **接口不存在** | `BusinessException(404, ...)`；`NoResourceFoundException` | `用户不存在` / `请求的接口不存在` |
| **405**（新增） | 请求方法不支持 | `HttpRequestMethodNotSupportedException` | `请求方法不支持` |
| 500 | 系统内部错误 | 未捕获异常兜底 | `系统内部错误，请联系管理员` |

> ⚠️ **405 是本次新增的业务码**，前端按 P1-1 需同步到请求层的 code 分流逻辑。404 的语义从「业务资源不存在」扩展为「业务资源不存在 **或** 接口路径不存在」，两者靠 `message` 区分。

### 3.2 业务逻辑

#### 框架级错误的 Result 包装（前端文档 P0-2）

`GlobalExceptionHandler` 新增三个 handler，使这三类错误也返回 `Result` 结构而非 Spring 默认错误体：

| 异常 | 来源 | 返回 | 日志级别 |
|------|------|------|----------|
| `NoResourceFoundException` | 路径无匹配 handler（如 `/api/not-exist`） | `Result.error(404, "请求的接口不存在")` | `warn` |
| `HttpRequestMethodNotSupportedException` | 方法不匹配（如 `POST /api/users`） | `Result.error(405, "请求方法不支持")` | `warn` |
| `MethodArgumentTypeMismatchException` | 路径参数类型转换失败（如 `/api/users/abc`） | `Result.error(400, "请求参数格式不正确")` | `warn` |

原因：这三类异常过去被 `@ExceptionHandler(Exception.class)` 兜底成 `code=500 系统内部错误`，语义错误且掩盖前端的路径 / 方法拼写问题。更具体的 handler 优先级高于 `Exception.class`，兜底逻辑不受影响。

技术细节（实际路径、实际方法、实际参数值）只进日志，不进 `message`（前端文档 P1-2）。

#### 用户查询

| 方法 | 逻辑 |
|------|------|
| `getAllUsers()` | `userMapper.selectList(0, 200)` → 逐条 `UserConverter.toDTO` → 返回 `List<UserDTO>`；无数据返回空列表（前端文档 P0-4，不返回 `null`） |
| `getUserById(id)` | `id == null \|\| id <= 0` → `BusinessException("用户 ID 不合法")`（400）；`userMapper.selectById(id)` 返回 `null` → `BusinessException(404, "用户不存在")`；否则 `UserConverter.toDTO` |

两个方法都标 `@Transactional(readOnly = true)`。

**`message` 去技术细节**：原 `"用户不存在: id=" + id` 改为 `"用户不存在"`，`id` 改为 `log.warn` 输出。前端直接展示 `message`，不应看到内部入参（前端文档 P1-2）。

**列表分页的过渡处理**：编码规范要求「列表查询必须 `LIMIT` 分页，禁止无界查询」，但 `GET /api/users` 的现有契约是裸数组、前端已按 `User[]` 建型。本次不改契约，做法是 SQL 层固定 `LIMIT 0, 200` 兜底，Service 内以常量 `DEFAULT_LIST_LIMIT = 200` 表达。**这是过渡措施**，真正的分页响应结构（前端文档 P1-3）等首个带列表的业务需求时统一定义，届时新增分页接口而非改这个。

### 3.3 数据模型

#### 表 `user`

> 表名加反引号书写。`user` 在 MySQL 8.4 是非保留关键字，可作表名，但与系统表 `mysql.user` 同名，SQL 中统一写 `` `user` `` 避免歧义。

| 列 | 类型 | 约束 | 说明 |
|----|------|------|------|
| `id` | `BIGINT UNSIGNED` | PK, AUTO_INCREMENT | 用户 ID |
| `name` | `VARCHAR(50)` | NOT NULL | 用户名 |
| `email` | `VARCHAR(100)` | NOT NULL, UNIQUE(`uk_user_email`) | 邮箱 |
| `created_at` | `DATETIME` | NOT NULL DEFAULT CURRENT_TIMESTAMP | 创建时间 |
| `updated_at` | `DATETIME` | NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP | 更新时间 |

`ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci`，表与字段均有 `COMMENT`。

初始数据（V2，即原内存 mock 的 3 条，保证前端联调结果与改造前一致）：

| id | name | email |
|----|------|-------|
| 1 | 张三 | zhangsan@example.com |
| 2 | 李四 | lisi@example.com |
| 3 | 王五 | wangwu@example.com |

#### Java 侧

| 类型 | 类名 | 字段 |
|------|------|------|
| Entity | `User` | `Long id` / `String name` / `String email` / `LocalDateTime createdAt` / `LocalDateTime updatedAt` |
| DTO | `UserDTO` | `Long id` / `String name` / `String email`（**未改动**） |
| Converter | `UserConverter` | `toDTO` / `toEntity`（**未改动**，不涉及时间字段） |

`User` 新增的两个时间字段只提供 getter/setter，**不进构造器** —— 现有 `User(Long, String, String)` 构造器被 `UserConverter.toEntity` 使用，改签名会波及无关代码。MyBatis 走无参构造 + setter 映射。

列名 → 字段名靠全局 `mybatis.configuration.map-underscore-to-camel-case=true`，不写 `<resultMap>`。

#### Mapper 方法清单

| 方法 | SQL | 说明 |
|------|-----|------|
| `List<User> selectList(@Param("offset") long offset, @Param("size") int size)` | `SELECT ... FROM \`user\` ORDER BY id LIMIT #{offset}, #{size}` | 参数全用 `#{}` |
| `User selectById(@Param("id") Long id)` | `SELECT ... FROM \`user\` WHERE id = #{id}` | 不存在返回 `null` |

Mapper 只做存取，返回 Entity，不返回 DTO、不含业务逻辑。Controller 不注入 Mapper。

### 3.4 事务边界

| 方法 | 注解 |
|------|------|
| `UserServiceImpl.getAllUsers()` | `@Transactional(readOnly = true)` |
| `UserServiceImpl.getUserById(Long)` | `@Transactional(readOnly = true)` |

本次无写操作，无跨方法事务。

### 3.5 依赖清单

```xml
<dependency>
  <groupId>org.mybatis.spring.boot</groupId>
  <artifactId>mybatis-spring-boot-starter</artifactId>
  <version>4.0.1</version>   <!-- 必须显式写；不在 Boot BOM 中；绝不可用 3.x -->
</dependency>
<dependency>
  <groupId>com.mysql</groupId>
  <artifactId>mysql-connector-j</artifactId>
  <scope>runtime</scope>
</dependency>
<dependency>
  <groupId>org.springframework.boot</groupId>
  <artifactId>spring-boot-flyway</artifactId>   <!-- Boot 4 必需，见下方说明 -->
</dependency>
<dependency>
  <groupId>org.flywaydb</groupId>
  <artifactId>flyway-core</artifactId>
</dependency>
<dependency>
  <groupId>org.flywaydb</groupId>
  <artifactId>flyway-mysql</artifactId>
</dependency>
```

除 MyBatis starter 外都不写版本，由 Boot 4.0.10 BOM 托管。

> ⚠️ **`spring-boot-flyway` 是本次实测补上的，skill `ms-coding-standards` 与 core 文档原先给的四依赖清单在 Boot 4 下不生效。**
> Spring Boot 4 把各集成的自动配置从 `spring-boot-autoconfigure` 拆成了独立模块，`FlywayAutoConfiguration` 位于 `org.springframework.boot:spring-boot-flyway`（包 `org.springframework.boot.flyway.autoconfigure`），`flyway-core` 不会传递带入它。
> 只加 `flyway-core` 的表现是**静默失效**：编译通过、依赖树正常、应用正常启动，但启动日志里一条 Flyway 记录都没有，表也没建。已回填到 core 文档与 skill。

实际解析结果（`dependency:tree`，BUILD SUCCESS 无冲突）：

| 依赖 | 版本 |
|------|------|
| `mybatis-spring-boot-starter` | 4.0.1 |
| `spring-boot-starter-jdbc` | 4.0.10（含 `HikariCP` 7.0.2、`spring-jdbc` 7.0.11） |
| `mybatis` / `mybatis-spring` | 3.5.19 / 4.0.0 |
| `mysql-connector-j` | 26.10.0 |
| `spring-boot-flyway` | 4.0.10 |
| `flyway-core` / `flyway-mysql` | 11.14.1 |

### 3.6 配置项清单

入库的 `src/main/resources/application.properties`：

| 配置项 | 值 | 说明 |
|--------|----|----|
| `spring.application.name` | `demo` | 原有 |
| `server.port` | `8080` | **显式固定**（前端文档 P0-3，Vite 代理 target 依赖它） |
| `spring.datasource.url` | `jdbc:mysql://localhost:3306/minishop?useUnicode=true&characterEncoding=UTF-8&serverTimezone=Asia/Shanghai` | 本机开发库 |
| `spring.datasource.username` | `${DB_USER:root}` | 占位，可用环境变量覆盖 |
| `spring.datasource.password` | `${DB_PASSWORD:}` | 占位，本机库空密码 |
| `mybatis.mapper-locations` | `classpath:mapper/*.xml` | |
| `mybatis.configuration.map-underscore-to-camel-case` | `true` | 全局统一，不写 `<resultMap>` |
| `spring.flyway.enabled` | `true` | |
| `spring.flyway.locations` | `classpath:db/migration` | |

**不入库**：真实凭据只能放 `application-local.properties`（后端 `.gitignore` 已忽略）或环境变量。本次未创建该文件 —— 本机库是 root 空密码，占位默认值即可连上。

**无自动建表配置**，表结构只由 Flyway 脚本定义。

> ⚠️ **`characterEncoding` 必须填 Java 字符集名 `UTF-8`，不能填 `utf8mb4`。**
> core 文档与 skill 原先给的 URL 模板写的是 `characterEncoding=utf8mb4`，实测连接直接失败：
> `java.sql.SQLException: Unsupported character encoding 'utf8mb4'`（根因 `java.io.UnsupportedEncodingException`）。
> 该参数走 `Charset.forName()`，接受的是 Java 字符集名；驱动会自行把 `UTF-8` 映射到服务端的 `utf8mb4`。
> 已实测验证中文正确落库：`SELECT hex(left(name,1)) FROM user WHERE id=1` 得到 `E5BCA0`，即「张」的 UTF-8 编码。已回填 core 文档与 skill。

### 3.7 测试处理

`DemoApplicationTests` 原为 `@SpringBootTest` + 空 `contextLoads()`。引入 `DataSource` 后它会尝试连库，本机 MySQL 未启动时直接启动失败。

改为 `@WebMvcTest(UserController.class)` + `@MockitoBean UserService` + MockMvc 断言，只验证 Web 层与 `Result` 包装，不加载 DataSource / Flyway / MyBatis，**不依赖本机 MySQL**。

> Boot 4 的注解包路径有变：`@WebMvcTest` 在 `org.springframework.boot.webmvc.test.autoconfigure`（**不再是** `org.springframework.boot.test.autoconfigure.web.servlet`）；`@MockitoBean` 在 `org.springframework.test.context.bean.override.mockito`。

| 测试方法 | 断言 | 结果 |
|----------|------|------|
| `getAllUsers_returnsResultWrapper` | `GET /api/users` → HTTP 200，`code=200`，`data[0].id/name` 为 mock 值 | ✅ |
| `getUserById_businessExceptionMappedToResultCode` | Service 抛 `BusinessException(404,...)` → HTTP 200，`code=404`，`data` 不存在 | ✅ |
| `getUserById_typeMismatchMappedTo400` | `GET /api/users/abc` → `code=400` | ✅ |
| `postUsers_methodNotSupportedMappedTo405` | `POST /api/users` → `code=405` | ✅ |

> Mapper 层与 Flyway 迁移**没有自动化测试覆盖**，依赖第六章的真实启动实测。接入测试库 `minishop_test` 的集成测试是后续待办，见第五章。

## 四、注意事项

- **联调前置**：MySQL 必须在 3306 运行（启：`/usr/local/mysql/bin/mysqld_safe --basedir=/usr/local/mysql --datadir=/usr/local/mysql/data &`），否则应用启动即失败（Flyway 连不上库）。
- **Flyway 已执行的脚本不可修改**。`V1` / `V2` 已在本机 `minishop` 库执行并记录校验和，改动它们会导致下次启动校验失败；修正一律新增 `V3`。
- **SQL 评审稿**：`01-doc/02-developer/MS-1/sql/` 下与 `src/main/resources/db/migration/` 下的脚本逐字一致，改一处必须同步另一处。
- **CORS 未配置**（前端文档 P2-1）：开发期前端走 Vite 代理，不需要。生产非同域部署时再由用户决定方案。
- **前端无需改动**：接口路径、`data` 结构、字段名类型全部未变。唯一需要前端同步的是**新增的 405 错误码**与 404 语义扩展。
- `id` 仍为自增 `BIGINT`，当前值 1~3，JS 精度无风险（前端文档 P1-8 暂不触发）。若后续改用雪花 ID，需按 P1-8 把 `id` 序列化为字符串并通知前端改类型。

## 五、已知限制与后续待办

| 项 | 现状 | 后续 |
|----|------|------|
| 分页 | `GET /api/users` SQL 层固定 `LIMIT 0,200`，响应仍是裸数组 | 首个列表业务需求时定义统一分页结构（前端文档 P1-3） |
| Mapper / Flyway 自动化测试 | 无，靠手动实测 | 建 `minishop_test` 库 + `@SpringBootTest` 集成测试（需用户同意建库） |
| 参数校验 | 仍是 Service 内手写 if，无 `@Valid` | 首个写接口（POST / PUT）落地前引入 `spring-boot-starter-validation`（需用户确认依赖） |
| 写操作接口 | 无 | 按需求推进（前端文档 P1-4） |
| 鉴权 | 无（前端文档 P2-2） | 方案由用户决策后落地 |
| 金额 / 时间字段的传输约定 | 本次无此类字段（前端文档 P1-6、P1-7） | 首次出现时在对应开发文档中明确 |
| 包名 `com.example.demo` / artifactId `litttle` | 未改（前端文档 P2-4） | 待用户决策 |

## 六、验证记录

### 6.1 构建与单测

| 项 | 结果 |
|----|------|
| `./mvnw -q compile` | ✅ 通过（exit 0，无输出） |
| `./mvnw test` | ✅ `Tests run: 4, Failures: 0, Errors: 0, Skipped: 0` / BUILD SUCCESS |
| `./mvnw dependency:tree` | ✅ BUILD SUCCESS，版本见 3.5 节，无冲突 |
| `./mvnw -DskipTests package` | ✅ 产出 `target/litttle-0.0.1-SNAPSHOT.jar` |

### 6.2 真实启动 + Flyway 迁移（2026-12-02 18:40 实测）

以 `java -jar` 后台启动，启动后关闭，未长驻。

| 项 | 结果 |
|----|------|
| 应用启动 | ✅ `Tomcat started on port 8080`，`Started DemoApplication in 4.962 seconds`，全程 0 条 ERROR 日志 |
| Flyway 连接 | ✅ `Database: jdbc:mysql://localhost:3306/minishop (MySQL 8.4)` |
| Flyway 迁移 | ✅ `Successfully applied 2 migrations to schema minishop, now at version v2` |
| `flyway_schema_history` | ✅ V1 / V2 两行，`success = 1` |
| `user` 表数据 | ✅ 3 行，`created_at` / `updated_at` 由数据库默认值填充 |
| 中文编码 | ✅ `SELECT hex(left(name,1)) FROM user WHERE id=1` → `E5BCA0`，「张」的 UTF-8 编码，无乱码 |

> Flyway 对 MySQL 8.4 有一条 `WARN`：`Using MySQL 8.4 which is newer than the version Flyway has been verified with. The latest verified version of MySQL is 8.1.` 仅为兼容性提示，迁移实际执行成功，不影响功能。

### 6.3 接口链路（curl 实测）

| 请求 | 实际响应 | 判定 |
|------|----------|------|
| `GET /api/users` | `{"code":200,"data":[{"id":1,"name":"张三",...},{...},{...}],"message":"success"}` | ✅ 数据来自数据库 |
| `GET /api/users/2` | `{"code":200,"data":{"id":2,"name":"李四","email":"lisi@example.com"},"message":"success"}` | ✅ |
| `GET /api/users/99` | `{"code":404,"data":null,"message":"用户不存在"}` | ✅ message 无技术细节（P1-2） |
| `GET /api/users/0` | `{"code":400,"data":null,"message":"用户 ID 不合法"}` | ✅ |
| `GET /api/users/abc` | `{"code":400,"data":null,"message":"请求参数格式不正确"}` | ✅ 原为 500，已修正 |
| `GET /api/not-exist` | `{"code":404,"data":null,"message":"请求的接口不存在"}` | ✅ **P0-2 落地**，HTTP 状态仍为 200 |
| `POST /api/users` | `{"code":405,"data":null,"message":"请求方法不支持"}` | ✅ 新增 405 |
| `DELETE /api/users/1` | `{"code":405,"data":null,"message":"请求方法不支持"}` | ✅ |
| `GET /hello` | `{"code":200,"data":"Hello Spring Boot!","message":"success"}` | ✅ 未受影响 |

所有响应 `Content-Type: application/json`，HTTP 状态码一律 200，业务结果由 `Result.code` 表达 —— 与前端请求层「只按 code 判断成败」的实现一致。

**前端文档 P0 四项全部满足**：P0-1 ✅、P0-2 ✅（已实测，前端原标注「未实测」可更新）、P0-3 ✅、P0-4 ✅。

> P0-4（空列表返回 `[]` 而非 `null`）依据的是 MyBatis 对 `List` 返回类型恒返回空集合的框架契约，**未做空表的实地验证**（现库有 3 条初始数据，清空再灌回会动开发库数据）。

### 6.4 实测中发现并修复的两个缺陷

两个问题都不会在编译期暴露，均由真实启动发现：

| # | 问题 | 表现 | 修复 |
|---|------|------|------|
| 1 | Boot 4 下 `flyway-core` 不含自动配置 | 编译通过、依赖树正常、应用正常启动，但**启动日志零条 Flyway 记录，表没建** | 补 `org.springframework.boot:spring-boot-flyway` 依赖 |
| 2 | `characterEncoding=utf8mb4` 非法 | 启动不报错（Hikari 懒初始化），首次请求才抛 `CannotCreateTransactionException` → `Unsupported character encoding 'utf8mb4'`，接口返回 `code=500` | 改为 `characterEncoding=UTF-8` |

两者的来源都是 core 文档 / skill 中「依赖树解析通过」就下结论的配置模板 —— **解析通过不等于运行时生效**。已按 skill `ms-knowledge-feedback` 回填。

## 七、变更记录

| 日期 | 改动内容 |
|------|----------|
| 2026-12-02 | 初始版本（设计稿）：MySQL + MyBatis + Flyway 接入方案、框架级错误的 Result 包装、对前端 P0 诉求的回应 |
| 2026-12-02 | 落地并实测完成：补 `spring-boot-flyway` 依赖（Boot 4 自动配置拆模块）、修正 `characterEncoding` 为 `UTF-8`、`DemoApplicationTests` 改 `@WebMvcTest` 并扩到 4 个用例；第六章替换为真实验证结果（Flyway 迁移成功、接口链路 9 项全绿、前端 P0 四项满足） |
| 2026-12-03 | **本期的 `user` 表与 User 全链路已删除**（经用户授权）：`V5__drop_legacy_user_table.sql` + 后端 8 个文件。原因是它与 MS-1-01 的 `account` 账号体系零关联、表名与 `user1`/`user2` 账号名撞车，持续造成「账号和用户怎么关联」的误解。`GET /api/users` 现返回 `code=404 请求的接口不存在`。`DemoApplicationTests` 的 4 个用例已迁移到 `SessionController`/`StallController` 并扩到 6 个。本文正文保留当时记录不改写，仅加头部提示 |
