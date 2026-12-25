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
