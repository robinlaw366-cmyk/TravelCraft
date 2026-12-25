# iOS TestFlight 发布指南（旅记 TravelCraft）· 无 Mac 版

把 app 装到自己 iPhone 上真机验证，走 TestFlight 内部测试：
不需要上架审核，内部测试员（最多 100 人）上传后几分钟就能装。

**全程不需要 Mac。** 构建在 GitHub Actions 的 macOS 云机器上跑
（仓库已配好 `.github/workflows/ios-testflight.yml`，手动触发）；
证书、描述文件、API Key 全部在 Apple 网页上生成，CSR 在本地
用 openssl 生成（Windows/Linux 都行）。Codemagic 作为备选见文末。

当前工程状态：Bundle ID `com.travelcraft.travelcraft`，版本 `1.0.0`，
最低 iOS 15.0（adaptive_liquid_glass 要求，iOS 26+ 原生玻璃、15–25 shader），显示名「旅记」，权限文案（定位/相册/相机）与
出口合规声明已补齐，1024 图标无透明通道。

## 1. 开通 Apple Developer Program（必须，99 美元/年）

- 个人账号即可。在 iPhone 上装 **Apple Developer** app，
  用自己的 Apple ID 登录 → Account → Enroll，填个人信息、
  人脸/证件验证、付款。审核通常 24–48 小时。
- 也可在 developer.apple.com 网页报名。没有付费开发者账号
  无法用 TestFlight。

## 2. 注册 App ID 并在 App Store Connect 建 app

1. developer.apple.com → Certificates, Identifiers & Profiles →
   **Identifiers** → ＋ → App IDs → App → Description 填
   `TravelCraft`，Bundle ID 选 Explicit 填
   `com.travelcraft.travelcraft` → Register。
2. appstoreconnect.apple.com → 我的 App → ＋ 新建 App：
   平台 iOS；名称填「旅记」（App Store 名称全球唯一，若被占用
   换「旅记 TravelCraft」之类，桌面显示名不受影响）；
   Bundle ID 选刚注册的；SKU 填唯一字符串如 `travelcraft-ios-001`。

## 3. 生成签名材料（纯网页 + 本地 openssl）

需要三样东西：分发证书（.p12）、描述文件（.mobileprovision）、
App Store Connect API Key（.p8）。前两样用于给 app 签名，
第三样用于把构建上传到 TestFlight。

### 3.1 生成 CSR（本地 openssl，不要用在线工具）

Apple 发证书前要一份 CSR（证书签名请求），它和你的私钥配对。
**不要用在线 CSR 生成网站**——私钥在别人服务器上生成等于把
签名权交出去。用本地 openssl（Windows 可装 Git for Windows
自带的 openssl，或用 WSL；Linux/macOS 自带）：

```bash
# 生成私钥（妥善保管，不要上传到任何地方）
openssl genrsa -out ios_distribution.key 2048
# 生成 CSR
openssl req -new -key ios_distribution.key \
  -out CertificateSigningRequest.certSigningRequest \
  -subj "/emailAddress=你的AppleID邮箱/CN=你的名字/C=CN"
```

### 3.2 在网页换分发证书并合成 .p12

1. developer.apple.com → **Certificates** → ＋ →
   选 **Apple Distribution** → Continue → 上传上一步的
   `.certSigningRequest` → 下载 `distribution.cer`。
2. 本地把证书与私钥合成 .p12（设一个导出密码，记住它，
   后面要填进 GitHub Secrets）：

```bash
openssl x509 -in distribution.cer -inform DER -out distribution.pem -outform PEM
openssl pkcs12 -export -inkey ios_distribution.key -in distribution.pem \
  -out distribution.p12 -passout pass:你设的导出密码
```

### 3.3 生成描述文件

developer.apple.com → **Profiles** → ＋ → Distribution 区选
**App Store Connect** → Continue → App ID 选
`com.travelcraft.travelcraft` → 证书选 3.2 建的
Apple Distribution → 起个名如 `TravelCraft AppStore` →
Generate → 下载 `.mobileprovision`。

### 3.4 生成 App Store Connect API Key

appstoreconnect.apple.com → **用户和访问** → **集成** →
App Store Connect API → ＋ 生成密钥，名称随意，角色选
**App Manager** → 下载 `AuthKey_XXXX.p8`（**只能下载一次**，
丢了只能作废重建），并记下页面上的 **Key ID** 与 **Issuer ID**。

## 4. 填 GitHub Secrets

仓库 → Settings → Secrets and variables → Actions →
New repository secret，逐个添加。base64 内容在本地生成后整段
粘贴（Linux/WSL/Git Bash：`base64 -w0 文件名`；PowerShell：
`[Convert]::ToBase64String([IO.File]::ReadAllBytes("文件名"))`）：

| Secret | 内容 |
| --- | --- |
| `BUILD_CERTIFICATE_BASE64` | `distribution.p12` 的 base64 |
| `P12_PASSWORD` | 3.2 合成 .p12 时设的导出密码 |
| `BUILD_PROVISION_PROFILE_BASE64` | `.mobileprovision` 的 base64 |
| `KEYCHAIN_PASSWORD` | 任意自设字符串（CI 临时钥匙串用） |
| `APP_STORE_CONNECT_API_KEY_ID` | 3.4 的 Key ID |
| `APP_STORE_CONNECT_API_ISSUER_ID` | 3.4 的 Issuer ID |
| `APP_STORE_CONNECT_API_KEY_BASE64` | `AuthKey_XXXX.p8` 的 base64 |
| `CLOUDBASE_ENV_ID` | CloudBase 环境 ID（可不填：登录/云端不可用，游客模式正常） |
| `CLOUDBASE_ACCESS_TOKEN` | CloudBase token（同上） |

私钥 `ios_distribution.key` 与 `.p8` 原文件只留本地备份，
不要提交进仓库；Secrets 是它们唯一的上云位置。

## 5. 运行云构建并上传

仓库 → **Actions** → **iOS TestFlight** → Run workflow。
build number 留空自动用 run number（每次递增，满足上传要求）。
流程：装 Flutter 3.50.4 → pub get / analyze / test →
导入证书与描述文件 → `flutter build ipa --release` →
用 API Key 上传 TestFlight。跑完到 App Store Connect →
TestFlight 标签页等处理完成（约 5–30 分钟）。

## 6. TestFlight 安装（内部测试）

1. App Store Connect → 你的 app → TestFlight → 内部测试 →
   建一个组，把自己的 Apple ID 加为内部测试员
   （需先在「用户和访问」把该账号加为用户，角色任意）。
2. 构建处理完后在组里启用该构建；**内部测试无需 Beta 审核**。
3. iPhone 装 **TestFlight** app，同一 Apple ID 登录，
   接受邀请即可安装「旅记」。
4. 外部测试（给团队外的人）需提交 Beta App 审核，
   首次通常 1 天内，之后同版本小改免审。

## 7. 每次上传注意

- **build number 必须递增**（同一版本号下），CI 默认用
  run number 天然递增；手动填时注意比上次大。
- 版本号（1.0.0）在 `pubspec.yaml` 的 `version:` 改。
- 分发证书有效期 1 年、描述文件随证书失效；到期重走第 3 节
  并更新对应 Secrets。

## 8. 常见坑

- **图标**：1024 图标不能带透明通道（本仓库已是 RGB，没问题）。
- **权限文案**：Info.plist 已补定位（仅使用期间）、相册、相机
  中文说明；无后台定位需求，不要加 Always 权限，会被审核追问。
- **出口合规**：已设 `ITSAppUsesNonExemptEncryption=false`，
  上传时不再逐次询问。
- **隐私问卷**：正式上架时需填 App 隐私（手机号、位置等如实
  勾选）；仅内部测试可暂缓。
- **CloudBase token**：只经 Secrets 注入，不要写进仓库或打包
  `.env`。为空时 app 游客模式可运行，登录与云同步不可用。
- **签名报错**：描述文件的 App ID 必须与
  `com.travelcraft.travelcraft` 一致；证书须为 Apple
  Distribution 类型且与描述文件里选的是同一张。
- **处理中卡住**：TestFlight 构建「处理中」超 1 小时，
  多为合规/图标问题，查注册邮箱的 Apple 邮件。

## 备选：Codemagic

不想维护 GitHub Actions 签名步骤时可用 Codemagic
（codemagic.io，免费额度含 macOS 构建分钟数）：连接 GitHub
仓库 → 选 Flutter workflow → 在 Codemagic 里填 App Store
Connect API Key，它可自动管理证书与描述文件并直传 TestFlight。
缺点是多一个第三方账号与额度限制；本仓库默认走 GitHub Actions。
