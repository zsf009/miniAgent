---
name: ms-coding-standards
description: miniShop 项目前后端编码约定速查。当需要确认分层职责、统一响应结构、异常处理、依赖注入方式、组件与请求层写法，或执行代码规范校验时激活。后端约定提取自 minShop 现有代码，前端约定为首个需求落地时的基线。
---

## 一、后端：Spring Boot 4.0.10 / Java 17 / Maven

代码根：`/Users/qianqianqian/myWork/java/minShop`，包根：`com.example.demo`

> ⚠️ 包名是 `com.example.demo`，Maven artifactId 是 `litttle`，与项目名 miniShop 不一致。这是脚手架遗留，**不要擅自重命名包**，需要改名时先问用户。

### 分层与包结构（已落地，必须沿用）

```
com.example.demo
├── DemoApplication.java          # 启动类
├── controller/                   # 路由层：接收请求、调 Service、返回 Result
├── service/                      # 业务接口（面向接口编程）
│   └── impl/                     # 业务实现，@Service 标注在 impl 上
├── mapper/                       # 数据访问：@Mapper 接口，SQL 在 resources/mapper/*.xml
├── model/
│   ├── entity/                   # 数据库实体，不直接出接口
│   ├── dto/                      # 对外数据传输对象
│   └── converter/                # Entity ↔ DTO 转换，静态方法 + 私有构造
└── common/                       # Result / BusinessException / GlobalExceptionHandler
```

持久层方案 **MySQL 8.4 + MyBatis 4.0.1 + Flyway 已落地**（`account` / `stall` 两表 + 对应 Mapper），见下方「二、持久层约定」。**不再就选型询问用户。**

### 硬性约定

| 约定 | 说明 |
|------|------|
| Controller 无业务逻辑 | 只做参数接收 + 调用 Service + `Result.success(...)` 包装 |
| 依赖注入用构造器 | `private final XxxService x;` + 构造器赋值，禁止 `@Autowired` 字段注入 |
| 统一响应 `Result<T>` | 只用静态工厂 `Result.success(data)` / `Result.error(code, msg)`，`Result` 构造器私有 |
| 业务失败抛 `BusinessException` | Service 层抛出，`GlobalExceptionHandler` 统一转 `Result`；不在 Controller 里 try-catch |
| 错误码语义 | `BusinessException(msg)` → 400；`BusinessException(404, msg)` → 资源不存在；系统异常 → 500。框架级错误也已包进 `Result`：路径不存在 → 404、方法不匹配 → 405、参数类型错 → 400 |
| message 面向用户 | `message` 会被前端直接展示，**不许带技术细节**（入参值、SQL、堆栈、内部 ID），这些只进日志 |
| Entity 不出接口 | Service 返回 DTO，经 `XxxConverter.toDTO()` 转换，禁止在 Controller/Service 里散落转换代码 |
| 路由规范 | `@RequestMapping("/api/<资源复数>")` + `@GetMapping`/`@PostMapping`/`@PutMapping`/`@DeleteMapping`，路径参数用 `@PathVariable` |
| 日志 | `private static final Logger log = LoggerFactory.getLogger(Xxx.class);`，业务异常 `log.warn`，系统异常 `log.error` |
| 无 Lombok | 当前未引入，手写 getter/setter 和构造器；要引入先问用户 |
| 注释 | 中文 Javadoc。**用户是后端新手，注释按下方「注释详细度要求」写，不是可选项** |
| 缩进 | `.java` 用 4 空格；`pom.xml` 保持 tab（与现有文件一致） |

### 注释详细度要求（硬性，用户明确要求）

用户是后端新手。**每个 `.java` 文件顶部必须有详细的文件级说明**，不能只写一句"XX 的 Controller"。

文件头注释按需包含这些部分（用 `====` 分隔线分段，便于阅读）：

| 部分 | 内容 |
|------|------|
| 这个文件做什么 | 用途，一两句话说清，必要时列出它提供的接口/能力清单 |
| 它在链路中的位置 | 涉及框架机制时画 ASCII 流程图，说明请求/数据怎么流到这里、又流去哪 |
| 技术与方案 | 用了什么技术、为什么选它、有哪些候选被否决及理由 |
| 语法解释 | **高度封装或配置性的代码必须解释语法**，见下 |
| 职责边界 | 这个类不做什么，以及为什么不做 |
| 已知限制 | 方案的固有代价，明确标注"不是 bug" |
| 维护提示 | 以后改这里要注意什么 |

**需要解释语法的典型场景**（新手最容易卡住的地方）：

- 注解的作用与等价展开（`@RestController` = `@Controller` + `@ResponseBody`）
- 框架回调机制（拦截器三个方法的时机、`WebMvcConfigurer` 的 default 方法为何不用全实现）
- 依赖注入是怎么发生的（谁创建实例、谁传进来）
- 泛型嵌套的实际 JSON 形态（`Result<List<XxxDTO>>` 对应什么结构）
- 容易踩的包名差异（`jakarta.servlet` 而非 `javax.servlet`）
- 为什么用 A 不用 B（`request.setAttribute` 而非成员变量，因为单例并发会串号）
- 不可变对象、`static final` 常量、`final class` 的目的
- 异常捕获顺序（子类异常必须写在父类前）

方法级 Javadoc 仍需写清参数语义、返回值、抛出的异常与错误码。

反面例子（不要这样写）：

```java
/** 用户 Controller */          // ← 等于没说
/** 保存摊位 */                  // ← 没说校验规则、没说返回什么、没说抛什么
```

参考范本：`security/JwtService.java`、`security/JwtAuthInterceptor.java`、
`config/WebMvcConfig.java`、`controller/StallController.java`（2026-12-03 按此标准重写）。

### 校验命令

```bash
cd /Users/qianqianqian/myWork/java/minShop && ./mvnw -q compile      # 编译
cd /Users/qianqianqian/myWork/java/minShop && ./mvnw -q test         # 单测
```

### 新增一个接口的完整步骤

1. `model/entity/Xxx.java` — 实体（如需）
2. `model/dto/XxxDTO.java` — 对外结构
3. `model/converter/XxxConverter.java` — 转换（静态方法 + 私有构造）
4. `service/XxxService.java` — 接口，方法上用 Javadoc 写清异常语义
5. `service/impl/XxxServiceImpl.java` — `@Service`，参数校验失败抛 `BusinessException`
6. `controller/XxxController.java` — `@RestController` + `@RequestMapping("/api/xxxs")`，构造器注入
7. `./mvnw -q compile` 验证编译通过

---

## 二、持久层约定（已定型：MySQL + MyBatis + Flyway）

> 选型已确认，**不再询问用户**。本节即最终方案，落地后回填到 `core/miniShop-数据模型与存储架构.md`。

### 已验证的环境（2026-12-02 实测）

| 项 | 值 |
|----|-----|
| 数据库 | MySQL **8.4.11**（Oracle 官方 tar.gz，装在 `/usr/local/mysql`） |
| 端口 / socket | `3306` / `/tmp/mysql.sock` |
| 库名 | `minishop`，`utf8mb4` / `utf8mb4_0900_ai_ci` |
| 账号 | `root`，**空密码**（本机开发库） |
| 存储引擎 | InnoDB |
| 启停 | 启：`/usr/local/mysql/bin/mysqld_safe --basedir=/usr/local/mysql --datadir=/usr/local/mysql/data &`<br>停：`/usr/local/mysql/bin/mysqladmin -u root shutdown` |

### 依赖（已实测**运行时生效**，2026-12-02 真实启动验证）

```xml
<dependency>
  <groupId>org.mybatis.spring.boot</groupId>
  <artifactId>mybatis-spring-boot-starter</artifactId>
  <version>4.0.1</version>
</dependency>
<dependency>
  <groupId>com.mysql</groupId>
  <artifactId>mysql-connector-j</artifactId>
  <scope>runtime</scope>
</dependency>
<dependency>
  <groupId>org.springframework.boot</groupId>
  <artifactId>spring-boot-flyway</artifactId>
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

要点：

- `mybatis-spring-boot-starter` **必须显式写 `4.0.1`**，不在 Boot BOM 中。**绝不能用 3.x**（只支持 Boot 3，会炸）
- **`spring-boot-flyway` 不可省。** Spring Boot 4 把各集成的自动配置从 `spring-boot-autoconfigure` 拆成了独立模块，`FlywayAutoConfiguration` 在 `org.springframework.boot:spring-boot-flyway`（包 `org.springframework.boot.flyway.autoconfigure`），`flyway-core` 不传递带入它。漏掉的表现是**静默失效**：编译通过、依赖树正常、应用正常启动，但启动日志零条 Flyway 记录、表也没建。Boot 3 的写法在这里不适用
- 其余三个**不写 `<version>`**，由 Boot 4.0.10 BOM 托管
- 实测解析结果：starter 4.0.1 自动带 `spring-boot-starter-jdbc:4.0.10`、`mybatis:3.5.19`、`mybatis-spring:4.0.0`、`HikariCP:7.0.2`、`spring-jdbc:7.0.11`；`mysql-connector-j:26.10.0`；`spring-boot-flyway:4.0.10`；`flyway-core`/`flyway-mysql:11.14.1`
- 改完 `pom.xml` 跑 `./mvnw -q compile` 只能验证**解析**。**解析通过不等于运行时生效** —— 持久层改动必须真实启动一次，确认日志里有 `Successfully applied N migrations`

> ⚠️ 遇到 Boot 4 下某个 starter 的自动配置「没反应」时，先查 `FlywayAutoConfiguration` 这类自动配置类到底在哪个 jar：
> `for j in $(find ~/.m2/repository/org/springframework/boot -name "*.jar" | grep -v sources); do unzip -l "$j" | grep -q "XxxAutoConfiguration.class" && echo "$j"; done`

### 包结构（在现有分层上扩展，不动已有层）

```
com.example.demo
├── mapper/XxxMapper.java              # @Mapper 接口，只声明方法
└── （resources）mapper/XxxMapper.xml   # SQL 定义
```

`src/main/resources/mapper/*.xml`，并在 `application.properties` 配 `mybatis.mapper-locations=classpath:mapper/*.xml`。

**不引入 JPA，不引入 MyBatis-Plus。**

### 职责边界（不可破）

- Mapper 只做数据存取，**不含业务逻辑**，不做 DTO 转换
- Mapper 方法返回 Entity 或基本类型，**不返回 DTO**
- Service 仍是唯一业务逻辑层，继续抛 `BusinessException`，负责 Entity→DTO 转换
- Controller 继续只返回 `Result<T>`，**绝不返回 Entity**
- **Controller 禁止直接注入 Mapper**，必须经 Service
- 注入方式仍为构造器注入

### SQL 规范

- 参数一律 `#{}`，**禁止 `${}`**（SQL 注入）。确需动态表名/列名时必须白名单校验
- 动态 SQL 用 `<if>` / `<where>` / `<foreach>`，不在 Java 里拼 SQL 字符串
- `<foreach>` 的 IN 条件必须限制集合大小上限，防止超长 SQL
- 列表查询必须分页（SQL `LIMIT #{offset}, #{size}`），**禁止无界查询直接返回接口**
- 结果映射显式写 `<resultMap>` 或开启 `mybatis.configuration.map-underscore-to-camel-case=true`，二者选一并全局统一
- 关联查询显式写 JOIN，不依赖嵌套 select（避免 N+1）

### 事务

- `@Transactional` 标注在 **Service 实现方法**上，不标在 Controller 或 Mapper 上
- 只读查询加 `@Transactional(readOnly = true)`
- 一个方法内多次写库必须在同一事务内
- `BusinessException` 继承 `RuntimeException`，抛出会触发回滚，这是预期行为
- **同类内部方法互调不走代理，事务不生效**；需要事务的方法必须由外部调用

### Schema 管理（Flyway）

- **禁止任何形式的自动建表**，表结构只由 Flyway 迁移脚本定义
- 脚本放 `src/main/resources/db/migration/`
- 命名 `V<序号>__<蛇形描述>.sql`，如 `V1__create_product_table.sql`
- **已执行过的迁移文件绝不修改**，改动一律新增版本号
- 建表语句必须显式 `ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci`
- 金额字段用 `DECIMAL(x,2)`，**禁止 `FLOAT`/`DOUBLE`**
- 每表必须有主键；`created_at` / `updated_at` 用 `DATETIME`
- SQL 评审稿同时放 `01-doc/02-developer/MS-N/sql/`，内容必须与 `db/migration/` 下实际脚本一致

### 配置与凭据

入库的 `src/main/resources/application.properties`（已落地，实测可连）：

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

- **`characterEncoding` 填 Java 字符集名 `UTF-8`，不能填 `utf8mb4`。** 该参数走 `Charset.forName()`，写 `utf8mb4` 会抛 `SQLException: Unsupported character encoding 'utf8mb4'`；驱动自己会把 `UTF-8` 映射到服务端 `utf8mb4`。坑在于 Hikari 懒初始化，**启动不报错，首次请求才 500**
- `server.port=8080` 显式固定：前端 `vite.config.ts` 的 `/api` 代理 target 依赖它，变更必须通知前端
- 凭据只能用 `${VAR:默认}` 占位
- 真实凭据放 `application-local.properties`（已在后端仓库 `.gitignore` 中忽略）
- **任何情况下不把真实密码写进会入库的文件**，校验时必须检查

### 测试策略

**已处理**：`DemoApplicationTests` 原为 `@SpringBootTest` + 空 `contextLoads()`，引入 DataSource 后会连库失败，现为 `@WebMvcTest({SessionController.class, StallController.class})` + `@MockitoBean AuthService`/`StallService` + 6 个 MockMvc 用例，不加载 DataSource / Flyway / MyBatis，不依赖本机 MySQL。

Boot 4 的注解包路径有变，照抄 Boot 3 的 import 会编译失败：

| 注解 | Boot 4 包路径 |
|------|---------------|
| `@WebMvcTest` | `org.springframework.boot.webmvc.test.autoconfigure`（不再是 `org.springframework.boot.test.autoconfigure.web.servlet`） |
| `@AutoConfigureMockMvc` | 同上 |
| `@MockitoBean` | `org.springframework.test.context.bean.override.mockito` |

后续新增需要连库的集成测试时，指向独立测试库 `minishop_test` 并让 Flyway 在测试前建表（建库需用户同意）。

**持久层相关改动只跑 `./mvnw -q test` 不够** —— Web 层切片测试不加载 DataSource，连不上库也能全绿。必须真实启动一次确认迁移执行：

```bash
cd /Users/qianqianqian/myWork/java/minShop && ./mvnw -q clean package -DskipTests
nohup java -jar target/litttle-0.0.1-SNAPSHOT.jar > /tmp/minishop-boot.log 2>&1 &
# 等 "Started DemoApplication"，确认日志含 "Successfully applied N migrations"，curl 验完即 pkill
```

启动前确认 MySQL 在跑，不自行启停数据库服务。

> ⚠️ **删除过源文件时必须加 `clean`。** Maven 增量编译不会清理 `target/classes` 里已无对应源文件的旧产物。实测教训：删掉 `UserMapper.xml` 与 `User` 类后只跑 `package`，残留在 `target/classes/mapper/` 的 XML 副本仍被 `mybatis.mapper-locations=classpath:mapper/*.xml` 扫到，启动时抛 `Could not resolve type alias ... ClassNotFoundException`。**`compile` 和 `test` 都测不出来**（Web 层切片不加载 MyBatis），只有真实启动才暴露。

---

## 三、前端：Vite 8 / React 19 / TypeScript 6

代码根：`/Users/qianqianqian/myWork/java/miniShop-web`

### 现状（脚手架）

- 入口 `src/main.tsx`，根组件 `src/App.tsx`，样式 `src/App.css` + `src/index.css`
- `package.json` 的 `name` 仍是 `my-app`，`"type": "module"`
- 依赖只有 `react` / `react-dom`；eslint 用 flat config（`eslint.config.js`）
- **没有**路由、状态管理、请求层、UI 组件库、CSS 预处理器

### 基线约定（首个需求落地时建立，建立后回填到 core 架构文档）

| 约定 | 说明 |
|------|------|
| 目录结构 | `src/pages/<模块>/` 页面、`src/components/` 公共组件、`src/services/` 请求、`src/types/` 类型、`src/utils/` 工具、`src/hooks/` 自定义 hook |
| 单文件单组件 | 一个 `.tsx` 只导出一个组件，子组件拆独立文件 |
| 组件写法 | 函数组件 + hooks；React 19 下不用 `forwardRef`（ref 已可直接作为 prop）；不用 class 组件 |
| 类型 | 开启 strict，禁止 `any`；接口响应类型定义在 `src/types/`，与后端 DTO 字段一一对应 |
| 请求层 | 统一封装在 `src/services/`，集中解包后端 `Result<T>`：`code !== 200` 时抛错，调用方只拿 `data` |
| 接口基地址 | 走 Vite `server.proxy` 把 `/api` 代理到后端，禁止在代码里硬编码 `http://localhost:8080` |
| 命名 | 组件 `PascalCase`，hook `useXxx`，工具函数 `camelCase`，类型 `PascalCase` |
| 样式 | 当前用普通 CSS 文件；引入 CSS Module / Tailwind / 组件库前必须先问用户 |
| 金额 | 金额计算不用浮点直接运算，以「分」为整数单位计算，或引入 `big.js`（引入前问用户） |

### 依赖引入规则（硬性）

脚手架阶段每一个新依赖都会定下长期技术选型。**引入任何新 npm 依赖前必须向用户说明用途与候选方案并取得确认**，不得自行决定路由库、状态库、UI 库、请求库。

### 校验命令

```bash
cd /Users/qianqianqian/myWork/java/miniShop-web && npx tsc -b --noEmit   # 类型检查
cd /Users/qianqianqian/myWork/java/miniShop-web && npm run lint          # eslint
cd /Users/qianqianqian/myWork/java/miniShop-web && npm run build         # 构建
```

---

## 四、前后端契约

- 后端所有接口返回 `{ code, message, data }`，前端在请求层统一解包
- 后端 DTO 字段名即前端类型字段名，命名用 `camelCase`，两端保持一致
- 路由前缀统一 `/api/`，资源名用复数（`/api/sessions`、`/api/stalls`、`/api/orders`）；从属资源用 `/api/<主资源复数>/{id}/<从属资源>`（如 `/api/owners/{ownerId}/stall`，单个从属资源用单数）
- 新增或修改接口时，前后端开发文档中的「接口设计」章节必须同步更新，字段名、类型、是否必填、错误码逐项对齐
