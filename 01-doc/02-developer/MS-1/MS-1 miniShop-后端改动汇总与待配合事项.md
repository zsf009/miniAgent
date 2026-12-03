# MS-1 miniShop-后端改动汇总与待配合事项

> 迭代期：MS-1
> 文档性质：**后端侧的迭代期汇总**，不替代单个需求的开发文档。细节看明细文档，本文只做全景、接口契约总表和跨角色待配合清单。
> 维护者：`ms-developer-be`
> 最后更新：2026-12-03

## 阅读指引

| 你是 | 看哪里 |
|------|--------|
| `ms-developer-fe` | 第三章接口契约总表（权威，与代码实测一致）、**第四章待配合事项** |
| `ms-tester` | 第三章接口契约总表、第五章测试配合事项、第八章数据库现状 |
| 用户 | 第二章改动全景、第六章待决策事项、第七章已知缺口 |

明细文档：

| 文档 | 内容 |
|------|------|
| `MS-1-00 miniShop-前后端对接基础设施-后端.md` | 持久层接入、端口固定、框架级错误包装。⚠️ 其中 `user` 表相关描述已不是现状 |
| `MS-1-01 miniShop-账号登录与角色首页-后端.md` | 账号登录、摊位信息、建表与实现细节、完整实测记录 |
| `sql/V1`–`V5` | 迁移脚本评审稿，与 `minShop/src/main/resources/db/migration/` 逐字一致 |

## 一、本期后端产出一句话概述

从「只有内存 mock 数据的脚手架」变成「接通 MySQL 的、具备账号登录与摊位信息能力的后端」，并清理掉了脚手架遗留的示例对象。

## 二、改动全景（三轮）

### 轮次 1 — 前后端联通 + 数据库打通（MS-1-00）

| 改动 | 内容 |
|------|------|
| 持久层接入 | MySQL 8.4.11 + MyBatis 4.0.1 + Flyway 11.14.1，Hikari 连接池 |
| 新增依赖 5 项 | `mybatis-spring-boot-starter:4.0.1`（显式版本）、`mysql-connector-j`、`spring-boot-flyway`、`flyway-core`、`flyway-mysql` |
| 端口固定 | `server.port=8080` 显式写入配置（前端 Vite 代理 target 依赖它） |
| 框架级错误包装 | 路径不存在 → 404、方法不匹配 → 405、参数类型错 → 400，都包成 `Result`。此前这三类会被兜底成 `code=500`，掩盖真实原因 |
| message 去技术细节 | 入参值只进日志，不进 `message`（前端直接展示 `message` 给用户） |
| 测试改造 | `@SpringBootTest` → `@WebMvcTest`，不再依赖本机 MySQL |

两处**文档模板的错误**在这一轮被实测暴露并修正（已回填 core 与 skill）：

1. Boot 4 下只加 `flyway-core` **静默失效** —— 自动配置被拆到独立模块 `spring-boot-flyway`，漏了它编译通过、依赖树正常、应用正常启动，但一条 Flyway 日志都没有、表也没建
2. `characterEncoding=utf8mb4` 非法 —— 要填 Java 字符集名 `UTF-8`。因 Hikari 懒初始化，**启动不报错，首次请求才 500**

### 轮次 2 — 账号登录与摊位信息（MS-1-01）

20 个新增文件，**0 个已有文件被修改**，接口契约与开发文档骨架零偏差。

| 层 | 新增 |
|----|------|
| 迁移 | `V3` 建 `account` / `stall` 两表，`V4` 灌 5 条账号种子数据 |
| Entity | `Account`、`Stall` |
| DTO | `LoginRequest`、`SessionDTO`、`StallSaveRequest`、`StallDTO` |
| Converter | `AccountConverter`（剔除密码）、`StallConverter` |
| Mapper | `AccountMapper`、`StallMapper` + 两个 XML |
| Service | `AuthService`/`Impl`、`StallService`/`Impl` |
| Controller | `SessionController`、`StallController` |

三处实现决策（骨架把细节交由后端决定）：

| 决策 | 依据 |
|------|------|
| 时间字段用 `DATETIME(3)` 而非 `DATETIME` | 摊位列表按 `updated_at` 倒序，秒级精度下两次相邻保存会落在同一秒，排序不稳定、测试 flaky |
| 列名 `account_name`，DTO 字段仍是 `account` | `account` 表里再放 `account` 列读起来混乱，映射交给 Converter。**对外契约不受影响** |
| 排序补次级键 `ORDER BY updated_at DESC, id DESC` | 毫秒也可能撞 |

### 轮次 3 — 删除脚手架遗留的 User 全链路（用户授权）

起因：用户问「账号和用户是怎么关联上的，从数据库看不出来」。答案是**确实没有关联** —— `user` 表是个孤岛，与 `account` 既无外键、代码也零交叉引用，且表名与 `account` 里的 `user1`/`user2` 账号名撞车。

| 改动 | 内容 |
|------|------|
| 删表 | `V5__drop_legacy_user_table.sql` |
| 删文件 8 个 | `UserController`、`UserService`、`UserServiceImpl`、`User`、`UserDTO`、`UserConverter`、`UserMapper`、`UserMapper.xml` |
| 测试迁移 | `@WebMvcTest(UserController.class)` → `@WebMvcTest({SessionController, StallController})`，用例 4 → 6 |

> ⚠️ **不要重建 `user` 表。** 后续需要「用户资料」（姓名、手机号、头像）应在 `account` 上加字段，或新建 `account_profile` 一对一关联表。原 `user` 表的字段是脚手架随手编的，不是业务设计结果。
>
> `V1`/`V2` 两个脚本**保留在迁移链中且不可删改**（Flyway 校验历史校验和）。迁移链呈现「建了 user 表 → 又删掉」，这是正常的演进记录。

这一轮还撞到一个坑：**删除源文件后必须 `./mvnw clean`**。Maven 增量编译不清理 `target/classes`，残留的 `UserMapper.xml` 仍被 `mybatis.mapper-locations` 扫到而 `User` 类已不存在，启动抛 `ClassNotFoundException`。`compile` 和 `test` 都测不出来（Web 层切片不加载 MyBatis），**只有真实启动才暴露**。已写进 skill。

## 三、接口契约总表（权威，与代码实测一致）

全局约定：**HTTP 状态码恒为 200**，业务结果由 `Result.code` 表达。响应结构 `{code, message, data}`。

| 方法 | 路径 | 请求 | 响应 `data` |
|------|------|------|------------|
| POST | `/api/sessions` | `{account, password, role}` | `{accountId, account, role}` |
| GET | `/api/stalls` | — | `StallDTO[]`，按 `updatedAt` 倒序，无数据时 `[]` |
| GET | `/api/owners/{ownerId}/stall` | — | `StallDTO`，**未填写时为 `null` 且 `code=200`** |
| PUT | `/api/owners/{ownerId}/stall` | `{stallName, mainBusiness}` | `StallDTO`，从库重读的最新值 |
| GET | `/hello` | — | `"Hello Spring Boot!"`（健康检查，不在 `/api` 下，不走 Vite 代理） |

`StallDTO` = `{id, ownerId, stallName, mainBusiness, updatedAt}`

- `updatedAt` 实测序列化为 ISO-8601 字符串，如 `"2026-12-03T09:33:27.507"`（含毫秒），前端类型声明为 `string`
- `SessionDTO` 与 `StallDTO` **都不含密码字段**，密码在 Converter 层即被剔除

### 3.1 错误码全表

| code | 含义 | 触发来源 |
|------|------|----------|
| 200 | 成功 | — |
| 400 | 入参不合法 | 业务校验失败；路径/查询参数类型转换失败 |
| 404 | 资源不存在 **或接口路径不存在** | 账号不存在；路径无匹配 handler |
| **405** | 请求方法不支持 | 方法与路由不匹配 |
| 500 | 系统内部错误 | 未捕获异常兜底 |

### 3.2 `message` 全表（前端可直接展示，不要二次改写）

**登录**

| message | 场景 |
|---------|------|
| `请求内容不能为空` | 请求体为字面量 `null`。前端正常都带请求体，走不到这里 |
| `账号不能为空` / `密码不能为空` / `角色不能为空` | 对应字段为空（前端本地校验应先拦住，这些是兜底） |
| `角色参数不合法` | `role` 不是 `OWNER` / `CUSTOMER` |
| `账号或密码错误` | 账号不存在**或**密码错误，**两种情况文案完全相同** |
| `该账号是老板账号，请切换到老板登录` | 账号密码对但选了消费者入口 |
| `该账号是消费者账号，请切换到消费者登录` | 反之 |

**摊位**

| message | 场景 |
|---------|------|
| `摊主 ID 不合法` | `ownerId` 为空或 ≤ 0 |
| `该账号不是老板账号` | 用消费者账号调摊位接口 |
| `账号不存在` | `ownerId` 查不到账号（code=404，id 只进日志） |
| `请求内容不能为空` | `PUT` 的请求体为字面量 `null` |
| `请填写摊位名称` / `请填写主营业务` | 去首尾空格后为空 |
| `摊位名称不能超过 20 个字` / `主营业务不能超过 20 个字` | 去首尾空格后 > 20 |

**框架级**

| message | code |
|---------|------|
| `请求的接口不存在` | 404 |
| `请求方法不支持` | 405 |
| `请求参数格式不正确` | 400 |
| `系统内部错误，请联系管理员` | 500 |

> **不要按 message 文本做分支判断**（例如匹配「请切换到」字样）。后端改文案时这类判断会静默失效。需要区分的场景应由后端给不同 `code`。

### 3.3 固定账号清单（开发与演示用，**不渲染到页面**）

| accountId | 账号 | 密码 | 角色 |
|-----------|------|------|------|
| 1 | boss1 | 123456 | `OWNER` |
| 2 | boss2 | 123456 | `OWNER` |
| 3 | boss3 | 123456 | `OWNER` |
| 4 | user1 | 123456 | `CUSTOMER` |
| 5 | user2 | 123456 | `CUSTOMER` |

`accountId` 由迁移脚本显式指定，重启不变，可在前端联调与测试中直接预期。

### 3.4 关键行为（已实测）

| 行为 | 说明 |
|------|------|
| 账号去首尾空格 | `"  boss1  "` 能登录成功 |
| **密码不去空格** | `" 123456 "` 登录失败，空格可能是密码的一部分 |
| 保存摊位去首尾空格 | `"  老张煎饼  "` 入库为 `老张煎饼` |
| 重复保存刷新时间 | 保存**完全相同**的内容，`updatedAt` 也会刷新，该摊位重回列表最前 |
| 重复保存不产生第二个摊位 | 同一老板保存 5 次，`stall` 表始终 1 行 |
| 未填写的老板不进列表 | 摊位记录在首次保存时才创建 |
| 服务重启不影响登录 | 服务端不保存会话，登录态在前端 |

## 四、需前端配合事项

> 读者：`ms-developer-fe`。以下两项**后端已改动完成，前端侧未处理**，不处理会留下死引用和过期文档。后端不修改前端仓库。

### P0-1 删除指向已删除接口的两个死文件

| 文件 | 问题 |
|------|------|
| `src/services/user.ts` | 调用 `/api/users` 与 `/api/users/{id}`，**这两个接口已删除**，现返回 `{code:404,"message":"请求的接口不存在"}` |
| `src/types/user.ts` | 注释写「对应后端 `com.example.demo.model.dto.UserDTO`」，**该类已删除** |

已核实（2026-12-03）：两个文件**无任何其他文件 import**，是纯死代码，删除无连带影响。

MS-1-01 前端开发文档原写「`src/services/user.ts`、`src/types/user.ts` 是 MS-1-00 产物，本期不用也不删」，该判断已随后端删除而失效，删除时请同步更新那句话。

### P0-2 补齐 `src/types/api.ts` 的 code 语义注释

当前注释：

```
code 语义：200 成功 / 400 入参不合法 / 404 资源不存在 / 500 系统内部错误
```

两处过期：**缺 405**；**404 的语义已扩展**为「资源不存在 **或接口路径不存在**」，两者靠 `message` 区分。

功能不受影响（`http.ts` 对任意非 200 统一抛 `ApiError`），但注释会误导后续开发。完整语义见本文 3.1 节。

### P1-1 前端 core 文档第二章偏旧

`01-doc/00-ai-rules/core/miniShop-前端架构与编码规范约束.md` 第二章仍把 `src/services/user.ts`、`src/types/user.ts` 列为 `[现状]`，并遗漏了现已存在的 `src/pages/`、`src/router/`、`src/utils/`、`src/compat/`、`src/styles/` 等目录。

该文档属前端范畴，后端不改。

### 已解决，无需前端处理

- MS-1-00 前端文档第四章 P0-2 标注「⚠️ 此项前端未实测」—— **已由后端实测确认**：`GET /api/not-exist` 返回 `{"code":404,"message":"请求的接口不存在"}`，HTTP 状态仍为 200。前端可把该标注更新为已验证
- P0-1、P0-3、P0-4 三项前端诉求均已满足（见 MS-1-00 后端文档第六章）

## 五、需测试配合事项

> 读者：`ms-tester`

| 项 | 说明 |
|----|------|
| **造数据的落点** | 测试数据放 `tests/` 下，脚本写成可重复执行。**绝不要往 `minShop/src/main/resources/db/migration/` 加脚本** —— Flyway 已执行脚本的校验和不可改、迁移历史永久保留，测试数据会污染生产迁移链且不可逆 |
| 造数据的手段 | 直连本机 MySQL（库 `minishop`，root 空密码），或走 `PUT /api/owners/{ownerId}/stall` 接口 |
| 种子数据 vs 测试数据 | `account` 的 5 条是**种子数据**（系统运行必需，由 `V4` 维护，不要改动）；为跑用例造的摊位数据是**测试数据**，可随意增删 |
| 当前起点状态 | `account` 5 条、`stall` **0 条**。后端验证产生的摊位数据已清空，空列表空态可直接测 |
| 可预期的 accountId | 1–5 固定（见 3.3 节），用例里可以直接写死 |
| 接口契约 | 以本文第三章为准，`message` 文案逐字一致 |
| 测不出来的东西 | `./mvnw test` 的 `@WebMvcTest` 切片**不加载 DataSource**，连不上库也全绿。涉及数据库的验证必须真实起服务 |

## 六、需用户决策事项

| 项 | 现状 | 说明 |
|----|------|------|
| `spring-boot-starter-validation` | 未引入 | 本期校验是 Service 层手写 if。入参复杂度上来后建议引入，属新依赖需确认 |
| Mapper 层集成测试 | 无 | 需要建独立测试库 `minishop_test`，建库需授权 |
| 包名 / artifactId 改名 | `com.example.demo` / `litttle` | 与项目名无关，改动影响全部 import 与打包产物名 |
| 工作空间 README | 「已知待决策项」已过期 | 仍把持久层写成未定。README 不在后端 Agent 可写范围 |
| Lombok、接口文档工具 | 未引入 | 需确认 |

## 七、已知缺口与上线前必改

> ⚠️ **本期代码不得部署到任何可被外部访问的环境。**

| # | 缺口 | 风险 | 上线前改成 |
|---|------|------|-----------|
| 1 | **无身份认证** | `/api/owners/{ownerId}/stall` 的 `ownerId` 完全来自客户端，服务端只校验「这个 ID 是不是老板」，校验不了「请求者是不是这个账号」。**改 URL 里的数字就能读写别人的摊位**，`PUT` 是越权写，危害最大 | 服务端会话或签名令牌，身份由服务端解析，路径不再收 `ownerId` |
| 2 | 密码明文入库 | 库被读到即全部泄露 | 加盐哈希 |
| 3 | 账号固定且清单公开 | 任何人都能登录 | 真实注册流程 |
| 4 | 角色选错给明确提示 | 泄露账号存在性 | 统一回「账号或密码错误」 |
| 5 | `GET /api/stalls` 不分页 | 摊位增长后全量返回 | 进入「附近摊位发现」需求时改分页或按距离截断。`StallService.listAll()` 的 Javadoc 已注明这不是可沿用的先例 |

缺口 1、2 的替换点已写在 `StallController` 类注释和 `AuthServiceImpl` 类注释里。

### 已知现象（非缺陷）

`stall.id` 会跳号。InnoDB 对 `INSERT ... ON DUPLICATE KEY UPDATE` 即使走更新分支也会预分配自增值，实测同一老板连存 3 次后，下一个老板首存拿到的 `id` 是 4。不影响功能（对外展示与排序都不依赖它连续），记录在此以免被误判为 bug。

## 八、数据库现状

库 `minishop`（MySQL 8.4.11，本机 3306，root 空密码）。

| 表 | 行数 | 说明 |
|----|------|------|
| `account` | 5 | 固定账号种子数据，由 `V4` 维护 |
| `stall` | 0 | 摊位，老板首次保存时才产生记录 |
| `flyway_schema_history` | 5 | V1–V5 全部 `success=1` |

迁移链：

| 版本 | 脚本 | 内容 |
|------|------|------|
| V1 | `V1__create_user_table.sql` | 建 `user` 表（该表已由 V5 删除，脚本保留不可删） |
| V2 | `V2__init_user_data.sql` | 3 条示例用户数据（同上） |
| V3 | `V3__create_account_and_stall_table.sql` | 建 `account`、`stall` |
| V4 | `V4__init_account_data.sql` | 5 条账号种子数据 |
| V5 | `V5__drop_legacy_user_table.sql` | 删除 `user` 表（经用户授权） |

## 九、本地验证方式

```bash
# 1. 确认 MySQL 在跑（不要由 agent 启停数据库服务）
/usr/local/mysql/bin/mysqladmin -u root status

# 2. 构建。删过源文件时必须带 clean
cd /Users/qianqianqian/myWork/java/minShop && ./mvnw -q clean package -DskipTests

# 3. 起服务
java -jar target/litttle-0.0.1-SNAPSHOT.jar

# 4. 冒烟
curl -s -X POST localhost:8080/api/sessions -H 'Content-Type: application/json' \
  -d '{"account":"boss1","password":"123456","role":"OWNER"}'
curl -s localhost:8080/api/stalls
```

前端 `npm run dev` 后经 Vite 代理访问，**不要在前端代码里硬编码 `http://localhost:8080`**。

构建与测试命令：

| 命令 | 验证范围 | 验证不了什么 |
|------|----------|--------------|
| `./mvnw -q compile` | 依赖解析、语法 | 运行时一切 |
| `./mvnw test` | Web 层 6 个用例 | **不加载 DataSource**，数据库通不通测不出来 |
| 真实启动 | Flyway 迁移、MyBatis 映射、数据库连通 | — |

本期三次踩坑都属于「编译和单测全绿但跑不起来」，持久层或删文件的改动**必须真实启动一次**。

## 十、变更记录

| 日期 | 改动内容 |
|------|----------|
| 2026-12-03 | 初始版本。汇总 MS-1 三轮后端改动（MS-1-00 联通与数据库打通、MS-1-01 账号登录与摊位、User 全链路清理），固化接口契约总表与 `message` 全表，落档此前只在对话中汇报的跨角色待配合事项（前端 2 项 P0 + 1 项 P1、测试 7 项、用户决策 5 项） |
