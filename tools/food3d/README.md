# 「吃了」动画的写实食物模型（6.30）

1. 绘境（gpt-image-2.5）生成 6 张照片贴图：蛋壳、馒头皮、烤鸡皮、西兰花、「饭票牛奶」纸盒正面（原图在共享文件夹 fanpiao-3d/raw/）。
2. `python3 maketex.py raw/ out/`：调色、做成无缝、算法线图；碗的青花蓝边是程序画的（需要先跑第 3 步生成 bowl_regions.txt）。
3. `blender -b -P build.py -- out build`：Blender 里建碗、馒头(rice)、鸡蛋、鸡腿、西兰花、牛奶盒（名字和旧 food3d 一样），导出 food.json。Ubuntu 的 Blender 没有 USD，所以：
4. `python3 writeusd.py out/food.json 旧food3d.usdc out/`（需要 `pip install usd-core`）：写成 food3d.usdz，饭票(ticket)从旧文件原样拷过来。
5. 贴图转 jpg 放到 `ios-native/Fanpiao/Models3D/FoodTex/`，App 里 `FoodTex.swift` 按材质名 f_xxx 挂上。
6. `render.py` 出预览图（Cycles）。
7. 圆桌的菜：dishtex.py（6 张菜照片 → Models3D/DishTex），App 里 DishTex.mound 生成一堆菜的形状；dishes.py 出预览。
