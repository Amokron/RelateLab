# 停播前一小时 · 原画联动版 2D 片头

首页「看片头」可重播，首次开局播放结束或跳过后进入交接便笺。独立的 film-seen-v1 记录是否看过片头。图文梗概仍可单独查看。解码出错时自动打开图文梗概，继续收听直接恢复进度。

## 52 秒分镜

| 时间 | 画面和声音 |
| --- | --- |
| 0–6 秒 | 林宁回忆隔着玻璃听不清的「等一下」。话筒键亮起，直播电平归零 |
| 6–10 秒 | 交接册落下，红线标出空白的「事故原因」 |
| 10–16 秒 | 雨夜校园中还有一盏灯。广播站将在 22:00 断电 |
| 16–28 秒 | 许舟带来原带。留言板指责林宁，他想在最后一期澄清 |
| 28–37.65 秒 | 林宁说清话筒和直播键的区别，要求先听一遍 |
| 37.65–41.72 秒 | 卷盘转动、减速。最先听到的，究竟是录音还是传言？ |
| 41.72–47.65 秒 | 两人隔着话筒对望。实习值班员要决定哪些声音可以公开 |
| 47.65–52 秒 | 片名和电平线浮现，片头中断的旋律在这里结束 |

横屏为 1920×1080，竖屏为 1080×1920。两版分别构图，每版 3,120 帧，H.264 60 fps，AAC 48 kHz 双声道。竖屏的卷盘镜头从手部移向轴心。双人镜头留出上下空间，保留两人的眼神和中间的话筒。

## 片头如何制作

[六幅原画](frames/prompts.md)与[十幅补绘](backplates/README.md)采用内置 imagegen 绘制。补绘提供被人挡住的空景、衣领、耳罩、手腕和第二种表情等素材。人物的动作由分层原画、关节、表情曲线及逐帧投影合成。每一帧都按其时间计算，原画本身不逐帧重画。

- [许舟](performance/reel.cjs)双手抬起卷盘，手腕按同一个卷盘坐标运动，衣袖跟随肘腕。切回近景后，他先看向对方，再低头看原带。
- [林宁](performance/lead.cjs)抬手扶耳机。拇指从耳罩后方靠近，其他手指在前景收拢，另一只手牵住耳机线。停顿时松手，再按紧耳罩。说“就一遍”前，镜头随她的呼吸推近。
- [对望镜头](performance/pair.cjs)让许舟先抬头，林宁稍后回应。手肘落在桌沿。[按键镜头](performance/console.cjs)让手指先接触键帽，再带着键帽一起下沉。
- [表演时间表](performance/beats.cjs)控制视线、头颈、肩膀、眉眼和重音。[面部](performance/face.cjs)按开合、圆唇和展唇等参数驱动，头部和下颌随之运动。画外音不驱动对望镜头。
- [配乐和混音](score.py)剪辑本地 voice/v4 中的 10 条录音，叠加本地合成的配乐及道具接触音。林宁的三段录音按出场顺序使用 1.19、1.10 和 1.16 倍速。原始 WAV 保持不变。
- [逐字表](syllables.json)和[发音轨道](tracks.json)只供离线制作参考，保留了 124 条角色录音的分析结果。轻声、儿化和连读处的字界为近似值。片头按剪辑使用对应片段，再结合实际音量和发音前后的过渡计算表演。

## 正文立绘

每人三张 480×480 透明 PNG，分别是平静、戒备和释然。剧情中的八种情绪由 [Performance.ets](../entry/src/main/ets/game/Performance.ets) 映射到整张立绘和短暂的情绪符号。切换表情时调暗原图、换图、恢复亮度，同一人物始终只有一个图像槽。

[StageActor.ets](../entry/src/main/ets/components/StageActor.ets) 在指定剧情节点用短促的平移、倾斜和缩放表现前倾、退缩等动作，完成后回到静止。语音只负责播放，正文不做对口型、局部眼部动画或持续呼吸循环。竖屏单人居中，双人各占半屏并柔化肩部交界。横屏保持左右站位。

## 从仓库还原成片

原始 MP4 按字节顺序分段存放在 [film](film/manifest.json)。打开工程构建时，根目录的 Hvigor 脚本会调用 [prepare-films.cjs](prepare-films.cjs) 自动还原两段视频并验证 SHA-256。安装包内只有两段成片。也可先执行 `node assets2d/prepare-films.cjs`，再从 `entry/src/main/resources/rawfile` 直接播放。此步骤不用联网或安装 FFmpeg。

## 在工程根目录重建片头

需要 Windows、Node.js 24、Python、NumPy、SciPy、FFmpeg，以及华文宋体、楷体、微软雅黑、Consolas 字体。把 FFMPEG 环境变量指向可执行文件，或放在 verification/local/intro-render/ffmpeg.exe。使用已附的发音轨道即可重新生成本片。

```powershell
npm.cmd install --prefix verification/local/open2d @napi-rs/canvas@0.1.80 --no-audit --no-fund
python assets2d/score.py
node verification/animation_check.cjs
node assets2d/opening.cjs --proof
node assets2d/opening.cjs
```

混音和音频时间表保存在 verification/local/cinema。检查 verification/local/performance 的分镜图和 MP4。可加 --wide 或 --portrait 单独渲染一个方向，--30 用于低帧率试片。要看无字幕原画机位的动作，可运行下列命令。

```powershell
node assets2d/performance/proof.cjs ning 29.9 30.71 32.93 34.52
node assets2d/performance/proof.cjs reel 16.05 16.79 17.31
```

先用独立输出目录检查成片，再按[工程说明](../README.md)构建 HAP。发布新成片时需要同步分段与校验清单，不能直接覆盖受校验的原文件。

```powershell
python verification/film_check.py --source verification/local/performance
python verification/art_check.py
node --disable-warning=ExperimentalWarning verification/check.mjs
```

构建后可运行 `python verification/film_check.py --hap entry/build/default/outputs/default/entry-default-unsigned.hap`。脚本检查解码帧数、横竖屏音轨一致性和安装包资源。片中“直播信号中断”的电平归零后会刻意静止约 1.2 秒，检查只允许该处有长停帧。

更换录音后再运行 python assets2d/align.py --refresh 重算字界，需 pypinyin、faster-whisper 和本地缓存的 medium 模型。有 CUDA 和 cuBLAS 时可加 --gpu。已有 anchors.json 且只调整发音规则时可用 --compile。重算后检查混音中每句的结束时间，再复核分镜和字幕。
