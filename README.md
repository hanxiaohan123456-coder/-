# 安卓应用仓库

本仓库保留原有文件，并提供可直接安装的 **晓寒词典** Android App。v0.7.0 在 v0.6.0（全 App 英文发音、任意层级收藏文件夹、六套透明水晶按钮与自定义背景、应用内热更新）基础上，为四个单词游戏补齐无限提示、错误音效、单词音标、每局血量（10/50/100 三档可调）、雷霆战机速度与打字解锁玩法，并提供一键分享到微信/QQ/抖音（含降级）、全屏背景与居中底部导航。

## 目录

| 路径 | 说明 |
| --- | --- |
| `english_learner/` | Flutter 工程（Android 已配置完整），含词库导入脚本与测试 |
| `english_learner/assets/words.db` | 词典库（原有 8 个分级标签 + 教材词条，按 word 去重） |
| `english_learner/assets/textbooks.json` | 教材目录：出版社 → 年级 → 册 → 单元 → 单词 |
| `english_learner/assets/materials.json` | 人教版初中英语离线资料：课文、重点、语法、练习与范文 |
| `english_learner/tools/import_textbooks.py` | 可重复执行的教材词库导入脚本 |
| `english_learner/tools/import_materials.py` | 可重复执行的 `english-materials` 课程资料导入脚本 |
| `english_learner/tools/build_db.py` | 原有示例/ECDICT 建库脚本 |
| `english_learner/lib/importers.dart` / `user_words_page.dart` | 手动导入词表、用户词库页面 |
| `english_learner/lib/translate_service.dart` | 免费无密钥在线翻译兜底（可注入 client） |
| `english_learner/assets/icon/app_icon.jpg` | Android 启动图标原图（「晓寒 词典」书本山水图） |
| `english_learner/assets/backgrounds/default_background.png` | 默认 App 背景图（可换本地相册图片） |
| `docs/favorites.md` | 收藏、嵌套文件夹、移动、重命名与安全删除说明 |
| `docs/updates.md` | App 内更新、校验、Git 回退与后续版本发布流程 |
| `update/latest.json` | App 热更新清单（版本、下载地址、大小与 SHA-256） |
| `releases/english-learner-v0.1.0.apk` | v0.1.0 已签名 release APK（历史版本） |
| `releases/english-learner-v0.6.0.apk` | v0.6.0 正式签名 release APK（历史版本） |
| `releases/english-learner-v0.7.0.apk` | v0.7.0 正式签名 release APK |
| `.github/workflows/android-english-learner.yml` | push / PR / 手动触发时测试、构建、校验并上传 APK |
| `xiaohan_duoyun.zip`、`.github/workflows/manual.yml`、`english_learner.zip` | 仓库原有内容，保持不变 |

## 直接安装

- 最新正式版：[`releases/english-learner-v0.6.0.apk`](releases/english-learner-v0.6.0.apk)（61,944,202 字节）
- 校验文件：[`releases/english-learner-v0.6.0.apk.sha256`](releases/english-learner-v0.6.0.apk.sha256)，SHA-256 为 `70ae3615c49e28fc5491a7908a209dc22b775ef840455b185501ff22d1909053`
- 历史版本：[`releases/english-learner-v0.5.0.apk`](releases/english-learner-v0.5.0.apk)、[`releases/english-learner-v0.1.0.apk`](releases/english-learner-v0.1.0.apk)

```bash
adb install -r releases/english-learner-v0.6.0.apk
```

应用信息（v0.6.0）：

- 应用名称：**晓寒词典**；包名：`com.xiaohan.english_learner`；版本：`0.7.0`（`versionCode=7`）
- 启动 Activity：`com.xiaohan.english_learner.MainActivity`
- `minSdk` / `targetSdk` / `compileSdk`：`24` / `36` / `36`
- 原生 ABI：`arm64-v8a`、`armeabi-v7a`、`x86_64`
- 核心离线：词典、教材与课程资料随 APK 打包；收藏/标注保存在独立 `user.db`。`INTERNET` 仅用于用户主动触发的在线翻译与更新检查。

## v0.6.0 功能与更新

- **全 App 英语发音**：所有英文正文使用统一可发音文本；喇叭按钮或长按正文可读单词/整句，点正文仍执行原来的查词、选择或列表动作。TTS 无引擎、无英文语言包或调用失败时静默降级。
- **收藏文件夹**：支持任意层级子文件夹、面包屑返回、移动/移出、同一层重名保护、重命名和确认删除。删除目录会把其中及后代目录里的收藏移回上一级，不会删除收藏；旧版 `fav` 记录升级后留在根目录。
- **外观设置**：六套水晶配色、圆角/直角、按钮不透明度，底部导航实时生效并持久化；可把本地图片缩放到长边不超过 1600 像素后设为全局背景，也可调背景不透明度或恢复默认。
- **作者与帮助**：设置 → 关于作者显示 `QQ 710013903`，点按复制号码；设置 → 帮助可看收藏说明。
- **热更新**：设置 → 检查更新会读取 `update/latest.json`，在用户确认后流式下载签名 APK，核对大小与 SHA-256，再交给 Android 系统安装器覆盖安装。系统会再次核对证书和权限，不静默加载外部 Dart 代码。
- **Git 回退**：源码、发布 APK 与清单都在 Git 历史中。出现问题时用新 revert 提交恢复源码、提高 `versionCode` 发布修复版；普通安装不能无提示降级旧版。详见 [docs/updates.md](docs/updates.md)。

## v0.7.0 功能与更新

- **无限提示**：四个游戏（雷霆战机、青蛙过河、单词俄罗斯方块、打地鼠）都新增「提示」按钮，不限次数直接给出答案单词、音标和释义；打地鼠/青蛙/雷霆战机的提示也可点喇叭朗读。
- **错误音效**：选错或漏答时播放内置离线提示音（`assets/sounds/error.wav`，随 APK 打包），无需网络；无音频引擎时静默降级。
- **全部单词显示音标**：地鼠、荷叶、敌机和答题选项在英文下方以 `/.../` 显示音标（词库无音标时不占位）。
- **每局制与可调血条**：四款游戏统一为每局制，血量耗尽本局结束；设置 → 游戏设置里血量三档可选 **10 / 50 / 100**，选错扣 1 点血，界面显示带数值的血条。通关/失败可一键分享本局成绩。
- **雷霆战机玩法调整**：看中文后在输入框输入正确英文单词才会「解锁」战机并自动发射子弹；未输入或输入错误时战机显示为锁定状态、不启动也不开火。设置里可分别调节战机移动、敌机下落、子弹飞行速度（0.5x–2.0x）。
- **一键分享**：设置 → 一键分享可分别分享到微信、QQ、抖音，并附系统分享入口。原生层优先拉起对应 App；未安装或该 App 不支持纯文本分享时降级为系统分享面板，仍不可用则复制文案到剪贴板并提示。抖音不支持直接分享纯文本，按此规则降级。
- **文案统一**：「大地鼠」全部改为「打地鼠」（标题、说明、注释）。
- **界面**：底部导航图标改为水平居中成组（宽屏不拉散、窄屏自适应）；启用 edge-to-edge 并将状态栏/导航栏设为透明，背景图全屏铺底，去掉顶部状态栏白边（按主人纠正：是顶部，不是底部）。
- **任务栏图标居中的结论**：本需求按「App 内底部导航图标居中对齐」实现；若指 Windows 系统任务栏图标居中，那是操作系统桌面行为，不属于 Android App 可控制范围，故不在本 App 内处理。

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

脚本会重建 `assets/words.db` 与 `assets/textbooks.json`，可重复执行且结果一致。替换词库后需把 `lib/db.dart` 的 `_dictVersion` 加 1（当前为 `3`），App 才会把新库复制到应用目录。

体积：`words.db` 约 1.6 MB（14,180 个去重词条），`textbooks.json` 约 0.8 MB。相对 Flutter APK 体积增量约 2.4 MB，可控。

### 数量统计

- 出版社 **20**（含 PEP 独立列为「人教版PEP」）；年级 **136**；册 **326**；单元 **434**
- kksy-s：328 本（小学 188 / 初中 56 / 高中 84），每册 1 个「全书」单元
- PEP：20 册 / 128 单元（小学 8 册 40 单元、初中 5 册 52 单元、高中 7 册 36 单元）
- 分级标签计数：primary 4,009 / zk 6,211 / gk 10,363 / cet4 5 / cet6 4 / ky 5 / toefl 3 / ielts 1

## 手动导入、翻译与搜索（v0.3）

底部导航新增「我的词库」：

- **手动输入**：一行一个词，支持 `apple`、`book,书`（逗号/制表符/中文逗号均可）。
- **导入文件**：`file_picker` 选择 `txt / csv / json`；CSV 识别 `word/en/english/单词` 与 `translation/zh/中文/释义` 表头，也支持无表头两列。
- **导入词表 JSON**：本 App「导出」按钮生成 `xiaohan-wordlist-v1` 格式，可直接再导入；也兼容 `{"words":[{"en":"book","zh":"书"}]}` 或纯字符串数组。格式示例：
  ```json
  {"format":"xiaohan-wordlist-v1","name":"我的词表","words":[{"word":"apple","phonetic":"ˈæpl","translation":"苹果"}]}
  ```
- 导入数据只写入应用私有的 `user.db`（新表 `user_words`），**不修改只读的 `assets/words.db`**；可查看、删除、编辑释义、导出。原有收藏/标注表不受影响。
- **翻译补全**：先用内置词库按单词离线匹配补齐音标与释义；匹配不到时走免费无密钥的 MyMemory 文本接口（`api.mymemory.translated.net`，不上传图片、不需要任何 API Key）。网络失败或额度用尽时保留原文并标记「待翻译」，可手动补写。未填密钥也能用全部功能。
- **全局搜索**：中英文前缀/包含匹配，结果分「内置词库 / 我的词库 / 短语」三段；点击可发音、收藏、写笔记。原有出版社→年级→册→单元浏览保留不变。

因在线翻译兜底，release 清单新增 `android.permission.INTERNET`；离线词库、手动导入、搜索、游戏本身仍不依赖网络。

## 初中英语离线资料（v0.5）

首页「初中英语资料」按年级 → 册 → 单元/课时进入，提供四个页签：

- **课文**：逐句中英对照、词汇/语法批注、全文大意、难句与阅读指引。点英文单词可查内置词典并发音。
- **重点讲解**：本课词汇、短语、句型、考点，以及单元写作句型和范文解析。
- **语法解释**：每册语法专题和一页速查表，离线阅读与复制。
- **课间练习**：点选即判分并显示答案、解析，统计正确率；本地保存状态仅覆盖当前页面生命周期。

`assets/materials.json` 约 4.3 MB，含 3 个年级、6 册、47 课时、163 篇课文、1,504 条词汇、41 个语法专题、440 篇范文、352 条写作句型，以及 376 道课文题和 1,152 道语法专项题。导入器不访问网络；输入相同则输出稳定，可直接重跑：

```bash
pip install lxml json5
python tools/import_materials.py \
  --source D:/build/english-materials-src \
  --out assets/materials.json
```

来源为 [1901151458-prog/english-materials](https://github.com/1901151458-prog/english-materials)，代码使用 MIT。自编文字使用 CC BY-NC-SA 4.0；教材转录（课文、词汇表、教材例句和部分语法原表）版权归人民教育出版社。本项目只用于个人学习、家庭辅导和教学教研，不得商业使用或把教材转录单独打包再分发。九年级下册来自网传电子版，仅供教师参考。App 资料首页也展示这些限制。

允许文字长按复制，但当前不打包源站 PDF，也不提供全文导出；语法按册展示，不按课时自动拆分。

## 构建与校验

```bash
cd english_learner
flutter pub get --enforce-lockfile
flutter analyze
flutter test
flutter build apk --release
```

`flutter test` 含 `test/textbook_catalog_test.dart`（出版社/年级/单元查询与多归属）、`test/importers_test.dart`（文本/CSV/JSON 解析与导出往返）、`test/translate_service_test.dart`（签名接口用可注入 mock client 覆盖成功、错误与实体解码）。

## 实际构建环境

本机工具链（安装于仓库之外，未写入仓库配置）：Flutter 3.50.3 stable（Dart 3.14.3）；Microsoft Build of OpenJDK 17.0.21.1+2；Android SDK Command-line Tools 19.0；SDK Platform 36；NDK 28.2.13676358；Build-Tools 36.0.0；Gradle Wrapper 9.5.0；AGP 9.3.1；Kotlin 2.4.20。依赖锁定于 `english_learner/pubspec.lock`。

## 发布签名

仓库**不包含**私钥、密钥密码、`key.properties`、`local.properties` 或任何令牌。`android/app/build.gradle.kts` 支持 `android/key.properties`（被 `.gitignore` 忽略）或环境变量 `RELEASE_STORE_FILE` / `RELEASE_STORE_PASSWORD` / `RELEASE_KEY_ALIAS` / `RELEASE_KEY_PASSWORD`；均未配置时退回标准 debug 签名，fork 与 CI 仍可产出可安装 APK。

## 已知限制

- kksy-s 的 xlsx 只有 `单词/英音/美音/释义`（少部分为两列无表头、无音标），**没有单元信息**，因此该来源每册统一为「全书」单元；只有 PEP 来源有真实单元划分。
- 「人教版」与「人教版PEP」在目录中并列，前者来自 kksy-s，后者来自 pep-english-words，避免不同来源的同名册互相覆盖。
- 发音依赖手机已安装的英文系统 TTS 引擎；无英文语音数据的设备无法发音。
- 在线翻译依赖网络与 MyMemory 免费额度；无网络时只会离线匹配，未匹配词标记「待翻译」。xlsx / docx 文件暂不支持直接导入，需先另存为 CSV UTF-8 或 TXT。
- Android 启动图标已替换为用户提供的原图，原图见 `english_learner/assets/icon/app_icon.jpg`；各密度 mipmap 已更新，工程无 adaptive icon 配置，无需额外前景/背景。
- 本机未连接真机；APK 通过静态包信息、签名、对齐、ZIP 校验与资源哈希验证。
- Windows 下 AGP 9 拒绝含非 ASCII 字符的项目路径，本地构建需将仓库检出到纯 ASCII 路径（CI 不受影响）。
