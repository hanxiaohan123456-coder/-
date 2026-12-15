# 安卓应用仓库

本仓库保留原有文件，并提供可直接安装的 **晓寒词典** Android App。v0.2.0 起内置两套开源教材词库，可按「出版社 → 年级 → 册 → 单元」逐级查看。

## 目录

| 路径 | 说明 |
| --- | --- |
| `english_learner/` | Flutter 工程（Android 已配置完整），含词库导入脚本与测试 |
| `english_learner/assets/words.db` | 词典库（原有 8 个分级标签 + 教材词条，按 word 去重） |
| `english_learner/assets/textbooks.json` | 教材目录：出版社 → 年级 → 册 → 单元 → 单词 |
| `english_learner/tools/import_textbooks.py` | 可重复执行的教材词库导入脚本 |
| `english_learner/tools/build_db.py` | 原有示例/ECDICT 建库脚本 |
| `releases/english-learner-v0.1.0.apk` | v0.1.0 已签名 release APK（历史版本） |
| `.github/workflows/android-english-learner.yml` | push / PR / 手动触发时测试、构建、校验并上传 APK |
| `xiaohan_duoyun.zip`、`.github/workflows/manual.yml`、`english_learner.zip` | 仓库原有内容，保持不变 |

## 直接安装

- 历史版本 APK：[`releases/english-learner-v0.1.0.apk`](releases/english-learner-v0.1.0.apk)
- v0.2.0 由 GitHub Actions 构建，push 后在 Actions 运行的 **Artifacts** 中下载 `english-learner-android-apk`（文件名 `english-learner-v0.2.0.apk`）。

```bash
adb install -r releases/english-learner-v0.1.0.apk
```

应用信息（v0.2.0）：

- 应用名称：**晓寒词典**；包名：`com.xiaohan.english_learner`；版本：`0.2.0`（`versionCode=2`）
- 启动 Activity：`com.xiaohan.english_learner.MainActivity`
- `minSdk` / `targetSdk` / `compileSdk`：`24` / `36` / `36`
- 原生 ABI：`arm64-v8a`、`armeabi-v7a`、`x86_64`
- 离线应用：词典与教材目录随 APK 打包；收藏/标注保存在独立 `user.db`；release 清单不申请 `INTERNET` 权限。发音调用系统 TTS。

## 数据来源与许可

| 数据源 | 内容 | 许可 | 说明 |
| --- | --- | --- | --- |
| [kksy-s/English](https://github.com/kksy-s/English) | `1.全国各大教材版本中小学同步/` 下 328 本 xlsx，20 个出版社，覆盖小学至高中 | **仓库无 LICENSE 文件** | 仅作学习研究用途导入词表，版权归原作者/出版社所有；请勿用于商业分发。xlsx 不含单元字段，统一归入「全书」单元。 |
| [cyforkk/pep-english-words](https://github.com/cyforkk/pep-english-words) | 人教版 PEP 小学 8 册 + 初中 5 册 + 高中 2019 七册，共 20 册、128 个单元 | MIT | 依 MIT 要求保留其版权与许可声明，详见该仓库 `LICENSE`。 |

词条字段沿用原库：`word / phonetic / translation / definition / tags / exchange / frq`。xlsx 的美音（无则英音）写入 `phonetic`，释义写入 `translation`；学段映射为原有标签 `primary / zk / gk`，原有 8 个分级（含 cet4/cet6/ky/toefl/ielts）行为不变。

## 教材词库生成

在仓库外的独立目录准备两个数据源，然后运行导入脚本（需 `pip install openpyxl`）：

```bash
git clone --depth 1 https://github.com/kksy-s/English.git            ../wordlists/English
git clone --depth 1 https://github.com/cyforkk/pep-english-words.git ../wordlists/pep-english-words
cd english_learner
python tools/import_textbooks.py \
  --english-root ../wordlists/English \
  --pep-root ../wordlists/pep-english-words
```

脚本会重建 `assets/words.db` 与 `assets/textbooks.json`，可重复执行且结果一致。替换词库后需把 `lib/db.dart` 的 `_dictVersion` 加 1（当前为 `2`），App 才会把新库复制到应用目录。

体积：`words.db` 约 1.6 MB（14,180 个去重词条），`textbooks.json` 约 0.8 MB。相对 Flutter APK 体积增量约 2.4 MB，可控。

### 数量统计

- 出版社 **20**（含 PEP 独立列为「人教版PEP」）；年级 **136**；册 **326**；单元 **434**
- kksy-s：328 本（小学 188 / 初中 56 / 高中 84），每册 1 个「全书」单元
- PEP：20 册 / 128 单元（小学 8 册 40 单元、初中 5 册 52 单元、高中 7 册 36 单元）
- 分级标签计数：primary 4,009 / zk 6,211 / gk 10,363 / cet4 5 / cet6 4 / ky 5 / toefl 3 / ielts 1

## 构建与校验

```bash
cd english_learner
flutter pub get --enforce-lockfile
flutter analyze
flutter test
flutter build apk --release
```

`flutter test` 含新增的 `test/textbook_catalog_test.dart`，覆盖按出版社/年级/单元查询、跨单元/跨出版社多归属，以及对生成库的结构校验。

## 实际构建环境

本机工具链（安装于仓库之外，未写入仓库配置）：Flutter 3.50.3 stable（Dart 3.14.3）；Microsoft Build of OpenJDK 17.0.21.1+2；Android SDK Command-line Tools 19.0；SDK Platform 36；NDK 28.2.13676358；Build-Tools 36.0.0；Gradle Wrapper 9.5.0；AGP 9.3.1；Kotlin 2.4.20。依赖锁定于 `english_learner/pubspec.lock`。

## 发布签名

仓库**不包含**私钥、密钥密码、`key.properties`、`local.properties` 或任何令牌。`android/app/build.gradle.kts` 支持 `android/key.properties`（被 `.gitignore` 忽略）或环境变量 `RELEASE_STORE_FILE` / `RELEASE_STORE_PASSWORD` / `RELEASE_KEY_ALIAS` / `RELEASE_KEY_PASSWORD`；均未配置时退回标准 debug 签名，fork 与 CI 仍可产出可安装 APK。

## 已知限制

- kksy-s 的 xlsx 只有 `单词/英音/美音/释义`（少部分为两列无表头、无音标），**没有单元信息**，因此该来源每册统一为「全书」单元；只有 PEP 来源有真实单元划分。
- 「人教版」与「人教版PEP」在目录中并列，前者来自 kksy-s，后者来自 pep-english-words，避免不同来源的同名册互相覆盖。
- 发音依赖手机已安装的英文系统 TTS 引擎；无英文语音数据的设备无法发音，但词库、搜索、收藏、标注和游戏不依赖网络。
- 启动图标沿用 Flutter 模板默认图标。
- 本机未连接真机；APK 通过静态包信息、签名、对齐、ZIP 校验与资源哈希验证。
- Windows 下 AGP 9 拒绝含非 ASCII 字符的项目路径，本地构建需将仓库检出到纯 ASCII 路径（CI 不受影响）。
