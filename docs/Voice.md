# 配音与环境音

序章、各条分支和旁白共 248 个稳定的 `voiceKey`。单句凭文件名接入 `entry/src/main/resources/rawfile/voice/v4/`。旧版语音位于上一级目录，本版对白从独立目录读取，以免错播旧台词。缺少音频时文字仍可完整推进。 [逐句节奏表](VoiceDirection.md)

## 手动生成

1. 许舟、林宁、旁白在 MiniMax 各挑三种候选音色，分别使用节奏表开头的两句试听。
2. 选定后按表内文件名导出。同一角色各分支沿用同一音色。独立停顿输出 0.5 秒静音。
3. 接入时统一为 24 kHz 单声道 PCM WAV。人物响度目标为 −18 LUFS，旁白额外低 1.5 dB，峰值限制 −2 dBTP，音频首尾淡入淡出各 20 ms。

## 脚本支持

```powershell
node --disable-warning=ExperimentalWarning verification/voice-manifest.mjs
python verification/minimax.py --casting
python verification/minimax.py
python verification/minimax.py --qa
```

默认操作只在本地做预检。生成脚本先按源字符计数，价格使用账号配置里的每百万字单价。可复制 `verification/voice.config.example.json` 为 `verification/voice.config.json`，填写候选音色、最终音色、账号单价、可用模型及备用模型。

脚本只有在传入 `--yes`、配置齐全且当前文案与本地 `story-freeze` 一致时才会发请求。使用 `MINIMAX_API_KEY`，国内账号可按要求提供 `MINIMAX_GROUP_ID`。密钥和本地配置不随仓库发布。原始音频按照请求参数的 SHA-256 缓存，调整一条台词时可复用其他条目。 [MiniMax 同步配音文档](https://platform.minimax.io/docs/api-reference/speech-t2a-http)

验收报告位于 `verification/local/minimax-qc.csv`。脚本检查缺文件、PCM 格式、1.2–6.0 秒时长、3.2–5.6 字/秒及首尾静音。标记需复核的片段应试听。正式交付前使用 `--qa --strict` 验证。

## 卷带机

`verification/tape-audio.py` 使用 FFmpeg 将两段旧版人物语音做 300–2800 Hz 带通、加粉噪和轻微抖动。试听可在对应剧情解锁后播放。雨声仍是原有独立循环。
