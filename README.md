# RelateLab · 停播前一小时

面向《移动应用开发基础》期末大作业主题一的 HarmonyOS 互动短篇。玩家在校园广播站停播前一小时里处理一盘旧录音。支持、尊重边界或越界的操作会更新人物的信任、披露意愿与边界开放度，改变角色愿意说的话、愿意做的决定，以及最后留下的结局。

当前工程为**逐句对话版**：竖屏双人舞台、逐句推进与重听、两位角色独立配音、雨声环境音、对白记录、三个可达结局、按行存档。

- ArkTS 规则与 ArkUI 界面，三幕正文 + 三条结局分支。
- 每句人物对白有独立音频编号，切句时前一句立即停止；静音、缺音频、连续点击都不会卡住剧情。
- Preferences 自动存档到**当前对白行**。结束进程后重启，可回到同一句继续。
- 两张 AI 插画背景，两套三表情角色立绘。素材来源见 [docs/Art.md](docs/Art.md)，配音管线见 [docs/Voice.md](docs/Voice.md)。

[软件需求说明书](Software_Requirements.md) · [模拟器验收日志](verification/emulator-results.txt)

> 截图与录屏仍是 `fbf0424` 样稿版本的证据（[docs/demo](docs/demo)）。逐句对话版的画面需要在模拟器或真机上重新采集，见「验证」一节。

## 功能

| 模块 | 行为 |
| --- | --- |
| 首页 | 继续收听（有存档）、从头开始、结局收集进度。覆盖进度前确认。 |
| 舞台 | 背景交叉淡入；左右双人同屏；发言者提升并提亮，聆听方压暗；换表情保持站位。 |
| 对白 | 逐句显示，28 ms/字。轻点补全当前句，再点进入下一句。旁白无姓名签、无语音。 |
| 选项 | 段尾出现三条选项，附一句后果提示；选项不标记「好/坏」，决定后先播回应再推进。 |
| 语音 | 每句一个人物音频，切句、记录、静音、退出都会停止旧请求；旧回调不会改动画面。 |
| 记录 | 回看已读内容与已做选择，按幕分组，只读不改状态。 |
| 存档 | 每次推进与选择后写入 Preferences；存档带版本与选项历史，读取时回放校验。 |
| 结局 | 三条：林宁亲自说、代读核对文字、把原录音播出去。已解锁结局跨存档保留。 |

## 开发环境和运行方法

使用 DevEco Studio 5.0.13.240、HarmonyOS SDK 5.0.5（API 17）、Hvigor 5.0.5。Windows 上请克隆到 ASCII 路径，如 `D:\HarmonyOS\RelateLab`。当前 Hvigor 版本会拒绝中文工程路径。

1. 在 DevEco Studio 打开仓库根目录并等待项目同步。
2. 通过 Device Manager 启动 HarmonyOS 5.0.5（API 17）手机模拟器。
3. 运行 `entry` 模块。仓库不包含签名材料；安装到真机时在 DevEco Studio 配置自己的调试签名。
4. 首页进入广播站。第一幕分别试「先听完整盘带子」「先问一句：她愿意吗」，第二幕用「先问她希望你怎么办」或「坦白你听见了什么」，第三幕选择「请林宁自己说」，比较不同前序下的回应与结局。

命令行构建（复用 DevEco 自带工具链）：

```powershell
$env:DEVECO_SDK_HOME = 'D:\DevEco Studio\sdk'
$env:JAVA_HOME = 'D:\DevEco Studio\jbr'
$env:Path = "D:\DevEco Studio\jbr\bin;D:\DevEco Studio\tools\node;D:\DevEco Studio\tools\ohpm\bin;$env:Path"
hvigorw --mode module -p product=default -p module=entry@default assembleHap --no-daemon
```

## 验证

```powershell
node --disable-warning=ExperimentalWarning verification/check.mjs
```

- 纯逻辑：8 组 Python 规则对照、27 条选项组合、921 个存档恢复点、三条结局可达性与可达条件、语音编号唯一性、阈值边界、篡改存档与 v1 存档迁移。[输出](verification/results.txt)
- 构建：`hvigorw assembleHap` 通过；未签名的 HAP 不能直接安装，安装前需在 DevEco 配置签名。
- 模拟器：脚本 `verification/emulator_check.py` 保留在仓库，用于重跑两条代表路线。`fbf0424` 样稿曾完成模拟器验收；逐句对话版的画面与音频仍需在模拟器上复测。
- 素材重建：`verification/voice-manifest.mjs` 从 `Story.ets` 导出全部人物台词，`verification/tts.py` 重新合成每句音频，`verification/ambience.py` 生成 30 秒雨声循环。

## 目录

```
entry/src/main/ets/
  pages/Index.ets        首页、舞台、对白、选项、记录、结局
  game/Story.ets         场景、台词、选项、反应、结局文本
  game/Game.ets          逐句推进、选择、结局判定、存档编解码
  game/Relationship.ets  Relationship Engine v1.12 角色状态更新子集
  game/SaveSlot.ets      Preferences 存档与结局收集
  game/Audio.ets         AVPlayer 语音与环境音
entry/src/main/resources/rawfile/
  voice/                 每句人物对白的 wav
  audio/rain_loop.wav    雨声循环
verification/            逻辑测试、素材脚本、模拟器脚本
docs/                    美术与配音说明、截图与录屏
```

## 算法与素材

关系更新沿用 Relationship Engine v1.12 的角色状态更新分支，选取信任 T、披露意愿 D、边界开放 B 三个维度与 `support`、`boundary_respect`、`boundary_violation` 三种事件；预写选项直接产生结构化输入，可靠性与门控取 1。允许林宁亲自发言的条件是 `T ≥ 0.256 且 B ≥ 0.1535`，只有先尊重过她的范围才能达到。

配音为构建期合成的普通话语音（许舟：Yunxi，林宁：Xiaoyi），逐句独立文件，运行时完全离线。图片为 AI 辅助生成，提示词记录在 [docs/Art.md](docs/Art.md)。
