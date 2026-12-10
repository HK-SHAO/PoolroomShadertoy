<p align="center">
  <a href="https://shao.fun/voxpool">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="docs/images/voxpool-dark.svg">
      <img src="docs/images/voxpool.svg" width="180" alt="体素池核 VOXPOOL">
    </picture>
  </a>
</p>

<h1 align="center">Poolrooms for Shadertoy</h1>

<p align="center">穿过日照柱廊和彩窗，下水游一圈。</p>

<p align="center">
  <strong><a href="https://shao.fun/voxpool">打开体素池核 WebGPU 原版 ↗</a></strong>
  · <a href="#导入-shadertoy">导入 Shadertoy</a>
  · <a href="README.md">English</a>
</p>

[![阳光斜照白瓷柱廊和浅蓝色水池](docs/images/poolrooms-webgpu.webp)](https://shao.fun/voxpool)

<p align="center"><sub>泳池 · VOXPOOL 原版 WebGPU 4K 离线渲染</sub></p>

## VOXPOOL 的九张地图

在[体素池核原版](https://shao.fun/voxpool)探索九张地图，用体素材质建造，再把自己的世界导出成一张地图卡。

<table>
  <tr>
    <td align="center" width="33%"><a href="https://shao.fun/voxpool/#map-pool"><img src="docs/images/maps/pool.webp" width="100%" alt="阳光斜照白瓷柱廊和浅蓝色水池"></a><br>泳池</td>
    <td align="center" width="33%"><a href="https://shao.fun/voxpool/#map-tide"><img src="docs/images/maps/tide.webp" width="100%" alt="阶梯状白瓷拱顶下的长池"></a><br>潮汐浴殿</td>
    <td align="center" width="33%"><a href="https://shao.fun/voxpool/#map-oculus"><img src="docs/images/maps/oculus.webp" width="100%" alt="浅蓝色水池上方的一圈天窗"></a><br>天光水院</td>
  </tr>
  <tr>
    <td align="center" width="33%"><a href="https://shao.fun/voxpool/#map-ember"><img src="docs/images/maps/ember.webp" width="100%" alt="赤陶墙和白色楼梯围着十字形水池"></a><br>赤陶庭院</td>
    <td align="center" width="33%"><a href="https://shao.fun/voxpool/#map-aeropolis"><img src="docs/images/maps/aeropolis.webp" width="100%" alt="云中的白色拱门和蓝色水道"></a><br>天空水城</td>
    <td align="center" width="33%"><a href="https://shao.fun/voxpool/#map-reverie"><img src="docs/images/maps/reverie.webp" width="100%" alt="品红和青色玻璃把柱廊和水池染成彩色"></a><br>梦境回廊</td>
  </tr>
  <tr>
    <td align="center" width="33%"><a href="https://shao.fun/voxpool/#map-prism"><img src="docs/images/maps/prism.webp" width="100%" alt="浅水中有玻璃、镜面台座和小岛"></a><br>棱镜水庭</td>
    <td align="center" width="33%"><a href="https://shao.fun/voxpool/#map-backrooms"><img src="docs/images/maps/backrooms.webp" width="100%" alt="一排顶灯下的黄色墙纸走廊"></a><br>后室</td>
    <td align="center" width="33%"><a href="https://shao.fun/voxpool/#map-cornell"><img src="docs/images/maps/cornell.webp" width="100%" alt="红绿墙围着把水面亮纹投向后墙的方池"></a><br>康奈尔盒</td>
  </tr>
</table>

## 导入 Shadertoy

Shadertoy 移植版打开后会播放约 114 秒的循环运镜。按移动或转向键、点击画面，即可接管镜头。三个反馈缓冲区实时生成瓷砖、体积云和水面光路，八音盒由 GPU 合成。详见[渲染说明](docs/rendering.md)和[可编辑的 MIDI 乐谱](music/README.md)。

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

## Shadertoy 实拍

| 水下马赛克通道                                                   | 彩窗                                                                    |
| ---------------------------------------------------------------- | ----------------------------------------------------------------------- |
| ![从水下看到蓝色马赛克墙和水面焦散](docs/images/underwater.webp) | ![彩窗透出的日光落在浅水池和池边瓷砖上](docs/images/stained-glass.webp) |

[入口走廊](docs/images/corridor.webp) · [水池表面](docs/images/pool.webp)

## 兼容性

需要 WebGL 2 和可渲染的 `RGBA32F`（`EXT_color_buffer_float`）。若浏览器没有 `OES_texture_float_linear`，将所有 Buffer 输入设为 **Nearest / Clamp**，由着色器插值。缓冲纹理的尺寸和格式由 Shadertoy 决定。

三个双缓冲目标在 **1080p 约占 190 MiB**，在 **4K 约占 759 MiB**，另有浏览器开销。显存较少的设备可先以 640×360 运行。视口太小时会只显示程序化天空，放大后会恢复体素场景。

本版本已在 Windows 上验证实体 Intel Iris Xe 和 NVIDIA RTX 4070 Laptop。覆盖 Intel 的 D3D11、OpenGL、Vulkan，以及 NVIDIA 的 D3D11、Vulkan。D3D11 冷编译可能更慢。测试条件和计时见[渲染说明](docs/rendering.md#validation)。

## 体素池核海报

<p align="center">
  <a href="https://shao.fun/voxpool/#poster-title"><img src="docs/images/voxpool-poster.webp" width="340" alt="体素池核海报，天窗照入斜阳，水面将亮纹反射到右侧瓷砖墙"></a>
</p>

<p align="center"><sub>海报的场景由 WebGPU 原版以 4096 × 6144 渲染，保留天窗下的水面倒影和墙上焦散。</sub></p>

## 贡献与许可证

本地验证与报错信息见[贡献指南](CONTRIBUTING.md)，安全问题请通过[私密渠道](SECURITY.md)反馈。

本独立项目的着色器与文档使用 [GNU 通用公共许可证第 3 版](LICENSE)，标识符为 `GPL-3.0-only`。FastAtmosphere 和 GT7 色调映射保留各自的 MIT 许可声明。海报、默认封面和着色器的素材署名见[第三方声明](THIRD_PARTY_NOTICES.md)。
