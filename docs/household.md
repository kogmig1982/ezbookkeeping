# 家庭共享账本试用

本功能默认关闭。只为相互信任、同意共同修改和删除交易的家庭成员开启。请先阅读[设计](designs/household.md)。仅支持一个共享组，需部署包含此改动的镜像。

## 开启与撤销

1. 先备份数据库、附件和部署配置。给每人创建独立用户，保留各自密码。建议使用新成员账号，确保默认币种、记账习惯设置一致。不要复用有私人账本的账号。
2. 在部署目录中执行 `docker compose exec ezbookkeeping ./ezbookkeeping userdata user-get --username 用户名`，核对每个账号的 UID。完整保留十进制数字，不经过电子表格或 JavaScript 数值转换。
3. 将下面的示例替换为真实 UID 和显示名，写入 Compose 引用的本地 .env。第一位固定为户主，其余为成员。不要将环境文件提交到 Git。

```dotenv
EBK_HOUSEHOLD=101:Alex,202:Sam
```

4. 重建应用容器，刷新设备上的网页并重新登录。核对共享账户和历史余额。成员原有流水不会合并或删除。共享覆盖 Web/PWA 的交易、账户、分类、标签、交易模板、交易图片、统计及交易导出。个人资料、密码、导入预设、自定义图标、MCP 和个人偏好不随之共享。成员不能通过清空数据接口重置账本，但仍可逐条删除或批量删除。
5. 撤权时移除成员条目并重建应用容器，完全关闭共享则移除整行。检查旧会话不再能请求家庭数据。已经下载或缓存的内容无法远程收回。成员原账本恢复可见。不要随意调整首位 UID。配置只验证格式，不校验账号是否存在。

列表用方括号显示管理员配置的记账人名称。改名影响历史显示，已移除成员显示编号。旧记录、后台自动记录不猜测作者。导入显示导入人，导出再导入不会保留原始操作人。

## 可选邮件

共享无需发信。只有启用验证、找回密码等功能时才需要邮件服务。先在 Resend 验证发信域名，创建仅有发送权限的密钥。按 [Resend SMTP 文档](https://resend.com/docs/send-with-smtp) 配置以下变量。示例地址和密钥均为占位符。

```dotenv
EBK_MAIL_ENABLE_SMTP=true
EBK_MAIL_SMTP_HOST=smtp.resend.com:465
EBK_MAIL_SMTP_USER=resend
EBK_MAIL_SMTP_PASSWD=REPLACE_LOCALLY
EBK_MAIL_SMTP_SKIP_TLS_VERIFY=false
EBK_MAIL_FROM_ADDRESS=ledger@example.com
EBK_USER_ENABLE_EMAIL_VERIFY=true
```

仅在部署端受限的环境文件或密钥管理器中保存密钥。确认发件人和应用根地址，经过授权再测试发信。启用密码重置前先完成用户邮箱验证。若 Compose 的 environment 明确设置了 EBK_AUTH_ENABLE_FORGET_PASSWORD=false，需要单独修改该项，保留邮箱验证要求和关闭公开注册的设置。SMTP 本身不会自动创建邀请流程。
