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
  <a href="https://github.com/HK-SHAO/PoolroomShadertoy/actions/workflows/validate.yml"><img src="https://github.com/HK-SHAO/PoolroomShadertoy/actions/workflows/validate.yml/badge.svg" alt="Validate shaders"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0--only-blue" alt="许可证：GPL-3.0-only"></a>
</p>

<p align="center">
  <strong><a href="https://www.shadertoy.com/view/7fjcW3">在 Shadertoy 体验 ↗</a></strong>
  · <a href="#导入-shadertoy">从源码导入</a>
  · <a href="https://shao.fun/voxpool">体素池核原版 ↗</a>
  · <a href="README.md">English</a>
</p>

[![阳光斜照白瓷柱廊和浅蓝色水池](docs/images/poolrooms-webgpu.webp)](https://shao.fun/voxpool)

<p align="center"><sub>体素池核 WebGPU 原版中的泳池地图</sub></p>

本项目把[体素池核（VOXPOOL）](https://shao.fun/voxpool)的泳池地图移植到了 Shadertoy。三个反馈缓冲区先把场景体素化，再实时渲染程序化瓷砖、体积云和水面光路。配乐由 Sound 页签实时合成，用八音盒音色演奏萨蒂的《第一号吉诺佩蒂》。场景准备好后，加载环淡出并开始约 57 秒的循环运镜。此时可移动、转向或点击画面接管镜头。

## 导入 Shadertoy

[打开已发布的作品](https://www.shadertoy.com/view/7fjcW3)，直接进入泳池场景。

1. 打开 [Shadertoy 新建页](https://www.shadertoy.com/new)，添加 **Common**、**Buffer A**、**Buffer B** 和 **Buffer C** 页签。
2. 把各个源文件的完整内容粘贴到对应页签，并按下表设置输入。
3. 编译后重置播放时间。要听到配乐，须先开启扬声器，再重置一次。

| 页签     | 源码                           | iChannel0 | iChannel1 | iChannel2 | iChannel3 |
| -------- | ------------------------------ | --------- | --------- | --------- | --------- |
| Common   | [common.glsl](common.glsl)     |           |           |           |           |
| Buffer A | [buffer-a.glsl](buffer-a.glsl) | Buffer A  | Keyboard  | Buffer C  | Buffer B  |
| Buffer B | [buffer-b.glsl](buffer-b.glsl) | Buffer A  | Buffer B  |           |           |
| Buffer C | [buffer-c.glsl](buffer-c.glsl) | Buffer A  | Buffer B  | Buffer C  |           |
| Image    | [image.glsl](image.glsl)       | Buffer C  | Buffer B  |           |           |
| Sound    | [sound.glsl](sound.glsl)       |           |           |           |           |

所有输入都要关闭 **VFlip**。采样方式除 Keyboard 用 **Nearest / Clamp** 外，其余 Buffer 输入一律用 **Linear / Clamp**。更新已有的着色器时，要一次替换全部页签并重置播放，否则新旧版本的页签混在一起，缓冲区的数据布局可能对不上，画面就会出错。

## 控制

| 操作       | 输入                                                   |
| ---------- | ------------------------------------------------------ |
| 移动       | `WASD` 或方向键                                        |
| 转向       | 按住鼠标左键拖动，或使用 `IJKL`                        |
| 加速       | `Shift`                                                |
| 下蹲或下潜 | 按住 `Q`、`C` 或 `Ctrl`                                |
| 跳跃或上浮 | 按住 `Space` 或 `E` 蓄力，松开即起跳；在水中按住会上浮 |
| 重置运镜   | `R`                                                    |

朝池沿走过去就能爬上岸。如果切换标签页回来后某个键像是卡住了，可以点一下预览区域，按 `R`，再重新按一次那个键。

| 水下马赛克通道                                                   | 彩窗                                                                    |
| ---------------------------------------------------------------- | ----------------------------------------------------------------------- |
| ![从水下看到蓝色马赛克墙和水面焦散](docs/images/underwater.webp) | ![彩窗透出的日光落在浅水池和池边瓷砖上](docs/images/stained-glass.webp) |

## 运行要求

运行这个着色器需要 WebGL 2，并且浏览器要支持渲染到 `RGBA32F` 目标（`EXT_color_buffer_float`）。如果浏览器不支持 `OES_texture_float_linear`，把所有 Buffer 输入都设为 **Nearest / Clamp** 也能运行，因为着色器这时会自己做插值。

三个双缓冲目标在 1080p 下约占 190 MiB 显存，在 4K 下约占 759 MiB。显存较少的设备可以先用 640×360 的视口运行。视口小到放不下体素图集时，画面里只会显示天空，放大视口后场景就会恢复。

Windows 上的 Chrome 和 Edge 默认通过 ANGLE D3D11 运行 WebGL，在核显上首次编译可能要将近一分钟。通道结构、测试硬件和帧时间见[渲染说明](docs/rendering.md)。

## 体素池核原版

[体素池核](https://shao.fun/voxpool)基于 WebGPU，共有九张地图可以游览。玩家也可以在原版里用体素材质建造，再把自己的世界导出成图片卡片分享。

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

## 参与贡献

欢迎提交问题报告和拉取请求，本地验证着色器的方法见[贡献指南](CONTRIBUTING.md)。想改配乐的话，可以编辑 [MIDI 乐谱](music/README.md)后重新生成 Sound 页签的数据表。

## 许可证

着色器和文档采用 [GPL-3.0-only](LICENSE) 许可证。其中 FastAtmosphere 和 GT7 色调映射沿用 MIT 许可，体素池核的地图封面和海报沿用 CC BY-SA 4.0，完整署名见[第三方声明](THIRD_PARTY_NOTICES.md)。
