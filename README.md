<div align="center">
  <img src="Resources/Pets/duo_D09.png" width="190" alt="花妖桌宠 Q 版双人立绘，执手对望">
  <h1>花妖桌宠 · Hua Yao Pet</h1>
  <p>把越剧《花妖》的花旦和小生请到桌面。点击人物看戏词、换一身 Q 版造型，也可以让她们陪你看 AI 任务进度。</p>
  <p>
    <a href="#下载与安装">下载与安装</a> ·
    <a href="#使用指南">使用指南</a> ·
    <a href="#ai-联动与用量">AI 联动与用量</a> ·
    <a href="#关于越剧花妖">剧目与主创</a>
  </p>
</div>

## 下载与安装

| 选择 | 显示位置 | 环境要求 | 下载 |
| --- | --- | --- | --- |
| **macOS 独立版 v1.3.9** | 系统桌面 | Apple 芯片，macOS 13 或更新 | [macOS ZIP][macos] |
| **Windows 独立版 v1.1.8** | 系统桌面 | Windows 10 22H2 或 Windows 11，x64 | [Windows ZIP][windows] |
| **DeepSeek Harness 插件 v1.2.5** | 窗口内 | 支持第三方插件的 DeepSeek Harness 0.2.2 系列桌面版，macOS 和 Windows 共用一包 | [下载 TGZ][harness] |

[GitHub 最新发布][latest-release] · [夸克网盘项目文件夹][quark] · [最新版 PDF 用户手册与图鉴][guide] · [macOS 演示视频][demo] · [SHA-256 校验文件][checksums]

### macOS

1. 解压 ZIP，把「花妖桌宠.app」拖到「应用程序」并打开。
2. 点击屏幕顶部菜单栏的戏曲面具图标，或右键桌宠，打开菜单。

安装包未做 Apple 公证。如果首次启动被拦截，确认文件来自本项目发布页，然后在「系统设置 → 隐私与安全性」中为该应用选择「仍要打开」。

升级时先从菜单退出旧桌宠，再解压并替换应用。如果新桌宠提示授权、系统「辅助功能」里的开关已经打开，用减号移除旧的「花妖桌宠」条目，再用加号添加刚安装的应用并打开开关。如果授权提示仍在，退出并重新打开当前版本。

### Windows

1. 完整解压 ZIP，进入 `HuaYaoPet-Windows-x64` 文件夹。
2. 双击 `HuaYaoPet.exe`，保留同目录的全部文件和 `Pets` 文件夹。安装包已包含运行库，未做数字签名。
3. 右键桌宠打开菜单。桌宠隐藏后，可从任务栏通知区域找到花妖图标并选择「显示桌宠」。

### DeepSeek Harness 插件

1. 下载 `.tgz` 并保留压缩包。在 DeepSeek Harness 侧栏选择「插件 → 添加插件」，粘贴文件的完整本地路径。
2. 确认预览中的包名为 `huayao-harness-pet`，安装后选择「立即启用」。收到重启提示时，重启 DeepSeek Harness。
3. 回到聊天页，在窗口右下角查看桌宠。停用或卸载也在「插件」页操作。[DeepSeek Harness 插件详细说明](HarnessPlugin/README.md)

### 校验下载文件

下载 [SHA256SUMS.txt][checksums]，用下面的命令计算文件的 SHA-256，并与清单中同名文件的值比较。示例请在下载目录运行，按所下载的文件替换文件名。

- macOS 终端运行 `shasum -a 256 huayao-desktop-macos-arm64.zip`。
- Windows PowerShell 运行 `Get-FileHash -Algorithm SHA256 .\huayao-desktop-windows-x64.zip`。

## 使用指南

<p align="center">
  <img src="docs/screenshots/macos-desktop.png" width="250" alt="macOS 独立版桌宠实机截图，Q 版双人执手对望">
</p>

- **换装与互动**。内置 21 款双人、13 款花旦、4 款小生 Q 版立绘。每种模式会记住上次选中的造型。点击人物可以看戏词。独立版点击时还会轻跳一下。花瓣和待机闲聊可分别关闭。
- **独立版桌面设置**。拖动人物移动位置，用菜单调大小、置顶、隐藏和唤回。可设置四边吸附距离，单人造型可在贴左时镜像。支持按事件设置音效、音量和气泡文案，可给气泡配图。
- **DeepSeek Harness 窗口内的花台**。在「陪伴」里奉茶、签到、查看成就、玩「辨花影」。可拖动桌宠并记住位置。设置中可隐藏桌宠、恢复到右下角，或导出与导入本地 JSON 存档。

v1.3.9 修复立绘切换，加入网页联动和豆包最近结果。安装指南与图鉴包含 38 款造型，H04「白衣·展袖舒身」沿用指定手型。[v1.3.9 发布说明][release]

## AI 联动与用量

| 版本 | 会话与任务 |
| --- | --- |
| **macOS 独立版** | 在「项目与任务」查看 DeepSeek Harness、Codex、WorkBuddy、TRAE、Google Antigravity、豆包客户端与网页，以及 DeepSeek、ChatGPT 和 Gemini 网页状态。 |
| **Windows 独立版** | 在「项目与任务」查看 DeepSeek Harness、Codex 和 WorkBuddy。TRAE、Google Antigravity 和豆包客户端也有联动入口。豆包、DeepSeek、ChatGPT 和 Gemini 的网页版在 Windows 上为预览功能。 |
| **DeepSeek Harness 插件** | 跟随当前会话，显示思考、工作、等待确认及完成等状态。请在会话界面处理审批。 |

- **状态换姿**。可让桌宠在工作、等待回答或需要授权等状态下临时换姿。独立版可查看最近任务结果，也可清空桌宠里的任务状态。
- **联动设置**。独立版读取本地 DeepSeek Harness、Codex、WorkBuddy 状态，可按平台关闭。TRAE 和 Antigravity 需要在「AI 联动」菜单配置 Hooks，也可从该菜单移除。移动 macOS 应用后，需要重新配置 Antigravity Hooks。[Google Antigravity Hooks 文档](https://antigravity.google/docs/hooks)
- **网页与豆包联动**。在菜单开启豆包、DeepSeek 网页、ChatGPT 网页或 Gemini 网页后，保持普通对话在前台。macOS 需要授权辅助功能。对话文本只在内存中比较。豆包最近结果保存时间、来源、事件编号与结束判断，保留 30 分钟，可从任务菜单清空。
- **用量与余额**。独立版菜单的「用量与余额…」包含 DeepSeek Harness 用量估算、每轮费用、每日预算和峰谷价倒计时。输入 DeepSeek API 密钥后，可查看官方余额和观测账本。密钥分别保存在 macOS 钥匙串或 Windows 凭据管理器。用量按本地日志与对应时段的公开单价估算，余额账本只统计实际观测到的区间。[DeepSeek 计费说明](https://api-docs.deepseek.com/zh-cn/quick_start/pricing)

## 关于越剧《花妖》

越剧《花妖》取材于蒲松龄《聊斋志异·香玉》。黄生与花妖香玉、绛雪相遇，故事由相知写到离别与守候。李旭丹饰香玉、绛雪，王婉娜饰黄生。

### 主创团队

| 职务 | 主创 |
| --- | --- |
| 出品人／制作人 | 李旭丹 |
| 艺术指导 | 王志萍 |
| 主演 | 李旭丹 饰 香玉／绛雪，王婉娜 饰 黄生 |
| 编剧 | 魏睿 |
| 导演／舞美设计／平面设计／多媒体设计 | 朱燕鸣 |
| 副导演 | 牟元笛 |
| 影像导演 | 杨君武 |
| 唱腔设计 | 黄莺 |
| 作曲／编曲 | 蒋笑、刘星羽 |
| 伴奏制作／编曲 | 江君亮 |
| 灯光设计 | 缪伟 |
| 造型设计 | 蒋沁颖 |
| 服装设计 | 李旭丹 |
| 服装制作 | 庞丽丽（绍兴市兰曦秀服饰设计有限公司） |
| 摄影 | 张予希、俞旭紊、余秀鹏 |

### 演出与购票信息

- 时间　2026 年 12 月 12 日至 13 日，每晚 19:15
- 地点　上海长江剧场·黑匣子
- 票价　280 元／380 元

## 从源码构建

| 部分 | 环境 | 在仓库根目录运行 |
| --- | --- | --- |
| [macOS 独立版](Sources/HuaYaoPet) | Xcode 命令行工具 | `bash Scripts/build.sh` |
| [Windows 独立版](WindowsPet/README.md) | .NET 10 SDK | `dotnet publish WindowsPet/Desktop -c Release -r win-x64 --self-contained true` |
| [DeepSeek Harness 插件](HarnessPlugin/README.md) | Node.js/npm、Python 3、Pillow | `bash HarnessPlugin/scripts/build.sh` |

macOS 回归测试运行 `bash Scripts/test-macos.sh`，另需 `zstd` 和 Pillow。Windows 可运行 `dotnet run --project WindowsPet/ReaderSmoke -c Release` 检查读取器。[Windows 自动构建与启动测试](https://github.com/giifft/huayao-harness-pet/actions/workflows/windows-pet.yml)

## 代码许可与立绘使用

项目自有软件代码和构建文件采用 MIT 许可，第三方组件沿用各自许可。[MIT LICENSE](LICENSE)

本桌宠为越剧《花妖》饭制作品。本案立绘与人物形象不对外授权，禁止商用，仅作越剧《花妖》宣传之用，无商业用途。二创产生的一切衍生权益归越剧《花妖》出品人李旭丹女士所有。[立绘使用声明](NOTICE-ARTWORK.zh-CN.txt)

[release]: https://github.com/giifft/huayao-harness-pet/releases/tag/v1.3.9
[macos]: https://github.com/giifft/huayao-harness-pet/releases/download/v1.3.9/huayao-desktop-macos-arm64.zip
[windows]: https://github.com/giifft/huayao-harness-pet/releases/download/v1.3.9/huayao-desktop-windows-x64.zip
[harness]: https://github.com/giifft/huayao-harness-pet/releases/download/v1.3.9/huayao-harness-pet-1.2.5.tgz
[guide]: https://github.com/giifft/huayao-harness-pet/releases/latest/download/huayao-guide.pdf
[demo]: https://github.com/giifft/huayao-harness-pet/releases/download/v1.3.9/huayao-demo-v1.3.9.mp4
[checksums]: https://github.com/giifft/huayao-harness-pet/releases/download/v1.3.9/SHA256SUMS.txt
[quark]: https://pan.quark.cn/s/410d36a347e7
[latest-release]: https://github.com/giifft/huayao-harness-pet/releases/latest
