# 随手+

<img src="Resources/logo-1024.png" width="112" alt="随手+ logo">

本地 Mac 收藏工具：快速保存最近看到的**文案、图片、网址**。全部数据只存在本机，没有任何网络请求。

Logo（简约版）：暖米色圆角底 + 斜放的珊瑚色便签卡（两条白色文字条）+ 一道墨色巢弧——把内容收进巢里。同一图形用于 App 图标与悬浮按钮（`Resources/LogoMark.png` 透明底），App 内的强调色（选中 tab、选中行、排序按钮、开关、按钮、链接）统一为珊瑚色，顶栏用暖米色底，与悬浮按钮主题一致。

## 功能

- 收藏列表：顶部横向分类 tab（全部 / 文案 / 图片 / 网址，带数量）；左列列表 + 右侧详情，可拖动分隔线
- 速记：搜索框下方「＋ 速记一条想法」横向按钮，展开小编辑器直接记临时想法（Enter 保存、Shift+Enter 换行、Esc 取消，⌘↩ 也可保存），保存为文案收藏，来源记为「速记」
- 搜索：正文、网址、来源页面标题、来源 App；搜索框右侧有排序按钮，点击切换「按日期分组」——同一自然日归为一组，组头显示日期（`今天/昨天 · yyyy/MM/dd 周X`）与条数，组与组之间、组内均按保存时间由近到远；开关状态本地持久化
- 预览：文案全文（可选中复制）、图片原图、网址卡片（标题 + 链接，一键打开）
- 文案可继续编辑：详情页点「编辑」直接改内容（带排版的条目保留富文本编辑，纯文本条目保持纯文本），输入停顿 0.8 秒自动保存，点「完成」或切换条目立即保存；保存时间与来源不变
- 网址也可编辑：详情页点「编辑」可改标题 / 备注与链接（校验有效性、自动补 `https://`、同一链接去重防冲突，失败时提示并保留原值）；保存时间与来源不变；顶部「打开 / 复制」保留，编辑过程中也能打开 / 复制输入框里的当前链接
- 图片可写文案 / 备注：详情页点「编辑」，编辑表单与网址类型一致放在顶部（标题 + 「文案 / 备注」输入框 + 保存修改/取消/Finder/复制按钮），图片仍显示在下方；可留空，Enter / ⌘↩ 保存、Shift+Enter 换行、Esc 取消；保存后文案显示在图片下方并作为列表标题与搜索内容；原图文件、尺寸、保存时间与来源不变
- 删除与锁定：列表行内垃圾桶按钮、条目右键、Delete 键、详情页按钮；图片文件一并删除；详情页删除按钮旁有锁按钮，锁定后列表行显示锁图标且删除按钮置灰，任何删除入口都会提示「文档被锁，请先解锁」，解锁后恢复（不影响查看与编辑）
- 文案保留排版：⌥S / ⌥V / 服务抓取时，若剪贴板带 HTML 或 RTF 则一并保存富文本快照；详情页可切换「排版 / 纯文本」预览（纯文本仍用于搜索与「复制文案」）
- 每条记录保存时间（`yyyy/MM/dd HH:mm`）、来源 App、来源页面标题与链接
- 图片原图存本地文件；网址记录标题与链接（同一 URL 再次收藏只更新标题/来源/时间）
- 快捷键可自定义：设置页「快捷键」区点一下当前按键后直接按新组合（需含 ⌘ / ⌥ / ⌃ 之一，Esc 取消），可恢复默认；修改即时生效并持久化，冲突或被系统/其他 App 占用时自动回滚并提示；菜单栏、工具栏、提示文案会跟随显示新键位
- 全局悬浮收藏按钮：圆形徽章（暖米色底 + 与 App 图标同款 Logo 图形），`NSPanel` 置顶于所有 App 之上（含全屏 App），接收拖拽即收藏；**任意入口保存成功**（拖到按钮、⌥S、⌥V、服务、拖到主窗口）都会在按钮上播放动效：徽章下压回弹 + 珊瑚色涟漪扩散 + 右下角 ✓ 角标，其中拖入还会先有一张小珊瑚卡片从上方落入巢中；可按住拖动位置（位置持久化），点击打开主窗口，**双击直接呼出速记编辑器**（右键菜单也有「速记一条想法」）；可在 **主窗口右上角齿轮 / ⌘, / 菜单栏图标 ▸ 设置…** 打开的设置页首节「全局悬浮按钮」一键关闭（也可在菜单栏菜单或按钮右键里隐藏）

## 保存入口

| 入口 | 操作 | 能存什么 | 依赖 |
|---|---|---|---|
| **系统服务（右键）** | 浏览器里选中文字 / 图片后：右键 ▸ 服务 ▸ 收藏到 随手+ | 文本（显示为「收藏到 随手+」）、图片、链接 | macOS 的「服务」子菜单由浏览器提供；Safari 有，Chrome 不提供「服务」子菜单 |
| **⌥S 抓取选中内容**（可在设置里改） | 任意 App 选中内容后按下；没有选中时保存当前页网址 | 文本、当前页网址 | 辅助功能权限（读 AX；读不到时模拟 ⌘C 并恢复剪贴板） |
| **⌥V 保存剪贴板**（可在设置里改） | 复制后按下 | 文本 / 链接 / 图片自动识别；也支持 Finder 里复制的图片或文本文件 | 无 |
| **拖拽** | 图片、链接、文字拖进主窗口 | 全部 | 无 |
| **全局悬浮按钮** | 屏幕上的圆形悬浮按钮（默认显示，可拖动位置并记住）：把图片 / 链接 / 文字拖上去即收藏；点击打开主窗口，右键可隐藏 | 图片、链接、文字、文件 | 无 |
| **菜单栏图标** | 打开主窗口、保存剪贴板、抓取选中内容、悬浮按钮开关、权限状态、设置 | — | 无 |

> macOS 不允许第三方 App 往其他 App 的右键菜单一级注入菜单项。真正随浏览器右键出现的是「服务」子菜单（Safari 可用）；Chrome 里用 ⌥S 替代，效果等同于右键保存当前选中内容。
>
> 默认的 ⌥S、⌥V 都是不带 ⌘ 的组合键，会全局截获 Option+S / Option+V（美式键盘下原本输入 `ß`、`√` 等字符）；可在设置页「快捷键」里改成带 ⌘ / ⌃ 的组合，或点「恢复默认」。

## 首次使用

1. 运行 `open dist/随手+.app`（首次启动后系统会登记本 App 的服务入口）。
2. 按 ⌥S 前需授权辅助功能：主窗口顶部横幅点「去授权」→ 系统设置 → 隐私与安全性 → 辅助功能 → 打开 随手+。
   未授权时 ⌥S 不可用，但 ⌥V、Safari 服务菜单、拖拽都正常。
3. Safari：选中文字右键 ▸ 服务 ▸ 收藏到 随手+。若菜单里暂时没有，先打开一次 随手+；仍没有则在 系统设置 → 键盘 → 键盘快捷键 → 服务 里确认已勾选。

## 构建

环境：macOS 14+，Xcode（Swift 5.10+）。无第三方依赖。

```bash
./Scripts/build_app.sh          # 生成 dist/随手+.app（ad-hoc 签名）
open dist/随手+.app
swift test --disable-sandbox    # 运行 ClipNestCore 单元测试
```

重新生成图标（可选）：

```bash
swift Scripts/make_icon.swift /tmp/AppIcon.iconset Resources/logo-1024.png Resources/LogoMark.png
iconutil -c icns /tmp/AppIcon.iconset -o Resources/AppIcon.icns
```

> 本机 SwiftPM 的 manifest 编译沙箱不可用，因此构建与测试都带 `--disable-sandbox`。
> 签名：`build_app.sh` 自动选用本机 Apple Development 证书（可用 `SIGN_IDENTITY` 指定其它身份）。证书签名的 designated requirement 按「Bundle ID + 证书」记忆，重建二进制后辅助功能授权不失效；找不到证书时回退 ad-hoc，此时每次重建都要在系统设置里把「随手+」的辅助功能开关关一下再打开。

## 数据位置

```
~/Library/Application Support/ClipNest/      # 内部沿用旧目录名，已有收藏不迁移
├── clipnest.sqlite     # 条目元数据（WAL 模式）
└── images/             # 图片原文件（PNG/JPEG/GIF/HEIC 原样保存，其它格式转 PNG）
```

数据表 `items`：`id, type(text|image|url), content, url, image_file, image_width, image_height,
source_app, source_url, source_title, created_at, content_html`（`content_html` 为富文本快照，旧库启动时自动补列）。搜索为参数化 `LIKE`（已转义 `% _ \`）。

## 项目结构

> 工程目录、Swift 模块与可执行文件名仍为 `ClipNest`（内部标识），App 名称与界面展示为「随手+」。

```
ClipNest/
├── Package.swift
├── Resources/Info.plist               # NSServices 声明
├── Resources/AppIcon.icns
├── Resources/logo-1024.png            # Logo 预览图（简约版）
├── Resources/LogoMark.png             # 透明底 Logo 图形（打包进 App，供悬浮按钮使用）
├── Scripts/build_app.sh               # 构建 + 组装 .app + lsregister + ad-hoc 签名
├── Scripts/make_icon.swift
├── Sources/
│   ├── ClipNestCore/                  # 库（模型 / 存储 / 抓取）
│   │   ├── Models/Item.swift
│   │   ├── Models/ItemGrouping.swift  # 按自然日分组 + 组内时间二级排序
│   │   ├── Storage/Database.swift     # libsqlite3 薄封装：单连接 + 串行队列 + WAL
│   │   ├── Storage/ItemRepository.swift  # ItemStore：增删查、筛选、搜索、URL 去重
│   │   ├── Storage/ImageStore.swift   # 原图落盘、格式归一、尺寸、缩略图缓存
│   │   ├── Capture/
│   │   │   ├── PasteboardReader.swift # 剪贴板内容识别（文本带 HTML/RTF 富文本）
│   │   │   ├── AXContext.swift        # AX 读选中文本 / 网页地址与标题
│   │   │   ├── SelectionReader.swift  # 模拟 ⌘C 拿完整内容（含 HTML）并恢复剪贴板
│   │   │   └── PageContext.swift      # 来源 App / 页面信息
│   │   └── RichText/RichTextRenderer.swift # HTML/RTF → 富文本（本地解析，不加载远程资源）
│   └── ClipNest/                      # 可执行 App（SwiftUI）
│       ├── App/ClipNestApp.swift      # Window + MenuBarExtra + Settings 场景
│       ├── App/AppDelegate.swift      # servicesProvider 注册、全局热键注册
│       ├── App/AppState.swift         # @Observable 全局状态与所有保存/删除流程
│       ├── App/FloatingButtonController.swift # 全局悬浮收藏按钮（NSPanel 置顶 + 拖拽 + 可拖动）
│       ├── HotKey/HotKeyManager.swift # Carbon 全局热键 ⌥S / ⌥V
│       ├── Services/ServicesProvider.swift # 三个 @objc 服务方法
│       └── Views/                     # ContentView / Brand 色板 / 顶部 FilterTabBar / QuickNoteComposer 速记 / 列表（含行内删除）/ 详情（含 RichTextEditor 编辑）/ RichTextPreview / 设置 / 菜单栏 / 拖拽
└── Tests/ClipNestCoreTests/ItemStoreTests.swift
```

## 已知限制

- 富文本只保存所选内容的 HTML 片段（标题、加粗、斜体、列表、链接、代码块等），不是整页视觉快照；拖拽进来的文字只有纯文本；更早保存的条目没有富文本快照，只有纯文本。
- ⌥S 会模拟一次 ⌘C 再恢复剪贴板（0.35 秒内完成），这样才能拿到带排版的 HTML；不改变剪贴板内容。
- 右键「服务」菜单由各浏览器自行决定：Safari 提供；Chrome / Edge 不提供。Chrome 用 ⌥S 替代（选中文字后按下即可）。
- 服务入口只带得过来文本 / 图片 / 链接本身，来源页面 URL 尽力通过 AX 获取（需要辅助功能权限），拿不到时只记录来源 App。
- ⌥S 在没有辅助功能权限时只提示授权，不会读取其他 App 的选中内容。
- 改变存储目录、FTS5 全文搜索未实现，可在 `ItemStore` 上扩展。
