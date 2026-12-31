# 开发与上游同步

## 准备

先检查 `git status -sb`、`git remote -v`、`git log -1 --oneline`。本 Fork 的 origin 指向个人仓库，upstream 指向 mayswind/ezbookkeeping。部署基线在 production/v2.2.0。核实实际版本后从目标基线创建工作分支，避免误将 main 的版本变更带入发布。

以当前分支的 go.mod、package-lock.json、Dockerfile 为准。v2.2.0 的容器构建使用 Go 1.27.4 和 Node 26.13.1。原生构建需要 Git、Go、C 编译工具链、Node 和 npm。Windows 可通过 Docker 构建，或在准备好工具链后使用 build.bat。

## 隔离运行

在干净的开发副本中执行。确认 Docker 构建上下文不含密钥、生产挂载、备份或测试报告。以下命令只绑定本机，使用临时数据库。PowerShell 窗口关闭前先用 Ctrl+C 停止，容器删除后测试数据丢弃。

```powershell
docker build -t ezbk-dev:local .
if ($LASTEXITCODE -ne 0) { throw 'Build failed' }
$key = [guid]::NewGuid().ToString('N') + [guid]::NewGuid().ToString('N')
docker run --rm -p 127.0.0.1:18066:8080 -e "EBK_SECURITY_SECRET_KEY=$key" -e EBK_SERVER_ROOT_URL=http://127.0.0.1:18066/ ezbk-dev:local
```

访问 http://127.0.0.1:18066/ 创建虚构用户。端口冲突时同时修改映射和根地址。前端独立调试用 `npm ci`、`npm run serve`，先检查 vite.config.ts 的代理目标，确保只连接开发后端。执行[测试](testing.md)后再交付。

## 合并上游

用 `git fetch upstream --tags` 更新引用，在独立分支比较目标版本。优先审查身份、金额、数据库同步和接口差异。保留本 Fork 的回归测试及开发约定，完成升级演练后再合并。不要为同步版本直接重置生产分支或重写共享历史。
