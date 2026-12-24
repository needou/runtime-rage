# Steel Rift

基于 Godot 4.8 的 2.5D 坦克 MOBA。玩法来自经典 90 坦克大战，操作改成英雄选择、右键移动、QWER 技能、基地攻防和小地图。

仓库：<https://github.com/needou/runtime-rage>

## 截图

![选择坦克：烈焰炮](docs/screenshots/select-cannon.jpg)

![战斗界面](docs/screenshots/battle-hud.jpg)

## 运行

1. 安装 [Godot 4.8](https://godotengine.org/) 和 Go。
2. 启动后台：进入 `server/`，运行 `start_server.bat`，或执行 `go run ./cmd/server`。
3. 用 Godot 打开 `game/project.godot`。
4. 运行主场景 `scn/Main.tscn`。单机可直接开战；联网需要先启动后台。

建议使用 Forward+ / Vulkan。窗口默认 1280×720。

## 操作

| 操作 | 按键 |
| --- | --- |
| 选择坦克 | 角色选择界面点击对应卡片 |
| 移动 | 鼠标右键点击地面 |
| 选择目标 | 鼠标右键点击坦克或基地，目标脚下会出现选中圈 |
| 攻击 | 鼠标左键点击敌人，或朝地面开火；右键点敌人也会攻击 |
| 技能 | `Q` `W` `E` `R` |
| 平移视角 | 鼠标移到屏幕边缘 |
| 缩放视角 | 滚轮 |
| 跳转视角 | 左键点击右下角小地图 |
| 回到玩家 | `空格` |

回到己方基地附近会快速回复生命和能量。摧毁对方基地获胜。

## 英雄

| 英雄 | 定位 | 特点 |
| --- | --- | --- |
| 守护者 | 防御型 | 高生命、高护甲，移速慢 |
| 疾风者 | 速度型 | 移速和攻速高，身板薄 |
| 烈焰炮 | 火力型 | 射程远、伤害高，护甲薄 |
| 守护之光 | 辅助型 | 能量多，带治疗和控制 |

每个英雄有 4 个技能，消耗能量并有冷却。

## 战场

- 地图 64×64 格，蓝方基地在左下，红方基地在右上。
- 砖墙可被炮弹打碎，钢墙不可破坏。
- 水域阻挡坦克，树林提供遮挡。
- 双方基地周围有自动防御炮塔和围栏。每局两侧基地各自有概率出现高地，带坡度。
- 自己的坦克脚下有光环。右键可点选坦克或基地，目标脚下会出现选中圈。

## 目录

```text
game/                  游戏客户端（Godot）
game/project.godot     Godot 项目配置
game/scn/Main.tscn     主场景
game/scripts/          游戏逻辑
game/models/           坦克与场景模型
game/textures/         地面、砖墙、树木等贴图
docs/screenshots/      游戏截图
server/                联网后台（Go）
```

## 第三方素材

`game/textures/` 中的草地、泥土、砖、金属、冰、树皮和叶片贴图来自 [ambientCG](https://ambientcg.com/)，按 CC0 提供。这些素材仍遵循其原始授权，不因本仓库许可证而改变。

`game/audio/` 中的战斗音效来自 [Kenney](https://kenney.nl/) 的 Impact Sounds 与 Sci-fi Sounds，按 CC0 提供。界面点击音来自 Kenney [Interface Sounds](https://kenney.nl/assets/interface-sounds)，同样按 CC0 提供。

背景音乐同样为 CC0：选坦克 / 大厅使用 ElectronicFreaker 的 [SpacyLoop](https://opengameart.org/content/spacyloop)，战斗使用 gmason 的 [Tense Future Loop](https://opengameart.org/content/tense-future-loop)。

界面中文使用 SIL OFL 免费字体：正文为 Adobe [思源黑体](https://github.com/adobe-fonts/source-han-sans)，标题为 atelierAnchor [得意黑](https://github.com/atelier-anchor/smiley-sans)。

坦克模型由项目作者提供。

## 许可证

本项目原创代码与文档使用 **MITNC-1.0**（MIT + NO CLAUDE License）。

- 对普通使用者：接近 MIT，可以学习、修改、分发，也可以商用。
- 对 Anthropic, PBC 及其关联方：不授予任何权利。
- 这不是 OSI 定义下的开源许可证，因为排除了特定主体。
- GitHub 可能将其显示为自定义许可证 / Other。

完整条款见 [LICENSE](LICENSE)。SPDX 标识为 `LicenseRef-MITNC-1.0`。

第三方素材不受 MITNC 重新授权，仍按其原许可证使用。
