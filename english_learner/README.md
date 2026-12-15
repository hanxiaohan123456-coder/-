# 晓寒词典（Flutter）— 安卓版 v0.5.0

## 一、运行与构建
```bash
flutter pub get --enforce-lockfile
flutter analyze
flutter test
flutter run                   # 手机连电脑，开启 USB 调试
flutter build apk --release   # 产物：build/app/outputs/flutter-apk/app-release.apk
```

安卓工程已配置：应用名「晓寒词典」、包名 `com.xiaohan.english_learner`、TTS 与语音识别服务查询声明，Android 11+ 发音与跟读评分可用。手机需装有英文语音引擎；语音识别依赖系统识别服务，没有时自动降级。

### Release 签名（v0.4.0 起）

正式包必须用 release keystore 签名，否则覆盖安装会报签名冲突。签名参数不提交仓库，二选一：

- 在 `english_learner/android/key.properties`（已被 gitignore）写入 `storeFile / storePassword / keyAlias / keyPassword`；
- 或在构建前设置环境变量 `RELEASE_STORE_FILE / RELEASE_STORE_PASSWORD / RELEASE_KEY_ALIAS / RELEASE_KEY_PASSWORD`。

证书应为 `CN=Xiaohan Dictionary`，SHA-256 指纹 `a6701485f6dd0fbfec4c414d9041c03ddcc6cf8389e39b13ee0f17c8b46490d4`。缺少签名配置时 Gradle 回退到 debug 签名，仅用于本地调试，不能用于覆盖安装。

## 二、词库

`assets/words.db` 含 `words` 与 `phrases` 两表，字段沿用 `word / phonetic / translation / definition / tags / exchange / frq`。原有 8 个分级标签 `primary / zk / gk / cet4 / cet6 / ky / toefl / ielts` 继续通过 `tags` 过滤，行为不变。

`assets/textbooks.json` 同时保存两套结构：

- 「出版社 → 学段/年级 → 册 → 单元」的教材词表；
- 「分类（中考/高考/四六级/考研/托福/雅思/新概念…）→ 词书 → 全书词表」。为避免 624 本词书的归属关系把 JSON 撑到几十 MB，全部词条收进一个去重词表 `vocab`，每本书只存按单词 id 排序后的 delta-varint + base64 序列，App 端按同样规则解码。

同一单词在 `words.db` 中按 word 去重，在教材/词书目录中保留多单元、多词书归属。替换词库后把 `lib/db.dart` 的 `_dictVersion` 加 1（当前 `3`）。

### 数据来源

| 来源 | 内容 | 许可 |
| --- | --- | --- |
| [kksy-s/English](https://github.com/kksy-s/English) | 328 本教材同步 xlsx（20 个出版社）+ 其余分类词书 624 本（18 个分类） | 仓库无 LICENSE，仅作学习研究导入，勿商业分发 |
| [cyforkk/pep-english-words](https://github.com/cyforkk/pep-english-words) | 人教版 PEP 小学 8 + 初中 5 + 高中 2019 七册，20 册 128 单元 | MIT |

统计（v0.4.0）：20 出版社 / 136 年级 / 326 册 / 434 单元；18 个分类 / 624 本词书；`words.db` 81,278 条去重词条（≈8.6 MB），`textbooks.json` ≈4.6 MB。v0.3.0 时为 14,180 词，本版把词书资料全部并入并按英文单词去重，新增 67,098 词。

### 重新生成

```bash
pip install openpyxl xlrd
# 在仓库外的独立目录克隆数据源
python tools/import_textbooks.py \
  --english-root ../wordlists/English \
  --pep-root ../wordlists/pep-english-words \
  --all-books-root ../wordlists/English
```

脚本可重复执行、输出稳定（`--all-books-root` 指向同一份 kksy-s/English 检出目录即可，脚本会跳过教材子目录）。原有示例词表仍由 `tools/build_db.py` 维护。

### 已知限制

- kksy-s 的 xlsx 无单元字段，该来源每册统一为「全书」单元；少部分文件（闽教/陕西/鲁教/鲁科）为两列无音标格式。
- 「人教版」（kksy-s）与「人教版PEP」（pep-english-words）并列，避免不同来源互相覆盖。
- 624 本词书按目录名归类；同名词书用「子目录 / 文件名」区分。极少数旧版 `.xls` 依赖 `xlrd`，解析失败会跳过并在脚本输出里列出。

## 三、教材词库界面

首页「教材词库（按出版社）」进入级联选择：出版社 → 年级 → 册 → 单元。选定单元后可查看词表、在单元内搜索、点右上角按钮用本单元单词进游戏。没有选择或无数据时回退到首页原有的分级词库列表。

## 四、词书分类浏览（v0.4.0）

首页「词书（分类浏览）」进入分类下拉（中考 / 高考 / 四级 / 六级 / 考研 / 托福 / 雅思 / 新概念…）→ 该分类下的词书列表（显示全书词数）→ 全书词表。词表页复用原有单元词表界面，可搜索、发音、收藏、进游戏、跟读练习。

## 五、发音跟读与打分（v0.4.0）

首页「发音跟读练习」或单元词表右上角麦克风进入：

1. 听原音（系统 TTS，可切慢速/正常）；
2. 点「开始录音（跟读）」录下自己的读音；
3. 「听我的（回放对比）」回放；
4. 「语音识别打分」调用系统语音识别，把识别文本与目标单词比对，输出 0–100 分。

评分规则：满分 100，**60 分及格**；≥90 优秀，75–89 良好，60–74 及格，<60 不及格。相似度按归一化编辑距离计算，识别结果里包含目标词（如整句朗读）记满分命中。没有语音识别服务或麦克风未授权时只保留听音/录音/回放，评分入口自动禁用并提示降级，不影响其他功能。

## 六、我的词库：手动导入 / 翻译 / 导出

底部「我的词库」入口：

- 手动输入：一行一个词，支持 `apple`、`book,书`、`go\t去`。
- 导入文件：`txt / csv / json`。CSV 可带表头（`word,translation,phonetic` 或 `单词,释义,音标`），也可无表头两列。
- 词表 JSON：App「导出」生成 `xiaohan-wordlist-v1`，可直接再导入；兼容 `{"words":[{"en":"book","zh":"书"}]}` 与字符串数组。
  ```json
  {"format":"xiaohan-wordlist-v1","name":"我的词表","words":[{"word":"apple","phonetic":"ˈæpl","translation":"苹果"}]}
  ```
- 导入词条只写入 `user.db` 的 `user_words` 表，不动只读 `assets/words.db`；可查看、删除、编辑/补写释义、导出。
- 翻译补全：先用内置词库离线匹配，匹配不到再调用免费无密钥的 MyMemory 接口；失败时保留原文标记「待翻译」，可手动补写。不需要任何 API Key。
- xlsx / docx 暂不支持，请先另存为 CSV UTF-8 / TXT。因在线翻译，Android 清单声明 `INTERNET` 权限。

## 七、单词游戏

雷霆战机 / 青蛙过河 / 单词俄罗斯方块 / 打地鼠。默认按所选分级取词；从教材单元进入时只用该单元词表。题目与选项来自同一词池，答对自动朗读。

## 八、全局搜索

顶部「搜索」同时覆盖内置词库、用户导入词与短语，英文/中文、前缀/包含均可查；结果分段展示，点击进详情可发音、收藏、写笔记。原有按学段/年级/单元的浏览入口保留不变。

## 九、初中英语资料：课文、讲解、语法与课间练习（v0.5.0）

首页「初中英语资料」进入离线资料库，按「年级 → 册 → 单元/课时」浏览。每
个课时有四个页签：

- **课文**：逐句中英对照、词汇/语法批注、全文大意、难句与阅读指引。点英文
  单词会查询内置词典；只命中一个词条时进入既有详情页，多个结果先列出候选；
  内置词典未收录时仍调用系统 TTS 发音。
- **重点讲解**：重点词汇的音标、词性和助记，课文中的短语/句型/考点，以及
  单元写作句型和范文亮点。发音与词典详情复用现有功能。
- **语法解释**：本册 41 个语法专题和六张一页速查表，逐项展开阅读、可选复制。
- **课间练习**：课文选择题和 24 套语法专项共 1,528 题。点选后立即显示对错、
  正确答案与解析，统计已答/答对数量；完成后按正确率给分，可重新作答。判分
  完全在本地进行，不记录成绩，也不需要网络或账号。

资源为 `assets/materials.json`（约 4.3 MB），由
`tools/import_materials.py` 从 [1901151458-prog/english-materials](https://github.com/1901151458-prog/english-materials)
提取。源站点使用纯静态 HTML 和 JavaScript 数据，重新生成步骤：

```bash
pip install lxml json5
python tools/import_materials.py \
  --source D:/build/english-materials-src \
  --out assets/materials.json
```

脚本不访问网络、不修改源仓库；不写入时间戳，输入相同则输出相同，可重复运行。
当前内置统计：3 个年级、6 册、47 课时、163 篇课文、1,504 条词汇、41 个语法
专题、440 篇范文与 352 条写作句型；376 道课文练习加 1,152 道专项题。

### 内容来源与许可

代码导入器本身遵守源仓库 MIT 许可。源站文字内容采用 **CC BY-NC-SA 4.0**；
教材转录（课文原文、词汇表、教材例句、部分语法原表）版权归**人民教育出版社**。
本 App 仅把这些内容用于个人学习、家庭辅导、课堂教学与教研参考，不得商业使用；
教材转录不得单独抽取、打包或再分发。九年级下册来源为网传电子版，仅供教师参考。
来源名称、许可与使用限制也写入 `materials.json`，并显示在 App 资料首页。

已知限制：资料是源站快照，不自动同步更新；语法讲解按册展示而不是逐课时拆分；
界面只内置文本，源站 PDF 未打包进 APK；中文译文和题解可复制，但不提供全文导出。

## 十、已有功能

分级词库 · 教材词库 · 词书分类 · 我的词库 · 单词详情（音标、中英释义、词形变化）· 美音/英音朗读（系统 TTS，离线）· 跟读录音与评分 · 搜索（中英文，含用户词）· 收藏（单词与短语）· 标注（掌握程度、高亮色、笔记）· 单词游戏。收藏、标注与导入词保存在独立 `user.db`，更新词库不会丢失。

## 十一、测试

`flutter test` 包含：`materials_model_test.dart`（年级/册/课时结构、来源统计、
全部题目的选项/答案/解析完整性、范文与语法速查）、`textbook_catalog_test.dart`
（四级层级查询、词书 delta-varint 编解码与多归属）、`shadow_score_test.dart`
（评分 59/60 边界、分档文案、空识别与短语评分）、`importers_test.dart`
（文本/CSV/JSON 解析与导出往返）、`translate_service_test.dart`（mock client
覆盖成功/错误与实体解码）以及原有模型测试。
