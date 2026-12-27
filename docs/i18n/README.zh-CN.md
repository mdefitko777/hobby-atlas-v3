<div align="center">

# Hobby Atlas

[한국어](../../README.md) · **简体中文** · [English](README.en.md)

把高达模型 · 战斗陀螺 X · 宝可梦 · Fate · 魔法少女小圆 · 装甲核心 · 乐高的官方商品、发售日和新消息集中到一处，<br>
并用喜欢 · 已购 · 图鉴记录收藏的安卓应用

<img src="../screenshots/hero.png" alt="首页 · 商品详情 · 图鉴 · 桌面小组件" width="860">

</div>

> 本文译自韩文 README，以韩文版为准。

## 目录

- [概述](#概述)
- [主要功能](#主要功能)
- [安装](#安装)
- [开发环境](#开发环境)
- [发布](#发布)
- [项目结构](#项目结构)
- [架构](#架构)
- [数据来源与权利](#数据来源与权利)
- [安全与隐私](#安全与隐私)

## 概述

当前版本是 **Hobby Atlas 1.3.0**。1.3.0 大幅调整了界面：底栏改为 首页 · 种类 · 📷 · 图鉴 · 收藏，搜索合并成顶栏的 🔍（按当前页面的范围搜索），日历放进首页，My Page 成为收藏的第一个标签，首页新增「预订截止」时间轴，所有商品格子下加了「价格 · 发售月」。旧版的功能全部保留。

Hobby Atlas 是一个个人安卓应用。它把分散在各官方网站的模玩商品信息集中到一个应用里，并把收藏记录保存在设备和账号中。

- 商品数据由 [Gunpula](https://github.com/mdefitko777/Gunpula) 仓库每天从官方网站收集，以 JSON 发布到 GitHub Pages。应用只下载用户选择的频道。
- 收藏记录保存在设备上，登录后通过 Supabase 账号与其他设备同步。
- `main` 分支即发布版。推送后 GitHub Actions 会以新 APK 或 Shorebird 补丁的方式更新已安装的应用。

## 主要功能

| 画面 | 功能 |
|---|---|
| 首页 | 所选频道的预告横幅（官方消息优先，非官方消息标「비공식」）、新品、即将发售。可在图片上直接喜欢 · 标记已购 |
| 搜索 | 按名称或描述查找。无关键词时按全部 · 种类 · 世代浏览，或按机体分组 |
| 相机 | 用照片 · 条形码 · 相册 · 分享的图片查找商品。使用设备上的图像模型，无需联网 |
| 日历 | 按日期查看发售日和预告（官方 · 非官方） |
| 收藏 | 喜欢 · 预约 · 已购 · 图鉴，月度支出 |
| 商品详情 | 官方图片、日本定价、韩国行情、官方页面、我的记录（价格 · 日期 · 存放位置 · 备注）、分享卡片 |
| Mezastar | 对战推荐、相机、排名、对战记录、统计、QR 钱包 |
| 战斗陀螺 X | 组合 · 保存 · 卡组、对战记录、统计、陀螺相机 |
| 宝可梦地图 | 关都地区 3D 地图。点地点，会在地图上显示那里出现的宝可梦；点宝可梦，会播放叫声并飞到它身边 |
| 桌面小组件 | Mezastar · 战斗陀螺 X · 相机，可自由调整大小并选择显示的功能 |
| 通知 | 所选频道的新品 · 再版 · 发售日变更，以及自定义条件（频道 · 作品 · 种类） |
| 好友 | 用 `@ID` 加好友，互相查看收藏和照片墙 |
| 宽屏 | 折叠屏展开时为双栏画面，可选择标签栏位置 |

## 安装

1. 从 [`v1.3.0`](https://github.com/mdefitko777/hobby-atlas-v3/releases/tag/v1.3.0) 下载并安装 Hobby Atlas 1.3.0 的 APK（arm64 安卓设备）。最新构建在 [`apk-latest`](https://github.com/mdefitko777/hobby-atlas-v3/releases/tag/apk-latest)。
2. 之后的更新由应用提示并在应用内下载。只改动 Dart 代码的更新会在下次启动时自动生效。

## 开发环境

需要：Flutter 3.47（Dart 3）、Android SDK、JDK 17 或更高。

```bash
flutter pub get
dart analyze lib test tool
flutter test
```

- 测试不会连接真实服务器，假后端在 `test/support/fake_backend.dart`。
- 路径含韩文时 `flutter analyze` · `flutter test` 可能卡住，请改用 `dart analyze`，并在英文路径的 worktree 中运行测试。
- 网页预览（`flutter run -d chrome`）中官方图片会被 CORS 拦截，真机上正常显示。
- Supabase 表与行级权限规则在 `docs/supabase-v3-*.sql`，执行顺序见 [AGENTS.md](../../AGENTS.md)。

## 发布

推送到 `main` 后，[`.github/workflows/android-apk.yml`](../../.github/workflows/android-apk.yml) 根据改动的文件决定发布方式（由 `tool/release_plan.dart` 判断）。

| 改动 | 发布方式 |
|---|---|
| 只有 Dart 代码（`lib/`） | **Shorebird 补丁**，后台下载，下次启动时生效 |
| 原生代码 · 插件 · 资源 · `pubspec` | 签名的**新 APK**，上传到 `apk-latest` |
| 只有文档 · 测试 | 不发布 |

- 提交标题含 `[minor]` 时不显示更新提示。
- 有风险的改动先推到其他分支，用 `gh workflow run android-apk.yml --ref <分支>` 只做试构建，不会发布任何东西。
- 签名密钥和 Shorebird 令牌只保存在 GitHub Actions secrets 中。

## 项目结构

```
lib/
├── data/            下载 · 缓存 · 解析 · 存储
├── logic/           纯 Dart 规则（搜索 · 筛选 · 等级 · 陀螺组合 …）
├── sync/            账号 · 同步 · 好友 · 照片共享（Supabase）
├── notifications/   通知规则
├── background/      后台检查
├── widgets/         公用组件
└── screens/         画面（a_ 首页 … w_ 首次启动）
test/                测试
tool/                截图 · 设计指南 · 应用图标 · 数据表生成脚本
docs/                设计指南 · Supabase SQL · 截图 · 用语表
```

## 架构

```
官方网站 ──(每天, GitHub Actions)──▶ Gunpula ──(GitHub Pages JSON)──▶ 应用
                                                                     │
                                       设备存储 ◀──── 收藏记录 ──────┤
                                                                     │
                            Supabase（登录后同步 · 好友） ◀──────────┘
```

- **图片搜索**：在设备上运行 SigLIP2 模型（LiteRT），照片不会上传。
- **宝可梦地图**：地图文件在单独的仓库中制作并存放在 Supabase Storage。应用只下载改动的文件，由设备上的本地服务器提供给 WebView。

## 数据来源与权利

- 商品图片 · 名称 · 价格归各厂商官方网站所有，应用只按地址显示。
- 宝可梦名称 · 图鉴数据 · 图片 · 叫声来自 [PokeAPI](https://pokeapi.co)。宝可梦相关权利归 Nintendo · Creatures · GAME FREAK · The Pokémon Company 所有。
- 本应用是与上述公司无关的非官方个人项目，不出售、不盈利。

## 安全与隐私

- 密钥 · 密码 · 签名密钥不放在仓库中。
- `config/supabase.json` 中的值是设计上要放进应用的公开 anon key，数据由服务器的行级权限规则（RLS）保护。
- 截图中不包含真实用户的姓名 · 照片 · 记录。
