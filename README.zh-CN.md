# Poolrooms for Shadertoy

[English](README.md) · [渲染说明（英文）](docs/rendering.md) · [GPLv3](LICENSE)

![阳光下的瓷砖柱廊和泛起波纹的浅水池](docs/images/colonnade.webp)

这是 VOXPOOL 的可交互体素场景。你可以穿过日照走廊和彩窗，在浅水池与深水井之间游动。打开后会播放约 114 秒的循环运镜。按移动或转向键、点击画面，即可从当前视角接管镜头。

场景在 Shadertoy 中使用三个反馈缓冲区，实时生成瓷砖材质、体积云和八音盒配乐。所需输入均由 Shadertoy 提供。仓库另附[可编辑的 MIDI 乐谱](music/README.md)。

## 导入 Shadertoy

1. 打开 [Shadertoy 新建页](https://www.shadertoy.com/new)，添加 **Common**、**Buffer A**、**Buffer B** 和 **Buffer C**。如需配乐，再添加 **Sound**。
2. 将各文件的完整内容粘贴到对应页签，按下表配置输入。
3. 编译后重置播放时间。若要听到配乐，开启扬声器后再重置一次。

| 页签     | 源码                           | iChannel0 | iChannel1 | iChannel2 | iChannel3 |
| -------- | ------------------------------ | --------- | --------- | --------- | --------- |
| Common   | [common.glsl](common.glsl)     |           |           |           |           |
| Buffer A | [buffer-a.glsl](buffer-a.glsl) | Buffer A  | Keyboard  | Buffer C  | Buffer B  |
| Buffer B | [buffer-b.glsl](buffer-b.glsl) | Buffer A  | Buffer B  |           |           |
| Buffer C | [buffer-c.glsl](buffer-c.glsl) | Buffer A  | Buffer B  | Buffer C  |           |
| Image    | [image.glsl](image.glsl)       | Buffer C  | Buffer B  |           |           |
| Sound    | [sound.glsl](sound.glsl)       |           |           |           |           |

Buffer 输入设为 **Linear / Clamp**，Keyboard 设为 **Nearest / Clamp**。关闭 **VFlip**，空白输入留空。更新时一起替换全部页签并重置播放。若从旧的四缓冲版本升级，请移除 Buffer D。

## 控制

| 操作       | 输入                                                       |
| ---------- | ---------------------------------------------------------- |
| 移动       | `WASD` 或方向键                                            |
| 转向       | 按住鼠标左键拖动，或使用 `IJKL`                            |
| 加速       | `Shift`                                                    |
| 下蹲或下潜 | 按住 `Q`、`C` 或 `Ctrl`                                    |
| 跳跃或上浮 | 在地面按住 `Space` 或 `E` 蓄力，松开跳跃。游泳时按住上浮。 |
| 重置运镜   | `R`                                                        |

面向池沿移动可攀上平台。如果切走窗口后按键卡住，点击预览区域，按 `R`，再松开并重新按下受影响的按键。

## 效果图

| 水下马赛克通道                                                   | 彩窗                                                                    |
| ---------------------------------------------------------------- | ----------------------------------------------------------------------- |
| ![从水下看到蓝色马赛克墙和水面焦散](docs/images/underwater.webp) | ![彩窗透出的日光落在浅水池和池边瓷砖上](docs/images/stained-glass.webp) |

[入口走廊](docs/images/corridor.webp) · [水池表面](docs/images/pool.webp)

## 兼容性

需要 WebGL 2 和可渲染的 `RGBA32F`（`EXT_color_buffer_float`）。若浏览器没有 `OES_texture_float_linear`，将所有 Buffer 输入设为 **Nearest / Clamp**，由着色器插值。缓冲纹理的尺寸和格式由 Shadertoy 决定。

三个双缓冲目标在 **1080p 约占 190 MiB**，在 **4K 约占 759 MiB**，另有浏览器开销。显存较少的设备可先以 640×360 运行。视口太小时会只显示程序化天空，放大后会恢复体素场景。

本版本已在 Windows 上验证实体 Intel Iris Xe 和 NVIDIA RTX 4070 Laptop。覆盖 Intel 的 D3D11、OpenGL、Vulkan，以及 NVIDIA 的 D3D11、Vulkan。D3D11 冷编译可能更慢。测试条件和计时见[渲染说明](docs/rendering.md#validation)。

## 贡献与许可证

本地验证与报错信息见[贡献指南](CONTRIBUTING.md)，安全问题请通过[私密渠道](SECURITY.md)反馈。

本独立项目的原创内容使用 [GNU 通用公共许可证第 3 版](LICENSE)，标识符为 `GPL-3.0-only`。FastAtmosphere 和 GT7 色调映射保留各自的 MIT 许可声明。署名和来源见[第三方声明](THIRD_PARTY_NOTICES.md)。
