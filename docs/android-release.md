# Android 真机验证与发布

应用 ID：`com.travelcraft.travelcraft`，最低系统 Android 6.0（minSdk 23）。
主流真机装 **arm64-v8a** 包；老设备才需要 armeabi-v7a。

## 一、侧载安装（真机验证最快）

1. 把 `TravelCraft-arm64.apk` 传到手机（微信/数据线/网盘均可）。
2. 点开安装；系统提示「未知来源」时，按提示允许该应用安装未知应用后重试。
   国产 ROM 可能还有「纯净模式/风险提示」，选择「继续安装」即可。
3. 当前 APK 是 **debug 签名**：可以正常装、正常用，但不能上架应用商店。
4. **签名不一致需先卸载**：之后若换成正式签名的包（或反过来），Android 会拒绝覆盖安装，
   需先卸载旧版再装，本地数据（游客攻略等）会随卸载清除，重要数据请先导出离线行程包。
5. 这个包没有注入 CloudBase token：游客模式（本地攻略、地图、体检、副驾等）可完整验证；
   手机号登录与云端同步需要构建时注入，见下文「构建时注入配置」。

## 二、正式签名 keystore

上架或长期分发必须用自己的正式签名，且**一旦丢失无法找回、无法更新已发布应用**，务必多处备份。

生成（在装有 JDK 的电脑上执行，密码与别名自行设定并妥善保管）：

```bash
keytool -genkeypair -v \
  -keystore travelcraft-upload.jks \
  -alias upload \
  -keyalg RSA -keysize 2048 -validity 10000
```

本地构建时，在 `android/key.properties` 写入（该文件已被 .gitignore 忽略，**不要提交**）：

```properties
storeFile=<keystore 的绝对路径，或相对 android/app 的路径>
storePassword=<keystore 密码>
keyAlias=upload
keyPassword=<key 密码>
```

没有 `key.properties` 时 release 自动回退 debug 签名。

云构建（GitHub Actions `.github/workflows/android-apk.yml`）走 Secrets，
在仓库 Settings → Secrets and variables → Actions 添加：

| Secret | 内容 |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | keystore 文件的 base64（`base64 -w0 travelcraft-upload.jks`） |
| `ANDROID_KEYSTORE_PASSWORD` | keystore 密码 |
| `ANDROID_KEY_ALIAS` | key 别名（如 `upload`） |
| `ANDROID_KEY_PASSWORD` | key 密码 |

不配这些 Secrets 时流水线用 debug 签名并在日志里明示。

## 三、构建时注入配置

CloudBase 配置通过 `--dart-define` 注入，不要写进代码或打包 `.env`：

```bash
flutter build apk --release --split-per-abi \
  --dart-define=CLOUDBASE_ENV_ID=<环境 ID> \
  --dart-define=CLOUDBASE_ACCESS_TOKEN=<访问 token>
```

云构建时把这两个值放进 GitHub Secrets（`CLOUDBASE_ENV_ID`、`CLOUDBASE_ACCESS_TOKEN`），
流水线会自动注入；不配则构建出的包只能用游客模式。

## 四、版本号

每次对外发布的包必须递增 `versionCode`（`pubspec.yaml` 里 `version: 1.0.0+1` 的 `+` 后数字，
或构建时 `--build-number=<数字>`）。GitHub Actions 默认用 run number 作 versionCode，
手动触发时也可填指定值。versionName（`1.0.0`）按语义版本手动调整。

## 五、Google Play 内部测试

1. 注册 Google Play 开发者账号：一次性 25 美元，需身份验证。
2. Play Console 创建应用（包名 `com.travelcraft.travelcraft`，创建后不可更改）。
3. 构建 **AAB** 而非 APK：`flutter build appbundle --release`，用正式签名（建议开启
   Play App Signing，上传密钥即上面的 keystore）。
4. 在「测试 → 内部测试」轨道上传 AAB，添加测试人员邮箱，生成加入链接；
   测试人员通过链接加入后从 Play 商店安装，无需审核等待（内部测试通常很快可用）。
5. 正式发布前还需补齐：隐私政策 URL、数据安全表单、目标 API 级别要求等。

## 六、国内应用商店简述

华为、小米、OPPO、vivo、应用宝等均可上架，一般需要：企业或个人开发者账号（多需实名/软著）、
正式签名的 APK、隐私政策、应用截图与介绍、权限说明。个人开发者在部分商店受限，
且各商店审核尺度不一；仅真机验证阶段用侧载或 Play 内部测试即可，不必急着上国内商店。
