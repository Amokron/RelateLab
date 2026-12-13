# 配音与环境音

## 原则

每句人物对白一个独立文件，文件名就是 `Game.voiceKey` 的值：场景行用 `<节点>_<行号>`，选择后的反应行用 `<节点>_<选项>_<序号>`。旁白不配音。文件名由脚本从 `Story.ets` 推导，不手写，所以改台词后重新生成即可，不会出现句子与音频错位。

## 音色

| 角色 | 音色 | 语速 | 音高 | 理由 |
| --- | --- | --- | --- | --- |
| 许舟 | `zh-CN-YunxiNeural` | +4% | -3Hz | 年轻、偏主动的男声，句尾利落。 |
| 林宁 | `zh-CN-XiaoyiNeural` | -3% | +1Hz | 更轻、更收的女声，迟疑句不会被读成撒娇。 |

构建期使用 Edge TTS 在线合成，逐句导出 mp3 后转为 24 kHz 单声道 16 bit wav，并做 `loudnorm I=-18` 统一响度、首尾 30–50 ms 淡入淡出。运行时不联网，HAP 内只带 wav。

## 生成方式

```powershell
node --disable-warning=ExperimentalWarning verification/voice-manifest.mjs
$env:PYTHONPATH = '<edge-tts 安装目录>'
$env:FFMPEG = '<ffmpeg.exe>'
python verification/tts.py
python verification/ambience.py
```

- `voice-manifest.mjs` 读取 `Story.ets`，输出 `verification/voice-lines.json`，测试会检查编号唯一。
- `tts.py` 逐句合成、统一响度，写到 `entry/src/main/resources/rawfile/voice/`。
- `ambience.py` 用 numpy 合成 30 秒无缝雨声（窗边雨、低频楼体、稀疏水滴），写到 `rawfile/audio/rain_loop.wav`。

## 需要复测的点

1. 切句时前一句是否立即停止，连续快速点击是否只保留最后一句的声音。
2. 重听、打开记录、静音、退到后台再回来，旧语音是否彻底停止。
3. 缺少某个 wav 时，文字与下一步是否仍然可用。
4. 真机上音量是否合适（当前环境音 0.3、语音 1.0）。
