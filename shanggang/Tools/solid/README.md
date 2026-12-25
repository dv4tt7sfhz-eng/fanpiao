# 照片怎么变成立体的

App 里 `Resources/Solid/*.s3d` 都是这里做出来的，全在自己电脑上算，不联网，不花钱。

1. `mattes.py`：把人和手里的东西从照片里抠出来。
2. `solid.py`：一层一层剥。最前面是伸出来的手，然后是人，然后是架子，最后是墙和地。拿走一层就把后面补好，每层都有自己的远近。
   - 架子、横杆按平面算远近，不会弯。
   - 头发和身体的边往里让一点，转的时候不会甩出去。
3. `face.py`：露脸的照片，用脸上的点算出真人的头型。脸最多转 12 度。`sr.py` 给脸补细节。
4. `pack.py`：打成一个小文件（`S3D1`）。`all.py` 是每张图的特别交代。
5. `film.py`：会动的八张背景，把视频里每一格的动作或远近也放进去。`srvid.py` 把视频里的脸变清楚。
6. `exact.py`：动作小图、身体图这些自己画的 3D 图，远近直接从模型里拿，是准的。
7. `wpack.py`：手表用的小一号。

手机上怎么画看 `Sources/UI/Solid.swift`，手表看 `Watch/Relief.swift`。杠铃片、月亮、纸和尺子是真的模型，看 `Sources/UI/Things.swift`。

## 用到的模型（只在做图的时候用，不放进 App）

| 模型 | 做什么 | 许可 |
|---|---|---|
| Depth Anything V2 Small | 看照片里每个地方有多远 | Apache-2.0 |
| BiRefNet lite、IS-Net | 抠人 | MIT、Apache-2.0 |
| LaMa | 补后面被挡住的地方 | Apache-2.0 |
| MediaPipe Face Landmarker | 找脸上的点 | Apache-2.0 |
| Real-ESRGAN | 给脸补细节 | BSD-3-Clause |
