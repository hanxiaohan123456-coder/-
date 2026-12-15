import 'dart:convert';

const String updateManifestUrl =
    'https://raw.githubusercontent.com/hanxiaohan123456-coder/-/main/update/latest.json';

class UpdateManifest {
  final String versionName;
  final int versionCode;
  final String apkUrl;
  final String sha256;
  final int sizeBytes;
  final String notes;

  const UpdateManifest({
    required this.versionName,
    required this.versionCode,
    required this.apkUrl,
    required this.sha256,
    required this.sizeBytes,
    required this.notes,
  });

  factory UpdateManifest.parse(String source) {
    final map = jsonDecode(source);
    if (map is! Map<String, dynamic>) {
      throw const FormatException('更新清单不是 JSON 对象');
    }
    final versionName = map['versionName'];
    final versionCode = map['versionCode'];
    final apkUrl = map['apkUrl'];
    final checksum = map['sha256'];
    final size = map['sizeBytes'];
    final notes = map['notes'];
    if (versionName is! String ||
        !RegExp(r'^\d+\.\d+\.\d+$').hasMatch(versionName)) {
      throw const FormatException('更新版本号格式无效');
    }
    if (versionCode is! int || versionCode <= 0) {
      throw const FormatException('更新版本代码无效');
    }
    if (apkUrl is! String) throw const FormatException('缺少 APK 下载地址');
    final uri = Uri.tryParse(apkUrl);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host != 'raw.githubusercontent.com' ||
        !uri.path.endsWith('.apk')) {
      throw const FormatException('APK 地址必须是本仓库的 HTTPS .apk 文件');
    }
    if (checksum is! String || !RegExp(r'^[0-9a-f]{64}$').hasMatch(checksum)) {
      throw const FormatException('缺少有效的 SHA-256 校验值');
    }
    if (size is! int || size <= 0 || size > 300 * 1024 * 1024) {
      throw const FormatException('APK 大小无效');
    }
    if (notes is! String) throw const FormatException('缺少更新说明');
    return UpdateManifest(
      versionName: versionName,
      versionCode: versionCode,
      apkUrl: apkUrl,
      sha256: checksum,
      sizeBytes: size,
      notes: notes.trim(),
    );
  }

  bool isNewerThan(int currentVersionCode) => versionCode > currentVersionCode;
}
