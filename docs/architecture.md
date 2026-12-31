# 架构与代码入口

基线为 v2.2.0。桌面和手机分别提供 Vue 界面，共用 Go 服务。手机端支持安装为 PWA。开发时要检查两个入口，避免只改其中一个。

| 层次 | 从这里开始 | 重点核对 |
| --- | --- | --- |
| 桌面和移动入口 | `src/desktop-main.ts`、`src/mobile-main.ts` | 路由、表单、不同屏幕尺寸 |
| 交易页面 | `src/views/desktop/transactions/`、`src/views/mobile/transactions/` | 列表、详情、编辑与错误提示 |
| 共用逻辑 | `src/views/base/transactions/`、`src/stores/`、`src/models/` | 接口类型、缓存、切换用户后清理状态 |
| 服务端 | `ezbookkeeping.go`、`cmd/`、`pkg/middlewares/`、`pkg/api/transactions.go` | 请求身份、参数与响应 |
| 业务与存储 | `pkg/services/transactions.go`、`pkg/models/transaction.go`、`pkg/datastore/` | 查询范围、余额一致性、数据库事务 |

## 追踪一笔交易

从两端的列表或编辑页追踪共用逻辑，再查 API 如何获取当前 UID，沿服务调用核对查询条件和事务。最后检查图片、分类、标签、导入导出、报表和定时任务是否走同样的授权路径。可用 `git grep -n GetCurrentUid -- pkg` 找调用点。

## 家庭共享的设计边界

当前版本以用户为数据归属单位。家庭共享尚未实现。未来设计中应区分登录人、数据归属人和操作人。个人资料、密码、二次验证始终使用真实登录身份。共享成员关系只能授权指定范围的账务操作。不要全局改写会话 UID。详见[数据边界](database.md)。
