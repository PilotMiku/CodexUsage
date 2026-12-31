# 开发与测试

[返回项目首页](../README.md)

## 源码结构

- `Sources/Usage.swift` 负责读取日志、去重和增量缓存。
- `Sources/Analytics.swift` 汇总筛选后的数据并生成 CSV。`Sources/Store.swift` 管理后台刷新、筛选和保存对话框。
- `Sources/App.swift` 管理窗口和菜单。`Sources/Dashboard.swift` 和 `Sources/Appearance.swift` 提供界面、日期选择和玻璃外观。`Sources/Charts.swift` 和 `Sources/Ranking.swift` 绘制图表、排行榜。
- `Sources/Motion.swift` 负责分段选择器和按压动效。
- `Sources/Recap.swift` 计算回顾统计与评语。`Sources/RecapView.swift` 和 `Sources/RecapArt.swift` 绘制五页内容和总结卡。
- `Sources/Icon.swift` 仅在构建时从 `Assets/Usage-2.1.png` 生成各分辨率的图标。图标设计记录见 `Assets/Icon-prompt.md`。

## 本地测试

在仓库根目录使用 Bash 或 Zsh。以下测试只使用临时数据。最后一项等待实际的 30 秒自动刷新。

```sh
mkdir -p .build
swiftc -swift-version 5 Sources/Usage.swift Tests/Index.swift -o .build/index-test
.build/index-test
swiftc -swift-version 5 Sources/Usage.swift Sources/Analytics.swift Tests/AnalyticsTests.swift -o .build/analytics-test
.build/analytics-test
swiftc -swift-version 5 Sources/{Usage,Analytics,Recap}.swift Tests/RecapTests.swift -o .build/recap-test
.build/recap-test
swiftc -swift-version 5 -D CHECK Sources/{Usage,Analytics,Store}.swift Tests/StoreTests.swift -o .build/store-tests
.build/store-tests
```

## 原生界面检查

以下命令会打开原生测试窗口，核对本机日志的合计、筛选与 CSV，然后将测试窗口的截图存入 `.build`。**截图可能包含真实用量和本机项目名，提交前请检查。**正式版本不包含截图功能。

```sh
bash build.sh check
CODEX_USAGE_APPEARANCE=dark CODEX_USAGE_GLASS=liquid bash build.sh check
CODEX_USAGE_COMPACT=1 CODEX_USAGE_GLASS=frosted bash build.sh check
CODEX_USAGE_SHEET=calendar bash build.sh check
CODEX_USAGE_HOVER=1 bash build.sh check
CODEX_USAGE_SHEET=recap CODEX_USAGE_PAGE=4 bash build.sh check
CODEX_USAGE_SHEET=recap CODEX_USAGE_FILTERED=1 CODEX_USAGE_SCOPE=selected bash build.sh check
```

## 构建与安装

运行 `bash build.sh` 会生成 `.build/Codex 用量.app`。脚本按本机架构编译，并使用 `codesign` 做本机临时签名和签名检查。这个流程不包含 Developer ID 签名或 Apple 公证。

`bash build.sh install` 适合首次安装。更新时先运行 `git pull --ff-only` 和 `bash build.sh`，验证新版后退出旧应用，在访达中将构建产物复制到个人的「应用程序」文件夹。保留原有日志和缓存即可。

## 统计细节

回顾会使用打开时的快照。最长连续活跃或峰值并列时取最早一段。年度点阵按从左到右、从上到下的顺序排列，亮度表示用量。日期范围超过 384 天时，点阵会合并相邻日期。

`Tests/Dump.swift` 是本地诊断工具。默认输出中包含项目路径和模型等信息，请勿直接发布输出或将它加入版本控制。
