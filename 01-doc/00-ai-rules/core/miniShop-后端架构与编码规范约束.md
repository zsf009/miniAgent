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
│   └── UserController           GET /api/users、GET /api/users/{id}
├── service
│   ├── UserService              接口
│   └── impl
│       └── UserServiceImpl      实现（经 UserMapper 读库，@Transactional(readOnly=true)）
├── mapper
│   └── UserMapper               @Mapper 接口，SQL 在 resources/mapper/UserMapper.xml
├── common
│   ├── Result                   统一响应结构
│   ├── BusinessException        业务异常
│   └── GlobalExceptionHandler   全局异常处理（含框架级 404/405/400）
└── model
    ├── entity / User            实体，对应表 `user`
    ├── dto / UserDTO            传输对象
    └── converter / UserConverter  Entity ↔ DTO 转换
```

资源目录：

```
src/main/resources
├── application.properties       端口、数据源、MyBatis、Flyway 配置
├── db/migration/                Flyway 迁移脚本（V1 建表、V2 初始数据）
└── mapper/UserMapper.xml        MyBatis SQL
```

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

构造器注入，字段用 `private final`。代码中没有任何 `@Autowired`，`UserController` 的注释说明了理由：构造器注入比 `@Autowired` 字段注入更利于测试和不可变性。

```java
@RestController
@RequestMapping("/api/users")
public class UserController {
    private final UserService userService;

    public UserController(UserService userService) {
        this.userService = userService;
    }
}
```

日志用 SLF4J `LoggerFactory.getLogger(当前类.class)`，由 starter 传递依赖，pom 未显式声明。`GlobalExceptionHandler` 与 `UserServiceImpl` 都已声明 logger；业务异常用 `log.warn`，系统异常用 `log.error` + 堆栈。入参值等技术细节记日志、不进 `Result.message`。

## 六、现有接口清单 [现状]

端口**显式固定为 8080**（`server.port=8080`），无统一 context-path。前端 `vite.config.ts` 的 `/api` 代理 target 依赖此值，**变更必须通知前端**。

| 方法 | 路径 | 请求参数 | 响应 | 来源 |
|------|------|----------|------|------|
| GET | `/hello` | 无 | `Result<String>`，data 为 `"Hello Spring Boot!"` | `HelloController` |
| GET | `/api/users` | 无 | `Result<List<UserDTO>>`，无数据时 `[]` | `UserController` |
| GET | `/api/users/{id}` | 路径参数 `id`（`Long`） | `Result<UserDTO>`；id≤0 → 400，不存在 → 404 | `UserController` |

全部为 GET，无 `@PostMapping` / `@PutMapping` / `@DeleteMapping`，无 `@RequestBody`，无 `@RequestParam`。

路由约定：业务接口用 `/api/<资源复数>`（如 `/api/users`、`/api/products`）；`/hello` 是健康检查，不遵循此约定。

数据来源已是数据库（`user` 表），不再是内存 mock。`GET /api/users` 在 SQL 层固定 `LIMIT 0, 200` 兜底（编码规范禁止无界查询），响应结构仍是裸数组；正式分页结构待首个列表类业务需求统一定义。

## 七、Entity / DTO / Converter 约定 [现状]

- Entity 与 DTO 分离，Controller 返回值只用 DTO，不暴露 Entity
- 转换集中在 `model.converter` 下的静态工具类，构造器私有禁止实例化
- 转换方法成对提供 `toDTO` / `toEntity`，入参为 null 时返回 null
- 转换调用发生在 Service 层
- getter / setter / 构造器全部手写（未引入 Lombok）

`User` 比 `UserDTO` 多 `createdAt` / `updatedAt`（`LocalDateTime`，对应表的 `created_at` / `updated_at`），这两个字段**不进 DTO**，是目前唯一的字段裁剪案例。两者共有字段为 `Long id`、`String name`、`String email`。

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

2026-12-02 落地：MySQL 8.4.11（库 `minishop`）+ MyBatis 4.0.1 + Flyway 11.14.1。`user` 表已建、初始数据已迁入、`UserServiceImpl` 的内存 mock 已移除。完整细节见 `core/miniShop-数据模型与存储架构.md` 与 `01-doc/02-developer/MS-1/MS-1-00 miniShop-前后端对接基础设施-后端.md`。

| 项 | 落地情况 |
|----|----------|
| 数据库 | MySQL 8.4.11，库 `minishop`，`utf8mb4` / `utf8mb4_0900_ai_ci`，InnoDB |
| ORM | `mybatis-spring-boot-starter` 4.0.1（显式版本），连接池 HikariCP 7.0.2 |
| 驱动 | `mysql-connector-j` 26.10.0（runtime） |
| 迁移工具 | `spring-boot-flyway` + `flyway-core` + `flyway-mysql`，已执行 V1 / V2 |
| Mapper | `mapper/UserMapper.java` + `resources/mapper/UserMapper.xml` |
| 事务 | `UserServiceImpl` 两个查询方法标 `@Transactional(readOnly = true)` |

**不引入 JPA，不引入 MyBatis-Plus。**

> ⚠️ 工作空间 README 的「已知待决策项」仍把持久层写成未定，**该处已过期**。README 不在本 Agent 可写范围，需用户自行同步。

### 硬性要点

- Mapper 只做存取，返回 Entity 或基本类型，**不返回 DTO、不含业务逻辑**；Controller **禁止直接注入 Mapper**
- SQL 参数一律 `#{}`，**禁止 `${}`**；列表查询必须分页，禁止无界查询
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
| 安全鉴权 | ❌ | 无 Spring Security，无登录、权限、拦截器、过滤器 |
| CORS | ❌ | 无跨域配置。**开发期不需要**：前端走 Vite `/api` 代理。仅生产非同域部署时才需放开，方案由用户决定 |
| 分页 | ❌ | `GET /api/users` SQL 层有 `LIMIT 0,200` 兜底，但无分页参数与分页响应结构 |
| 写操作接口 | ❌ | 仅 GET，无 `@RequestBody` |
| 配置类 | ❌ | 无 `@Configuration` 类 |
| 多环境配置 | ❌ | 无 `application.yml`、无 profile 文件；`application-local.properties` 未创建（本机库空密码，占位默认值够用） |
| 业务单测 | ⚠️ 部分 | `DemoApplicationTests` 为 `@WebMvcTest` + 4 个 Web 层用例；**Service / Mapper 层无单测**，Mapper 与迁移靠真实启动实测 |

引入任何新依赖前必须与用户确认，不自行决定。

## 十一、测试现状

`src/test/java/com/example/demo/DemoApplicationTests.java`：`@WebMvcTest(UserController.class)` + `@MockitoBean UserService`，不加载 DataSource / Flyway / MyBatis，因此不依赖本机 MySQL 是否运行。4 个用例覆盖正常返回、`BusinessException` → `code`、参数类型错 → 400、方法不匹配 → 405。

Boot 4 的测试注解包路径有变，照抄 Boot 3 的 import 会编译失败：

| 注解 | Boot 4 包路径 |
|------|---------------|
| `@WebMvcTest` | `org.springframework.boot.webmvc.test.autoconfigure`（**不再是** `org.springframework.boot.test.autoconfigure.web.servlet`） |
| `@AutoConfigureMockMvc` | 同上 |
| `@MockitoBean` | `org.springframework.test.context.bean.override.mockito` |

## 十二、变更记录

| 日期 | 改动内容 | 来源 |
|------|----------|------|
| 2026-12-02 | 初始版本，基于 minShop 代码分析生成 | 代码分析 |
| 2026-12-02 | 第九章持久层由「待裁决」改为「已定型」，补全实测依赖树、SQL / 事务 / Flyway 职责边界、`DemoApplicationTests` 连库失败的处理要求 | skill `ms-coding-standards` |
| 2026-12-02 | **持久层落地后全面回填**：依赖清单补 `mapper` 层与五项新依赖（含 Boot 4 必需的 `spring-boot-flyway`）；错误码表新增 405 与框架级 404/400，异常链路补四个 handler；接口清单标注端口固定 8080；第八章新增接口步骤补入建表与 Mapper，Service 模板改为经 Mapper 读库且 message 去技术细节；第十章持久层改 ✅、CORS 说明细化；新增第十一章测试现状（含 Boot 4 测试注解包路径变更） | MS-1-00 后端落地实测 |
