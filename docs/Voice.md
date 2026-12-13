# 配音与环境音

本仓库已附带正式配音，构建和运行均无需账号、网络或合成步骤。以下脚本供后续修改台词使用。

序章、各条分支和旁白共 248 个稳定的 `voiceKey`。单句凭文件名接入 `entry/src/main/resources/rawfile/voice/v4/`。旧版语音位于上一级目录，本版对白从独立目录读取，以免错播旧台词。缺少音频时文字仍可完整推进。 [逐句节奏表](VoiceDirection.md)

开场梗概的七条可选旁白使用 `synopsis_0` 至 `synopsis_6`，同样放进 `voice/v4/`。逐屏播放，切屏立即停止。没有音频的屏仍按文字推进。启用 MiniMax 的现有旁白配置后，可单独预检、生成和质检这七条。

```powershell
python verification/minimax.py --synopsis
python verification/minimax.py --synopsis --yes
python verification/minimax.py --synopsis --qa
```

梗概质检写入 `verification/local/minimax-synopsis-qc.csv`。该模式的合成范围只有七张梗概卡。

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

中断后重新运行 `python verification/minimax.py --yes`，脚本会从缓存重建已生成的句子，并只向接口请求缺少缓存的句子。遇到明确的限流响应会等待后重试。其他失败会在 `verification/local/minimax-failure.txt` 记录台词编号与错误。只需重做本地音频裁边时，可运行 `python verification/minimax.py --repair-local`。

角色的 `local_tempo` 仅在本地导出时生效，保持人声音高，继续使用原始 MP3 缓存。调整后可用 `python verification/minimax.py --repair-local --role xu --role narration` 重建对应声道。

目前旁白以 `1.16` 的本地节奏重导，正文自动播放在当前配音播完后留约 0.34 秒。角色首次出场介绍退场后才开始播放该句。底部「重听」可回放当前对白或旁白。

更换许舟音色时，在本地配置修改 `voices.xu.voice_id`，用 `python verification/minimax.py --role xu` 预估费用，再用 `python verification/minimax.py --role xu --yes` 生成。该批语音全部合成后才替换游戏资源。中途出错可重跑同一命令，已下载的音频会从缓存复用。

验收报告位于 `verification/local/minimax-qc.csv`。脚本检查缺文件、PCM 格式、1.2–6.0 秒时长、3.2–5.6 字/秒及首尾静音。标记需复核的片段应试听。`--qa --strict` 还会把节奏提示计为失败。当前正文 248 个文件均存在，64 条触发时长或字速提示，详见[语音质检](../verification/voice-qc.csv)。这些提示不代表缺音，也不能替代对情绪和读音的人工试听。

## 卷带机

`verification/tape-audio.py` 使用 FFmpeg 将两段旧版人物语音做 300–2800 Hz 带通、加粉噪和轻微抖动。试听可在对应剧情解锁后播放。常驻雨声循环已停用。
