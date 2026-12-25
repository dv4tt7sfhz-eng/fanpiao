# 教程片子（2.0）

每个动作一条，六段连着放：两个要踩稳、抓稳的地方 → 动作准备 → 往下 → 回来 → 找发力 → 完整做一次。

- `films.py`：55 条片子的字，和每段要指哪里
- `film.py`：排镜头、灯、线和字放在哪里（会自己挑看得见的角度）；`FV_` 是手动改过的角度
- `shoe.py` 鞋和袜子，`soft.py` 把肌肉抹平，`view.py`、`ras.c` 在电脑上画
- `sheets.py <动作>` 出一张小图看；`mp4.py <动作> <名字> <文件>` 出视频（前面加 `OMP_NUM_THREADS=1`，不然会卡住）
- `fexport.py` 写 `Resources/films.json`、`Resources/film.bin`；`fpatch.py <动作>` 只换几条；`ref.py` 更新 `Tests/film-check.json`

人、动作、器材在 `Tools/fig3`，这里的脚本要和它放在一起跑。画面、字、镜头都是自己做的。
