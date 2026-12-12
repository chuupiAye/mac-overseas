# Mac外区伴侣（MacOverseas）

专为中国大陆 Mac 用户打造的 **外区设备功能体检、场景化引导伴侣 App（原生 Liquid Glass）+ 交互式网页指南**。

> 与定位修改工具 **[MacGPS（Mac位置修改）](https://github.com/chuupiAye/macgps)** 清晰分工：
> - **MacGPS** 专注做好系统定位修改、高德/国际地图纠偏、`countryd` 同步与安全还原；
> - **MacOverseas（Mac外区伴侣）** 全程**只读免 sudo**，自动读取你的硬件区码（`CH/A` 国行 vs 外版）、SIP、语言、`countryd` 与 6 路实时网络探针，带你逐项解锁外区功能、生成专属代理规则并一键导出 AI Agent 排障提示词。

## 在线交互式网页指南（GitHub Pages）

- 网页版指南：**https://chuupiaye.github.io/mac-overseas/**（零安装，手机电脑都能看；勾选机型、代理客户端和目标场景即可生成专属路线图、代理规则和 AI 提示词）
- 原生 macOS 伴侣 App（Universal 2：Apple Silicon + Intel，macOS 13+，macOS 26+ 自动启用原生 Liquid Glass）：前往 **[Releases](https://github.com/chuupiAye/mac-overseas/releases)** 下载 `MacOverseas-1.0.0-macOS-Universal.zip`

## 覆盖的 8 大外区解锁场景

| 场景 | 核心卡点 | 需要 MacGPS？ | 需要关 SIP？ |
|---|---|---|---|
| **Siri AI / Apple 智能** | 国行 `CH/A` 需 `enableMacosAI` 伪装 `LL/A` + 海外定位与 `countryd` + 全局英文 + 代理 TUN/PCC 中继 | 推荐（替代 `wloc`） | 仅国行需调 SIP（外版免） |
| **Siri ChatGPT 扩展** | 依赖 Apple 智能前置 + OpenAI 支持地区节点（避开香港/大陆）+ `SiriPreferenceExtension` 走 TUN | 联动 Apple 智能 | 同上 |
| **Apple News & News+** | 海外定位 + 锁定 `countryd` + 系统地区 `US/GB/CA/AU`（可保留中文界面）+ 代理放行 | **核心必需** | **无需关闭 SIP** |
| **国际版苹果地图 & 3D** | 去除高德标，解锁 3D 精细城市、Look Around 街景与全球公交 | **核心必需** | **无需关闭 SIP** |
| **聚焦搜索与国际天气** | 恢复海外 Spotlight 知识建议卡片、Wiki 与国际气象雷达 / AQI | 推荐 | **无需关闭 SIP** |
| **iCloud+ 私密代理** | 非云上贵州外区 Apple ID + 放行 `mask.icloud.com` / `*.apple-dns.net` | 可选辅助 | **无需关闭 SIP** |
| **TV+ / 图书 / 播客 / 健身** | 「媒体与购买项目」切外区 Apple ID（无需退主 iCloud）+ 媒体分流 | Fitness+ 可选 | **无需关闭 SIP** |
| **开发调试与安全回退** | CoreLocation 多地区测试、副作用说明（iPhone 镜像 / iOS App）与升级前一键安全还原 | **核心工具** | **无需关闭 SIP** |

## 原生 App 核心特性

1. **全程只读体检，绝不索要管理员密码**：
   - 直接通过 IOKit 读取 `IOPlatformExpertDevice` 的 `region-info`（准确判断国行 `CH/A` 或海外/已伪装 `LL/A`、`ZP/A`）；
   - 检测 `csrutil status`（含 `Kext Signing`）、`nvram boot-args`（识别会破坏 PCC 证明的 `amfi_get_out_of_my_way=1`）、`RegionSpoof.kext`、已安装的 `MacGPS`、全局语言、系统地区、`countryd` 锁定状态与 `ActiveTileGroup.pbd`；
   - 后台并行运行 6 路非阻塞网络探针：`pep/gcc`、`gspe19-ssl`、`guzzoni.apple.com`、`apple-relay`、`api.openai.com`、`mask.icloud.com`，同步检测 Fake-IP（`198.18.0.0/15`）及 Surge「TUN + 系统代理双开」坑点。
2. **动态场景化步骤与一键快捷操作**：
   - 一键唤起或下载 **MacGPS**；
   - 按客户端（**Clash Verge / Mihomo**、**Surge Mac**、**Shadowrocket / Stash / Loon**、**软路由/旁路由**）动态生成对应场景专属代理规则；
   - 免 sudo 一键刷新用户级 Siri / PCC 中继守护进程（`privatecloudcomputed`、`networkserviceproxy`、`swtransparencyd`）；
   - 一键复制 **AI Agent 排障提示词**（脱敏安全，不含坐标、IP、密码或订阅链接），直接粘贴给 Claude Code / Codex / Cursor / ChatGPT 定位并协助修复本机代理。

## 从源码构建（macOS 13+，需 Xcode Command Line Tools）

```bash
bash build.sh                 # 运行单元测试并编译 Universal 2（arm64 + x86_64）App
bash Tools/package.sh         # 生成 Universal 2 ZIP 与 SHA-256 校验文件
```

## 致谢与配套生态

- 定位与 `countryd` 同步：**[chuupiAye/macgps](https://github.com/chuupiAye/macgps)**
- 国行 macOS Apple 智能资格解锁与 `perapp-zh` 汉化：**[SkyBlue997/enableMacosAI](https://github.com/SkyBlue997/enableMacosAI)**

## 许可证

[MIT License](LICENSE)
