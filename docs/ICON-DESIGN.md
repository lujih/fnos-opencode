# 应用图标设计（v1.0.11）

## 方案
深色（OpenCode 视觉）× 飞牛元素融合：
- **OpenCode 特征**：纵向窗口字标（白色边框 + 内部分层内容区，取官方 brand 图形的比例语言）；
- **飞牛特征**：圆角方形底、蓝色系、两侧牛角（窗口即“牛脸”）；
- 深海军蓝渐变底（接近 OpenCode 官方头像底色），白/灰高对比。

## 文件
| 文件 | 尺寸 | 说明 |
| --- | --- | --- |
| `apps/opencode-fnos/ICON.PNG` | 64×64 | 包图标（小尺寸单独渲染） |
| `apps/opencode-fnos/ICON_256.PNG` | 256×256 | 包图标（大尺寸） |
| `app/ui/images/icon_64.png` | 64×64 | 入口图标 |
| `app/ui/images/icon_256.png` | 256×256 | 入口图标 |

## 规范核对
- PNG / sRGB / RGBA（圆角外透明）；单文件 <1024KB；
- 圆角方形主体（半径约 22.5%），主体不贴边；64px 可辨认；
- 深浅背景下均有足够对比度（最终图标：仓库 `ICON.PNG` / `ICON_256.PNG`，512 源文件由设计流程保留）；
- 不使用 OpenCode/Anomaly 官方 logo 原图，不使用飞牛官方牛头原图；为风格化融合，应用描述继续保留非官方声明。

## 源文件
`../icons/final-I-64.png`、`../icons/final-I-256.png`、`../icons/final-I-512.png`（工作区父目录，不入包）。
