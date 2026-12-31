<p align="center">
  <img src="Assets/Usage-2.1.png" width="112" height="112" alt="Codex Usage 应用图标">
</p>

<h1 align="center">Codex 用量</h1>

<p align="center">
  <a href="README.md">English</a> · <strong>简体中文</strong>
</p>

<p align="center">
  在 Mac 上查看 Codex 每天用了多少 Token、哪些模型用得最多，以及用量集中在哪些项目。
</p>

<p align="center">
  <strong>macOS 26+</strong> · SwiftUI + AppKit · 本地统计 · 简体中文与英文
</p>

<p align="center">
  <a href="#安装">安装</a> · <a href="#用量回顾">用量回顾</a> · <a href="#数据与隐私">数据与隐私</a> · <a href="Docs/Development.md">开发与测试</a>
</p>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="Docs/Images/dashboard-dark.webp">
  <img src="Docs/Images/dashboard-light.webp" width="100%" alt="Codex 用量看板，显示近 30 天的用量概览、每日趋势、模型分布与项目排行">
</picture>

<p align="center"><sub>本文所有截图均使用模拟数据。</sub></p>

## 安装

需要 **macOS 26 或更高版本**。在 [GitHub Releases](https://github.com/PilotMiku/CodexUsage/releases) 下载文件名以 `macOS-universal.zip` 结尾的压缩包，解压后将应用拖入「应用程序」。同一个安装包支持 Apple 芯片和 Intel Mac，无需浏览器、Node.js 或 API 密钥。

**签名说明**　发布包使用临时签名，未经 Developer ID 签名和 Apple 公证。若 macOS 阻止打开，可按下方步骤从源码构建。

### 切换语言

默认跟随系统。在「显示 → 语言 → English」切换为英文，在「View → Language → 简体中文」切回中文。切换立即生效，保留当前筛选条件，下次打开仍使用你选的语言。界面、回顾、总结卡和 CSV 表头会一起切换，项目路径和模型名保留原文。

### 从源码安装

需安装包含 Swift 编译器和 macOS 26 或更新 SDK 的 Xcode 工具链。

```sh
git clone https://github.com/PilotMiku/CodexUsage.git
cd CodexUsage
bash build.sh install
open "$HOME/Applications/Codex 用量.app"
```

脚本按当前 Mac 的架构编译并在本机签名。安装后可从访达或 Spotlight 打开「Codex 用量」。如果安装目录已有同名应用，脚本会保留现有版本。只想试用或检查更新时，在项目目录运行以下命令。

```sh
bash build.sh
open ".build/Codex 用量.app"
```

## 找出哪一天、哪个项目用了最多 Token

1. **选时间范围。** 默认显示近 30 个自然日。点击或拖动顶部的日期选项，或按 `⌘D` 自选起止日期。
2. **定位用量高峰。** 在「每日趋势」里切换折线或柱状图。悬停查看输入、输出、推理和缓存明细，点击某天即可查看当天的模型和项目。趋势图会保留前后日期，便于对比。
3. **继续筛选。** 点击模型或项目可叠加条件，用标签上的 × 移除单项。会话菜单可以排除自动审查，或单独查看主会话、子代理和自动审查。
4. **排序和导出。** 点击排行表头排序，按 `⌘E` 导出 CSV。项目搜索框只影响表格显示，若要只导出某个项目，请先点击该项目所在行。

窗口打开时每 30 秒检查一次日志，切回应用时也会刷新。按 `⌘R` 可立即刷新。关闭窗口后应用退出，下次启动会补读新增记录。

## 用量回顾

点击「用量回顾」或按 `⌘Y`，翻阅五页总结，查看总量、活跃节奏、常用模型、主要项目和使用风格。选择年份可看全年记录，选择「当前筛选」可以单独回顾一个项目或一段时间。

<p align="center">
  <img src="Docs/Images/recap.webp" width="49%" alt="活跃日点阵和最长连续活跃天数">
  <img src="Docs/Images/verdict.webp" width="49%" alt="根据连续活跃记录生成的年度称号和评语">
</p>

称号和评语由本机规则根据连续活跃天数、用量分布等统计生成。最后一页可以保存 **1200 × 1560 像素的 PNG 总结卡**，只展示日期、评语和汇总数字，省略项目名称、路径和模型名。

## 数据与隐私

应用在本机读取 Codex 的 JSONL 日志，无需联网。它只反映这台 Mac 上能找到的记录，不能据此推算订阅剩余额度或实际账单。

| 数据 | 位置与用途 |
| --- | --- |
| 会话日志 | 默认只读 `~/.codex/sessions/` 和 `~/.codex/archived_sessions/`。如果启动环境设置了 `CODEX_HOME`，则从该目录下的对应子目录读取。 |
| 本地缓存 | `~/Library/Caches/local.codex.usage/index-v1.json` 保存文件信息、读取位置、项目路径、模型与用量汇总，不保存对话正文。退出应用后移除该文件可重新索引。 |
| CSV 导出 | 按日期、项目、模型和会话类型分组。**CSV 含项目目录，分享前请检查。** |

### 怎样理解统计数字

- **Token 总量**等于输入加输出。缓存输入已包含在输入中，推理用量已包含在输出中。
- **缓存命中率**等于缓存输入除以全部输入。日均用量会计入所选范围内没有使用记录的日期。
- **会话数**在每个统计范围内按会话去重。跨天或切换模型的会话可能出现在多个分组中，各组会话数之和可能大于总会话数。
- **日期与归属**按系统本地时区划分，模型取对应轮次的记录，项目按会话起始工作目录归类。
- **日志去重**按累计计数的增量统计。相同会话在活跃目录和归档目录中只计一次。分支有可用的本次用量时，会扣除首条记录中继承的历史用量。

## 外观与快捷键

在「显示 → 玻璃外观」切换通透、标准和磨砂。界面跟随系统浅色与深色模式，并响应「减少动态效果」「减弱透明度」和「增强对比度」。概览卡片只在指针附近显示柔光，移出后立即消失。

| 快捷键 | 功能 |
| --- | --- |
| `⌘R` | 立即刷新 |
| `⌘D` | 自定义日期 |
| `⌘E` | 导出 CSV |
| `⌘Y` | 打开用量回顾 |
| `⌘/` | 查看统计说明 |
| `←` / `→` | 趋势图获得焦点时选择日期，或在回顾中翻页 |
| `Return` / `Esc` | 在趋势图中应用或清除日期筛选 |

窗口和菜单使用 AppKit，图表由 SwiftUI 绘制。日期切换动效参考了 [Liquid Glass UI](https://liquidglass.onemorethink.dev/docs/ai)，使用系统玻璃和原生动画实现。

[查看项目结构、构建说明和测试方法 →](Docs/Development.md)
