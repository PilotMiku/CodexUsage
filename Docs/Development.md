# 开发与测试

[中文首页](../README.zh-CN.md) · [English README](../README.md)

以下命令在仓库根目录运行。请使用 macOS 26 或更新版本，并安装包含 macOS 26 SDK 的 Xcode 或命令行工具。

## 源码结构

- `Sources/Usage.swift` 负责读取日志、去重和增量缓存。
- `Sources/Localization.swift` 管理语言选择、界面文案和数字格式。`Resources/en.lproj` 与 `Resources/zh-Hans.lproj` 提供系统显示的应用名称。
- `Sources/Analytics.swift` 汇总筛选后的数据并生成 CSV。`Sources/Store.swift` 管理后台刷新、筛选和保存对话框。
- `Sources/App.swift` 管理窗口和菜单。`Sources/Dashboard.swift` 和 `Sources/Appearance.swift` 提供界面、日期选择和玻璃外观。`Sources/Charts.swift` 和 `Sources/Ranking.swift` 绘制图表、排行榜。
- `Sources/Motion.swift` 负责分段选择器和按压动效。
- `Sources/Recap.swift` 计算回顾统计与评语。`Sources/RecapView.swift` 和 `Sources/RecapArt.swift` 绘制五页内容和总结卡。
- `Sources/Icon.swift` 仅在构建时从 `Assets/Usage-2.1.png` 生成各分辨率的图标。图标设计记录见 `Assets/Icon-prompt.md`。

## 语言选择

在「显示 → 语言」（View → Language）中选择「跟随系统」、简体中文或 English。默认按系统首选语言列表的顺序，使用最先匹配的中文或英文。若均未匹配，则使用英文。应用会记住选择，切换后立即更新看板、菜单和后续导出的 CSV 与 PNG。项目路径和模型名称保留原文。

开发时可用 `CODEX_USAGE_LANGUAGE=en`、`zh` 或 `system` 指定本次启动的语言。新文案使用 `L("中文", "English")`，英文数量使用 `L10n.count` 处理单复数。日期和数字按 `L10n.locale` 格式化。

## 本地测试

```sh
bash Tests/run.sh
```

脚本将测试程序编译到 `.build/tests/`。测试使用内存样本和临时目录，不读取本机 Codex 日志，也不打开窗口。脚本先检查语言选择、数字格式和日志索引，再分别以英文和中文运行数据分析、CSV 和回顾测试。最后两个 Store 进程并行等待一次真实的 30 秒自动刷新，检查新增记录和筛选状态。任何一项失败都会返回非零退出码。

## 原生界面检查

以下命令会打开原生测试窗口，核对本机日志的合计、筛选与 CSV，然后将测试窗口的截图存入 `.build`。**截图可能包含真实用量和本机项目名，提交前请检查。**正式版本不包含截图功能。

```sh
CODEX_USAGE_LANGUAGE=en CODEX_USAGE_SWITCH=1 bash build.sh check
CODEX_USAGE_LANGUAGE=zh CODEX_USAGE_APPEARANCE=dark bash build.sh check
CODEX_USAGE_APPEARANCE=dark CODEX_USAGE_GLASS=liquid bash build.sh check
CODEX_USAGE_COMPACT=1 CODEX_USAGE_GLASS=frosted bash build.sh check
CODEX_USAGE_SHEET=calendar bash build.sh check
CODEX_USAGE_HOVER=1 bash build.sh check
CODEX_USAGE_LANGUAGE=en CODEX_USAGE_SHEET=recap CODEX_USAGE_PAGE=4 CODEX_USAGE_CARD=1 bash build.sh check
CODEX_USAGE_SHEET=recap CODEX_USAGE_FILTERED=1 CODEX_USAGE_SCOPE=selected bash build.sh check
```

`CODEX_USAGE_SWITCH=1` 会操作语言菜单，核对切换前后的筛选条件、汇总数字和窗口尺寸。`CODEX_USAGE_PAGE` 可取 0 至 4。`CODEX_USAGE_CARD=1` 会额外生成当年的 PNG 总结卡。窗口截图文件名只区分外观和玻璃样式，比较不同语言时请先重命名同名文件。

## 构建与安装

运行 `bash build.sh` 会生成 `.build/Codex 用量.app`。脚本按本机架构编译，并使用 `codesign` 做本机临时签名和签名检查。这个流程不包含 Developer ID 签名或 Apple 公证。

`bash build.sh install` 适合首次安装。更新时先运行 `git pull --ff-only` 和 `bash build.sh`，验证新版后退出旧应用，在访达中将构建产物复制到个人的「应用程序」文件夹。保留原有日志和缓存即可。

## 发布打包

确认 `Info.plist` 中的版本号后，运行以下命令。

```sh
bash build.sh release
cd .build/release/assets
shasum -a 256 -c SHA256SUMS.txt
```

打包脚本分别编译 arm64 和 x86_64，再用 `lipo` 合并为 `.build/release/Codex Usage.app`。同一个应用包含中英文。脚本检查架构和临时签名、验证 ZIP 完整性，并在 `.build/release/assets/` 生成 `CodexUsage-<版本号>-macOS-universal.zip` 和 `SHA256SUMS.txt`。最后一条命令可单独复核压缩包的校验值。此步骤仅生成本地文件，不会发布到 GitHub。

## 统计细节

回顾会使用打开时的快照。最长连续活跃或峰值并列时取最早一段。年度点阵按从左到右、从上到下的顺序排列，亮度表示用量。日期范围超过 384 天时，点阵会合并相邻日期。

`Tests/Dump.swift` 是本地诊断工具。默认输出中包含项目路径和模型等信息，请勿直接发布输出或将它加入版本控制。
