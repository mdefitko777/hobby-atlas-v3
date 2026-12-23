<div align="center">

# Hobby Atlas

[한국어](../../README.md) · **简体中文** · [English](README.en.md)

高达模型 · 战斗陀螺 X · 宝可梦周边——在一个 App 里看多个官方网站的新品，并记录买过的东西。<br>
GAI3008 期末提交版 · Zheng Bowen · 标签 `v2.0`

<img src="../final/hero.png" alt="首页 · 商品详情 · 桌面小组件 · 陀螺统计" width="860">

</div>

> 这是韩文 README 的翻译（略有精简）。以韩文版为准。

## main 和这个分支

**这个 App 现在有真实用户**，两台手机每天在用。推到 `main` 后，GitHub Actions 会打包新 APK，那两台手机的 App 会自己下载更新。

所以期末作业没有直接放进 `main`：课堂用的服务器设置和示例记录不能进到真实用户的手机里。期末作业在 `v3/final` 分支完成，用标签 `v2.0` 提交。

| | `main`（真实使用） | `v3/final`（期末提交 · `v2.0`） |
|---|---|---|
| 使用者 | 2 位真实用户，每天 | 教授 · 助教 · 发表 |
| App | `com.mdefitko.hobbyatlas`「Hobby Atlas」 | 演示版 `com.mdefitko.hobbyatlas.final`「HA 기말」，和正式版分开安装 |
| 服务器 | Supabase 账号同步 | **json-server** `/purchases`（期末必做），去掉了 Supabase 设置文件 |
| 状态管理 | App 自己的 ChangeNotifier | **Provider** 从最上层往下传 |
| 示例记录 | 无 | 第一次打开时放入：已购 6 个 · 卡匣对战 26 局 · 陀螺组合 4 个 · 阵容 1 个 · 对局 16 局 |
| 更新 | 推到 `main` 后两台手机自动更新 | 关掉自动更新，直接安装 APK |
| 期末专用画面 | 无 | 设置 › 开发者 › json-server · 服务器上的记录（4 种状态）· 暗黑模式示例 |
| 开发者一栏 | 管理员账号 + 连点版本号 7 次 | 连点版本号 7 次（无密码），演示版默认打开 |

**相同的部分：** 画面和功能都一样。`main` 新加的功能（桌面小组件、战斗陀螺 X 工具、标签栏位置等）都把提交搬到了这个分支。

## 1. App 介绍

- 在一个画面里看多个官方网站的新品 · 发售日 · 新消息。
- 拍盒子就能找出是哪个商品。
- 买过的商品连同购买价 · 购买日 · 存放位置 · 备注一起记录。
- 卡匣对战（Mezastar）和战斗陀螺 X 可以一局一局记录，看统计和下一局推荐。
- 点桌面小组件就能直接打开 App 里的工具。

期中 App（hobbyDB v2）只是展示 24 个机体和 24 个模型的画面原型。期末 App 每天从官方网站收集真实商品数据，并把我的记录读写到 json-server。

## 2. 问题和目的

- **谁：** 收集多个品牌兴趣商品的人。
- **不便 1：** 想确认新品和发售日，要一个个打开各品牌的官网，而且大多是日文。
- **不便 2：** 记不住已经买过什么，会重复购买，也不知道花了多少钱。
- **最低点：** 在店里拿着盒子，想不起来有没有买过的那一刻。
- **目的：** 在一个 App 里看多个官网的商品和新闻，并记录买过的东西和花的钱。
- **判断标准：** 真机上「找商品 → 写记录 → 在收藏和服务器上确认」能走完；2 分钟内完成；错误的值（文字 · 负数 · 过大的金额）不会被保存。

## 3. 使用的技术

| 技术 | 位置 | 作用 |
|---|---|---|
| Future · async/await | `lib/data/catalog.dart` · `lib/data/purchase_repository.dart` | 等待网络时画面不卡 |
| Form · 输入检查 | `lib/screens/d_my_record.dart` · `lib/logic/form_rules.dart` | 购买价只能是 0–1,000 万韩元的数字，服务器地址检查格式 |
| FutureBuilder 4 种状态 | `lib/screens/k_server_records.dart` | 加载 · 错误 + 重试 · 空 · 数据 |
| Provider | `lib/main.dart` · `lib/marks.dart` · `lib/sync/purchase_server_sync.dart` | 在详情里改了，首页 · 收藏 · 月度支出一起变 |
| json-server | `server/db.json` · `lib/data/purchase_repository.dart` | `GET · POST · PATCH · DELETE /purchases` |
| 动画 + 减少动画 | `lib/widgets/routes.dart` · `lib/theme.dart` | 详情从右边滑入；手机开了「移除动画」就直接切换 |
| 暗黑模式示例 | `lib/widgets/dark_pattern_demo.dart` | 预先勾选——坏例子和诚实例子并排 |
| 画面引导 · 首次选频道 | `lib/widgets/coach.dart` · `docs/coach-text.md` · `lib/screens/w_first_run_screen.dart` | 第一次打开先选频道。第一次进入画面时用圆圈和箭头讲几个按钮，点 ? 可以翻看全部 |
| 平台通道 · 桌面小组件 | `HomeWidgets.kt` · `lib/home_widgets.dart` | 3 个小组件，选择显示的功能 |
| AI | `lib/ml/visual_search.dart`（手机内的图像模型）· 开发用 Claude Code | 提交里的 `AI:` 行 |

## 4. 设计和实现

- 画面只负责显示和输入；`UserStore` 是我的记录的唯一来源（SSOT）。
- 记录先存在手机里；json-server 开着时，`PurchaseServerSync` 和服务器同步，两边不同就以后改的为准（`updatedAt`）。
- 商品数据来自另一个仓库 [Gunpula](https://github.com/mdefitko777/Gunpula)：GitHub Actions 每天从官网收集，发布到 GitHub Pages。
- 跟踪一个值：详情 › 我的记录 › 购买价 → `form_rules.dart` 检查 → `UserStore.setRecord` → `PATCH /purchases/:id` → `server/db.json`。

## 5. 验证和思考

- **自动测试：** `flutter test` 1,243 个通过，`dart analyze` 0 个问题。
- **真机：** Samsung Galaxy Z Fold6（Android 16）。POST · PATCH 记录见 [docs/final/실기기.md](../final/실기기.md)。
- **用户评价：** [docs/final/리뷰.md](../final/리뷰.md)。
- **已知限制：** 拍照识别能认出机体，但分不出等级（HG · RG · MG），所以显示多个候选让用户选。json-server 跑在笔记本上，真机要用 USB 连。

## 6. 运行方法

```bash
npx json-server@0.17.4 --watch server/db.json --port 3000   # 服务器
flutter pub get && flutter run                                # App
flutter build apk --release --dart-define=CLASS_DEMO=true     # 期末演示版「HA 기말」
dart analyze lib test tool && flutter test                    # 检查
```

真机（USB）：`adb reverse tcp:3000 tcp:3000` 后，服务器地址填 `http://localhost:3000`。

## 7. 参考资料和 AI 使用记录

- Flutter · provider · http · json-server 0.17.4 · Material 3 · 尼尔森可用性 10 原则 · [期末指南](https://hongsw.github.io/gai3008-final-starter/guide/)
- 数据来源：各官方网站 → [Gunpula](https://github.com/mdefitko777/Gunpula)（本人制作的数据仓库）。
- 期末作业的提交最后一行写着 `AI: 工具 / 采纳 / 修改 / 放弃`。App 画面里没有 AI 生成的文字或图片。
