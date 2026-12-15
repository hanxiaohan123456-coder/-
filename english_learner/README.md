# 晓寒词典（Flutter）— 安卓版 v0.3.0

## 一、运行与构建
```bash
flutter pub get --enforce-lockfile
flutter analyze
flutter test
flutter run                   # 手机连电脑，开启 USB 调试
flutter build apk --release   # 产物：build/app/outputs/flutter-apk/app-release.apk
```

安卓工程已配置：应用名「晓寒词典」、包名 `com.xiaohan.english_learner`、TTS 服务查询声明，Android 11+ 发音可用。手机需装有英文语音引擎。

## 二、词库

`assets/words.db` 含 `words` 与 `phrases` 两表，字段沿用 `word / phonetic / translation / definition / tags / exchange / frq`。原有 8 个分级标签 `primary / zk / gk / cet4 / cet6 / ky / toefl / ielts` 继续通过 `tags` 过滤，行为不变。

v0.2.0 起新增 `assets/textbooks.json`，按「出版社 → 学段/年级 → 册 → 单元」组织两套开源教材词库；同一单词在 `words.db` 中按 word 去重，在教材目录中保留多单元/多出版社归属。替换词库后把 `lib/db.dart` 的 `_dictVersion` 加 1（当前 `2`）。

### 数据来源

| 来源 | 内容 | 许可 |
| --- | --- | --- |
| [kksy-s/English](https://github.com/kksy-s/English) | 328 本教材同步 xlsx，20 个出版社 | 仓库无 LICENSE，仅作学习研究导入，勿商业分发 |
| [cyforkk/pep-english-words](https://github.com/cyforkk/pep-english-words) | 人教版 PEP 小学 8 + 初中 5 + 高中 2019 七册，20 册 128 单元 | MIT |

统计：20 出版社 / 136 年级 / 326 册 / 434 单元 / 14,180 个去重词条。`words.db` ≈ 1.6 MB，`textbooks.json` ≈ 0.8 MB。

### 重新生成

```bash
pip install openpyxl
# 在仓库外的独立目录克隆两个数据源
python tools/import_textbooks.py \
  --english-root ../wordlists/English \
  --pep-root ../wordlists/pep-english-words
```

脚本可重复执行、输出稳定。原有示例词表仍由 `tools/build_db.py` 维护。

### 已知限制

- kksy-s 的 xlsx 无单元字段，该来源每册统一为「全书」单元；少部分文件（闽教/陕西/鲁教/鲁科）为两列无音标格式。
- 「人教版」（kksy-s）与「人教版PEP」（pep-english-words）并列，避免不同来源互相覆盖。

## 三、教材词库界面

首页「教材词库（按出版社）」进入级联选择：出版社 → 年级 → 册 → 单元。选定单元后可查看词表、在单元内搜索、点右上角按钮用本单元单词进游戏。没有选择或无数据时回退到首页原有的分级词库列表。

## 四、我的词库：手动导入 / 翻译 / 导出

底部「我的词库」入口：

- 手动输入：一行一个词，支持 `apple`、`book,书`、`go\t去`。
- 导入文件：`txt / csv / json`。CSV 可带表头（`word,translation,phonetic` 或 `单词,释义,音标`），也可无表头两列。
- 词表 JSON：App「导出」生成 `xiaohan-wordlist-v1`，可直接再导入；兼容 `{"words":[{"en":"book","zh":"书"}]}` 与字符串数组。
  ```json
  {"format":"xiaohan-wordlist-v1","name":"我的词表","words":[{"word":"apple","phonetic":"ˈæpl","translation":"苹果"}]}
  ```
- 导入词条只写入 `user.db` 的 `user_words` 表，不动只读 `assets/words.db`；可查看、删除、编辑/补写释义、导出。
- 翻译补全：先用内置词库离线匹配，匹配不到再调用免费无密钥的 MyMemory 接口；失败时保留原文标记「待翻译」，可手动补写。不需要任何 API Key。
- xlsx / docx 暂不支持，请先另存为 CSV UTF-8 / TXT。因在线翻译，Android 清单新增 `INTERNET` 权限。

## 五、单词游戏

雷霆战机 / 青蛙过河 / 单词俄罗斯方块 / 大地鼠。默认按所选分级取词；从教材单元进入时只用该单元词表。题目与选项来自同一词池，答对自动朗读。

## 六、全局搜索

顶部「搜索」同时覆盖内置词库、用户导入词与短语，英文/中文、前缀/包含均可查；结果分段展示，点击进详情可发音、收藏、写笔记。原有按学段/年级/单元的浏览入口保留不变。

## 七、已有功能

分级词库 · 教材词库 · 我的词库 · 单词详情（音标、中英释义、词形变化）· 美音/英音朗读（系统 TTS，离线）· 搜索（中英文，含用户词）· 收藏（单词与短语）· 标注（掌握程度、高亮色、笔记）。收藏、标注与导入词保存在独立 `user.db`，更新词库不会丢失。

## 八、测试

`flutter test` 包含：`textbook_catalog_test.dart`（四级层级查询与多归属）、`importers_test.dart`（文本/CSV/JSON 解析与导出往返）、`translate_service_test.dart`（mock client 覆盖成功/错误/实体解码）以及原有模型测试。
