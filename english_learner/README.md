# 晓寒词典（Flutter）— 安卓版 v0.1

## 一、第一次运行
```bash
flutter create --org com.example --project-name english_learner --platforms=android .
# 上面命令会补全 android/ 目录，不会覆盖已有的 lib/ 与 pubspec.yaml
flutter pub get
flutter run            # 手机连电脑，开启 USB 调试
flutter build apk --release   # 打包 APK：build/app/outputs/flutter-apk/app-release.apk
```

## 二、必改两处（安卓）
**1) 桌面显示名称改为「晓寒词典」**：编辑 `android/app/src/main/AndroidManifest.xml`，把 `<application` 里的 `android:label="english_learner"` 改成 `android:label="晓寒词典"`。也可以直接运行：
```bash
sed -i 's/android:label="[^"]*"/android:label="晓寒词典"/' android/app/src/main/AndroidManifest.xml
```

**2) 发音声明**
编辑 `android/app/src/main/AndroidManifest.xml`，在 `<manifest>` 里、`<application>` 之前加入：
```xml
<queries>
  <intent><action android:name="android.intent.action.TTS_SERVICE"/></intent>
</queries>
```
手机需装有英文语音引擎（多数手机自带 Google 文字转语音）。

## 三、换成完整词库
当前 `assets/words.db` 只有 25 个示例词。导入完整词库：
```bash
# 1) 下载 ECDICT 的 ecdict.csv：https://github.com/skywind3000/ECDICT
# 2) 准备 primary.txt（小学词表，每行一个单词，可按你们教材整理）
python3 tools/build_db.py --ecdict ecdict.csv --primary primary.txt --phrases my_phrases.csv
# 3) 把 lib/db.dart 里的 _dictVersion 加 1，重新打包
```
说明：ECDICT 自带 初中/高中/四六级/考研/托福/雅思 标签；**小学没有官方标签，需要自备词表**。

## 四、单词游戏（底部“游戏”标签）
- ✈️ 雷霆战机：看中文，左右拖动战机，击落写着正确英文的敌机
- 🐸 青蛙过河：选对单词跳一步，连跳 10 步过河
- 🧱 单词俄罗斯方块：消行后弹出单词题，答对 +200 分，答错底部升起方块行
- 🐹 大地鼠：看中文，点击举着正确单词的地鼠
可在游戏页选择词库（小学/初中/…），题目和选项都取自该词库，答对会自动朗读单词。

## 五、已有功能
分级词库 · 单词详情（音标、中英释义、词形变化）· 美音/英音朗读（系统TTS，离线）· 搜索（中英文）· 收藏（单词与短语）· 标注（掌握程度、高亮色、笔记）。收藏和标注存在独立的 user.db，更新词库不会丢。

## 六、后续多端
- iOS / macOS：同一套代码，在 Mac 上 `flutter create --platforms=ios,macos .` 后打包
- Windows：`--platforms=windows`，并加 `sqflite_common_ffi` 初始化
- 鸿蒙：使用 OpenHarmony 版 Flutter 适配，插件（sqflite、flutter_tts）需确认鸿蒙支持
