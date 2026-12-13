# 《停播前一小时》模拟器验收

[播放或保存操作实录](https://raw.githubusercontent.com/Amokron/RelateLab/main/docs/demo/relatelab-emulator.mp4) · [GitHub 文件页](relatelab-emulator.mp4) · [测试记录](../../verification/emulator-results.txt) · [返回工程说明](../../README.md)

实录采自 HarmonyOS API 17 手机模拟器。原画面由 HDC 连续采集，操作通过 UiTest 执行。无声节选剪去了部分对白阅读时间，添加了操作说明和点按圆环。关系数值来自对应路线的模块测试，游戏画面中不显示分数。片头和正文配音可在应用内播放。

| 时间 | 操作与结果 |
| --- | --- |
| 00:00 | 从[首页](home.jpg)进入，暂停、继续和跳过片头，阅读[交接便笺](briefing.jpg)和[交接册](handover.jpg) |
| 00:26 | 轻点[许舟](xu.jpg)看插话，长按打开[角色卡](role.jpg)，回看[对白记录](history.jpg) |
| 00:48 | 在[录音室](scene.jpg)询问林宁意愿，到[走廊](ning.jpg)说明自己听过的内容 |
| 00:59 | 对照[节目单](program.jpg)与[值班记录](control.jpg)，核实两处操作及签字 |
| 01:12 | [第三次决定](review.jpg)请她确认，终幕[邀请她发言](invite.jpg) |
| 01:20 | [原句](reaction.jpg) → 强制停止进程 → [重新启动并继续](continue.jpg) → [恢复原句](resume.jpg)。该段连续保留 |
| 01:32 | 路线 A 到达[把自己的声音留下](voice.jpg) |
| 01:39 | 路线 B 只改第三次决定，再次邀请。林宁[婉拒](decline.jpg)，结局变成[把余下的事留在档案袋里](statement.jpg) |
| 02:05 | [横屏选择](wide.jpg)解锁录音，操作[卷带机](tape.jpg)，观察播放、停止和倒带 |
| 02:26 | [同屏对白](studio.jpg)、[横屏的末轮决定](wide-invite.jpg)与[转回竖屏的同一组选择](portrait.jpg) |
| 02:34 | 直接播出原带，进入[所有人都听见了](aired.jpg)，首页显示[收集 3/3](collection.jpg) |

## 重现存档与三条结局

使用空白模拟器或隔离安装包。脚本会重新开始游戏、覆盖测试进度并结束测试进程。请避开有个人进度的设备。本轮在单独的工程副本中仅把 `AppScope/app.json5` 的 `app.bundleName` 改为 `com.amokron.relatelab.rigqa1213`，构建并安装到模拟器。使用正式包名时应在空白模拟器上去掉 `--bundle` 参数。

打开已配置 HDC、Hvigor 和 Python 3 的 PowerShell，进入工程根目录。先用 `hdc list targets` 查看模拟器地址。以下示例沿用本次的隔离包名及端口。

```powershell
hvigorw --mode module -p product=default -p module=entry@default assembleHap --no-daemon
hdc -t 127.0.0.1:5555 install -r entry/build/default/outputs/default/entry-default-unsigned.hap
python verification/emulator_check.py (Get-Command hdc.exe).Source 127.0.0.1:5555 --bundle com.amokron.relatelab.rigqa1213 --course
```

`--course` 重跑两种邀请和播出原带，核对资料门槛、进程号变化及恢复后第一句，并将截图和结果写到 `verification/local/course/`。系统时钟及进程号每次运行可能不同。`--orientation` 和 `--props` 可单独检查布局及卷带机。

## 独立异常测试

在隔离包中保留合法的 Preferences 外层结构，仅把 `chapter-v1` 内容替换成不完整的 JSON。再次启动时[提示上次存档无法读取](corrupt.jpg)，入口允许新开一局。通过序章后，新的存档可以[重启续读第一幕](fresh-restart.jpg)。此测试独立于上述录屏。可用 [Preferences 打桩测试](../../verification/preferences_mock.mjs)配合主测试脚本复验异常处理，无需手动改动个人存档。
