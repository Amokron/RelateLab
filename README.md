# RelateLab · 停播前一小时

六年前，校园广播站的一次直播突然中断。今晚十点，广播站将永久断电。许舟想把原带播出去，林宁只想知道谁会听到后半段。作为最后一晚的实习值班员，你要先查清话筒暂停与线路切断之间的三分钟，再决定最后一期节目里留下谁的声音。

**《移动应用开发基础》主题一 · 交互式剧情探索与多分支决策系统**　｜　个人项目 [Amokron](https://github.com/Amokron)　｜　HarmonyOS · ArkTS · ArkUI

[**观看模拟器操作实录（MP4，2 分 49 秒）**](https://raw.githubusercontent.com/Amokron/RelateLab/main/docs/demo/relatelab-emulator.mp4) · [仓库内下载与时间索引](docs/demo/README.md) · [需求说明](Software_Requirements.md) · [逻辑测试](verification/results.txt) · [模拟器记录](verification/emulator-results.txt)

[![横屏第三幕，许舟与林宁等待值班员做出最后的决定。点击打开操作录屏](docs/demo/wide-invite.jpg)](https://raw.githubusercontent.com/Amokron/RelateLab/main/docs/demo/relatelab-emulator.mp4)

> 操作实录是 API 17 模拟器的无声节选，圆环标明点按位置。01:20 是关闭进程到恢复同一句的连续画面，01:39 起对比第三次选择改变后的结果。游戏内有普通话配音和带声音的片头。

## 如何运行

1. 在 Windows 安装 DevEco Studio 和 HarmonyOS SDK 5.0.5（API 17）。本次验证使用 DevEco Studio 5.0.13.240、Hvigor 5.0.5 和 API 17 手机模拟器。使用不含中文的项目路径。
2. 克隆整个仓库，在 DevEco Studio 打开包含 `build-profile.json5` 的根目录，等待工程同步。

   ```powershell
   git clone https://github.com/Amokron/RelateLab.git D:\HarmonyOS\RelateLab
   ```

3. 在 Device Manager 启动 API 17 手机模拟器，选择 `entry` 模块并运行。首次构建会在本地还原两段片头并校验 SHA-256，不用 Git LFS、合成服务或素材制作工具。真机调试需自行配置签名，仓库没有签名材料。
4. 轻点「进入广播站」。第一次进入会播放 52 秒片头，可暂停或跳过。接过钥匙，翻开交接册，再进入第一幕。有进度时点「继续收听」可回到当前句。

在已经配置好 DevEco 工具链的终端中，也可以从项目根目录执行以下命令。输出为 `entry/build/default/outputs/default/entry-default-unsigned.hap`。

```powershell
hvigorw --mode module -p product=default -p module=entry@default assembleHap --no-daemon
```

## 交互与画面

| 首页 | 逐句对白 | 行动选择 | 查阅原件 |
|:---:|:---:|:---:|:---:|
| [![首页](docs/demo/home.jpg)](docs/demo/home.jpg) | [![林宁在走廊回应](docs/demo/ning.jpg)](docs/demo/ning.jpg) | [![许舟和三个选项](docs/demo/scene.jpg)](docs/demo/scene.jpg) | [![节目单](docs/demo/program.jpg)](docs/demo/program.jpg) |

- **读对白**。点整个对白框可推进，遇到选择时先显示行动卡。可重听、静音、自动播放或回看记录。退到后台会停止当前语音。
- **了解角色**。轻点人物查看插话，长按看角色卡，关闭后回到原句。两人各有三张完整 2D 立绘，表情切换配合短时动作。正文不使用局部口型贴图。
- **核对线索**。先看节目单，再对照值班记录。两份都看过才能继续。卷带机能播放已解锁片段，支持停止、倒带和回听。
- **切换方向**。首页和播放设置均可切换。横竖屏分别使用独立背景和片头，横屏将对白与行动卡分放两侧。
- **保留进度**。从第一幕起，推进或选择会更新 Preferences 单存档。读档时回放选择历史并核对行号与关系数值。存档损坏会提示重开，开新局保留已收集的结局。

## 同一句邀请为何有不同结果

序章之后有三幕，四轮选择各有三项，共 81 种组合。林宁使用 `reserved` 配置，许舟使用 `warm` 配置。选项可触发支持、尊重边界或越界事件。系统计算信任 T、披露意愿 D 和边界开放度 B。邀请林宁自己说时，只有更新后的 **T ≥ 0.256 且 B ≥ 0.1535** 才能进入她亲自发言的结局。

两轮都先选「先问一句：她愿意吗」和「坦白你听见了什么」，核对两份记录后只改变第三次决定，最后都选「请林宁自己说」。

| 第三次决定 | 邀请后 T | 邀请后 B | 最终结果 |
| --- | ---: | ---: | --- |
| 把两处操作分开写，请她确认 | 0.26769 | 0.15388 | [把自己的声音留下](docs/demo/voice.jpg) |
| 先做内部备忘，稿子回去再定 | 0.26528 | 0.15204 | [把余下的事留在档案袋里](docs/demo/statement.jpg) |

两轮信任都够，只有第一轮的边界开放度达到门槛。第二轮林宁会说「但不是今晚。」直接选择「让许舟把录音放出去」会进入第三个结局[所有人都听见了](docs/demo/aired.jpg)。

## 复验

安装 Node.js 24 后，在仓库根目录运行。测试直接加载工程中的纯 ArkTS 模块，存储测试仅替换平台 Preferences 接口。ArkUI 布局和实际持久化另用模拟器验证。

```powershell
node --disable-warning=ExperimentalWarning verification/check.mjs --audio-ready
```

- 8 个固定对照样例，81 条路线，12,238 个状态编解码检查点。三种结局分别有 7、47、27 条路径。检查点包含重复前缀和序章，不等同于设备写盘次数。
- 覆盖精确阈值、非法选项、旧版迁移、伪造存档、首次及覆盖写盘失败。[模块测试日志](verification/results.txt) · [模拟器重现步骤](docs/demo/README.md)
- 248 条剧情对白与旁白均附 WAV。独立梗概的七屏为文字卡，语音可选。[片头与包内资源校验](verification/media-results.txt) · [配音清单](docs/VoiceDirection.md) · [时长和字速质检](verification/voice-qc.csv)

如需单独复核数值，在仓库根目录执行 `python verification/make_reference.py --check`（Python 3.9 及以上，仅用标准库）。脚本按两名角色的参数各计算四个样例，逐项核对信任、披露意愿和边界开放度。省略 `--check` 时将结果输出到终端，原始测试数据保持不变。

## 工程位置

| 模块 | 文件与职责 |
| --- | --- |
| 入口与页面 | [EntryAbility](entry/src/main/ets/entryability/EntryAbility.ets) 加载主页面，[Index](entry/src/main/ets/pages/Index.ets) 管理界面状态、手势、方向和生命周期 |
| 情节与规则 | [Story](entry/src/main/ets/game/Story.ets) 定义内容，[Game](entry/src/main/ets/game/Game.ets) 执行选择与回放，[Relationship](entry/src/main/ets/game/Relationship.ets) 计算状态变化 |
| 线索与表现 | [Facts](entry/src/main/ets/game/Facts.ets)、[Props](entry/src/main/ets/game/Props.ets) 维护时间与道具，[components](entry/src/main/ets/components) 管理舞台、立绘、梗概和片头 |
| 本地服务 | [SaveSlot](entry/src/main/ets/game/SaveSlot.ets) 写入进度和收集记录，[Audio](entry/src/main/ets/game/Audio.ets) 用 AVPlayer 播放逐句语音 |
| 制作和测试 | [2D 片头与重建步骤](assets2d/README.md) · [美术来源](docs/Art.md) · [语音制作](docs/Voice.md) · [验证脚本](verification/) |

## 来源与分工

本项目由 Amokron 负责剧本与交互设计、角色关系规则的实现、工程集成和测试。玩家的选择会改变许舟和林宁的状态，游戏根据此前的决定选择后续对白和结局。剧情、图片与配音都保存在本地，游戏可离线运行。

插画由 ImageGen 辅助生成，普通话配音由 MiniMax 合成，Codex 辅助编程、排错、测试与文档整理。
