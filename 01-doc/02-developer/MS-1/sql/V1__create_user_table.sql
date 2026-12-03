-- 用户表。
-- 表名 user 在 MySQL 8.4 是非保留关键字，可作表名；与系统表 mysql.user 同名，
-- 故所有 SQL 中统一加反引号书写。
CREATE TABLE `user`
(
    `id`         BIGINT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '用户 ID',
    `name`       VARCHAR(50)     NOT NULL COMMENT '用户名',
    `email`      VARCHAR(100)    NOT NULL COMMENT '邮箱',
    `created_at` DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    `updated_at` DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
    PRIMARY KEY (`id`),
    UNIQUE KEY `uk_user_email` (`email`)
) ENGINE = InnoDB
  DEFAULT CHARSET = utf8mb4
  COLLATE = utf8mb4_0900_ai_ci COMMENT ='用户';
