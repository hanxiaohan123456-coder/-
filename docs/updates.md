# 热更新与 Git 回退说明

## App 内更新流程

入口：首页右上角「设置」→「检查更新（热更新）」。

1. App 读取仓库 `main` 分支的 [`update/latest.json`](../update/latest.json)。
2. 清单里的 `versionCode` 高于当前 App 时才显示更新。
3. 点“下载并安装更新”后，APK 下载到 App 私有缓存；下载过程限制总大小并显示进度。
4. 只有文件字节数等于清单 `sizeBytes` 且实际 SHA-256 等于 `sha256` 才交给 Android 系统安装器。
5. 系统安装器还会核对 APK 的发布证书。App 使用固定的 `CN=Xiaohan Dictionary` 证书签名，因此后续版本必须用同一 keystore 签名，才能覆盖安装并保留 `user.db`、设置和背景。
6. Android 8 及以上首次使用需在系统页面允许“安装未知应用”，返回更新页后再点一次“安装更新”。

这是“下载新版本 APK 后由系统更新”，不是静默替换 Flutter/Dart 代码。它能避免 Android 禁止动态加载外部代码、签名不一致和内存中替换正在运行代码的问题，也不依赖付费热更新服务。更新检查只在用户主动打开页面时发生。

## 发布一个后续版本

1. 修改功能，并把 `english_learner/pubspec.yaml` 的 `version` 升为例如 `0.6.1+7`；同时修改 `lib/app_version.dart`。单元测试会检查两处一致。
2. 用原 release keystore 构建 APK，运行 `analyze`、`test`、`apksigner`、`zipalign` 校验。
3. 把 APK 复制到仓库 `releases/english-learner-v0.6.1.apk` 并生成 `.sha256`。
4. 修改 `update/latest.json`，填写新 `versionName`、`versionCode`、原始文件下载 URL、APK 字节数、完整 SHA-256 和中文更新说明。
5. 先在单独分支验证，再合并并 push `main`。App 读取的是 `main` 上已提交的清单和 APK；无效 URL、大小或校验值不会通过 App 内校验。

更新时间线要求先让 APK 文件可从 HTTPS 下载，再发布指向它的清单。回滚或临时撤回时，把清单恢复到上一份已验证版本；清单只向右升级，不要让 `versionCode` 倒退。

## Git 保留与回退机制

项目本身就是 Git 仓库，`main` 每个发布点都有提交和历史 APK。Git 保留的是源码与发布物的历史，不会让用户手机上的 APK 自动降级。

发现新版本问题时：

1. 用 `git log --oneline --decorate` 找到问题提交，用 `git show <commit>` 检查差异。
2. 使用 `git revert <commit>` 创建一个“撤销该改动”的新提交，不要对已经推送的 `main` 做 force push。若问题来自较早合并，先确认撤销范围。
3. 把版本升到更高的修复版（例如出问题的 `0.6.1+7` 之后发布 `0.6.2+8`），重新测试、签名构建并更新清单。Android 正常覆盖安装要求新包 `versionCode` 更高。
4. 紧急离线回退可以先备份 `user.db`，再安装仓库中的旧 APK。普通系统安装不接受更低版本；全新安装旧包通常需要先卸载，而卸载会删掉 App 私有数据。有调试环境时也可以用 `adb install -r -d` 并先备份数据，但不要把这条命令当作普通用户流程。

v0.6.0 之前的稳定基线是 Git 提交 `acd967b`（v0.5.0 发布物）。v0.6.0 功能提交之后如需整体回退，应新建 revert 提交并发布更高的修复版本，保留可审计历史。

## 校验边界

- 清单地址固定在本仓库 `main`，不接受任意 URL。
- APK 地址只接受 `raw.githubusercontent.com` 的 HTTPS `.apk`；后续若更换域名，需要代码与测试一起修改。
- 清单 SHA-256 防止损坏或传输替换；系统签名校验防止非作者 APK 覆盖安装。
- 下载到 `cache/updates/`，原生安装入口只接受该目录中的 `.apk`，并经 `FileProvider` 临时授权给系统安装器。
