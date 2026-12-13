# AGENTS.md · RelateLab

面向在本仓库工作的 AI 代理与协作者。先读这一页，再动代码。

## 这是什么

HarmonyOS（ArkTS / ArkUI，API 17）互动短篇《停播前一小时》，课程期末大作业。玩家在广播站停播前一小时处理一盘旧录音，选择会改变两位 NPC 的关系状态、台词与结局。

## 硬约束

- **API 17 / SDK 5.0.5 / Hvigor 5.0.5**。不要引入需要更高 API 的接口；`fdSrc` 播放、`Preferences`、`Stack`/`ForEach` 是当前基线。
- **工程路径必须是 ASCII**。中文路径会让 Hvigor 直接失败。
- **ArkTS 限制**：不能用 `any`/`unknown`；对象字面量要有接口类型；不要用对象展开；`interface` 代替交叉类型；`@State` 只放可观察的简单状态。
- **课程证据必须真实**：截图、录屏、测试输出都要来自实际运行。没有跑过的验证不要写进 README、报告或提交信息。
- **存档兼容**：`decodeSave` 会回放选项历史并核对节点与行号。改剧情时必须同步升 `VERSION` 或保持旧格式可读，否则用户存档会失效。

## 常用命令

```powershell
# 构建（DevEco 自带工具链）
$env:DEVECO_SDK_HOME = 'D:\DevEco Studio\sdk'
$env:JAVA_HOME = 'D:\DevEco Studio\jbr'
$env:Path = "D:\DevEco Studio\jbr\bin;D:\DevEco Studio\tools\node;D:\DevEco Studio\tools\ohpm\bin;$env:Path"
hvigorw --mode module -p product=default -p module=entry@default assembleHap --no-daemon

# 逻辑测试（Node 24）
node --disable-warning=ExperimentalWarning verification/check.mjs

# 更新配音清单与本地核查
node --disable-warning=ExperimentalWarning verification/voice-manifest.mjs
python verification/minimax.py --qa
```

## 代码地图

- `entry/src/main/ets/game/Story.ets`：纯内容。`Line`、`Choice`、`Reaction`、三个正文场景 + 三个结局。
- `entry/src/main/ets/game/Game.ets`：纯逻辑。逐句推进、选项校验、结局判定、存档编解码、对白记录重建、`voiceKey`。
- `entry/src/main/ets/game/Relationship.ets`：Relationship Engine v1.12 子集，不要为了让剧情「更爽」私改公式。
- `entry/src/main/ets/pages/Index.ets`：唯一页面，首页 / 舞台 / 对白 / 选项 / 记录 / 结局。
- `entry/src/main/ets/game/Audio.ets`：AVPlayer 逐句语音，按请求编号失效旧播放。
- `verification/`：不参与打包，但必须与代码同步更新。

## 改动流程

1. 先读相关代码，再改；一次只改一个可验证的层次（内容 / 逻辑 / 表现 / 音频）。
2. 改完立刻构建；逻辑改动同时更新 `check.mjs` 并跑通。
3. 剧情改动后重新生成 `verification/voice-lines.json` 与 wav；测试会检查编号唯一。
4. 提交信息写清「做了什么、为什么、怎么验证」，不要写「优化若干」。
5. 不提交 `build/`、`oh_modules/`、`verification/local/`、签名材料。

## 质量基线（自称完成前逐条过）

- 双击/连点不会跳句、串音或重复计事件。
- 每句对白都能读到；没有音频时文字仍完整推进。
- 发言者与聆听者在画面上可区分，换表情时站位不跳。
- 三条结局都能走到，且只有先尊重边界才解锁「亲自说」。
- 退出重进回到同一句；篡改存档被拒绝并给出下一步。
- 首页、对白、选项、记录、结局五种界面在 360×780 到 480×1040 之间不溢出。
- README 与报告里的说法能在当前代码或测试输出里找到依据。

## 12 月 8 日历史评审记录

下列清单保留最初评审语境。当前功能与证据以 [README](README.md) 和[运行记录](docs/demo/README.md)为准。片头由 Hvigor 在收集资源前自动还原，原始分段位于 assets2d/film。

1. 在模拟器或真机复测逐句对话版，补新截图与录屏（现有截图是 `fbf0424` 样稿）。
2. 场景只有两张背景，第三幕仍复用录音室；按《新版制作规格》补「决定与行动」场景与道具状态。
3. 立绘只有三种表情、没有姿态切换；补一套正面交流姿态与道具互动姿态。
4. 没有音乐层与操作音效；雨声之外的情绪推进靠台词与动效。
5. 设置项只有静音；文字速度、音量、语言可后续补。
