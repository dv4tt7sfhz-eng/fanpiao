# 上杠

运动 App（iPhone，SwiftUI）。数据只存在手机里。

- `Sources/Core`：动作库、算重量、恢复、排一周、存数据。不碰界面，可以单独测：
  `swiftc -swift-version 5 Sources/Core/*.swift Tests/main.swift -o /tmp/t && /tmp/t`
- `Sources/UI`：界面
- `Resources/Video`：`clip01.mp4` 到 `clip08.mp4`，放进去就会自动播放；没有就显示同一张照片
- 字体：思源黑体（改名「Shanggang Hei」的子集）、Barlow Condensed，都是 OFL 许可

## 手表数次数（1.8）
- `Shared/Reps.swift`：模型怎么算、怎么认开始和放下。`Watch/reps.bin`：教好的数，121 KB。
- 用来教和测的数据：Data Source: Microsoft Exercise Recognition from Wearable Sensors dataset (https://github.com/microsoft/Exercise-Recognition-from-Wearable-Sensors)，许可证 CDLA-Permissive-2.0（https://cdla.dev/permissive-2-0/）。`Tests/lateral.bin` 是里面的一小段。
- 数据是绑在小臂上的传感器记的，不是 Apple Watch。

## 手表认动作（1.10）
- `Shared/Know.swift`：模型怎么算、你自己的记录怎么比、什么时候换、什么时候问。`Watch/moves.bin`：教好的数，130 KB。怎么教的、测了多准，在 `Tools/know/README.md`。
- 数据和上面是同一份，加上我们自己的 3D 动作。你自己的记录只存在手表里（`know.json`），不传出去。
- `Sources/Core/Loose.swift`：随便练，不按课表，做什么记什么。

## 1.11
- `Sources/Core/Gyms.swift`：你那里有哪些杠铃片、哑铃，只推荐凑得出来的重量。
- `Sources/Core/More.swift`：和上次比、左右分开、减重量接着做、大约最多能举多重、力量水平、目标体重。
- `Sources/Core/Past.swift`：改以前的训练、补忘了记的、把今天的改动存进计划、轮着练。
- `Sources/UI/PastUI.swift`：上面这些的页面。
- 力量水平的数据：van den Hoek 等 2024，809,986 条力量举比赛成绩，CC BY 4.0，https://doi.org/10.1016/j.jsams.2024.07.005 。只用了 18 到 35 岁、男女分开的第 10 到 90 百分位。

## 2.6：固定器械、龙门架、找发力感
- `Sources/Core/Catalog2.swift`：新加的 48 个动作，排在哪里看 `after`。`Gear` 多了 `.cable`（龙门架）。辅助引体、辅助双杠是机器帮你托，重量越重越轻松，所以只记次数（`helped`）。
- `Resources/feel.json`：103 个动作的找发力感，每个 7 步；原文在 `Tools/fig3/feel/`。`Sources/Core/FeelGuide.swift` 读它，`Sources/UI/FeelUI.swift` 是页面。
- 新动作的 3D 在 `Tools/fig3/m7.py`（龙门架）、`m8.py`（器械），小图 `pics48.py`、白天小图 `Tools/day/day48.py`，片子 `Tools/film/newfilms.py`。
- 2.6.1：这 48 个动作的大图换成真人照片（绘境画的，和老动作同一个风格）。`Tools/solid/crop.py` 切图，`inst.py` 放进手机、手表、小组件，`whole.py` 做立体版（器械和龙门架不切层，绳子才不会断；老的 8 个器械动作也换成这个），`wpack.py` 的 `small` 做手表版。列表小图 f-、l- 还是 3D。
- 提交说明带 [p28] 只拍这几页、只点相关的几项。
