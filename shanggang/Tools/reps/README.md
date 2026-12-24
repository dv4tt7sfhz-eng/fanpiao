# 重新教「手表数次数」的模型
1. 下载微软的数据（见上一层 README 里的网址），把 singleonly 那个文件转成 single.pkl。
2. `python3 prep.py` 拼回整场训练；`python3 net2.py 0 5000 g0.pt` 用一半人教、另一半人测；`python3 net2.py 2 6000 g_all.pt` 用全部人教。
3. `python3 export2.py g_all.pt gall.bin` 写成手表读的格式，放到 `Watch/reps.bin`。
4. `main.swift` + `Shared/Reps.swift` 编在一起，可以一格一格喂数据，像真戴着一样测。
2026-12-24 的结果（47 个没见过的人，376 组，头尾自己认）：全对 66%，差 1 次以内 89%，差 2 次以内 94%，没有漏掉的组。
