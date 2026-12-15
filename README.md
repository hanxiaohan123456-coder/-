# 安卓应用仓库

本仓库保留原有文件，并新增了可直接安装的 **晓寒词典** Android App。

## 目录

| 路径 | 说明 |
| --- | --- |
| `english_learner.zip` | 本次保存的原始附件（SHA-256：`108e3bc2e786ccd38f4337e84d7be1e49851c2f78fb2627d01dc8c10f4654237`） |
| `english_learner/` | 已配置完整 Android 工程、离线资源、测试与构建脚本的 Flutter 项目 |
| `releases/english-learner-v0.1.0.apk` | 已签名并通过校验的 release APK（可直接 `adb install`） |
| `releases/english-learner-v0.1.0.apk.sha256` | 发布 APK 的 SHA-256 校验文件 |
| `.github/workflows/android-english-learner.yml` | 每次 push / pull request / 手动触发时自动测试、构建、校验并上传 APK |
| `xiaohan_duoyun.zip`、`.github/workflows/manual.yml` | 仓库原有内容，保持不变 |

## 直接安装

发布 APK：[`releases/english-learner-v0.1.0.apk`](releases/english-learner-v0.1.0.apk)

```bash
adb install -r releases/english-learner-v0.1.0.apk
```

应用信息：

- 应用名称：**晓寒词典**
- 包名：`com.xiaohan.english_learner`
- 版本：`0.1.0`（`versionCode=1`）
- 启动 Activity：`com.xiaohan.english_learner.MainActivity`
- `minSdk` / `targetSdk` / `compileSdk`：`24` / `36` / `36`
- 原生 ABI：`arm64-v8a`、`armeabi-v7a`、`x86_64`
- 发布 APK 的 SHA-256：`0e0b87a74d4d361b11cd5199922f37d99aad2209a33fd1466fcc0b10f9a19cde`
- 应用为离线 Flutter 应用：内置 SQLite 词典随 APK 打包，收藏/标注保存在应用私有数据库；release 清单不申请 `INTERNET` 权限。发音调用系统 TTS 引擎，已加入 Android 11+ 所需的 `TTS_SERVICE` 查询声明。

## 实际构建环境

本机实际使用的工具链（安装于仓库之外的本地工具目录，未写入仓库配置）：

- Flutter `3.50.3` stable（Dart `3.14.3`）
- Microsoft Build of OpenJDK `17.0.21.1+2` LTS
- Android SDK Command-line Tools `19.0`
- Android SDK Platform `35`、`36`（工程编译使用 `36`）`n- Android NDK `28.2.13676358`（Gradle 构建时自动安装）
- Android SDK Build-Tools `35.0.0`、`36.0.0`、`37.0.0`（校验使用 `36.0.0`）
- Android SDK Platform-Tools `37.0.3`
- Gradle Wrapper `9.5.0`（已提交 `gradlew`、`gradlew.bat`、`gradle-wrapper.jar`）
- Android Gradle Plugin `9.3.1`，Kotlin Gradle Plugin `2.4.20`
- 依赖锁定：`english_learner/pubspec.lock`（使用官方 `pub.dev` 地址）

## 构建与校验

```bash
cd english_learner
flutter pub get --enforce-lockfile
flutter analyze
flutter test
flutter build apk --release
```

本机生成的 APK 已通过：

- `aapt2 dump badging` 与 `apkanalyzer`：包名、应用名、启动 Activity、版本、`minSdk/targetSdk`、ABI、TTS 查询声明检查
- `apksigner verify --verbose --print-certs`：APK Signature Scheme v2 验证通过，单个 RSA 4096 位签名者
- `zipalign -c 4`：通过
- `python -m zipfile -t`：ZIP 完整性通过
- APK 内 `assets/flutter_assets/assets/words.db` 的 SHA-256 与源文件一致

## 发布签名

仓库**不包含**私钥、密钥密码、`key.properties`、`local.properties` 或任何令牌。

`english_learner/android/app/build.gradle.kts` 支持两种不提交仓库的签名来源：

1. `english_learner/android/key.properties`（已被 `.gitignore` 忽略）；
2. 环境变量 `RELEASE_STORE_FILE`、`RELEASE_STORE_PASSWORD`、`RELEASE_KEY_ALIAS`、`RELEASE_KEY_PASSWORD`。

若均未配置，release 构建会退回使用标准 debug 签名，使 fork 和 CI 仍可产出可安装 APK。GitHub Actions 工作流默认使用 debug 签名；如仓库配置了 `ANDROID_KEYSTORE_BASE64`、`ANDROID_STORE_PASSWORD`、`ANDROID_KEY_ALIAS`、`ANDROID_KEY_PASSWORD` 四个 Secrets，则会自动使用发布密钥签名。

本次提交的 APK 使用本机生成的 RSA 4096 发布密钥签名；证书 SHA-256 指纹为：

`A6:70:14:85:F6:DD:0F:BF:EC:4C:41:4D:90:41:C0:3D:DC:C6:CF:83:89:E3:9B:13:EE:0F:17:C8:B4:64:90:D4`

## 已知限制

- 随附件提供的 `assets/words.db` 仅含 25 个示例单词和 10 条短语；完整词库需按 `english_learner/README.md` 的说明生成并替换。
- 发音依赖手机已安装的英文系统 TTS 引擎；没有英文语音数据的设备可能无法发音，但词库、搜索、收藏、标注和游戏不依赖网络。
- 启动图标沿用 Flutter 模板默认图标，尚未做品牌化设计。
- 本机没有连接真机。已安装 Android Emulator `37.3.10` 和 API 30 x86_64 AVD，但 `emulator -accel-check` 返回 `6`（未安装 hardware hypervisor driver）；强制 TCG 软件模拟后 `adb` 一直显示 `offline`，因此本机未完成实际安装/启动。APK 已通过静态包信息、签名、对齐、ZIP 校验和资源哈希验证，建议在真机或启用硬件加速的模拟器上执行 `adb install -r releases/english-learner-v0.1.0.apk`。

## Windows 构建路径提示

Android Gradle Plugin 9 会拒绝包含非 ASCII 字符的项目路径。本机 Windows 用户目录名含中文，因此本地构建在仓库之外的纯 ASCII 临时目录中完成；如在本机继续本地构建，请将仓库检出到纯 ASCII 路径。GitHub Actions 的检出路径本身为 ASCII，不受影响。
