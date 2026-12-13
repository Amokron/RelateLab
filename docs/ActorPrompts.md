# 《停播前一小时》3/4 身立绘

每位角色按下表生成 6 个姿态，每个姿态导出 neutral 和 guarded 两档。统一使用 1080×1620 透明 PNG，头顶留 6%，膝下留 8%。在双人对照图上核对两人的眼高，再锁定各角色的头部尺寸和膝部锚点。保存到 `entry/src/main/resources/rawfile/`。同一人的两档表情保持同样的发际线、肩线和身体位置。 [旧版美术参考](Art.md)

> Waist-to-knee three-quarter-body sprite for a Chinese college radio drama. Match the reference identity, clothing, hand-painted gouache texture, midnight teal shadows and muted amber rim light. Use a locked 1080×1620 transparent canvas, stable knee anchor and scale. No background, labels or extra props except those in the pose. Keep camera fixed. Make a neutral expression and a restrained guarded expression separately.

| 姿态 | 文件中间段 | 画面要求 |
| --- | --- | --- |
| 正面交流 | `front` | 身体微朝舞台中央，手自然下垂。 |
| 递纸 | `handOver` | 一只手向中央递半张节目单，另一只手仍在腰侧。 |
| 按录音键 | `pressKey` | 视线落向台面，一指朝前下方按键。 |
| 后退半步 | `recoil` | 重心移向后腿，拿纸者把纸收回胸前。 |
| 低头 | `bow` | 轻俯下颌，肩与脚保持锚点。 |
| 转身 | `turnAway` | 肩和目光略转向窗边，让面部仍可辨识。 |

**许舟**使用 `xu_knee_<姿态>_<neutral|guarded>.png`。22 岁，黑色短发、细圆框眼镜、深绿工作夹克和象牙白衬衫。递纸动作直接，停手时有些犹豫。例 `xu_knee_handOver_guarded.png`。

**林宁**使用 `ning_knee_<姿态>_<neutral|guarded>.png`。22 岁，黑色短发别在耳后、锈棕针织衫和奶白色衬衣。递纸只把纸送到对方伸手可及的位置，后撤幅度小。例 `ning_knee_recoil_neutral.png`。
