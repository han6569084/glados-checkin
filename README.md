# GLaDOS 自动签到

每天定时用 Playwright 模拟浏览器访问 [glados.space](https://glados.space/console/checkin)，自动完成签到。

## 目录结构

```
glados-checkin/
├── checkin.py          # 核心签到脚本（Playwright）
├── config.json         # 签到 URL 和超时配置
├── run-daily.sh        # 每日执行入口（由 systemd timer 调用）
├── setup-state.sh      # 首次登录 — 保存浏览器 session
├── setup-systemd.sh    # 安装/更新 user-level systemd timer
├── setup-cron.sh       # 旧版 cron 安装脚本（仅兼容保留）
├── systemd/
│   ├── glados-checkin.service   # systemd user service 模板
│   └── glados-checkin.timer     # systemd user timer 模板（Persistent=true）
├── state/
│   └── glados_session.json   # 登录态（Playwright storage state）
└── logs/
    └── checkin-YYYYMMDD-HHMMSS.log   # 每次运行日志（保留最近 30 条）
```

## 依赖

- **Python 虚拟环境**：复用 `feishu-mcp-reauth` 的 venv
  - 路径：`../feishu-mcp-reauth/.venv/bin/python`
  - 需要安装：`playwright`（含 Chromium 浏览器内核）
- `systemd --user` timer

### 首次安装 Playwright（如尚未安装）

```bash
../feishu-mcp-reauth/.venv/bin/pip install playwright
../feishu-mcp-reauth/.venv/bin/playwright install chromium
```

## 快速开始

### 第一步：保存登录态

首次使用需要在有界面的浏览器中手动登录，让脚本捕获 session：

```bash
./setup-state.sh
```

脚本会打开一个 Chromium 窗口，在其中完成 GLaDOS 登录（邮箱/Google/GitHub 均可），登录成功后回到终端按 **Enter**。登录态将保存至 `state/glados_session.json`。

> 登录态有效期通常为数周到数月。失效后重新执行此步骤即可。

### 第二步：手动测试

确认签到脚本可以正常运行：

```bash
./run-daily.sh
```

查看输出，确认出现 `[OK] Clicked button` 或类似成功日志。

### 第三步：安装 systemd timer

```bash
./setup-systemd.sh
```

默认在每天 **北京时间 00:10** 执行签到。

该 timer 使用 `Persistent=true`。如果机器在计划执行时关机或 user manager 暂停，systemd 会在下次恢复后自动补跑一次。

这台机器如需在未登录桌面会话时也继续运行 user timer，需要启用 linger：

```bash
sudo loginctl enable-linger "$USER"
```

如果已经启用，`setup-systemd.sh` 会直接安装并启动 timer。

自定义时间（按这台机器的本地时区解释；例如改为北京时间 23:00）：

```bash
./setup-systemd.sh --on-calendar "*-*-* 23:00:00"
```

安装后可通过 `systemctl --user list-timers glados-checkin.timer` 确认条目。

## 配置

编辑 `config.json` 调整以下参数：

| 字段 | 默认值 | 说明 |
|------|--------|------|
| `checkin_url` | `https://glados.space/console/checkin` | 签到页面 URL |
| `timeout_ms` | `30000` | 页面加载超时（毫秒） |
| `feishu_webhook_url` | `https://www.feishu.cn/flow/api/trigger-webhook/...` | 每次执行后发送结果摘要的飞书 webhook |

## 日志

每次运行在 `logs/` 目录生成一个带时间戳的日志文件，同时输出到 `logs/cron.log`。脚本自动保留最近 30 条，旧日志自动清理。运行结束后，无论成功或失败，都会向 `feishu_webhook_url` 发送一条结果摘要通知。

```bash
# 查看最近一次运行结果
ls -t logs/checkin-*.log | head -1 | xargs cat

# 实时跟踪脚本输出汇总
tail -f logs/cron.log

# 查看 systemd timer 最近状态
systemctl --user status glados-checkin.timer

# 查看 service 日志
journalctl --user -u glados-checkin.service -n 100 --no-pager
```

## 签到失败排查

| 现象 | 原因 | 解决方法 |
|------|------|----------|
| `[WARN] No check-in button found` | Session 失效或页面结构变化 | 重新运行 `./setup-state.sh` 刷新登录态 |
| `[ERROR] Target page, context or browser has been closed` | Playwright 崩溃 | 检查 Chromium 是否安装：`playwright install chromium` |
| 无日志生成 | Timer 未触发 | 确认 timer：`systemctl --user list-timers glados-checkin.timer` |
| 签到成功但天数不增加 | 当日已签到 | 属于正常情况，GLaDOS 不允许重复签到 |

## 重置

若需完全重置登录态：

```bash
rm state/glados_session.json
./setup-state.sh
```

## 迁移说明

如之前装过 cron 版本，执行 `./setup-systemd.sh` 时会自动移除旧的 `glados-checkin` crontab 条目，避免重复执行。
