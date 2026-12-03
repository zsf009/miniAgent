# miniShop - 后端架构与编码规范约束

> 代码仓库：`/Users/qianqianqian/myWork/java/minShop`（注意是 `minShop`，单个 i）
> 文档性质：`[现状]` 部分严格来自代码，可逐项核对；标 `❌` 的能力是代码中尚不存在的，落地后由 `ms-developer-be` 回填。
> 最近一次大改：2026-12-02 持久层落地（MySQL + MyBatis + Flyway），见第九章与变更记录。

## 一、技术栈与版本 [现状]

| 项 | 值 | 来源 |
|----|----|----|
| 父工程 | `spring-boot-starter-parent` 4.0.10 | `pom.xml` |
| Java | 17 | `<java.version>17</java.version>` |
| 构建 | Maven（含 Maven Wrapper `mvnw`） | `pom.xml`、`.mvn/wrapper` |
| Maven 坐标 | groupId `com.example`，artifactId `litttle`，version `0.0.1-SNAPSHOT` | `pom.xml` |
| 根包名 | `com.example.demo` | `src/main/java` |

依赖清单（2026-12-02 持久层落地后）：

| 依赖 | 版本 | scope | 说明 |
|------|------|-------|------|
| `spring-boot-starter-webmvc` | BOM | 默认 | Spring Boot 4 的 Web MVC starter（旧名 `spring-boot-starter-web` 已改名） |
| `mybatis-spring-boot-starter` | **4.0.1（显式）** | 默认 | 不在 Boot BOM 中必须写版本；**绝不能用 3.x**（只支持 Boot 3） |
| `mysql-connector-j` | BOM（26.10.0） | runtime | MySQL 驱动 |
| `spring-boot-flyway` | BOM（4.0.10） | 默认 | **Boot 4 必需**，`FlywayAutoConfiguration` 在此模块，`flyway-core` 不传递带入 |
| `flyway-core` / `flyway-mysql` | BOM（11.14.1） | 默认 | 迁移引擎与 MySQL 支持 |
| `spring-boot-starter-webmvc-test` | BOM | test | Web MVC 测试支持 |

构建插件：`spring-boot-maven-plugin`。

> ⚠️ **Boot 4 的自动配置已按集成拆成独立模块**（`spring-boot-flyway`、`spring-boot-jdbc` 等），不再集中在 `spring-boot-autoconfigure`。只加第三方库（如 `flyway-core`）而漏掉对应的 `spring-boot-xxx` 模块时，表现是**静默失效**：编译通过、依赖树正常、应用正常启动，功能却完全没生效。照抄 Boot 3 的依赖清单会踩这个坑。
> 排查手法：`for j in $(find ~/.m2/repository/org/springframework/boot -name "*.jar" | grep -v sources); do unzip -l "$j" | grep -q "XxxAutoConfiguration.class" && echo "$j"; done`

> ⚠️ 两处命名不一致，属待决策项：artifactId `litttle` 与项目名 miniShop 无关联且有拼写冲突；包名 `com.example.demo` 仍是脚手架默认值。改名会影响全部 import 与打包产物名，需用户决策后统一执行。

## 二、包结构与分层职责 [现状]

```
com.example.demo
├── DemoApplication              启动类
├── controller
│   ├── HelloController          GET /hello
│   ├── SessionController        POST /api/sessions
│   └── StallController          GET /api/stalls、GET/PUT /api/owners/{ownerId}/stall
├── service
│   ├── AuthService              登录接口
│   ├── StallService             摊位接口
│   └── impl
│       ├── AuthServiceImpl      登录实现
│       └── StallServiceImpl     摊位实现
├── mapper
│   ├── AccountMapper            @Mapper 接口，SQL 在 resources/mapper/AccountMapper.xml
│   └── StallMapper              同上
├── common
│   ├── Result                   统一响应结构
│   ├── BusinessException        业务异常
│   └── GlobalExceptionHandler   全局异常处理（含框架级 404/405/400）
└── model
    ├── entity
    │   ├── Account              账号实体，对应表 `account`
    │   └── Stall                摊位实体，对应表 `stall`
    ├── dto
    │   ├── LoginRequest         登录入参
    │   ├── SessionDTO           登录返回（不含密码）
    │   ├── StallSaveRequest     保存摊位入参
    │   └── StallDTO             摊位对外结构
    └── converter
        ├── AccountConverter     Account → SessionDTO，剔除密码
        └── StallConverter       Stall ↔ StallDTO
```

资源目录：

```
src/main/resources
├── application.properties       端口、数据源、MyBatis、Flyway 配置
├── db/migration/                Flyway 迁移脚本 V1–V5
└── mapper/                      AccountMapper.xml、StallMapper.xml
```

> 入参 DTO 用 `XxxRequest` 后缀（`LoginRequest` / `StallSaveRequest`），与出参 DTO 的 `XxxDTO` 区分，都放在 `model/dto` 下，不单独建 `vo` / `param` 包。

分层职责：

| 层 | 职责 | 禁止事项 |
|----|------|----------|
| `controller` | 接收请求、调用 Service、返回 `Result<T>` | 不写业务判断，不写 try/catch，不直接返回 Entity，**不注入 Mapper** |
| `service` | 定义业务接口，面向接口编程 | — |
| `service.impl` | 业务逻辑、参数业务校验、抛 `BusinessException`、调用 Converter 转 DTO、事务边界 | 不感知 HTTP（无 `HttpServletRequest`、不拼 `Result`） |
| `mapper` | 数据存取，返回 Entity 或基本类型 | 不含业务逻辑，不做 DTO 转换，**不返回 DTO** |
| `model.entity` | 持久化视角对象，字段对应表列 | 不对外暴露给 Controller 返回值 |
| `model.dto` | 对外传输对象 | — |
| `model.converter` | Entity ↔ DTO 静态转换，含 null 判空 | 不含业务逻辑 |
| `common` | 响应包装、异常、全局处理 | — |

## 三、统一响应 `Result<T>` 约定 [现状]

`common/Result.java` 字段：

| 字段 | 类型 | 说明 |
|------|------|------|
| `code` | `int` | 业务状态码，非 HTTP 状态码 |
| `message` | `String` | 提示信息 |
| `data` | `T` | 业务数据，失败时为 `null` |

JSON 形态：`{ "code": 200, "message": "success", "data": ... }`

构造器私有，只能通过静态工厂创建：

| 工厂方法 | code | message |
|----------|------|---------|
| `success(T data)` | 200 | `"success"` |
| `success()` | 200 | `"success"` |
| `success(String message, T data)` | 200 | 传入值 |
| `error(int code, String message)` | 传入值 | 传入值 |
| `error(String message)` | 500 | 传入值 |

状态码语义（已实测，2026-12-02）：

| code | 含义 | 触发来源 |
|------|------|----------|
| 200 | 成功 | 正常返回 |
| 400 | 入参不合法 | `BusinessException` 单参构造；`MethodArgumentTypeMismatchException`（路径/查询参数类型转换失败） |
| 404 | 资源不存在 **或接口路径不存在** | `BusinessException(404, msg)`；`NoResourceFoundException` |
| 405 | 请求方法不支持 | `HttpRequestMethodNotSupportedException` |
| 500 | 系统内部错误 | 未捕获异常兜底 |

**`message` 是面向终端用户的文案，前端会直接展示**，因此不许带技术细节（入参值、SQL、堆栈、内部 ID），这些只进日志。

**关键事实**：异常经全局处理器转换后，HTTP 状态码仍是 200（已实测，含 404 / 405 场景），业务结果完全由 `Result.code` 表达。前端请求层必须按 `code` 判断成败，不能只看 HTTP 状态。

## 四、异常链路 [现状]

```mermaid
flowchart LR
    A["Service 校验失败"] --> B["抛 BusinessException"]
    B --> C["GlobalExceptionHandler"]
    C --> D["Result.error(code, message)"]
    E["未预期异常"] --> C
    C --> F["Result.error 系统内部错误 code=500"]
```

`BusinessException`（继承 `RuntimeException`）：

- `BusinessException(String message)` → `code = 400`
- `BusinessException(int code, String message)` → 自定义 code
- 提供 `getCode()`

`GlobalExceptionHandler`（`@RestControllerAdvice`）的 handler 清单：

| `@ExceptionHandler` | 处理 | 返回 | 日志 |
|---------------------|------|------|------|
| `BusinessException` | Service 抛出的业务错误 | `Result.error(e.getCode(), e.getMessage())` | `warn` |
| `NoResourceFoundException` | 路径无匹配 handler | `Result.error(404, "请求的接口不存在")` | `warn`，带实际 method + path |
| `HttpRequestMethodNotSupportedException` | 方法不匹配 | `Result.error(405, "请求方法不支持")` | `warn`，带实际方法与支持的方法 |
| `MethodArgumentTypeMismatchException` | 参数类型转换失败 | `Result.error(400, "请求参数格式不正确")` | `warn`，带参数名与实际值 |
| `Exception` | 其余一切 | `Result.error("系统内部错误，请联系管理员")`（500） | `error` + 堆栈 |

约定：

- 可预期的业务错误一律抛 `BusinessException` 并写清面向用户的 message；不在 Controller 捕获异常
- **框架级错误必须显式包成 `Result`**。Spring 默认的 404 / 405 错误体形如 `{timestamp, status, error, path}`，没有 `code` 字段，前端请求层会直接判为「响应结构不符合 Result」，真实原因被掩盖
- 更具体的 handler 优先于 `Exception.class` 兜底。**缺了专门 handler 时这几类错误会被兜底成 `code=500`**，语义错误且掩盖前端的路径 / 方法拼写问题
- 技术细节只进日志，不进 `message`

## 五、依赖注入约定 [现状]

构造器注入，字段用 `private final`。代码中没有任何 `@Autowired` 字段注入 —— 构造器注入更利于测试和不可变性。

```java
@RestController
@RequestMapping("/api/sessions")
public class SessionController {
    private final AuthService authService;

    public SessionController(AuthService authService) {
        this.authService = authService;
    }
}
```

多依赖同理，全部进构造器（`StallServiceImpl` 注入 `StallMapper` + `AccountMapper`）。

日志用 SLF4J `LoggerFactory.getLogger(当前类.class)`，由 starter 传递依赖，pom 未显式声明。`GlobalExceptionHandler`、`AuthServiceImpl`、`StallServiceImpl`、`JwtService` 都已声明 logger；业务异常用 `log.warn`，系统异常用 `log.error` + 堆栈。入参值等技术细节记日志、不进 `Result.message`。**密码与 token 不进任何级别的日志。**

### 注释详细度要求（硬性）

**用户是后端新手**，每个 `.java` 文件顶部必须有详细的文件级说明：用途、在请求链路中的位置（涉及框架机制时画 ASCII 图）、技术选型与被否决的候选、职责边界、已知限制、维护提示。

**高度封装或配置性的代码必须附语法解释** —— 注解的等价展开、框架回调时机、依赖注入如何发生、泛型对应的 JSON 形态、易踩的包名差异（`jakarta` vs `javax`）、异常捕获顺序等。

完整清单与反面例子见 skill `ms-coding-standards`。参考范本：`security/JwtService.java`、`security/JwtAuthInterceptor.java`、`config/WebMvcConfig.java`、`controller/StallController.java`。

## 六、现有接口清单 [现状]

端口**显式固定为 8080**（`server.port=8080`），无统一 context-path。前端 `vite.config.ts` 的 `/api` 代理 target 依赖此值，**变更必须通知前端**。

| 方法 | 路径 | 请求参数 | 响应 | 来源 |
|------|------|----------|------|------|
| GET | `/hello` | 无 | `Result<String>`，data 为 `"Hello Spring Boot!"` | `HelloController` |
| POST | `/api/sessions` | body `{account, password, role}` | `Result<SessionDTO>`；凭据错 / 角色不匹配 → 400 | `SessionController` |
| GET | `/api/stalls` | 无 | `Result<List<StallDTO>>`，按 `updatedAt` 倒序，无数据时 `[]` | `StallController` |
| GET | `/api/owners/{ownerId}/stall` | 路径参数 `ownerId`（`Long`） | `Result<StallDTO>`；**未填写时 data 为 null 且 code=200**；非老板 → 400，账号不存在 → 404 | `StallController` |
| PUT | `/api/owners/{ownerId}/stall` | 路径参数 + body `{stallName, mainBusiness}` | `Result<StallDTO>`，返回从库重读的最新值 | `StallController` |

路由约定：业务接口用 `/api/<资源复数>`；从属资源用 `/api/<主资源复数>/{id}/<从属资源>`（如 `/api/owners/{ownerId}/stall`，单个从属资源用单数）；`/hello` 是健康检查，不遵循此约定。

`StallController` 同时承载 `/api/stalls` 与 `/api/owners/{ownerId}/stall` 两类路径，因此类上不加 `@RequestMapping` 前缀，路径写在方法注解里。

**`GET /api/stalls` 刻意不分页**，与「列表查询必须分页」的约定相悖，依据是本期账号固定、最多 3 个摊位。`StallService.listAll()` 的 Javadoc 已注明这不是可沿用的先例，进入「附近摊位发现」需求时必须改为分页或按距离截断。

## 七、Entity / DTO / Converter 约定 [现状]

- Entity 与 DTO 分离，Controller 返回值只用 DTO，不暴露 Entity
- 转换集中在 `model.converter` 下的静态工具类，构造器私有禁止实例化
- 转换方法成对提供 `toDTO` / `toEntity`，入参为 null 时返回 null
- 转换调用发生在 Service 层
- getter / setter / 构造器全部手写（未引入 Lombok）

现有两组 Entity/DTO 的字段差异：

| Entity | DTO | 被裁剪的字段 | 目的 |
|--------|-----|--------------|------|
| `Account` | `SessionDTO` | **`password`**、`createdAt`、`updatedAt` | 密码在 Converter 层就不参与转换，不依赖序列化配置，不可能随响应泄露 |
| `Stall` | `StallDTO` | `createdAt` | 对外只需要 `updatedAt`（列表排序依赖） |

`toDTO` / `toEntity` **成对提供不是硬性要求**：`AccountConverter` 只有 `toSessionDTO`，因为账号是固定种子数据，不存在由外部入参构造账号实体的场景，硬凑一个 `toEntity` 反而给密码字段开了个写入口。

## 八、新增接口的完整步骤

以新增「商品查询」为例，按既有模式逐层落地：

1. `src/main/resources/db/migration/V<N>__create_product_table.sql` — 建表（如需），同步 SQL 评审稿到 `01-doc/02-developer/MS-N/sql/`
2. `model/entity/Product.java` — 实体，字段 + 无参构造 + 业务字段构造 + getter/setter
3. `model/dto/ProductDTO.java` — 对外字段（按需裁剪）
4. `model/converter/ProductConverter.java` — 静态 `toDTO` / `toEntity`，含 null 判空
5. `mapper/ProductMapper.java` + `resources/mapper/ProductMapper.xml` — 数据存取，参数用 `#{}`，列表查询带 `LIMIT`
6. `service/ProductService.java` — 接口方法
7. `service/impl/ProductServiceImpl.java` — `@Service`，构造器注入 Mapper，`@Transactional`，业务校验 + 抛 `BusinessException` + Converter 转 DTO
8. `controller/ProductController.java` — `@RestController` + `@RequestMapping("/api/products")`，构造器注入，返回 `Result<T>`

Controller 模板：

```java
@RestController
@RequestMapping("/api/products")
public class ProductController {
    private final ProductService productService;

    public ProductController(ProductService productService) {
        this.productService = productService;
    }

    @GetMapping("/{id}")
    public Result<ProductDTO> getById(@PathVariable Long id) {
        return Result.success(productService.getById(id));
    }
}
```

Service 实现模板：

```java
@Service
public class ProductServiceImpl implements ProductService {
    private static final Logger log = LoggerFactory.getLogger(ProductServiceImpl.class);

    private final ProductMapper productMapper;

    public ProductServiceImpl(ProductMapper productMapper) {
        this.productMapper = productMapper;
    }

    @Override
    @Transactional(readOnly = true)
    public ProductDTO getById(Long id) {
        if (id == null || id <= 0) {
            throw new BusinessException("商品 ID 不合法");
        }
        Product product = productMapper.selectById(id);
        if (product == null) {
            // 入参值只进日志；message 会被前端直接展示给用户，不许带技术细节
            log.warn("商品不存在, id={}", id);
            throw new BusinessException(404, "商品不存在");
        }
        return ProductConverter.toDTO(product);
    }
}
```

## 九、持久层 [现状：已落地]

2026-12-02 落地：MySQL 8.4.11（库 `minishop`）+ MyBatis 4.0.1 + Flyway 11.14.1。2026-12-03 落地 MS-1-01 的 `account` / `stall` 两表，并删除了脚手架遗留的 `user` 表与 User 全链路。完整细节见 `core/miniShop-数据模型与存储架构.md` 与 `01-doc/02-developer/MS-1/` 下两份后端开发文档。

| 项 | 落地情况 |
|----|----------|
| 数据库 | MySQL 8.4.11，库 `minishop`，`utf8mb4` / `utf8mb4_0900_ai_ci`，InnoDB |
| ORM | `mybatis-spring-boot-starter` 4.0.1（显式版本），连接池 HikariCP 7.0.2 |
| 驱动 | `mysql-connector-j` 26.10.0（runtime） |
| 迁移工具 | `spring-boot-flyway` + `flyway-core` + `flyway-mysql`，已执行 V1–V5 |
| Mapper | `mapper/AccountMapper.java`、`mapper/StallMapper.java` + `resources/mapper/` 下两个 XML |
| 事务 | Service 实现方法上标 `@Transactional`，只读查询加 `readOnly = true` |

**不引入 JPA，不引入 MyBatis-Plus。**

> ⚠️ 工作空间 README 的「已知待决策项」仍把持久层写成未定，**该处已过期**。README 不在本 Agent 可写范围，需用户自行同步。

### 硬性要点

- Mapper 只做存取，返回 Entity 或基本类型，**不返回 DTO、不含业务逻辑**；Controller **禁止直接注入 Mapper**
- SQL 参数一律 `#{}`，**禁止 `${}`**；列表查询必须分页，禁止无界查询（当前唯一例外是 `GET /api/stalls`，依据见第六章）
- `@Transactional` 只标在 Service 实现方法上；只读查询加 `readOnly = true`
- **禁止任何形式的自动建表**，表结构只由 Flyway 脚本定义；**已执行的脚本绝不修改**（会校验校验和，改了启动失败），修正一律新增版本号
- 凭据只能用 `${VAR:默认}` 占位，真实密码不写进会入库的文件
- `characterEncoding` 填 `UTF-8`，**不能填 `utf8mb4`**（后者直接连不上，且因 Hikari 懒初始化而延迟到首次请求才暴露）
- **持久层改动必须真实启动一次验证**。`./mvnw -q compile` 只验证依赖解析，`@WebMvcTest` 切片不加载 DataSource —— 两者全绿也不能证明数据库通了。要在启动日志里看到 `Successfully applied N migrations`

## 十、尚不存在的能力

| 能力 | 现状 | 说明 |
|------|------|------|
| 持久层 | ✅ 已落地 | 见第九章 |
| 参数校验 | ❌ | 无 `spring-boot-starter-validation`，无 `@Valid` / `@NotNull`；现仅 Service 内手写 if 判断。首个写接口落地前需引入（**要先问用户**） |
| Lombok | ❌ | 是否引入待用户决策 |
| 接口文档 | ❌ | 无 Swagger / SpringDoc |
| 安全鉴权 | ⚠️ **缺口** | 无 Spring Security、无拦截器、无过滤器。已有登录接口（`POST /api/sessions`）但**服务端不保存会话、不做身份认证** —— `/api/owners/{ownerId}/stall` 的 `ownerId` 完全来自客户端，改 URL 就能读写别人的摊位。密码明文存库。**本期代码不得部署到任何可被外部访问的环境**，下一个涉及登录态的需求必须首先改造 |
| CORS | ❌ | 无跨域配置。**开发期不需要**：前端走 Vite `/api` 代理。仅生产非同域部署时才需放开，方案由用户决定 |
| 分页 | ❌ | `GET /api/stalls` 刻意不分页（本期最多 3 条），无分页参数与分页响应结构。进入列表规模会增长的需求时必须补 |
| 写操作接口 | ✅ 部分 | 已有 `POST /api/sessions`、`PUT /api/owners/{ownerId}/stall`，均用 `@RequestBody` 收 JSON。无 DELETE |
| 配置类 | ❌ | 无 `@Configuration` 类 |
| 多环境配置 | ❌ | 无 `application.yml`、无 profile 文件；`application-local.properties` 未创建（本机库空密码，占位默认值够用） |
| 业务单测 | ⚠️ 部分 | `DemoApplicationTests` 为 `@WebMvcTest` + 6 个 Web 层用例；**Service / Mapper 层无单测**，Mapper 与迁移靠真实启动实测 |

引入任何新依赖前必须与用户确认，不自行决定。

## 十一、测试现状

`src/test/java/com/example/demo/DemoApplicationTests.java`：`@WebMvcTest({SessionController.class, StallController.class})` + `@MockitoBean AuthService` / `StallService`，不加载 DataSource / Flyway / MyBatis，因此不依赖本机 MySQL 是否运行。6 个用例覆盖正常返回且响应不含密码、`BusinessException` → `code`、空列表返回 `[]`、`data=null` 不是错误、参数类型错 → 400、方法不匹配 → 405。

> 类名沿用脚手架的 `DemoApplicationTests`，实际内容是 Web 层切片测试，与启动类无关。名字已不准确，后续可改名为 `WebLayerTests`（属额外变更，未执行）。

Boot 4 的测试注解包路径有变，照抄 Boot 3 的 import 会编译失败：

| 注解 | Boot 4 包路径 |
|------|---------------|
| `@WebMvcTest` | `org.springframework.boot.webmvc.test.autoconfigure`（**不再是** `org.springframework.boot.test.autoconfigure.web.servlet`） |
| `@AutoConfigureMockMvc` | 同上 |
| `@MockitoBean` | `org.springframework.test.context.bean.override.mockito` |

> ⚠️ **删除源文件后必须 `./mvnw clean`，不能只 `package`。** Maven 的增量编译不会清理 `target/classes` 中已无对应源文件的旧产物。删除 `UserMapper.xml` 后，残留在 `target/classes/mapper/` 里的副本仍会被 `mybatis.mapper-locations=classpath:mapper/*.xml` 扫到，而 `User` 类已不存在，启动时抛 `Could not resolve type alias ... ClassNotFoundException`。
> 这个坑 `compile` 和 `test` 都测不出来（Web 层切片不加载 MyBatis），**只有真实启动才暴露**。

## 十二、变更记录

| 日期 | 改动内容 | 来源 |
|------|----------|------|
| 2026-12-02 | 初始版本，基于 minShop 代码分析生成 | 代码分析 |
| 2026-12-02 | 第九章持久层由「待裁决」改为「已定型」，补全实测依赖树、SQL / 事务 / Flyway 职责边界、`DemoApplicationTests` 连库失败的处理要求 | skill `ms-coding-standards` |
| 2026-12-02 | **持久层落地后全面回填**：依赖清单补 `mapper` 层与五项新依赖（含 Boot 4 必需的 `spring-boot-flyway`）；错误码表新增 405 与框架级 404/400，异常链路补四个 handler；接口清单标注端口固定 8080；第八章新增接口步骤补入建表与 Mapper；第十章持久层改 ✅；新增第十一章测试现状 | MS-1-00 后端落地实测 |
| 2026-12-03 | **MS-1-01 落地回填**：包结构与资源目录改为 `Account`/`Stall` 两组全链路并补入参 DTO 命名约定（`XxxRequest`）；依赖注入与日志示例换成 `SessionController`/`AuthServiceImpl`；接口清单改为 4 个实际接口并补从属资源路由约定（`/api/owners/{ownerId}/stall`）与「`GET /api/stalls` 刻意不分页」的依据；第七章改为两组 Entity/DTO 裁剪对照表（含密码剔除），说明 `toDTO`/`toEntity` 成对非硬性要求；第十章安全鉴权由 ❌ 改为 ⚠️ 缺口并写明 `ownerId` 越权风险、写接口改 ✅ 部分 | MS-1-01 后端落地 |
| 2026-12-03 | **删除脚手架遗留的 User 全链路**（经用户明确授权）：8 个文件 + `V5__drop_legacy_user_table.sql`，`DemoApplicationTests` 迁移到 Session/Stall Controller 并扩到 6 个用例。新增「删除源文件后必须 `clean`」的踩坑记录 —— `target/classes` 残留的 `UserMapper.xml` 会导致启动失败，且 `compile` 与 `test` 都测不出来 | 用户授权 + 实测 |
