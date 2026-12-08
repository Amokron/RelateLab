# RelateLab · 停播前一小时

面向《移动应用开发基础》期末大作业主题一的 HarmonyOS 互动短篇。玩家在校园广播站停播前处理一段旧录音。支持、尊重边界或越界的操作会更新人物的信任、披露意愿与边界开放度。相同的邀请可能因前面的互动得到不同答复，并进入不同结局。

- ArkTS 规则与 ArkUI 界面，包含三幕、两位人物、两个可达结局。
- Preferences 自动存档。结束进程后重启，可从首页继续。
- 两张 AI 插画背景，两套带表情变化的角色立绘。参见[素材来源和生成提示](docs/Art.md)。

[软件需求说明书](Software_Requirements.md) · [模拟器实际运行录屏（MP4）](https://raw.githubusercontent.com/Amokron/RelateLab/main/docs/demo/relatelab-emulator.mp4) · [模拟器验收日志](verification/emulator-results.txt)

| 第一幕 | 重启后恢复第三幕 | 角色回应 |
| --- | --- | --- |
| ![第一幕](docs/demo/scene.jpg) | ![继续游戏后恢复第三幕](docs/demo/resume.jpg) | ![邀请后的角色回应](docs/demo/reaction.jpg) |

## 开发环境和运行方法

使用 DevEco Studio 5.0.13.240、HarmonyOS SDK 5.0.5（API 17）、Hvigor 5.0.5。Windows 上请克隆到 ASCII 路径，如 `D:\HarmonyOS\RelateLab`。当前 Hvigor 版本会拒绝中文工程路径。

1. 在 DevEco Studio 打开仓库根目录并等待项目同步。
2. 通过 Device Manager 启动 HarmonyOS 5.0.5（API 17）手机模拟器。
3. 运行 `entry` 模块。仓库不包含签名材料。需要安装到真机时，在 DevEco Studio 配置自己的调试签名。
4. 在首页进入广播站。第二幕分别尝试「仅发送经同意的片段」和「先发原录音」，第三幕均选择邀请林宁亲自说明，比较两种回应。

也可使用安装目录自带的 Node 与 Hvigor 构建 HAP。终端配置 DevEco SDK 路径、内置 JBR 和 OHPM 工具后，执行 `hvigorw --mode module -p product=default -p module=entry@default assembleHap --no-daemon`。已通过从 GitHub 全新克隆并构建的复现检查。

## 怎么验证

- `node --disable-warning=ExperimentalWarning verification/check.mjs`（Node.js 24）。运行游戏的纯 ArkTS 模块，检查 8 组 Python 对照、8 条选项组合、24 个存档恢复点及边界和异常用例。[算法测试输出](verification/results.txt)
- 安装 HAP 后，可用 `python verification/emulator_check.py <hdc.exe> <模拟器连接标识>` 重跑两条代表路线。脚本会在测试模拟器内重新开始 RelateLab，覆盖该应用的测试进度，并截取实际运行画面。
- 录屏基于 API 17 模拟器屏幕连续采样。覆盖进入剧情、选择、结束进程、恢复与两种结局。当前验证范围为模拟器。

算法移植范围是 Relationship Engine v1.12 的角色状态更新分支，选取 T、D、B 三个维度和 `support`、`boundary_respect`、`boundary_violation` 三种事件。预写选项直接产生结构化输入，可靠性与相关门控取 1。对照样例生成器接受原 Python 快照路径。
