# 3D 人、43 个动作、教程是怎么做的

1. 下载 human-muscle-rig（Robin Neubauer，CC BY 4.0；肌肉来自 BodyParts3D，© DBCLS，CC BY 4.0）的男性 1.1.1 版，解压后让 `rel` 指到它。
2. 编两个小工具：
   `gcc -O3 -march=native -ffast-math -shared -fPIC fk.c -o libfk.so -lm`
   `gcc -O3 -march=native -ffast-math -fopenmp -shared -fPIC ras.c -o libras.so -lm`
3. `python3 bake.py` 出 `fig.bin`；`python3 lesson.py all` 出 `lessons.json`；`python3 thumbs.py` 出小图。
4. 把 `fig.bin`、`lessons.json` 放进 `Resources/`。

- `rig.py` 骨架和求姿势，`props.py` 器械，`mv.py` 动作框架，`m1.py` 到 `m5.py` 是 43 个动作，`words.py` 是教程的字，`lesson.py` 自动找镜头，`view.py` 和 `ras.c` 在电脑上画出来检查，`chk.py` 查脚有没有踩进地里、动作顺不顺。
