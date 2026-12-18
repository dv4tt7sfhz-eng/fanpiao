# 本我 · 科幻钛银改版 交接文档

> 两边（Claude Duet 这边 和 电脑上的「本我」对话）都在这里看进度、接着做。每做完一步就更新这个文件并推到 `benwo-scifi` 分支。
> 规则：用户确认效果图之前，不推送、不覆盖 `benwo` 分支；只推 `benwo-scifi`。

## 用户要的风格（原话）
「科幻风格苹果的高级设计感钛、银，然后里面像这个一样整个软件都要贴图，生图模型在浏览器里面」
补充（原话）：「图片我不只是要生成科幻的还要一些大自然的啊励志的图片然后图片额度随便用」
补充（原话）：「我要再加一些看真实的图片就是看起来像相机拍的」
补充（原话）：「因为你考代码实现的颜色始终没有扩散模型的质感好你现在能贴图的贴图去掉代码上色的味道不要怕生图额度不够（1分钱一张随便生」
补充（原话）：「然后生成一些3d的东西并且贴图在模型上然后渲染」
补充（原话）：「整体配色苹果一些然后去点ai味」
补充（原话）：「整体配色苹果你这个太单调了」
补充（原话）：「立体的模型都要会动」
补充（原话）：「我很不满意的是你的所以建模都是冷冰冰的ai味你完全可以贴图的时把所以有建模都写实搞的像3d电影般立体」

## 已定方案
- 深空黑底；主色从橙色换成钛银：按钮、数字、边框用拉丝金属般的银灰渐变
- 主按钮做成白银色胶囊；卡片是深色玻璃 + 很细的银色描边
- 只留一种很淡的冷色光点缀
- 每页顶部铺一张生图大图，向下渐暗，标题和按钮压在图上
- 「卡住了？」四个去处和成长页练习改成带图大卡片
- 统一风格生成 15~20 张图（暗调、电影感、钛金属、科幻），3:4 竖图 1K

## 进度
| 时间（北京） | 谁 | 做了什么 |
|---|---|---|
| 12-18 18:35 | Duet | 从 `benwo` 分支（2.6.0，commit 0140e41）开出 `benwo-scifi`；注意：GitHub 上最新是 2.6.0，电脑上的 2.6.1 和 12 张图没推上来 |
| 12-18 19:00 | Duet | 生成 19 张图放进 `benwo/assets/scifi/`；全 App 改成钛银深色；每页顶部大图；「卡住了？」和成长练习改成大图卡片；今天页加每日励志图；`flutter analyze` 无问题，原有 38 个测试全过；效果图在 `docs/scifi-preview/`，等用户确认 |
| 12-18 19:30 | Duet | 2.7.1「生图质感」：再生成 18 张（6 张相机感真实照片、钛金属/烟熏玻璃/深空/分享卡 4 张材质、空球+满球、发光专注环、3 张 3×4 图标/徽章拼图）；代码渐变全部换成贴图：主按钮和勾选框铺拉丝钛金属照片、深色卡片垫烟熏玻璃、页面背景换深空图、进度球=空球+满球按比例露出、专注环换钛银发光环、38 个图标徽章换成生成的立体图（`assets/scifi/icons/`，深浅色都用）、拿到的徽章不再代码调色、分享卡底图换成弯曲钛金属板；「卡住了？」和成长练习换成真实照片；每日一句加跑步、书桌两张。analyze 无问题、38 个测试全过；效果图 `docs/scifi-preview/v271_*.jpg`，等用户确认 |
| 12-18 19:50 | Duet | 2.8「真 3D」：用 Ubuntu 官方源装的 Blender 4.0.2（后台 Python 脚本，Cycles CPU）建模渲染 15 张透明底 3D 图：今天页进度球 0~10 档（玻璃球 + 钛环 + 按比例升高的发光液态银）、叠石（贴生成的玄武岩石头纹理）、摊开的书（钛金属封面贴拉丝钛照片）、两个对话气泡（钛 + 玻璃）、液态银波浪丝带；反光全部来自生成的摄影棚全景图。放在 `benwo/assets/render/`，`Hero3D` 先查 `renderFor()` 再走旧逻辑。效果图 `docs/scifi-preview/v28_*.jpg`，等用户确认 |
| 12-18 21:40 | Duet | 2.9「苹果配色、去 AI 味」：深色改成苹果系统色（纯黑底、卡片 #1C1C1E、分割线 #38383A、次要字 #98989F），去掉卡片烟熏玻璃纹理、深空背景、按钮和圆点的蓝色发光、文字发光；38 个图标和环/球贴图去掉大部分颜色；6 张页面大图（今天、计划、守护、成长、报告、我的）换成 Blender 渲染的「苹果官网产品图」：黑底 + 黑色镜面地面 + 一个钛金属物体（球和底座、台阶、挂锁、石头和银色嫩芽、沙漏、钛板），不发光；其余生成图去掉蓝光；进度球液体和波浪从蓝光改成中性白银，3D 图重渲染。analyze 无问题、38 个测试全过；效果图 `docs/scifi-preview/v29_*.jpg`，等用户确认 |

| 12-18 23:40 | Duet | 2.9.1「苹果多色 + 会动 + 写实」：每页一个苹果强调色（今天橙、计划蓝、守护绿、成长薄荷、报告紫、我的粉），按钮和勾选框也用这一页的颜色，不再铺钛金属；所有 3D 模型用新脚本 `tools/blender/real.py` 按 3D 电影风格重做成写实场景（木桌、陶瓷、玻璃、植物、烛火、暖光、景深），而且全部会动（20 张循环动图 webp）；删掉 14 张没用到的旧图，素材总共只多约 1.2MB。analyze 无问题、38 个测试全过、15 页截图过；效果图 `docs/scifi-preview/v291_00|01.jpg`，录屏 `v291_pages.mp4`（4 个页面）、`v291_models.mp4`（16 个模型合集），等用户确认 |
| 12-19 00:05 | Duet | 2.9.2「小图标、徽章、分享卡也写实」：用户说「不断迭代今晚不能停」。22 个图标 + 14 个徽章全部换成 3D 电影写实小物件（陶瓷、木头、黄铜、纸、苔藓、烛火），徽章统一成「橡木圆台 + 黄铜边 + 上面一个小物件」；分享卡底图换成夜里书桌（蜡烛、笔记本、热茶、窗外城市灯光），上半张预先压暗和柔化，数字清楚。analyze 无问题、38 个测试全过、15 页截图过；效果图 `docs/scifi-preview/v292_00.jpg`、图标合集 `v292_icons.jpg`，等用户确认 |
| 12-19 00:20 | Duet | 2.9.3 细节统一：专注页的空圆环里放进会动的写实烛台，时长写在圆环下面；烛火重新渲染（以前太亮成一团白，现在看得出黄心橙尖，蜡烛上半截发暖光）；倒数日空页加一个写实台历和一句提示；右下角「添加」按钮跟着每页的颜色（倒数日黄、习惯绿等），不再是灰色。analyze 无问题、38 个测试全过、15 页截图过；效果图 `docs/scifi-preview/v293_00.jpg` |
## 注意
- 签名文件（`benwo/android/key.properties` + 签名文件）不在仓库里。Duet 这边打不出能覆盖安装的正式包；正式包需要在用户电脑上用原签名打。
- 生图网站：绘境 huijing.monvqu.xyz（gpt-image-2.5，约 $0.01/张），不充值。

## 图片清单（`benwo/assets/scifi/*.webp`，810 宽，3:4，黑底、下方渐隐到黑）
| 文件 | 内容 | 用在哪 |
|---|---|---|
| today | 钛金属球，中心发光 | 今天页顶部 |
| plan | 悬空的钛金属台阶 | 计划页顶部 |
| guard | 六边形玻璃护罩 | 守护页顶部 |
| growth | 鹅卵石上长出的银色嫩芽 | 成长页顶部 |
| report | 带光环的沙漏 | 报告页顶部 |
| urge | 液态银浪 | 「卡住了？」冲动冲浪、冲动冲浪页 |
| blank | 叠起来的石头 | 「卡住了？」留白、留白页、成长练习 |
| read | 钛金属书 | 「卡住了？」读10分钟、阅读页、成长练习 |
| meet | 两颗球之间一根暖色光线 | 「卡住了？」找人聊天、见面页、成长练习 |
| night | 海上的钛金属新月 | 成长练习「见面模式」 |
| focus / brain / lock | 钛金属环 / 钛金属大脑 / 金库门 | 备用（Hero3D 映射里 focus、brain 已接上） |
| self | 黑色方碑 | 「我的」页顶部卡片 |
| n_hiker / n_snow / n_forest / n_ocean / n_milkyway | 云上登山者 / 雪山 / 雾中松林 / 月光海浪 / 峡谷银河 | 今天页「今日一句」，每天换一张 |

生图提示词（绘境 gpt-image-2.5，1K 3:4）：
- 科幻：Cinematic sci-fi concept art for a premium mobile app header. <主体>. Deep space black background, Apple-style minimalist premium industrial design, studio rim light, one faint cool blue accent glow, fine metallic grain, shallow depth of field, subject in the upper half, bottom third fades to pure black empty space. No text, no letters, no logos, no people. Vertical composition.
- 大自然：Cinematic motivational nature photograph for a premium mobile app header. <主体>. Moody desaturated color grade with titanium silver and deep blue-black tones, high contrast, Apple wallpaper quality, ultra detailed, subject in the upper half, bottom third fades into deep dark shadow. No text, no letters, no logos. Vertical composition.

## 代码改动要点
- `kit/tokens.dart`：`kRed` 现在是钛银 `0xFFD5DAE0`（名字没改，全 App 跟着变）；新增 `kOnAccent`（钛银底上的深色字）、`kGlow`（唯一的冰蓝冷光）、`kTitanGradient`（拉丝钛银渐变）；深色 `darkSet` 改成深空黑 + 半透明深色玻璃 + 银色描边
- `main.dart`：`themeMode: ThemeMode.dark`，不再跟随系统
- `kit/glass.dart`：`PrimaryButton` 改成白银渐变胶囊、深色字
- `kit/page.dart`：`TabPage` 新增 `cover` 参数（顶部大图 + 渐隐 + 标题压在图上）
- `kit/art.dart`（新）：`ImageCard` 大图卡片、`DailyQuote` 每日励志图
- `kit/depth.dart`：`scifiFor()` 把旧橙色 3D 图映射到新图；`Icon3D` 深色下统一用钛银玻璃片；`GlassOrb` 改银色
- 勾选框（today / plan / habits）改钛银渐变 + 深色对勾；成就徽章去橙变钛银；分享卡改深色
- 截图：`SHOTS=1 flutter test test/shots/shots_test.dart`（没有思源黑体时自动用文泉驿正黑；默认深色）

## 下一步
1. 等用户看效果图（`docs/scifi-preview/`）确认
2. 用户说可以后：合到 `benwo` 分支；版本号升到 2.7.0
3. 正式 APK 要在用户电脑上用原签名打（Duet 这边没有签名文件）

## 2.7.1 新增图片
| 文件 | 内容 | 用在哪 |
|---|---|---|
| p_stones / p_read / p_night / p_cafe | 真实照片：海边叠石、窗边书和咖啡、夜里窗外城市、雨夜咖啡馆两杯咖啡 | 「卡住了？」和成长练习大卡片 |
| p_run / p_desk | 真实照片：海边公路跑步、雨夜书桌台灯 | 今天页「每日一句」轮换 |
| tex_titan | 拉丝钛金属特写 | 主按钮、勾选框、计划时间线圆点（`kTitanImage`） |
| tex_glass | 深色烟熏磨砂玻璃 | 深色卡片底层（`kGlassImage`） |
| bg_space | 深空壁纸，顶部淡淡星云 | 深色页面背景（替代 bg_dark） |
| share_bg | 石墨底 + 一片弯曲钛金属 | 专注分享卡底图（压暗 55%） |
| orb_empty / orb_full | 空玻璃球 / 装满银光的玻璃球，带钛环 | 今天页进度球、冲动冲浪呼吸球（`GlassOrb`：满球从下往上按比例露出） |
| ring_glow / ring_dim | 钛银发光环 / 同一张去色压暗 | 专注计时环 |
| icons/*.webp | 3 张拼图切出的 24 个图标 + 14 个徽章（透明底，256px） | `Icon3D`、成就徽章 |

提示词风格：真实照片用「Real candid photograph, not CGI … full-frame camera, 35mm f/1.8, natural light, film grain, slightly desaturated cool silver grade, deep shadows, subject in upper half, bottom third dark」；材质用「Seamless full-frame macro photograph of …」；图标拼图用「sheet of 12 … grid of 3 columns and 4 rows … brushed titanium and polished silver, faint cool blue glow, pure black background」，切图脚本思路：每格按最亮通道去黑底 + 外部漫水填充保留内部暗部，裁边居中成方形。

## 2.8 真 3D 渲染（Blender）
- 工具：Blender 4.0.2（`apt install blender`，Ubuntu 24.04 官方源）。没有降噪器，所以用 160 采样 + 840px 渲染再缩到 640 去噪点。
- 脚本：`benwo/tools/blender/render.py`（建模+材质+灯光+渲染），`post.py`（按透明边裁成正方形、留 6% 边、缩 640、存 webp）。
  - 用法：`SAMPLES=160 RES=840 blender -b -P render.py -- orb|stones|book|bubbles|wave <输出目录>`；进度球可用 `LEVELS=0,5,10` 只渲几档。
  - 贴图默认读脚本旁边的 `textures/`（也可用环境变量 `TEX` 指定）。
- 贴图（生成的，放在 `benwo/tools/blender/textures/`）：
  - `tex_titan.jpg`：拉丝钛金属（2.7.1 那张），盒式投影贴在钛环、书封面、气泡上，同时当凹凸
  - `tex_stone.jpg`：深灰玄武岩石头纹理（提示词「Seamless tileable texture, flat top-down macro photograph of the surface of a smooth dark grey basalt river stone …」）
  - `env_studio.jpg`：摄影棚全景（黑墙 + 三块白色柔光箱 + 一块淡蓝轮廓光），当世界环境，只给反光用；穿过玻璃看到的是深色（Light Path → Is Glossy Ray 切换），所以玻璃球在深色 App 里不发白
- 材质：玻璃（全透射 IOR 1.45）、钛（金属 + 拉丝贴图）、液态银（镜面金属 + 冷蓝自发光，朝上的液面更亮）、石头（石头贴图 + 凹凸 + 清漆）、书页（波纹条纹）
- 输出 `benwo/assets/render/`：`orb_00`~`orb_10`、`stones`、`book`、`bubbles`、`wave`（640×640 透明 webp）
- 代码：`lib/ui/kit/depth.dart` 新增 `renderFor()`：`today_orb_XX→orb_XX`、`blank_stones→stones`、`read_book→book`、`meet_bubbles→bubbles`、`urge_wave→wave`


## 2.9 苹果配色、去 AI 味

- 颜色：`kit/tokens.dart` 深色 = 苹果系统深色（canvas #000000、glass #1C1C1E、hairline #38383A、ink2 #98989F、ink3 #48484A）；`kGlow` 改灰 #98989F，原来用它的发光阴影全删了。
- `kit/glass.dart`：卡片不再垫 `kGlassImage`；主按钮去掉发光和白色高光渐变，只留钛金属贴图和 0.5 像素描边。
- `kit/page.dart`：深色下不画深空背景（纯黑）；`cover` 支持 `'render/xxx'` 这种路径。
- 图片：`assets/scifi/today|plan|guard|growth|report|self.webp` 已换成 Blender 产品图（1200×1040）；blank/brain/focus/lock/meet/night/read/urge/share_bg/bg_space 去色；`assets/scifi/icons/*`、ring_*、orb_*、tex_titan 只留 12% 颜色。
- Blender：`tools/blender/render.py` 新增 `cover_today|plan|guard|growth|report|self`（`SAMPLES=192 blender -b -P render.py -- cover_today 输出目录`，出 1200×1040 黑底 png，再存 webp）；封面模式不用全景图反光（会在地面留一个亮圈），只用面光；液体自发光改中性白，钛的颜色和玻璃不再偏蓝，`textures/env_studio.jpg` 去色。


## 2.9.1 苹果多色 + 模型会动 + 3D 电影写实

- 配色（`kit/tokens.dart`）：新增 `Ac`（苹果系统强调色：红 #FF453A、橙 #FF9F0A、黄 #FFD60A、绿 #30D158、薄荷 #63E6E2、青 #64D2FF、蓝 #0A84FF、靛 #5E5CE6、紫 #BF5AF2、粉 #FF375F）和 `PageTint`。每页一个主色：今天=橙、计划=蓝、守护=绿、成长=薄荷、报告=紫、我的=粉；子页面用 `Tinted` 包起来继承颜色。`Icon3D` 变成苹果设置里那种彩色圆角方块（`kIconTint`），报告柱状图、成长五项性格条、今天的百分比都按功能上色。不加发光。
- 写实 3D（`tools/blender/real.py`，替代 2.8/2.9 的 `render.py` 用于新图；旧脚本留着）：
  - 真材质：生成的无缝贴图 `textures/tex_wood|tex_linen|tex_terracotta|tex_moss|tex_soil.jpg` + 室内全景 `env_room.jpg`（暖色窗光，强度 0.35，转 200°）。陶瓷（釉面 + 饱和度 ×1.35）、玻璃/液体（`shadow_clear`：阴影光线直接穿过，里面不发黑）、纸（横线 + 书口条纹）、烛火（渐变自发光）、金属。
  - 电影灯光：`cine_lights` 暖色主光 + 轮廓光 + 补光，相机浅景深（f/2.8~5.6），Filmic High Contrast，曝光 -0.35。
  - 场景（全部会动）：今天=橙色马克杯咖啡起涟漪；计划=蓝色亚麻笔记本翻页；守护=玻璃罩里的绿植叶子摆动；成长=薄荷色花盆里嫩芽长高；报告=胡桃木沙漏紫沙流下；我的=粉色花瓶尤加利枝摇；专注=红烛台烛火跳动；夜晚=月亮灯呼吸 + 蓝色窗光；大脑=靛蓝底座牛顿摆；进度球=玻璃罐里橙汁晃动（0/2/4/6/8/10 六档）；留白=苔藓上叠石；阅读=橙布面书翻页；找人聊天=托盘上两杯咖啡；冲动冲浪=青釉碗水波（透明底 + 桌面版 `art_wave` 给「卡住了？」卡片）。
  - 用法：`SAMPLES=64 FRAMES=14 blender -b -P real.py -- cover_today 输出目录`（`PREVIEW=1` 出一帧小图）。每个场景返回 `anim(t,k)`，`loop` 首尾相接、`pingpong` 来回。
  - 后期：`python3 tools/blender/anim_post.py scene 帧目录 out.webp [宽 高] [--loop]`（缩小 + 电影暗角）；透明底模型 `obj 帧目录 out.webp 360 [--loop]`。都出 110ms/帧的循环动图 webp，`Image.asset` 直接播放。
- 代码：`PrimaryButton` 默认填这一页的 `PageTint` 颜色（黄、薄荷这类亮色配黑字），今天/习惯/计划的勾选圆点也一样；`kTitanImage`、`kGlassImage` 和 `tex_titan`、`tex_glass` 删掉。`renderFor` 的 `meet_bubbles→meet`；进度球只留双数档；删掉没用到的 `render/bubbles`、`orb_01/03/05/07/09`、`scifi/ring_dim|ring_glow|blank|read|meet|lock`；「卡住了？」冲动冲浪卡片 `scifi/urge.webp` 换成桌面版水波碗（`art_wave`）；`shots_test.dart` 支持 `SHOTS_ANIM=N` 连拍 N 帧做录屏。

## 2.9.2 小图标、徽章、分享卡也写实

- 用户原话：「不断迭代今晚不能停」。
- 图标和徽章（`assets/scifi/icons/*.webp`，256px 透明底，名字不变，代码不用改）：在绘境生成 4 张黑底图集（原图在共享文件夹 `benwo/raw/sheet_real_icons1|2.png`、`sheet_real_badges.png`、`sheet_real_badges2.png`），用 `tools/cut_icons.py 输出目录` 自动切：按行/列投影找每个物件，从边缘泛洪找黑底，大块纯黑的镂空（耳机头梁、锁扣里面）也挖掉；只有烛火、月亮灯、灯泡这几张保留暖色光晕（半透明 + 提亮），其它不留，免得暗处发白；两个杯子那种「一格两件」会叠在一起放大。`badge_habit_7/21` 用第 4 张图集（和其它徽章同样的橡木圆台）。
- 图标仍放在 `Icon3D` 的彩色圆角方块上（像 iPhone 设置），写实物件在上面效果不错，没改。徽章没拿到时仍是灰色半透明。
- 分享卡：`assets/scifi/share_bg.webp` 换成写实夜里书桌（720 宽），上 55% 预先压暗到约一半并轻微模糊；`share_card.dart` 改成 `topCenter` 对齐、压暗从 55% 降到 35%。

## 2.9.3 细节统一

- 专注设置页（`lock_pages.dart`）：`FocusRing` 中间是 `ClipOval` 里的 `scifi('focus')` 动图，时长数字移到圆环下面；专注进行中的页面还是圆环 + 倒计时，没动。
- 烛火：`real.py` 的 `m_flame` 颜色渐变改成蓝底 → 橙 → 黄心 → 橙红尖，发光强度 9 → 6；`candle()` 的蜡用高度渐变自发光，模拟点着时上半截透光。重新渲染了 `art_focus` → `assets/scifi/focus.webp`。
- `Tinted` 里加了 `floatingActionButtonTheme`：「添加」按钮用这一页的颜色，亮色配黑字。
- 倒数日空页：`scifiIcon('icon_calendar')` 150px + 「还没有倒数日」+ 提示。

