# 《停播前一小时》新增表情生成清单

以 `entry/src/main/resources/rawfile/xu_neutral.png` 和 `ning_neutral.png` 分别作为许舟、林宁的图像参考。每张图单独生成，提示词使用「共同提示词 + 对应角色 + 对应表情」，背景与画风参考 [Art.md](Art.md)。

## 共同提示词

> Edit the provided waist-up portrait for the Chinese indie visual novel 《停播前一小时》. Match the original hand-painted graphic novel gouache texture, midnight teal shadows, and soft muted amber rim light. Preserve the exact head size and coordinates, hair silhouette, body posture, crop, clothing, and lighting from the reference. Change only the facial expression. Export a single 480 × 480 PNG with transparent alpha. Preserve the reference margins. No words, outlines around the figure, props, background, or emotion symbols.

**许舟**。Chinese man, age 22, with short swept black hair, thin round glasses, and a dark green work jacket over an ivory shirt. Keep both glasses rims, their position, and lens reflections consistent with the reference.

**林宁**。Chinese woman, age 22, with a short black bob tucked behind one ear, a rust-brown knit sweater, and a cream collared shirt. Keep the exposed ear, loose strands, and collar in the same positions as in the reference.

| 表情 | 许舟文件 | 林宁文件 | 表情提示词 |
|---|---|---|---|
| 惊讶 | `xu_surprised.png` | `ning_surprised.png` | Brief, restrained surprise. Eyebrows lift slightly, eyes open a little wider, lips part as if about to ask a question. Keep the chin in place. |
| 受伤 | `xu_hurt.png` | `ning_hurt.png` | A quiet, hurt reaction. Inner brows tighten, eyes soften, lips press lightly together. No tears. |
| 思考 | `xu_thinking.png` | `ning_thinking.png` | Thoughtful hesitation. Gaze shifts slightly downward, brow draws gently in, lips stay lightly closed. Leave the pose and hands unchanged. |
| 温和 | `xu_warm.png` | `ning_warm.png` | A small, sincere smile with relaxed brows and softer eyes. Keep the smile closed-mouth and the cheeks understated. |
| 低落 | `xu_downcast.png` | `ning_downcast.png` | A downcast look. Lower the gaze and let the eyelids rest heavier, with slight tension at the corners of the mouth. Keep the head and shoulders in place. |

交付前用半透明叠图逐张核对眼睛、发际线和肩线的位置。将 PNG 按文件名放进 `entry/src/main/resources/rawfile/`，重建后应用会优先使用同名表情图。
