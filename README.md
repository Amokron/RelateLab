# RelateLab · 停播前一小时

面向《移动应用开发基础》期末大作业主题一的 HarmonyOS 互动短篇。玩家在校园广播站停播前一小时里处理一盘旧录音。支持、尊重边界或越界的操作会更新人物的信任、披露意愿与边界开放度，改变角色愿意说的话、愿意做的决定，以及最后留下的结局。

当前工程为**成品化改造版**。序章介绍钥匙交接和空白的事故原因，三幕保留四次决定和三种结局。单条路径有 146–158 个短句节拍。玩家可以翻看纸面节目单和值班记录，并回听已经解锁的卷带片段。新版人物对白和旁白等待 MiniMax 音频，流程可以完整以文字游玩。

- ArkTS 规则与 ArkUI 界面，三幕正文 + 三条结局分支。
- 每句人物对白有独立音频编号，切句时前一句立即停止；静音、缺音频、连续点击都不会卡住剧情。
- Preferences 自动存档到**当前对白行**。结束进程后重启，可回到同一句继续。
- 两张 AI 插画背景，两个角色各有三张现成表情图。五个新表情状态可复用原图，也可按文件名接入独立立绘。 [美术来源](docs/Art.md) · [新增表情生成清单](docs/ExpressionPrompts.md) · [配音说明](docs/Voice.md)

[软件需求说明书](Software_Requirements.md) · [模拟器验收日志](verification/emulator-results.txt)

> 仓库中的截图与录屏取自 `fbf0424` 样稿。新版本可以通过本地模拟器脚本重新采集。 [样稿资料](docs/demo)

## 功能

| 模块 | 行为 |
| --- | --- |
| 首页 | 继续收听（有存档）、从头开始、结局收集进度。覆盖进度前确认。 |
| 舞台 | 人物在固定的列内动作、倾听和换表情。雨、窗光、台灯和缓慢推镜随场景呈现，打开覆盖层暂停环境画布。 |
| 对白 | 发言侧用尾巴与姓名签标识。短句收起多余高度，长句可在气泡里滚动。轻点空白或底部按钮补全当前句，再点进入下一句。旁白气泡省去姓名签和尾巴。 |
| 核对线索 | 第二幕可展开纸面节目单和值班记录，核对两处操作及签字。核对决定会影响终幕的回应或结局。 |
| 卷带机 | 回听已解锁片段时可观察卷盘、计数和电平，支持暂停、停止和倒带。关闭面板立即结束播放。 |
| 横屏 | 已预设 28%／44%／28% 三段式布局和底部通栏。缺少宽背景时给出竖屏游玩提示。 |
| 角色互动 | 轻点已出场的角色会收到一句插话，再点任意区域回到当前句。长按打开角色卡。插话和角色卡保持当前剧情与存档进度。 |
| 选项 | 段尾出现三张行动卡，显示行动与代价提示。选择后先播回应，再推进。 |
| 语音 | 人物对白和旁白可按文件名接入音频。切句、静音、退出和角色插话会停止当前音频。已接入音频的句子在自动模式下播完后再继续。 |
| 记录 | 回看已读内容与已做选择，按幕分组，只读不改状态。 |
| 存档 | 每次推进与选择后写入 Preferences，恢复时回放校验。v3 恢复到原幕开头并提示重读。 |
| 结局 | 三条：林宁亲自说、代读核对文字、把原录音播出去。已解锁结局跨存档保留。 |

## 开发环境和运行方法

使用 DevEco Studio 5.0.13.240、HarmonyOS SDK 5.0.5（API 17）、Hvigor 5.0.5。Windows 上请克隆到 ASCII 路径，如 `D:\HarmonyOS\RelateLab`。当前 Hvigor 版本会拒绝中文工程路径。

1. 在 DevEco Studio 打开仓库根目录并等待项目同步。
2. 通过 Device Manager 启动 HarmonyOS 5.0.5（API 17）手机模拟器。
3. 运行 `entry` 模块。仓库不包含签名材料；安装到真机时在 DevEco Studio 配置自己的调试签名。
4. 首页进入广播站。依次选「先问一句：她愿意吗」「坦白你听见了什么」。看完两份记录后，分别尝试「把两处操作分开写，请她确认」和「先做内部备忘，稿子回去再定」。两轮的终幕都选择「请林宁自己说」，比较她的回应与结局。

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

- 纯逻辑覆盖 12 句插话、立绘回退、8 组 Python 规则对照、81 条选项组合、12238 个存档恢复点及 248 个对白和旁白编号。
- `hvigorw assembleHap` 可生成 HAP。本机 API 17 模拟器支持安装构建生成的未签名包。真机请按设备要求配置调试签名。
- 在模拟器安装 HAP 后可运行 `python verification/emulator_check.py <hdc.exe> <设备标识>`。脚本覆盖角色交互、重启后继续收听及三条结局路线，截图和日志输出到 `verification/local/`。
- 360×780 与 412×915 两套 API 17 模拟器屏幕配置都已检查首页、旁白、三张行动卡和两侧发言气泡。可在对应配置上加 `--screen 360x780` 或 `--screen 412x915` 复测。
- 添加 `--opening`、`--motion` 或 `--props`，可分别复测序章教学、连续推进与覆盖层暂停、纸面记录与卷带机。证据保存在 `verification/local/`。
- 添加 `--content` 可复测两份资料的阅读门槛、重启恢复和只改核对决定的两条路线。截图保存在 `verification/local/expanded/`。
- 配音与美术交接见 [配音说明](docs/Voice.md)、[逐句节奏表](docs/VoiceDirection.md)、[3/4 身立绘提示](docs/ActorPrompts.md)、[横屏背景提示](docs/BgPrompts.md)及[布局评审页](design/harness.html)。

## 目录

```
entry/src/main/ets/
  pages/Index.ets        首页、舞台、对白、选项、记录、结局
  components/StageActor.ets  立绘与角色手势
  components/StageImage.ets  舞台图片淡换
  game/Story.ets         场景、台词、选项、反应、结局文本
  game/Performance.ets  出场、表情映射与角色卡内容
  game/Game.ets          逐句推进、选择、结局判定、存档编解码
  game/Relationship.ets  Relationship Engine v1.12 角色状态更新子集
  game/SaveSlot.ets      Preferences 存档与结局收集
  game/Audio.ets         AVPlayer 语音与环境音
entry/src/main/resources/rawfile/
  voice/v4/              新版对白与旁白的 WAV（待接入）
  tape/                  已打包的两段磁带试听
  audio/rain_loop.wav    雨声循环
verification/            逻辑测试、素材脚本、模拟器脚本
docs/                    美术与配音说明、截图与录屏
```

## 算法与素材

关系更新沿用 Relationship Engine v1.12 的角色状态更新分支，选取信任 T、披露意愿 D、边界开放 B 三个维度与 `support`、`boundary_respect`、`boundary_violation` 三种事件；预写选项直接产生结构化输入，可靠性与门控取 1。允许林宁亲自发言的条件是 `T ≥ 0.256 且 B ≥ 0.1535`，只有先尊重过她的范围才能达到。

磁带试听由旧版普通话音频滤波并叠加底噪生成，运行时离线播放。新版 MiniMax 音色由用户试听后选定。现有胸像按原裁切显示，配有统一锚点的 3/4 身立绘到位后采用交叉淡入。 [美术来源](docs/Art.md)
