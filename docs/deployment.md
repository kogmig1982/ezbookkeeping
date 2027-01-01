# Windows 单机发布、备份与回退

正式副本为 `D:\code\other\ezbookkeeping`，运行清单位于 `deploy`。进入该副本后执行下面的 PowerShell 命令。托管任务目录仅用于开发和检查。不要直接从其他克隆操作同名生产容器。

| 位置 | 用途 |
| --- | --- |
| `deploy/.env` | 本机私有配置，包括签名密钥、域名、注册策略、可选 SMTP |
| `deploy/.env.example` | 只含示例。已有安装必须保留原签名密钥 |
| `deploy/compose.yaml`、`deploy/check.sh` | Compose 项目、网络和应用探针 |
| `deploy/compose.override.yaml` | 脚本生成的本地镜像选择，不入库 |
| `D:\code\other\ezbookkeeping-runtime` | data、storage、log、backups 和 import，独立于 Git 工作树 |

## 常用命令

```powershell
# 只检查脚本、忽略规则及 Compose 结构
.\deploy\test.ps1
# 仅构建已提交、干净工作树对应的镜像
.\deploy\build.ps1
# 应用 .env 修改，保持现有镜像
.\deploy\deploy.ps1 -UseCurrentImage
# 从当前提交构建并发布
.\deploy\deploy.ps1
# 单独冷备份，短暂停写后重启
.\deploy\backup.ps1
# 用最近一次备份的程序和配置回退，或显式传入 -BackupId
.\deploy\rollback.ps1
```

适用于现有 SQLite 服务。首次安装需先准备数据库、运行目录、Nginx Proxy Manager 网络、有效 .env 和可用本地镜像。脚本会检查现有 SQLite 和挂载。密钥在本机保存，避免运行输出完整配置的命令。不要使用清空忽略文件的 Git 清理命令。备份目录包含凭据和财务数据，应限权并另外做异机备份。

## 发布和故障恢复

1. 确认分支、提交、镜像来源和兼容性。先用独立服务演练迁移，完成[测试](testing.md)。默认构建通过 git archive 仅发送已提交文件，使用上游 BUILD_PIPELINE=1 模式，外部汇率联机检查需另跑。构建失败不停止应用。
2. 在维护窗口执行部署。共享锁防止脚本同时切换。先保留旧镜像和上次健康配置，停写并校验 data、storage 文件副本。保持部署期间无其他写入进程。恢复启动后检查镜像、挂载、Docker 健康、本机页面和公网 HTTPS。随后人工确认登录、旧账本、附件、注册策略。
3. 启动或探测失败时自动回退程序与配置。latest.txt 指向最近的冷备份，current.txt 指向上次健康配置。独立备份也更新 latest.txt。使用 `-BackupId backup-YYYYMMDD-HHmmss-fff` 选择历史备份。保留本地回滚镜像标签，不要未经核对清理。回退会用快照覆盖 .env、compose.yaml 和 check.sh，可能产生 Git 差异。
4. 脚本不自动还原账本。若迁移不兼容，先暂停写入并保护新增流水，在隔离副本验证恢复和合并方案，确认后再还原。Docker Desktop 依赖 Windows 登录。容器退出由 restart 策略处理，探针在宽限期后连续失败时终止应用进程。

## 导入与旧备份

随手记等原始文件放在运行目录的 import 子目录，保留原件。该目录不挂入容器，也不纳入应用冷备份。旧版快照的原始清单保留不变，回退时自动将旧挂载路径替换为当前运行目录。切换到旧代码时先检查挂载，禁止启动指向空目录的服务。
