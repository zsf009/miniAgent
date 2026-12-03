-- 账号与摊位表。
--
-- 时间字段用 DATETIME(3) 而非 core 文档约定的 DATETIME：
-- 摊位列表按 updated_at 倒序排列，秒级精度下两次相邻的人工保存可能落在同一秒，
-- 导致排序不稳定（需求文档测试要点明确要求「先 boss1 保存、再 boss2 保存，boss2 排在前」）。

CREATE TABLE `account`
(
    `id`           BIGINT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '账号 ID',
    `account_name` VARCHAR(50)     NOT NULL COMMENT '登录账号名',
    `password`     VARCHAR(100)    NOT NULL COMMENT '登录密码。本期为明文，仅限本机开发演示；上线前必须改为加盐哈希存储',
    `role`         VARCHAR(16)     NOT NULL COMMENT '角色：OWNER 老板 / CUSTOMER 消费者。一个账号只有一种角色，不可切换',
    `created_at`   DATETIME(3)     NOT NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT '创建时间',
    `updated_at`   DATETIME(3)     NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3) COMMENT '更新时间',
    PRIMARY KEY (`id`),
    UNIQUE KEY `uk_account_name` (`account_name`)
) ENGINE = InnoDB
  DEFAULT CHARSET = utf8mb4
  COLLATE = utf8mb4_0900_ai_ci COMMENT ='账号';

CREATE TABLE `stall`
(
    `id`            BIGINT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '摊位 ID',
    `owner_id`      BIGINT UNSIGNED NOT NULL COMMENT '摊主的账号 ID，关联 account.id。不建物理外键，关联由业务层保证',
    `stall_name`    VARCHAR(20)     NOT NULL COMMENT '摊位名称，消费者看到的招牌名。允许重复，不查重',
    `main_business` VARCHAR(20)     NOT NULL COMMENT '主营业务，这个摊位主要卖什么',
    `created_at`    DATETIME(3)     NOT NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT '创建时间',
    `updated_at`    DATETIME(3)     NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3) COMMENT '更新时间，摊位列表按此倒序排列',
    PRIMARY KEY (`id`),
    UNIQUE KEY `uk_stall_owner` (`owner_id`),
    KEY `idx_stall_updated_at` (`updated_at`)
) ENGINE = InnoDB
  DEFAULT CHARSET = utf8mb4
  COLLATE = utf8mb4_0900_ai_ci COMMENT ='摊位。记录在老板首次保存摊位信息时创建，因此表中存在的摊位信息必然是完整的';
