-- 初始用户数据。
-- 内容与改造前 UserServiceImpl 内存 mock 的 3 条记录一致，
-- 保证持久层接入后前端联调结果不变。
INSERT INTO `user` (`id`, `name`, `email`)
VALUES (1, '张三', 'zhangsan@example.com'),
       (2, '李四', 'lisi@example.com'),
       (3, '王五', 'wangwu@example.com');
