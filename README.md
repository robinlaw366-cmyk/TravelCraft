# TravelCraft / 旅记

面向旅行爱好者的可视化攻略创作与记忆分享 app（Flutter）。
产品规划见 [TravelCraft.md](TravelCraft.md)。

定位：**出发前体检 + 旅途副驾**，顺手把回忆留下来——把已有的行程
变得可执行，而不是再做一个攻略社区或 AI 一键生成。不做商业化。

## 功能总览（五轮迭代）

### 基础与安全（一、二轮）

- 地图零 key：flutter_map + OpenStreetMap 瓦片 + Nominatim 搜索 +
  OSRM 路径，坐标存储 GCJ-02、与 OSM 交互时自动转 WGS-84，
  老数据不偏移；服务层错误分类，失败有明确提示。
- 配置注入：CloudBase token 只经 `--dart-define` 注入，不打包
  `.env`；设置/帮助页落地；删除大量旧页面与弃用 API 迁移。

### 本地优先与出发前体检（三轮）

- **免登录游客模式**：登录页「先逛逛 · 游客模式（只存在这台
  设备）」，攻略 CRUD 全部存本机，与云端完全隔离；登录后个人
  中心提示同步本地攻略到云端，用户确认才上传、不静默合并。
- **粘贴导入**：粘贴攻略笔记/聊天记录，规则抽取候选地点，勾选
  确认后生成攻略与卡片；可选逐个用 Nominatim 补坐标（遵守限速
  与缓存，失败保留纯名称卡片）。
- **行程体检**：详情内自动检查同日站点过多、相邻距离过远、
  回头路、时间重叠/间隔过短、缺坐标/缺时间、日期越界、预算
  超支，给出评分与可操作改法（纯本地规则）。
- **足迹与每晚三句话**：完成旅行/城市/地点/天数统计，每份攻略
  可写三句话并生成分享卡文本。
- **液态玻璃导航层**：自研 GlassSurface（模糊+饱和度+高光
  描边），只用于悬浮底栏、详情顶栏、地图搜索框等导航层；
  设置页可切换液态玻璃/毛玻璃/不透明三档。内容卡保持不透明。

### 旅途副驾与离线（四轮）

- **今日副驾**：当天站点时间线、下一站倒计时、完成打勾（本机
  持久化）、相邻段距离/时长估算（标注「估算」）、一键地图查看/
  复制导航坐标；非旅行日期展示最近一天并说明。
- **离线行程包**：攻略/卡片/坐标/体检/分享文本打包存本机，
  断网可打开；可导出/导入 JSON。不预下载 OSM 瓦片（合规）。
- **预算**：攻略可选总预算、站点可选预计花费，详情预算进度条，
  体检含超预算分级提示。

### 主题统一与补齐功能（五轮）

- **令牌化主题**：`lib/theme/app_tokens.dart` 统一色板——青绿
  `#0c7563` 主色、珊瑚 `#d94f26` 强调、浅薄荷底 `#e9f0ed`、
  地图层水蓝/公园绿/沙黄、玻璃胶囊导航、不透明白卡；深色完整
  （底 `#0b1412`、主色 `#3ec9ab`、强调 `#ff8a63`），正文级配色
  对比度 ≥4.5:1 有单测守住；主题跟随系统/浅色/深色可切换并
  持久化。页面代码一律 `context.tokens` 取色，不写死颜色。
- **地图与列表同屏联动**：详情页标记带序号（与列表卡片序号徽标
  一致），珊瑚虚线按行程顺序连线；点标记滚动列表到对应卡片并
  高亮，点卡片地图聚焦该标记；无坐标卡片明确提示、地图不打点。
- **行程顺序一键优化**：按天最近邻 + 2-opt 重排（住宿固定当天
  最后、无坐标站点锚定原位、起点不动、结果距离不增），确认
  弹窗展示优化前后总距离与新顺序，已定时间站点位置变化会明确
  列出提示复核；用户确认才应用。
- **目的地天气**：Open-Meteo 免 key 逐日预报（温度区间、降水
  概率、中文天气状况、雨天提醒），详情页显示全程、副驾页显示
  当天；坐标 GCJ-02→WGS-84 转换，失败静默隐藏不阻塞行程，
  注明「数据来源 Open-Meteo」。
- **全面自检**：逐页空/错误状态、游客与登录文案统一、无障碍
  （语义标签、关键触控区 ≥44、2 倍字体不溢出有 widget 测试）、
  删除无引用旧组件、analyze 真实风险 info 清零。

## 「OK」判定清单

- [x] 功能闭环：建攻略 → 加站点（手动/粘贴导入/地图选点）→
      体检 → 优化顺序 → 副驾执行 → 离线包 → 足迹回忆，游客与
      登录两模式均可走通（云端真实上传见已知限制）。
- [x] 主题统一：全页面令牌取色，浅色新配色落地，写死颜色仅剩
      white/black/transparent 原语与品牌/艺术色（已注释）。
- [x] 深色模式：完整令牌、组件主题与玻璃深色变体，设置页可
      切换并持久化，对比度单测守住。
- [x] 测试：`flutter analyze` 0 error / 0 warning（剩余 info 均为
      Flutter 框架弃用提示）；`flutter test` 244/244 通过，
      含截图 harness 23 张逐张检查。
- [x] 空/错误状态与无障碍：关键页有空状态与失败重试入口；
      语义标签、触控区、字体缩放有自检与测试。

## 已知限制

- **真机未验证**：当前环境无 Android SDK/真机，液态玻璃真机
  帧率、地图瓦片联网效果、iOS 构建均未真机验证；截图中地图
  瓦片未加载（灰底+标记/路线正常）。
- **云端真实上传未验证**：CloudBase 真实环境未连通验证；
  `totalBudget`/`estimatedCost` 等字段已补齐读写，但云端数据
  模型需存在对应数字字段，否则写入可能被拒，上线前请在
  CloudBase 控制台核对 Guide/CardItem 模型字段。
- **离线瓦片合规**：离线包不含 OSM 瓦片，断网时地图底图可能
  空白（标记与路线仍在）；批量下载瓦片违反 OSM 使用政策，
  不做。
- **公共服务限流**：OSM 瓦片、Nominatim（≤1 请求/秒、只在用户
  提交搜索时请求、已缓存）、OSRM、Open-Meteo 均为公共免费
  服务，有合理用量限制；大流量需自托管或换商业服务。天气
  预报窗口约 16 天，已结束/太远的行程不显示天气。
- Web 端外框在 MaterialApp 之上取令牌回退浅色，深色 Web 外框
  未适配（移动端不受影响）。

## 运行

```bash
flutter pub get
flutter run \
  --dart-define=CLOUDBASE_ENV_ID=<你的云开发环境 ID> \
  --dart-define=CLOUDBASE_ACCESS_TOKEN=<访问令牌>
```

游客模式无需任何配置即可体验全部本地功能。

## 配置与密钥

- CloudBase 配置通过 `--dart-define` 注入（`CLOUDBASE_ENV_ID`、
  `CLOUDBASE_ACCESS_TOKEN`），代码中优先读取 dart-define，
  其次才读本地 `lib/.env`（仅开发调试，格式见 `.env.example`）。
- **不要把 `.env` 打包进 app**：`pubspec.yaml` 的 assets 里不要加
  `lib/.env`，否则 token 会随 APK/IPA 一起分发，解包即可获取。
- `lib/.env` 已被 `.gitignore` 忽略，不要把真实 token 提交到仓库。
- 地图与天气均零 key：OpenStreetMap/Nominatim/OSRM/Open-Meteo。
  请遵守各服务使用政策：显示 © OpenStreetMap contributors 署名、
  Nominatim 搜索 ≤1 次/秒且不要做自动补全、天气注明数据来源
  Open-Meteo。数据库坐标为 GCJ-02（历史高德数据），与外部
  WGS-84 服务交互时代码内自动互转。

## 测试

```bash
flutter test      # 244 个，含截图 harness（产物在仓库外 goals 目录）
flutter analyze   # 0 error / 0 warning
```

## 后端与开源替代评估

当前后端是腾讯云开发（CloudBase）：短信登录、数据模型
（Guide/CardItem）、文件存储。环境 ID 不是密钥，可用
`--dart-define=CLOUDBASE_ENV_ID` 覆盖；access token 必须用
`--dart-define=CLOUDBASE_ACCESS_TOKEN` 注入，不要打包进 app。

若要完全自托管开源后端，可评估（本轮未迁移，避免 app 不可用）：

| 方案 | 特点 | 迁移成本 |
| --- | --- | --- |
| PocketBase | 单文件 Go 程序，含 auth/DB/文件存储，适合个人项目 | 中：需重写 auth 与数据层，短信登录需接短信服务商 |
| Appwrite | 功能全（auth/DB/storage/functions），Docker 自托管 | 中高：服务较重 |
| Supabase 自托管 | Postgres + Auth + Storage，生态成熟 | 高：组件多，运维成本最高 |

注意：短信验证码本身依赖运营商/短信服务商，没有完全免费的
开源替代；自托管后端仍需自备短信通道，或改用邮箱/匿名登录。

## iOS TestFlight 发布

真机验证走 TestFlight 内部测试（免审核）。工程已就绪
（iOS 13+、权限文案、出口合规、云构建 workflow），
分步指南见 [docs/testflight.md](docs/testflight.md)：
开通开发者账号 → App Store Connect 建 app →
网页生成证书/描述文件/API Key 填 GitHub Secrets →
GitHub Actions 云构建（无需 Mac）→ TestFlight 安装。

## Android 真机验证与发布

侧载 APK 即可真机验证（游客模式免登录）；正式签名走
`android/key.properties` 或 GitHub Secrets，缺省回退 debug 签名。
分步指南见 [docs/android-release.md](docs/android-release.md)：
侧载安装、keystore 生成与保管、云构建出包、
Google Play 内部测试与国内商店简述。
