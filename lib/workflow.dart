import 'dart:io';
import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:http/http.dart' as http;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import 'package:xterm/xterm.dart';
import 'package:flutter_pty/flutter_pty.dart';

import 'package:path_provider/path_provider.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:wakelock_plus/wakelock_plus.dart';

import 'constants/defaults.dart';
import 'core/webview_scripts.dart';
import 'fullScreenWebPage.dart';
import 'l10n/app_localizations.dart';

//用户在初始化/升级时选择的Trilium安装包来源
class TriliumSelection {
  final String kind; // url / file
  final String? url;
  final String? filePath;
  final String? name;

  const TriliumSelection.online(this.url, {this.name})
      : kind = 'url',
        filePath = null;

  const TriliumSelection.local(this.filePath, this.name)
      : kind = 'file',
        url = null;
}

//系统文件选择器返回的本地安装包：path 为复制后的目标路径，name 为用户所选文件的原始名称
class PickedTriliumPackage {
  final String path;
  final String name;

  const PickedTriliumPackage(this.path, this.name);
}

class Util {

  static Future<void> copyAsset(String src, String dst) async {
    await File(dst).writeAsBytes((await rootBundle.load(src)).buffer.asUint8List());
  }
  static Future<void> copyAsset2(String src, String dst) async {
    ByteData data = await rootBundle.load(src);
    await File(dst).writeAsBytes(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
  }
  static void createDirFromString(String dir) {
    Directory.fromRawPath(const Utf8Encoder().convert(dir)).createSync(recursive: true);
  }

  static Future<int> execute(String str) async {
    Pty pty = Pty.start(
      "/system/bin/sh"
    );
    pty.write(const Utf8Encoder().convert("$str\nexit \$?\n"));
    return await pty.exitCode;
  }

  static void termWrite(String str) {
    G.termPtys[G.currentContainer]!.pty.write(const Utf8Encoder().convert("$str\n"));
  }

  //打开系统文件选择器，把用户选择的安装包复制到destPath，返回该路径和原始文件名；取消时返回null
  static Future<PickedTriliumPackage?> pickTriliumPackage(
      String destPath) async {
    final result = await D.androidChannel.invokeMapMethod<String, dynamic>(
      "pickTriliumPackage",
      {"destPath": destPath},
    );
    if (result == null) {
      return null;
    }
    final String? path = result["path"] as String?;
    if (path == null || path.isEmpty) {
      return null;
    }
    final String? rawName = (result["name"] as String?)?.trim();
    final String name = (rawName == null || rawName.isEmpty)
        ? path.split('/').last
        : rawName;
    return PickedTriliumPackage(path, name);
  }

  static final LocalAuthentication auth = LocalAuthentication();

  static Future<bool> authenticate() async {
    try {
      final bool canAuthenticateWithBiometrics = await auth.canCheckBiometrics;
      final bool canAuthenticate = canAuthenticateWithBiometrics || await auth.isDeviceSupported();
      if (!canAuthenticate) return true;

      final l10n = AppLocalizations.of(G.homePageStateContext)!;

      return await auth.authenticate(
        localizedReason: l10n.biometricUnlockReason,
        authMessages: <AuthMessages>[
          AndroidAuthMessages(
            signInTitle: l10n.biometricRequiredTitle,
            biometricHint: l10n.biometricHint,
            biometricNotRecognized: l10n.biometricNotRecognized,
            biometricSuccess: l10n.biometricSuccess,
            cancelButton: l10n.cancel,
            deviceCredentialsRequiredTitle: l10n.biometricRequiredTitle,
            deviceCredentialsSetupDescription: l10n.deviceCredentialsSetupDescription,
            goToSettingsButton: l10n.biometricGoToSettingsButton,
            goToSettingsDescription: l10n.biometricSettingsDescription,
          ),
        ],
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: false,
          useErrorDialogs: true,
        ),
      );
    } on PlatformException catch (e) {
      debugPrint(e.toString());
      return false;
    }
  }



  //所有key
  //int defaultContainer = 0: 默认启动第0个容器
  //bool autoLaunchGUI = true: 是否自动启动图形界面并跳转
  //String lastDate: 上次启动软件的日期，yyyy-MM-dd
  //bool isTerminalWriteEnabled = false
  //bool isTerminalCommandsEnabled = false 
  //int termMaxLines = 4095 终端最大行数
  //double termFontScale = 1 终端字体大小
  //bool isStickyKey = true 终端ctrl, shift, alt键是否粘滞
  //bool reinstallBootstrap = false 下次启动是否重装引导包
  //bool reinstallTrilium = false 下次启动是否重装/升级Trilium
  //bool wakelock = false 屏幕常亮
  //bool autoDetectPort = false 自动检测Trilium实际使用的端口并打开对应地址
  //bool isBackButtonCloseEnabled = true 按返回键时优先关闭网页内的弹窗和菜单
  //bool isTerminalMaskEnabled = true 启动后是否默认显示遮罩动画
  //? int bootstrapVersion: 启动包版本
  //String[] containersInfo: 所有容器信息(json)
  //{name, boot:"\$DATA_DIR/bin/proot ...", appStartCommand:"...", webUrl:"...", commands:[{name:"更新和升级", command:"apt update -y && apt upgrade -y"},
  // bind:[{name:"U盘", src:"/storage/xxxx", dst:"/media/meow"}]...]}
  //TODO: 这么写还是不对劲，有空改成类试试？
  static dynamic getGlobal(String key) {
    bool b = G.prefs.containsKey(key);
    switch (key) {
      case "defaultContainer" : return b ? G.prefs.getInt(key)! : (value){G.prefs.setInt(key, value); return value;}(0);
      case "autoLaunchGUI" : return b ? G.prefs.getBool(key)! : (value){G.prefs.setBool(key, value); return value;}(true);
      case "lastDate" : return b ? G.prefs.getString(key)! : (value){G.prefs.setString(key, value); return value;}("1970-01-01");
      case "isTerminalWriteEnabled" : return b ? G.prefs.getBool(key)! : (value){G.prefs.setBool(key, value); return value;}(false);
      case "isTerminalMaskEnabled" : return b ? G.prefs.getBool(key)! : (value){G.prefs.setBool(key, value); return value;}(true);
      case "isTerminalCommandsEnabled" : return b ? G.prefs.getBool(key)! : (value){G.prefs.setBool(key, value); return value;}(false);
      case "termMaxLines" : return b ? G.prefs.getInt(key)! : (value){G.prefs.setInt(key, value); return value;}(4095);
      case "termFontScale" : return b ? G.prefs.getDouble(key)! : (value){G.prefs.setDouble(key, value); return value;}(1.0);
      case "isStickyKey" : return b ? G.prefs.getBool(key)! : (value){G.prefs.setBool(key, value); return value;}(true);
      case "reinstallBootstrap" : return b ? G.prefs.getBool(key)! : (value){G.prefs.setBool(key, value); return value;}(false);
      case "reinstallTrilium" : return b ? G.prefs.getBool(key)! : (value){G.prefs.setBool(key, value); return value;}(false);
      case "wakelock" : return b ? G.prefs.getBool(key)! : (value){G.prefs.setBool(key, value); return value;}(false);
      case "autoDetectPort" : return b ? G.prefs.getBool(key)! : (value){G.prefs.setBool(key, value); return value;}(false);
      case "locale" : return b ? G.prefs.getString(key) : null;
      case "isPrivacyBlurEnabled" : return b ? G.prefs.getBool(key)! : (value){G.prefs.setBool(key, value); return value;}(false);
      case "isBiometricUnlockEnabled" : return b ? G.prefs.getBool(key)! : (value){G.prefs.setBool(key, value); return value;}(false);
      case "isBiometricOnlyOnStart" : return b ? G.prefs.getBool(key)! : (value){G.prefs.setBool(key, value); return value;}(false);
      //图片插入压缩: 0=原图, 1=标准(默认), 2=小体积
      case "imageCompressMode" : return b ? G.prefs.getInt(key)! : (value){G.prefs.setInt(key, value); return value;}(1);
      //图片插入格式: 0=原始JPG(默认), 1=WebP
      case "imageFormat" : return b ? G.prefs.getInt(key)! : (value){G.prefs.setInt(key, value); return value;}(0);
      //分享链接默认剪藏方式: 0=仅链接, 1=剪藏全文, 2=记住上次选择(默认)
      case "shareClipModeDefault" : return b ? G.prefs.getInt(key)! : (value){G.prefs.setInt(key, value); return value;}(2);
      //上次在分享面板中选择的剪藏方式: 0=仅链接(默认), 1=剪藏全文
      case "shareClipModeLast" : return b ? G.prefs.getInt(key)! : (value){G.prefs.setInt(key, value); return value;}(0);
      //按安卓返回键时优先关闭网页内的弹窗和菜单
      case "isBackButtonCloseEnabled" : return b ? G.prefs.getBool(key)! : (value){G.prefs.setBool(key, value); return value;}(true);
      case "statusBarColorMode" : return b ? G.prefs.getString(key)! : (value){G.prefs.setString(key, value); return value;}(StatusBarMode.system);
      case "statusBarHideText" : return b ? G.prefs.getBool(key)! : (value){G.prefs.setBool(key, value); return value;}(false);
      case "statusBarCustomColor" : return b ? G.prefs.getInt(key)! : (value){G.prefs.setInt(key, value); return value;}(0xFF1976D2);
      case "containersInfo" : return G.prefs.getStringList(key)!;
    }
  }

  static dynamic getCurrentProp(String key) {
    dynamic m = jsonDecode(Util.getGlobal("containersInfo")[G.currentContainer]);
    if (m.containsKey(key)) {
      return m[key];
    }
    switch (key) {
      case "boot" : return (value){addCurrentProp(key, value); return value;}(D.boot);
      case "appStartCommand" : return (value){addCurrentProp(key, value); return value;}(D.triliumStartCommand);
      // Trilium homepage
      case "webUrl" : return (value){addCurrentProp(key, value); return value;}(D.webUrl);
      // 用于把分享内容写入 Trilium 的 ETAPI token
      case "etapiToken" : return (value){addCurrentProp(key, value); return value;}("");
    }
  }

  //用来设置name, boot, webUrl等
  static Future<void> setCurrentProp(String key, dynamic value) async {
    await G.prefs.setStringList("containersInfo",
      Util.getGlobal("containersInfo")..setAll(G.currentContainer,
        [jsonEncode((jsonDecode(
          Util.getGlobal("containersInfo")[G.currentContainer]
        ))..update(key, (v) => value))]
      )
    );
  }

  //用来添加不存在的key等
  static Future<void> addCurrentProp(String key, dynamic value) async {
    await G.prefs.setStringList("containersInfo",
      Util.getGlobal("containersInfo")..setAll(G.currentContainer,
        [jsonEncode((jsonDecode(
          Util.getGlobal("containersInfo")[G.currentContainer]
        ))..addAll({key : value}))]
      )
    );
  }

  //限定字符串在min和max之间, 给文本框的validator
  static String? validateBetween(String? value, int min, int max, Function opr) {
    if (value == null || value.isEmpty) {
      return AppLocalizations.of(G.homePageStateContext)!.enterNumber;
    }
    int? parsedValue = int.tryParse(value);
    if (parsedValue == null) {
      return AppLocalizations.of(G.homePageStateContext)!.enterValidNumber;
    }
    if (parsedValue < min || parsedValue > max) {
      return AppLocalizations.of(G.homePageStateContext)!.enterNumberBetween(min, max);
    }
    opr();
    return null;
  }

  static Future<bool> isXServerReady(String host, int port, {int timeoutSeconds = 5}) async {
    try {
      final socket = await Socket.connect(host, port, timeout: Duration(seconds: timeoutSeconds));
      await socket.close();
      return true;
    } catch (e) {
      return false;
    }
  }

  static Future<void> waitForXServer() async {
    const host = '127.0.0.1';
    const port = 7897;
    
    while (true) {
      bool isReady = await isXServerReady(host, port);
      await Future.delayed(Duration(seconds: 1));
      if (isReady) {
        return;
      }
    }
  }

  static String getl10nText(String key, BuildContext context) {
    switch (key) {
      case 'projectUrl':
        return AppLocalizations.of(context)!.projectUrl;
      case 'issueUrl':
        return AppLocalizations.of(context)!.issueUrl;
      case 'discussionUrl':
        return AppLocalizations.of(context)!.discussionUrl;
      default:
        return AppLocalizations.of(context)!.projectUrl;
    }
  }


  //生成注入网页的图片压缩脚本, 在 Trilium 读取 <input type=file> 前用 canvas 缩放并重新编码
  //相机拍照和从相册选择的图片都会经过这里, 有效减小插入图片的体积
  //脚本始终注入, 从 window.__pocketCompressConfig 读取最新配置, 因此设置修改后可立即生效
  static Map<String, dynamic> imageCompressConfig() {
    final int mode = getGlobal("imageCompressMode") as int;
    final int format = (getGlobal("imageFormat") as int?) ?? 0;
    late int maxDim;
    late double quality;
    switch (mode) {
      case 2:
        maxDim = 1280;
        quality = 0.60;
        break;
      case 1:
      default:
        maxDim = 1920;
        quality = 0.75;
        break;
    }
    if (mode <= 0) {
      maxDim = 1920;
      quality = 0.85;
    }
    return {
      'webp': format == 1,
      'compressOn': mode > 0,
      'maxDim': maxDim,
      'quality': quality,
      'minBytes': 200 * 1024,
    };
  }

  //把当前设置推送到已加载的 WebView, 让修改立即生效
  static Future<void> applyImageCompressConfig() async {
    final controller = G.controller;
    if (controller == null) return;
    final cfg = imageCompressConfig();
    final js = 'window.__pocketCompressConfig = {webp: ${cfg['webp']}, compressOn: ${cfg['compressOn']}, maxDim: ${cfg['maxDim']}, quality: ${cfg['quality']}, minBytes: ${cfg['minBytes']}};';
    try {
      await controller.evaluateJavascript(source: js);
    } catch (e) {
      debugPrint("推送图片压缩配置失败: $e");
    }
  }

  static String buildImageCompressUserScript() {
    final cfg = imageCompressConfig();
    return """
(function () {
  if (window.__pocketImgCompress) return;
  window.__pocketImgCompress = true;
  var CFG = {webp: ${cfg['webp']}, compressOn: ${cfg['compressOn']}, maxDim: ${cfg['maxDim']}, quality: ${cfg['quality']}, minBytes: ${cfg['minBytes']}};

  function getCfg() {
    var c = window.__pocketCompressConfig;
    if (c && typeof c === 'object') {
      return {
        webp: c.webp === undefined ? CFG.webp : c.webp,
        compressOn: c.compressOn === undefined ? CFG.compressOn : c.compressOn,
        maxDim: c.maxDim === undefined ? CFG.maxDim : c.maxDim,
        quality: c.quality === undefined ? CFG.quality : c.quality,
        minBytes: c.minBytes === undefined ? CFG.minBytes : c.minBytes
      };
    }
    return CFG;
  }

  function isProcessable(f) {
    return f && (f.type === 'image/jpeg' || f.type === 'image/jpg');
  }

  function shouldProcess(f, cfg) {
    if (!isProcessable(f)) return false;
    if (cfg.webp) return true;
    return cfg.compressOn && f.size > cfg.minBytes;
  }

  function convert(file) {
    return new Promise(function (resolve) {
      var cfg = getCfg();
      var url = URL.createObjectURL(file);
      var img = new Image();
      img.onload = function () {
        try {
          var w = img.naturalWidth || img.width;
          var h = img.naturalHeight || img.height;
          if (!w || !h) { URL.revokeObjectURL(url); resolve(file); return; }
          var scale = cfg.compressOn ? Math.min(1, cfg.maxDim / Math.max(w, h)) : 1;
          var tw = Math.max(1, Math.round(w * scale));
          var th = Math.max(1, Math.round(h * scale));
          var canvas = document.createElement('canvas');
          canvas.width = tw;
          canvas.height = th;
          var ctx = canvas.getContext('2d');
          ctx.drawImage(img, 0, 0, tw, th);
          var mime = cfg.webp ? 'image/webp' : 'image/jpeg';
          var ext = cfg.webp ? 'webp' : 'jpg';
          canvas.toBlob(function (blob) {
            URL.revokeObjectURL(url);
            if (!blob) { resolve(file); return; }
            if (!cfg.webp && blob.size >= file.size) { resolve(file); return; }
            var name = file.name || ('image.' + ext);
            var dot = name.lastIndexOf('.');
            if (dot > 0) name = name.substring(0, dot);
            name = name + '.' + ext;
            try {
              resolve(new File([blob], name, { type: mime, lastModified: Date.now() }));
            } catch (e) { resolve(file); }
          }, mime, cfg.quality);
        } catch (e) { URL.revokeObjectURL(url); resolve(file); }
      };
      img.onerror = function () { URL.revokeObjectURL(url); resolve(file); };
      img.src = url;
    });
  }

  window.addEventListener('change', function (e) {
    var input = e.target;
    if (!input || input.tagName !== 'INPUT' || input.type !== 'file') return;
    if (input.getAttribute('data-pocket-compressed') === '1') {
      input.removeAttribute('data-pocket-compressed');
      return;
    }
    var files = Array.prototype.slice.call(input.files || []);
    if (!files.length) return;
    var need = false;
    var cfg = getCfg();
    for (var i = 0; i < files.length; i++) {
      if (shouldProcess(files[i], cfg)) { need = true; break; }
    }
    if (!need) return;
    e.stopImmediatePropagation();
    e.preventDefault();
    e.stopPropagation();
    Promise.all(files.map(function (f) {
      return shouldProcess(f, cfg) ? convert(f) : f;
    })).then(function (out) {
      try {
        var dt = new DataTransfer();
        out.forEach(function (f) { dt.items.add(f); });
        input.files = dt.files;
      } catch (err) {}
      input.setAttribute('data-pocket-compressed', '1');
      input.dispatchEvent(new Event('change', { bubbles: true }));
    }).catch(function () {
      input.setAttribute('data-pocket-compressed', '1');
      input.dispatchEvent(new Event('change', { bubbles: true }));
    });
  }, true);
})();
""";
  }

  //把返回键处理开关推送到已加载的 WebView, 让设置修改后立即生效
  static Future<void> applyBackButtonCloseConfig() async {
    final controller = G.controller;
    if (controller == null) return;
    final enabled = getGlobal("isBackButtonCloseEnabled") as bool;
    final js = 'window.__triliumBackCloseSetEnabled && window.__triliumBackCloseSetEnabled($enabled);';
    try {
      await controller.evaluateJavascript(source: js);
    } catch (e) {
      debugPrint("推送返回键关闭弹窗配置失败: $e");
    }
  }

  //按安卓返回键时优先关闭网页内的弹窗和菜单, 没有弹窗时保持原有返回行为
  static String buildBackButtonCloseUserScript() {
    final enabled = getGlobal("isBackButtonCloseEnabled") as bool;
    return WebViewScripts.get(
      'back_button_close.js',
      replacements: {'__BACK_CLOSE_ENABLED__': enabled.toString()},
    );
  }

  static Color statusBarCustomColor() {
    return Color(G.statusBarCustomColor.value);
  }

  static bool statusBarIsDark(String mode, Brightness brightness, Color customColor) {
    switch (mode) {
      case StatusBarMode.dark:
        return true;
      case StatusBarMode.custom:
        return ThemeData.estimateBrightnessForColor(customColor) == Brightness.dark;
      case StatusBarMode.system:
        return brightness == Brightness.dark;
      default:
        return false;
    }
  }

  static SystemUiOverlayStyle statusBarOverlayStyle(
    String mode,
    Brightness brightness,
    Color customColor,
  ) {
    final bool isDark = statusBarIsDark(mode, brightness, customColor);
    final Color backgroundColor = mode == StatusBarMode.custom
        ? customColor
        : (isDark ? Colors.black : Colors.white);
    return SystemUiOverlayStyle(
      statusBarColor: backgroundColor,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
    );
  }

  static Color? statusBarOverlayColor(String mode, Color surface, Color customColor) {
    switch (mode) {
      case StatusBarMode.light:
        return Colors.white;
      case StatusBarMode.dark:
        return Colors.black;
      case StatusBarMode.system:
        return surface;
      case StatusBarMode.custom:
        return customColor;
      default:
        return null;
    }
  }

  static Future<void> setStatusBarColorMode(String mode) async {
    await G.prefs.setString("statusBarColorMode", mode);
    G.statusBarColorMode.value = mode;
    await applyStatusBarMode();
  }

  static Future<void> setStatusBarHideText(bool hide) async {
    await G.prefs.setBool("statusBarHideText", hide);
    G.statusBarHideText.value = hide;
    await applyStatusBarMode();
  }

  static Future<void> setStatusBarCustomColor(Color color) async {
    final int value = color.toARGB32();
    await G.prefs.setInt("statusBarCustomColor", value);
    G.statusBarCustomColor.value = value;
    await applyStatusBarMode();
  }

  static Future<void> applyStatusBarMode() async {
    final String mode = G.statusBarColorMode.value;
    final bool isDark = statusBarIsDark(
      mode,
      PlatformDispatcher.instance.platformBrightness,
      statusBarCustomColor(),
    );
    try {
      await D.androidChannel.invokeMethod("setStatusBarMode", {
        "hidden": G.statusBarHideText.value,
        "lightIcons": isDark,
      });
    } catch (e) {
      debugPrint("设置状态栏失败: $e");
    }
  }

  static Future<void> clearAppCache() async {
    try {
      // 1. 清除临时目录（内部缓存 + WebView 等大部分缓存都在这里）
      final tempDir = await getTemporaryDirectory();
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }

      // 2. 清除外部缓存目录（Android/data/<package>/cache）
      final externalCacheDir = await getExternalCacheDirectories();
      if (externalCacheDir != null) {
        for (var dir in externalCacheDir) {
          if (dir.existsSync()) {
            dir.deleteSync(recursive: true);
          }
        }
      }

      // 3. 额外强制清理 InAppWebView 的缓存（你之前的问题根源）
      await InAppWebViewController.clearAllCache(includeDiskFiles: true);
      final cookieManager = CookieManager.instance();
      await cookieManager.deleteAllCookies();
      await cookieManager.removeSessionCookies();

      debugPrint("App 缓存清理完成");
    } catch (e) {
      debugPrint("清理缓存失败: $e");
    }
  }

  static String _getLangLabel(String langKey, BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    switch (langKey) {
      case 'zh-only':
        return l10n.versionLangZhOnly;
      case 'en-only':
        return l10n.versionLangEnOnly;
      case 'multi':
        return l10n.versionLangMulti;
      default:
        return '';
    }
  }

}

//来自xterms关于操作ctrl, shift, alt键的示例
//这个类应该只能有一个实例G.keyboard
class VirtualKeyboard extends TerminalInputHandler with ChangeNotifier {
  final TerminalInputHandler _inputHandler;

  VirtualKeyboard(this._inputHandler);

  bool _ctrl = false;

  bool get ctrl => _ctrl;

  set ctrl(bool value) {
    if (_ctrl != value) {
      _ctrl = value;
      notifyListeners();
    }
  }

  bool _shift = false;

  bool get shift => _shift;

  set shift(bool value) {
    if (_shift != value) {
      _shift = value;
      notifyListeners();
    }
  }

  bool _alt = false;

  bool get alt => _alt;

  set alt(bool value) {
    if (_alt != value) {
      _alt = value;
      notifyListeners();
    }
  }

  @override
  String? call(TerminalKeyboardEvent event) {
    final ret = _inputHandler.call(event.copyWith(
      ctrl: event.ctrl || _ctrl,
      shift: event.shift || _shift,
      alt: event.alt || _alt,
    ));
    G.maybeCtrlJ = event.key.name == "keyJ"; //这个是为了稍后区分按键到底是Enter还是Ctrl+J
    if (!(Util.getGlobal("isStickyKey") as bool)) {
      G.keyboard.ctrl = false;
      G.keyboard.shift = false;
      G.keyboard.alt = false;
    }
    return ret;
  }
}

//一个结合terminal和pty的类
class TermPty {
  late final Terminal terminal;
  late final Pty pty;

  TermPty() {
    terminal = Terminal(inputHandler: G.keyboard, maxLines: Util.getGlobal("termMaxLines") as int);
    pty = Pty.start(
      "/system/bin/sh",
      workingDirectory: G.dataPath,
      columns: terminal.viewWidth,
      rows: terminal.viewHeight,
    );
    pty.output
        .cast<List<int>>()
        .transform(const Utf8Decoder())
        .listen(terminal.write);
    pty.exitCode.then((code) {
      terminal.write('the process exited with exit code $code');
      if (code == 0) {
        SystemChannels.platform.invokeMethod("SystemNavigator.pop");
      }
      //Signal 9 hint
      if (code == -9) {
        D.androidChannel.invokeMethod("launchSignal9Page", {});
      }
    });
    terminal.onOutput = (data) {
      if (!(Util.getGlobal("isTerminalWriteEnabled") as bool)) {
        return;
      }
      //由于对回车的处理似乎存在问题，所以拿出来单独处理
      data.split("").forEach((element) {
        if (element == "\n" && !G.maybeCtrlJ) {
          terminal.keyInput(TerminalKey.enter);
          return;
        }
        G.maybeCtrlJ = false;
        pty.write(const Utf8Encoder().convert(element));
      });
    };
    terminal.onResize = (w, h, pw, ph) {
      pty.resize(h, w);
    };
  }

}

// Global variables
class PrivacyBlurOverlay extends StatelessWidget {
  final bool show;

  const PrivacyBlurOverlay({super.key, required this.show});

  @override
  Widget build(BuildContext context) {
    if (!show) return const SizedBox.shrink();
    return Positioned.fill(
      child: Container(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: Stack(
          children: [
            Center(
              child: FractionallySizedBox(
                widthFactor: 0.3,
                child: Image.asset("images/icon.png", opacity: const AlwaysStoppedAnimation(0.5)),
              ),
            ),
            BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: Container(color: Colors.transparent),
            ),
          ],
        ),
      ),
    );
  }
}

class AppLifecycleOverlay extends StatefulWidget {
  final Widget child;
  const AppLifecycleOverlay({super.key, required this.child});

  @override
  State<AppLifecycleOverlay> createState() => _AppLifecycleOverlayState();
}

class _AppLifecycleOverlayState extends State<AppLifecycleOverlay> with WidgetsBindingObserver {
  bool _isResumed = true;
  bool _isAuthenticated = true;
  bool _isAuthenticating = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (Util.getGlobal("isBiometricUnlockEnabled") as bool) {
      _isAuthenticated = false;
      _doAuthentication();
    }
  }

  Future<void> _doAuthentication() async {
    if (_isAuthenticating) return;
    _isAuthenticating = true;
    bool authenticated = await Util.authenticate();
    if (mounted) {
      setState(() {
        _isAuthenticated = authenticated;
        _isAuthenticating = false;
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      setState(() {
        _isResumed = true;
      });
      if (Util.getGlobal("isBiometricUnlockEnabled") as bool && !_isAuthenticated && !_isAuthenticating) {
        _doAuthentication();
      }
    } else if (state == AppLifecycleState.paused) {
      setState(() {
        _isResumed = false;
        // 当应用完全进入后台时，标记为未认证，这样下次回来时会触发认证
        // 如果开启了“仅在启动时验证”，且当前已经认证过，则不重置认证状态
        bool isBiometricOnlyOnStart = Util.getGlobal("isBiometricOnlyOnStart") as bool;
        if (!_isAuthenticating && !(isBiometricOnlyOnStart && _isAuthenticated)) {
          _isAuthenticated = false;
        }
      });
    } else if (state == AppLifecycleState.inactive) {
      // inactive 状态通常是系统对话框（如指纹识别）弹出，但也包括切到最近应用界面
      setState(() {
        _isResumed = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // 只有在非认证过程中，才允许因为 !_isResumed 显示模糊遮罩
    // 这样当指纹对话框弹出（导致 inactive -> _isResumed = false）时，只要正在认证中，就不会显示模糊
    bool showBlur = (!_isResumed && !_isAuthenticating && (Util.getGlobal("isPrivacyBlurEnabled") as bool)) ||
                    (!_isAuthenticated && (Util.getGlobal("isBiometricUnlockEnabled") as bool));
    return Stack(
      children: [
        widget.child,
        PrivacyBlurOverlay(
          show: showBlur,
        ),
      ],
    );
  }
}

const String kWebViewRouteName = 'pocketWebView';

class PocketNavigatorObserver extends NavigatorObserver {
  void _update(Route<dynamic>? route) {
    G.currentRouteName = route?.settings.name;
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _update(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _update(previousRoute);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    _update(newRoute);
  }
}

class G {
  static late String dataPath;
  static InAppWebViewController? controller;
  static int webViewCount = 0;
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();
  static final PocketNavigatorObserver navigatorObserver =
      PocketNavigatorObserver();
  static String? currentRouteName;
  static late BuildContext homePageStateContext;
  static late int currentContainer; //目前运行第几个容器
  static late Map<int, TermPty> termPtys; //为容器<int>存放TermPty数据
  static late VirtualKeyboard keyboard; //存储ctrl, shift, alt状态
  static bool maybeCtrlJ = false; //为了区分按下的ctrl+J和enter而准备的变量
  static ValueNotifier<double> termFontScale = ValueNotifier(1); //终端字体大小，存储为G.prefs的termFontScale
  static bool isStreamServerStarted = false;
  static bool isStreaming = false;
  //static int? streamingPid;
  static String streamingOutput = "";
  static late Pty streamServerPty;
  static ValueNotifier<int> pageIndex = ValueNotifier(0); //主界面索引
  static ValueNotifier<bool> isTerminalVisible = ValueNotifier(false); //终端是否显示，默认隐藏(显示启动遮罩)
  static ValueNotifier<bool> isTriliumReady = ValueNotifier(false); //Trilium服务是否已就绪，用于启动遮罩进度条
  static ValueNotifier<bool> terminalPageChange = ValueNotifier(true); //更改值，用于刷新小键盘
  static ValueNotifier<bool> bootTextChange = ValueNotifier(true); //更改值，用于刷新启动命令
  static ValueNotifier<String> updateText = ValueNotifier("随身Trilium"); //加载界面的说明文字
  static ValueNotifier<Locale?> locale = ValueNotifier(null); // 界面语言
  static ValueNotifier<String> statusBarColorMode = ValueNotifier(StatusBarMode.system); // 状态栏颜色模式
  static ValueNotifier<bool> statusBarHideText = ValueNotifier(false); // 是否隐藏状态栏文字
  static ValueNotifier<int> statusBarCustomColor = ValueNotifier(0xFF1976D2); // 状态栏自定义颜色
  static String postCommand = ""; //第一次进入容器时额外运行的命令

  static late SharedPreferences prefs;
}

class Workflow {

  static bool _initialized = false;

  static Future<void> setupBootstrap() async {
    //用来共享数据文件的文件夹
    Util.createDirFromString("${G.dataPath}/share");
    //用来存放可执行文件的文件夹
    Util.createDirFromString("${G.dataPath}/bin");
    //用来存放库的文件夹
    Util.createDirFromString("${G.dataPath}/lib");
    //挂载到/dev/shm的文件夹
    Util.createDirFromString("${G.dataPath}/tmp");
    //给proot的tmp文件夹，虽然我不知道为什么proot要这个
    Util.createDirFromString("${G.dataPath}/proot_tmp");
    //解压后得到bin文件夹和libexec文件夹
    //bin存放了proot, tar等
    //libexec存放了proot loader

    await Util.execute(
"""
export DATA_DIR=${G.dataPath}
export LD_LIBRARY_PATH=\$DATA_DIR/lib
cd \$DATA_DIR
ln -sf ../applib/libexec_busybox.so \$DATA_DIR/bin/busybox
ln -sf ../applib/libexec_busybox.so \$DATA_DIR/bin/sh
ln -sf ../applib/libexec_busybox.so \$DATA_DIR/bin/cat
ln -sf ../applib/libexec_busybox.so \$DATA_DIR/bin/xz
ln -sf ../applib/libexec_busybox.so \$DATA_DIR/bin/gzip

ln -sf ../applib/libexec_proot.so \$DATA_DIR/bin/proot

ln -sf ../applib/libexec_tar.so \$DATA_DIR/bin/tar

# new dependencies for busybox and tar due to acl and selinux change
ln -sf ../applib/libacl.so \$DATA_DIR/lib/libacl.so
ln -sf ../applib/libandroid-selinux.so \$DATA_DIR/lib/libandroid-selinux.so
# This libandroid-glob.so file is broken https://github.com/termux/termux-packages/issues/27315
#ln -sf ../applib/libandroid-glob.so \$DATA_DIR/lib/libandroid-glob.so
ln -sf ../applib/libiconv.so \$DATA_DIR/lib/libiconv.so
ln -sf ../applib/libcharset.so \$DATA_DIR/lib/libcharset.so
ln -sf ../applib/libattr.so \$DATA_DIR/lib/libattr.so
ln -sf ../applib/libpcre2-8.so \$DATA_DIR/lib/libpcre2-8.so

ln -sf ../applib/libbusybox.so \$DATA_DIR/lib/libbusybox.so.1.37.0
ln -sf ../applib/libtalloc.so \$DATA_DIR/lib/libtalloc.so.2
ln -sf ../applib/libproot-loader.so \$DATA_DIR/lib/loader

chmod -R +x bin/*
chmod -R +x libexec/proot/*
chmod 1777 tmp
""");
  }

  static Future<void> installTrilium() async {
    await Util.execute("""
export DATA_DIR=${G.dataPath}
export LD_LIBRARY_PATH=\$DATA_DIR/lib
cd \$DATA_DIR
\$DATA_DIR/bin/busybox tar -xJf ${D.triliumPackage}
# Trilium Plus
mv trilium-linux-arm64-server trilium 2>/dev/null || true
# Trilium Next
mv TriliumNotes-Server-* trilium 2>/dev/null || true
\$DATA_DIR/bin/busybox rm -rf ${D.triliumPackage}
""");
  }

  //初次启动要做的事情
  static Future<void> initForFirstTime() async {
    // 提前保存 context，避免跨 async 使用失效的 context
    final BuildContext ctx = G.homePageStateContext;
    final bool hasContext = ctx.mounted;

    final TriliumSelection selection;
    if (hasContext) {
      // 显示版本选择对话框
      selection = await showTriliumVersionSelector(ctx) ??
          _defaultOnlineSelection();
    } else {
      debugPrint("警告：初始化时 context 不可用，将使用默认在线版本继续");
      selection = _defaultOnlineSelection();
    }

    // ──────────────────────────────
    //      准备 trilium.tar.xz 文件
    // ──────────────────────────────
    await _prepareTriliumPackage(hasContext ? ctx : null, selection);

    // ──────────────────────────────
    //      继续原有的初始化流程
    // ──────────────────────────────
    if (hasContext) {
      G.updateText.value = AppLocalizations.of(ctx)!.installingBootPackage;
    }
    await setupBootstrap();

    if (hasContext) {
      G.updateText.value = AppLocalizations.of(ctx)!.installingTrilium;
    }
    await installTrilium();

    if (hasContext) {
      G.updateText.value = AppLocalizations.of(ctx)!.copyingContainerSystem;
    }

    await _finishContainerSetup();

    if (hasContext) {
      G.updateText.value = AppLocalizations.of(ctx)!.installationComplete;
    }
  }

  // 默认在线版本，用于无法显示选择框或用户直接关闭选择框时的回退
  static TriliumSelection _defaultOnlineSelection() {
    final ver = D.triliumVersions.first;
    return TriliumSelection.online(
      ver['url'] as String,
      name: ver['name'] as String?,
    );
  }

  // 辅助方法：显示版本选择对话框，返回选择的安装包来源
  static Future<TriliumSelection?> showTriliumVersionSelector(
      BuildContext context) {
    return showDialog<TriliumSelection>(
      context: context,
      barrierDismissible: false,
      builder: (context) => const _TriliumVersionSelectorDialog(),
    );
  }

  // 校验文件是否为xz压缩包(魔数FD 37 7A 58 5A 00)
  static Future<bool> _isValidXzArchive(String path) async {
    try {
      final file = File(path);
      if (!file.existsSync() || file.lengthSync() < 6) {
        return false;
      }
      final raf = await file.open();
      final bytes = await raf.read(6);
      await raf.close();
      return bytes.length == 6 &&
          bytes[0] == 0xFD &&
          bytes[1] == 0x37 &&
          bytes[2] == 0x7A &&
          bytes[3] == 0x58 &&
          bytes[4] == 0x5A &&
          bytes[5] == 0x00;
    } catch (_) {
      return false;
    }
  }

  // 根据用户选择准备trilium.tar.xz(在线/本地导入)
  static Future<void> _prepareTriliumPackage(
      BuildContext? ctx, TriliumSelection selection) async {
    final targetPath = "${G.dataPath}/${D.triliumPackage}";
    final bool hasContext = ctx != null && ctx.mounted;

    switch (selection.kind) {
      case 'file':
        if (hasContext) {
          G.updateText.value = AppLocalizations.of(ctx)!
              .usingCustomTriliumPackage(selection.name ?? '');
        }
        return;
      case 'url':
      default:
        if (hasContext) {
          G.updateText.value = AppLocalizations.of(ctx)!
              .downloadingTrilium(selection.name ?? selection.url ?? '');
        }
        try {
          final response = await http.get(Uri.parse(selection.url!));
          if (response.statusCode == 200) {
            await File(targetPath).writeAsBytes(response.bodyBytes);
            if (hasContext) {
              G.updateText.value =
                  AppLocalizations.of(ctx)!.downloadCompletePreparing;
            }
          } else {
            throw Exception("HTTP ${response.statusCode}");
          }
        } catch (e, stack) {
          debugPrint("下载失败: $e\n$stack");

          // 尽量在 context 还可用时提示用户
          if (hasContext) {
            await showDialog(
              context: ctx,
              barrierDismissible: false, // 建议不让点外面关闭
              builder: (alertCtx) => AlertDialog(
                title: Text(AppLocalizations.of(alertCtx)!.downloadFailed),
                content:
                    Text(AppLocalizations.of(alertCtx)!.downloadFailedMessage),
                actions: [
                  TextButton(
                    onPressed: () {
                      Navigator.pop(alertCtx);
                      // 然后退出
                      // SystemNavigator.pop();
                      exit(0);
                    },
                    child: Text(
                      AppLocalizations.of(alertCtx)!.exitApp,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
                ],
              ),
            );
          }
          exit(0);
        }
        return;
    }
  }

  // 辅助方法：完成容器系统安装（原有的后半部分）
  static Future<void> _finishContainerSetup() async {
    //存放容器的文件夹0和存放硬链接的文件夹.l2s
    Util.createDirFromString("${G.dataPath}/containers/0/.l2s");
    //这个是容器rootfs，被split命令分成了xa*，放在assets里
    //首次启动，就用这个，别让用户另选了
    // AssetManifest.json 已经移除 https://docs.flutter.dev/release/breaking-changes/asset-manifest-dot-json
    // 新方式：官方推荐，使用 AssetManifest API 获取 assets/xa* 文件列表
    final AssetManifest manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final List<String> xaFiles = manifest
        .listAssets()
        .where((String key) => key.startsWith('assets/xa'))
        .map((String key) => key.split('/').last)
        .toList();

    for (String name in xaFiles) {
      await Util.copyAsset("assets/$name", "${G.dataPath}/$name");
    }

    await Util.execute("""
export DATA_DIR=${G.dataPath}
export PATH=\$DATA_DIR/bin:\$PATH
export LD_LIBRARY_PATH=\$DATA_DIR/lib
export CONTAINER_DIR=\$DATA_DIR/containers/0
cd \$DATA_DIR
export PATH=\$DATA_DIR/bin:\$PATH
export PROOT_TMP_DIR=\$DATA_DIR/proot_tmp
export PROOT_LOADER=\$DATA_DIR/applib/libproot-loader.so
#export PROOT_L2S_DIR=\$CONTAINER_DIR/.l2s
\$DATA_DIR/bin/proot --link2symlink sh -c "cat xa* | \$DATA_DIR/bin/tar x -J --delay-directory-restore --preserve-permissions -v -C containers/0"
#Script from proot-distro
chmod u+rw "\$CONTAINER_DIR/etc/passwd" "\$CONTAINER_DIR/etc/shadow" "\$CONTAINER_DIR/etc/group" "\$CONTAINER_DIR/etc/gshadow"
echo "aid_\$(id -un):x:\$(id -u):\$(id -g):Termux:/:/sbin/nologin" >> "\$CONTAINER_DIR/etc/passwd"
echo "aid_\$(id -un):*:18446:0:99999:7:::" >> "\$CONTAINER_DIR/etc/shadow"
id -Gn | tr ' ' '\\n' > tmp1
id -G | tr ' ' '\\n' > tmp2
\$DATA_DIR/bin/busybox paste tmp1 tmp2 > tmp3
local group_name group_id
cat tmp3 | while read -r group_name group_id; do
  echo "aid_\${group_name}:x:\${group_id}:root,aid_\$(id -un)" >> "\$CONTAINER_DIR/etc/group"
  if [ -f "\$CONTAINER_DIR/etc/gshadow" ]; then
   echo "aid_\${group_name}:*::root,aid_\$(id -un)" >> "\$CONTAINER_DIR/etc/gshadow"
  fi
done
\$DATA_DIR/bin/busybox rm -rf xa* tmp1 tmp2 tmp3
""");
    // 一些数据初始化
    // $DATA_DIR 是数据文件夹, $CONTAINER_DIR 是容器根目录
    await G.prefs.setStringList("containersInfo", [
      jsonEncode({
        "name": D.containerName,
        "boot": D.boot,
        "appStartCommand": D.triliumStartCommand,
        "webUrl": D.webUrl,
      })
    ]);
  }

  static Future<void> _reinstallTrilium() async {
    // 清理缓存
    await Util.clearAppCache();
    // 提前保存 context，避免跨 async 使用失效的 context
    final BuildContext ctx = G.homePageStateContext;
    final bool hasContext = ctx.mounted;

    final TriliumSelection selection;
    if (hasContext) {
      // 显示版本选择对话框
      selection = await showTriliumVersionSelector(ctx) ??
          _defaultOnlineSelection();
    } else {
      debugPrint("警告：初始化时 context 不可用，将使用默认在线版本继续");
      selection = _defaultOnlineSelection();
    }

    // ──────────────────────────────
    //      准备 trilium.tar.xz 文件
    // ──────────────────────────────
    await _prepareTriliumPackage(hasContext ? ctx : null, selection);

    // ──────────────────────────────
    //      继续原有的初始化流程
    // ──────────────────────────────
    if (hasContext) {
      G.updateText.value = AppLocalizations.of(ctx)!.installingTrilium;
    }
    await installTrilium();
  }

  // 重装 rootfs（保留 /home/pocket 用户数据，使用 proot 删除避免权限问题）
  // 实时更新界面提示文字
  static Future<void> _doReinstallRootfs() async {
    final String containerDir = "${G.dataPath}/containers/${G.currentContainer}";
    final String userDataDir = "$containerDir/home/pocket";
    final String backupDir = "$containerDir/.pocket_backup";

    final BuildContext? ctx = G.homePageStateContext;

    // 1. 备份用户数据
    G.updateText.value = AppLocalizations.of(ctx!)!.reinstallRootfsBackup;
    debugPrint("步骤1: 备份 /home/pocket");
    final bool hasUserData = Directory(userDataDir).existsSync();

    if (hasUserData) {
      if (Directory(backupDir).existsSync()) {
        Directory(backupDir).deleteSync(recursive: true);
      }
      Directory(userDataDir).renameSync(backupDir);
      debugPrint("已备份 /home/pocket 到临时目录");
    }

    // 2. 删除旧 rootfs
    G.updateText.value = AppLocalizations.of(ctx)!.reinstallRootfsDeleting;
    debugPrint("步骤2: 删除旧 rootfs");
    await Util.execute("""
export DATA_DIR=${G.dataPath}
export PATH=\$DATA_DIR/bin:\$PATH
export LD_LIBRARY_PATH=\$DATA_DIR/lib
export CONTAINER_DIR=\$DATA_DIR/containers/${G.currentContainer}
cd \$DATA_DIR

\$DATA_DIR/bin/proot --link2symlink -r \$CONTAINER_DIR -w / /bin/sh -c '
  cd /
  find / -mindepth 1 -maxdepth 1 \
    ! -name ".l2s" \
    ! -name "proc" \
    ! -name "sys" \
    ! -name "dev" \
    -exec rm -rf {} + 2>/dev/null || true
'
""");

    // 3. 重新创建必要目录
    G.updateText.value = AppLocalizations.of(ctx)!.reinstallRootfsCreatingDirs;
    debugPrint("步骤3: 重新创建必要目录");
    Util.createDirFromString("$containerDir/.l2s");
    Util.createDirFromString("$containerDir/proc");
    Util.createDirFromString("$containerDir/sys");
    Util.createDirFromString("$containerDir/dev");
    Util.createDirFromString("$containerDir/tmp");

    // 4. 复制 rootfs 分卷文件
    G.updateText.value = AppLocalizations.of(ctx)!.reinstallRootfsCopyingFiles;
    debugPrint("步骤4: 复制 rootfs 分卷文件");
    final AssetManifest manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final List<String> xaFiles = manifest
        .listAssets()
        .where((key) => key.startsWith('assets/xa'))
        .map((key) => key.split('/').last)
        .toList();

    for (String name in xaFiles) {
      await Util.copyAsset("assets/$name", "${G.dataPath}/$name");
    }

    // 5. 解压新的 rootfs
    G.updateText.value = AppLocalizations.of(ctx)!.reinstallRootfsExtracting;
    debugPrint("步骤5: 解压新的 rootfs");
    await Util.execute("""
export DATA_DIR=${G.dataPath}
export PATH=\$DATA_DIR/bin:\$PATH
export LD_LIBRARY_PATH=\$DATA_DIR/lib
export CONTAINER_DIR=\$DATA_DIR/containers/${G.currentContainer}
cd \$DATA_DIR
export PROOT_TMP_DIR=\$DATA_DIR/proot_tmp
export PROOT_LOADER=\$DATA_DIR/applib/libproot-loader.so

\$DATA_DIR/bin/proot --link2symlink sh -c "
  cat xa* | \$DATA_DIR/bin/tar x -J --delay-directory-restore --preserve-permissions -v -C containers/${G.currentContainer}
"

# 修复常用权限
chmod u+rw "\$CONTAINER_DIR/etc/passwd" "\$CONTAINER_DIR/etc/shadow" "\$CONTAINER_DIR/etc/group" "\$CONTAINER_DIR/etc/gshadow" 2>/dev/null || true

echo "aid_\$(id -un):x:\$(id -u):\$(id -g):Termux:/:/sbin/nologin" >> "\$CONTAINER_DIR/etc/passwd" 2>/dev/null || true
echo "aid_\$(id -un):*:18446:0:99999:7:::" >> "\$CONTAINER_DIR/etc/shadow" 2>/dev/null || true

id -Gn | tr ' ' '\\n' > /tmp/tmp1 2>/dev/null
id -G | tr ' ' '\\n' > /tmp/tmp2 2>/dev/null
\$DATA_DIR/bin/busybox paste /tmp/tmp1 /tmp/tmp2 > /tmp/tmp3 2>/dev/null || true

cat /tmp/tmp3 | while read -r group_name group_id; do
  echo "aid_\${group_name}:x:\${group_id}:root,aid_\$(id -un)" >> "\$CONTAINER_DIR/etc/group" 2>/dev/null || true
  if [ -f "\$CONTAINER_DIR/etc/gshadow" ]; then
    echo "aid_\${group_name}:*::root,aid_\$(id -un)" >> "\$CONTAINER_DIR/etc/gshadow" 2>/dev/null || true
  fi
done

\$DATA_DIR/bin/busybox rm -rf xa* /tmp/tmp1 /tmp/tmp2 /tmp/tmp3 2>/dev/null || true
""");

    // 6. 恢复用户数据
    G.updateText.value = AppLocalizations.of(ctx)!.reinstallRootfsRestoring;
    debugPrint("步骤6: 恢复 /home/pocket 用户数据");
    if (hasUserData && Directory(backupDir).existsSync()) {
      Directory("$containerDir/home").createSync(recursive: true);

      if (Directory(userDataDir).existsSync()) {
        Directory(userDataDir).deleteSync(recursive: true);
      }

      Directory(backupDir).renameSync(userDataDir);
      debugPrint("已恢复 /home/pocket 用户数据");
    }

    G.updateText.value = AppLocalizations.of(ctx)!.reinstallRootfsComplete;
    debugPrint("Rootfs 重装并恢复用户数据完成");
  }

  static Future<void> initData() async {

    G.dataPath = (await getApplicationSupportDirectory()).path;

    G.termPtys = {};

    G.keyboard = VirtualKeyboard(defaultInputHandler);

    await Util.execute("ln -sf ${await D.androidChannel.invokeMethod("getNativeLibraryPath", {})} ${G.dataPath}/applib");

    //如果没有这个key，说明是初次启动
    if (!G.prefs.containsKey("defaultContainer")) {
      await initForFirstTime();
    } else {
      //检查是否需要重新安装/升级Trilium
      if (Util.getGlobal("reinstallTrilium")) {
        final triliumDir = Directory("${G.dataPath}/trilium");
        if (triliumDir.existsSync()) {
          triliumDir.deleteSync(recursive: true);
        }
        await _reinstallTrilium();
        G.prefs.setBool("reinstallTrilium", false);
      }
    }
    G.currentContainer = Util.getGlobal("defaultContainer") as int;

    // 是否需要重新安装引导包?
    if (Util.getGlobal("reinstallBootstrap")) {
      G.updateText.value = AppLocalizations.of(G.homePageStateContext)!.reinstallingBootPackage;
      await setupBootstrap();
      G.prefs.setBool("reinstallBootstrap", false);
    }

    // 是否需要重装 rootfs?
    if (G.prefs.getBool("reinstallRootfs") == true) {
      G.updateText.value = AppLocalizations.of(G.homePageStateContext)!.reinstallingRootfs;
      await _doReinstallRootfs();
      await G.prefs.setBool("reinstallRootfs", false);
    }

    G.termFontScale.value = Util.getGlobal("termFontScale") as double;

    //启动后是否默认显示遮罩动画，开启时默认隐藏终端(显示启动遮罩)
    G.isTerminalVisible.value = !(Util.getGlobal("isTerminalMaskEnabled") as bool);

    G.controller = null;

    //设置屏幕常亮
    WakelockPlus.toggle(enable: Util.getGlobal("wakelock"));
  }

  static Future<void> initTerminalForCurrent() async {
    if (!G.termPtys.containsKey(G.currentContainer)) {
      G.termPtys[G.currentContainer] = TermPty();
    }
  }

  static Future<void> launchCurrentContainer() async {
    String extraMount = ""; //mount options and other proot options

    //记录本次启动时间并清除上次启动遗留的端口记录
    //防止启动脚本还没写入新端口时, 读到上次的端口而打开错误的页面
    _containerLaunchTime = DateTime.now();
    clearStaleTriliumPort();

    Util.termWrite(
"""
export DATA_DIR=${G.dataPath}
export PATH=\$DATA_DIR/bin:\$PATH
export LD_LIBRARY_PATH=\$DATA_DIR/lib
export CONTAINER_DIR=\$DATA_DIR/containers/${G.currentContainer}
export EXTRA_MOUNT="$extraMount"
#export PROOT_L2S_DIR=\$DATA_DIR/containers/0/.l2s
cd \$DATA_DIR
export PROOT_TMP_DIR=\$DATA_DIR/proot_tmp
export PROOT_LOADER=\$DATA_DIR/applib/libproot-loader.so
${Util.getCurrentProp("boot")}
${G.postCommand}
clear""");
  }

  static Future<void> launchGUIBackend() async {
    Util.termWrite((Util.getGlobal("autoLaunchGUI") as bool)
        ? Util.getCurrentProp("appStartCommand")
        : "");
    // Util.termWrite("clear");
  }

  //本次容器启动的时间, 用于判断端口记录是否是本次启动写入的
  static DateTime? _containerLaunchTime;

  //端口记录文件路径(/home/pocket/.trilium_port)
  static String triliumPortFilePath() {
    return "${G.dataPath}/containers/${G.currentContainer}/home/pocket/.trilium_port";
  }

  //清除上次启动遗留的端口记录
  static void clearStaleTriliumPort() {
    try {
      final portFile = File(triliumPortFilePath());
      if (portFile.existsSync()) {
        portFile.deleteSync();
        debugPrint("已清除旧的端口记录文件");
      }
    } catch (e) {
      debugPrint(e.toString());
    }
  }

  //读取启动命令记录的实际端口(/home/pocket/.trilium_port)
  //只接受本次容器启动之后写入的记录, 避免被上次启动生成的端口信息误导
  static int? detectTriliumPort() {
    try {
      final portFile = File(triliumPortFilePath());
      if (!portFile.existsSync()) {
        return null;
      }
      if (_containerLaunchTime != null &&
          portFile.lastModifiedSync().isBefore(_containerLaunchTime!)) {
        return null;
      }
      return int.tryParse(portFile.readAsStringSync().trim());
    } catch (e) {
      debugPrint(e.toString());
    }
    return null;
  }

  //解析打开页面的地址
  //关闭自动检测时, 直接使用配置的webUrl
  //开启自动检测时, 读取启动命令记录的TRILIUM_PORT(/home/pocket/.trilium_port), 有则优先替换地址中的端口, 没有则使用配置的地址(默认8080)
  static String resolveWebUrl() {
    final String webUrl = Util.getCurrentProp("webUrl") as String;
    if (!(Util.getGlobal("autoDetectPort") as bool)) {
      return webUrl;
    }
    final port = detectTriliumPort();
    if (port != null && port > 0 && port < 65536) {
      return Uri.parse(webUrl).replace(port: port).toString();
    }
    return webUrl;
  }

  //本地 API 地址: 固定走 127.0.0.1, 端口沿用自动探测结果
  static String resolveLocalApiUrl() {
    final Uri url = Uri.parse(resolveWebUrl());
    return url.replace(host: '127.0.0.1').toString();
  }

  //生成笔记在网页端的打开地址
  static String noteUrl(String noteId) {
    final base = resolveWebUrl().replaceAll(RegExp(r'/+$'), '');
    return '$base/#$noteId';
  }

  static String noteUrlFromFragment(String fragment) {
    final base = resolveWebUrl()
        .split('#')
        .first
        .replaceAll(RegExp(r'/+$'), '');
    final normalized =
        fragment.startsWith('#') ? fragment.substring(1) : fragment;
    return '$base/#$normalized';
  }

  static String _noteTargetId(String url) {
    final String fragment = Uri.parse(url).fragment.split('?').first;
    final List<String> segments = fragment
        .split('/')
        .where((segment) => segment.isNotEmpty)
        .toList();
    return segments.isEmpty ? '' : segments.last;
  }

  static bool _fragmentMatches(String fragment, String targetId) {
    if (targetId.isEmpty) return true;
    final String path = fragment.split('?').first;
    final List<String> segments = path
        .split('/')
        .where((segment) => segment.isNotEmpty)
        .toList();
    return segments.isNotEmpty && segments.last == targetId;
  }

  static int _noteNavigationToken = 0;

  static Future<void> _ensureNoteLoaded(
    String url,
    String targetId,
    int token,
  ) async {
    const List<Duration> delays = [
      Duration(milliseconds: 350),
      Duration(milliseconds: 900),
      Duration(milliseconds: 1800),
    ];

    for (final Duration delay in delays) {
      await Future.delayed(delay);
      if (token != _noteNavigationToken) return;
      if (G.currentRouteName != kWebViewRouteName) return;

      final controller = G.controller;
      if (controller == null) continue;

      try {
        final current = await controller.getUrl();
        if (current != null && _fragmentMatches(current.fragment, targetId)) {
          return;
        }
      } catch (_) {}

      try {
        await controller.evaluateJavascript(
          source: 'window.location.href = ${jsonEncode(url)};',
        );
        debugPrint("重新应用深链跳转: $targetId");
      } catch (e) {
        debugPrint("重新应用深链跳转失败: $e");
      }
    }
  }

  static Future<void> openNoteFragment(String fragment) async {
    final String url = noteUrlFromFragment(fragment);
    final String targetId = _noteTargetId(url);
    final int token = ++_noteNavigationToken;
    final controller = G.controller;
    if (G.currentRouteName == kWebViewRouteName && controller != null) {
      try {
        await controller.evaluateJavascript(
          source: 'window.location.href = ${jsonEncode(url)};',
        );
        unawaited(_ensureNoteLoaded(url, targetId, token));
        return;
      } catch (e) {
        debugPrint("跳转笔记失败: $e");
      }
    }

    final navigator = G.navigatorKey.currentState;
    navigator?.popUntil(
      (route) => route.settings.name != kWebViewRouteName,
    );
    launchBrowser(url: url);
    unawaited(_ensureNoteLoaded(url, targetId, token));
  }

  //检查是否已经有 Trilium 在运行, 避免 Activity 重建时重复启动容器
  static Future<bool> isTriliumAlreadyRunning({
    Duration timeout = const Duration(seconds: 2),
  }) async {
    try {
      final Uri healthUri = Uri.parse(resolveWebUrl()).replace(
        path: '/api/health-check',
        query: null,
        fragment: null,
      );
      final response = await http.get(healthUri).timeout(timeout);
      return response.statusCode == 200 && response.body.contains('"status"');
    } catch (_) {
      return false;
    }
  }

  //等待Trilium服务就绪, 返回是否确认可访问
  //开启自动检测时, 只有读到本次启动写入的端口记录后才按实际端口探测,
  //记录没生成前不会去连配置地址, 因此不会误开占用端口的其它程序的页面
  //轮询间隔很短, 服务一就绪立即返回, 尽量少等待; 总时长超过maxWait仍未确认则返回false
  static Future<bool> waitForConnection({
    Duration maxWait = const Duration(seconds: 15),
  }) async {
    const pollInterval = Duration(milliseconds: 300);
    final deadline = DateTime.now().add(maxWait);
    final autoDetect = Util.getGlobal("autoDetectPort") as bool;

    //自动检测模式: 先等本次启动的端口记录生成再开始探测
    if (autoDetect) {
      while (detectTriliumPort() == null && DateTime.now().isBefore(deadline)) {
        await Future.delayed(pollInterval);
      }
    }

    while (DateTime.now().isBefore(deadline)) {
      //自动检测模式下必须已有新端口记录才允许探测, 否则可能连上别的程序
      if (!autoDetect || detectTriliumPort() != null) {
        try {
          final response = await http
              .get(Uri.parse(resolveWebUrl()))
              .timeout(const Duration(seconds: 2));
          if (response.statusCode < 500) {
            return true;
          }
        } catch (_) {}
      }
      await Future.delayed(pollInterval);
    }
    debugPrint("waitForConnection: 等待超时, 服务未确认就绪");
    return false;
  }

  //等服务就绪后再打开页面
  //[forceOpen]为true时(用户手动点击按钮)跳过等待, 立即打开页面
  //否则等待确认服务就绪后才打开, 未确认则不自动打开, 防止误开占用端口的其它程序
  static Future<void> openWebPage({
    bool forceOpen = false,
    Duration maxWait = const Duration(seconds: 15),
  }) async {
    if (!forceOpen) {
      final ready = await waitForConnection(maxWait: maxWait);
      if (!ready) {
        debugPrint("服务未确认就绪, 不自动打开页面, 可手动点击按钮打开");
        return;
      }
    }
    launchBrowser();
  }

  static Future<void> launchBrowser({String? url}) async {
    final String webUrl = url ?? resolveWebUrl();

    G.isTriliumReady.value = true;
    final route = MaterialPageRoute(
      settings: const RouteSettings(name: kWebViewRouteName),
      builder: (context) => InAppWebViewFullScreenPage(url: webUrl),
    );
    final navigator = G.navigatorKey.currentState;
    if (navigator != null) {
      navigator.push(route);
    } else {
      Navigator.push(G.homePageStateContext, route);
    }
  }

  //冷启动自动打开图形界面的完成信号(无论最终是否成功打开都会完成)
  static Completer<void>? _autoOpenCompleter;

  //分享弹窗等待自动打开图形界面的流程结束, 避免网页盖住弹窗
  static Future<void> waitForAutoOpen() async {
    final completer = _autoOpenCompleter;
    if (completer == null) return;
    await completer.future;
  }

  static Future<void> workflow({bool skipStartIfServerRunning = false}) async {
    if (_initialized) {
      G.isTriliumReady.value = true;
      if (!skipStartIfServerRunning &&
          (Util.getGlobal("autoLaunchGUI") as bool) &&
          G.currentRouteName != kWebViewRouteName) {
        launchBrowser();
      }
      return;
    }

    await initData();
    await initTerminalForCurrent();
    _initialized = true;

    //深链启动且已有 Trilium 在运行时, 直接复用现有服务, 不再重新启动容器
    if (skipStartIfServerRunning && await isTriliumAlreadyRunning()) {
      G.isTriliumReady.value = true;
      return;
    }

    launchCurrentContainer();
    if (Util.getGlobal("autoLaunchGUI") as bool) {
      launchGUIBackend();
      //分享弹窗不影响后台自动启动图形界面, 两者独立进行
      final completer = Completer<void>();
      _autoOpenCompleter = completer;
      unawaited(openWebPage(maxWait: const Duration(seconds: 60)).whenComplete(() {
        if (!completer.isCompleted) {
          completer.complete();
        }
      }));
    }
  }
}

//版本选择对话框：在线版本列表，左下角可进入自定义Trilium界面
//自定义界面支持填写下载链接，或从手机导入本地arm64安装包
enum _CustomTriliumSource { url, file }

enum _TriliumSubPage { none, custom, history }

class _TriliumVersionSelectorDialog extends StatefulWidget {
  const _TriliumVersionSelectorDialog();

  @override
  State<_TriliumVersionSelectorDialog> createState() =>
      _TriliumVersionSelectorDialogState();
}

class _TriliumVersionSelectorDialogState
    extends State<_TriliumVersionSelectorDialog> {
  final TextEditingController _urlController = TextEditingController();
  final PageController _pageController = PageController();
  TriliumSelection? _selected;
  bool _customView = false;
  bool _historyView = false;
  _TriliumSubPage _subPage = _TriliumSubPage.none;
  int _navToken = 0;
  _CustomTriliumSource _customSource = _CustomTriliumSource.file;
  bool _importing = false;
  String? _errorText;
  String? _pickedFilePath;
  String? _pickedFileName;

  @override
  void dispose() {
    _urlController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  bool _isSelectedVersion(Map<String, dynamic> ver) {
    if (_selected == null) {
      return false;
    }
    return _selected!.kind == 'url' && _selected!.url == ver['url'];
  }

  void _openCustomView() => _openSubPage(_TriliumSubPage.custom);

  void _openHistoryView() => _openSubPage(_TriliumSubPage.history);

  void _openSubPage(_TriliumSubPage page) {
    _navToken++;
    setState(() {
      _subPage = page;
      _customView = page == _TriliumSubPage.custom;
      _historyView = page == _TriliumSubPage.history;
      _errorText = null;
    });
    _animateToPage(1);
  }

  //返回应用内版本列表，不关闭整个初始化流程
  Future<void> _backToVersions() async {
    final int token = ++_navToken;
    setState(() {
      _customView = false;
      _historyView = false;
      _errorText = null;
    });
    if (!_pageController.hasClients) {
      return;
    }
    await _pageController.animateToPage(
      0,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
    if (!mounted || token != _navToken) {
      return;
    }
    setState(() => _subPage = _TriliumSubPage.none);
  }

  void _animateToPage(int index) {
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _selectVersion(Map<String, dynamic> ver) {
    setState(() {
      _selected = TriliumSelection.online(
        ver['url'] as String,
        name: ver['name'] as String?,
      );
      _errorText = null;
    });
  }

  Future<void> _importFromPhone() async {
    setState(() {
      _importing = true;
      _errorText = null;
    });

    try {
      final targetPath = "${G.dataPath}/${D.triliumPackage}";
      final picked = await Util.pickTriliumPackage(targetPath);
      if (!mounted) {
        return;
      }
      if (picked == null) {
        setState(() => _importing = false);
        return;
      }
      final path = picked.path;

      final bool valid = await Workflow._isValidXzArchive(path);
      if (!mounted) {
        return;
      }
      if (!valid) {
        try {
          File(path).deleteSync();
        } catch (_) {}
        setState(() {
          _importing = false;
          _errorText = AppLocalizations.of(context)!.invalidTriliumPackage;
        });
        return;
      }

      setState(() {
        _importing = false;
        _pickedFilePath = picked.path;
        _pickedFileName = picked.name;
      });
    } catch (e) {
      debugPrint("导入本地Trilium安装包失败: $e");
      if (!mounted) {
        return;
      }
      setState(() {
        _importing = false;
        _errorText = AppLocalizations.of(context)!.importFailed;
      });
    }
  }

  void _confirm() {
    final l10n = AppLocalizations.of(context)!;
    if (_customView) {
      if (_customSource == _CustomTriliumSource.url) {
        final url = _urlController.text.trim();
        final uri = Uri.tryParse(url);
        if (uri == null ||
            (uri.scheme != 'http' && uri.scheme != 'https') ||
            uri.host.isEmpty) {
          setState(() => _errorText = l10n.invalidUrl);
          return;
        }
        Navigator.of(context).pop(
          TriliumSelection.online(url, name: url.split('/').last),
        );
      } else {
        final path = _pickedFilePath;
        final name = _pickedFileName;
        if (path == null || name == null) {
          return;
        }
        Navigator.of(context).pop(TriliumSelection.local(path, name));
      }
      return;
    }
    final selection = _selected;
    if (selection != null) {
      Navigator.of(context).pop(selection);
    }
  }

  bool get _canConfirmCustom {
    if (_customSource == _CustomTriliumSource.url) {
      return _urlController.text.trim().isNotEmpty;
    }
    return _pickedFilePath != null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final double screenHeight = MediaQuery.sizeOf(context).height;
    final double keyboardHeight = MediaQuery.viewInsetsOf(context).bottom;
    final double contentHeight = keyboardHeight > 0
        ? ((screenHeight - keyboardHeight) * 0.55)
            .clamp(180.0, screenHeight * 0.5)
            .toDouble()
        : (screenHeight * 0.4).clamp(260.0, 380.0).toDouble();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && (_customView || _historyView)) {
          _backToVersions();
        }
      },
      child: AlertDialog(
        insetPadding:
            const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        titlePadding: const EdgeInsets.fromLTRB(20, 18, 12, 8),
        contentPadding: const EdgeInsets.fromLTRB(0, 4, 0, 0),
        actionsPadding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
        actionsAlignment: MainAxisAlignment.spaceBetween,
        actions: _buildActions(l10n),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        title: Row(
          children: [
            _buildHeaderIcon(),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                _customView
                    ? l10n.customTrilium
                    : (_historyView
                        ? l10n.historicalVersions
                        : l10n.selectTriliumVersion),
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            _buildLanguageButton(l10n),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          height: contentHeight,
          child: PageView(
            controller: _pageController,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              _buildVersionList(l10n),
              switch (_subPage) {
                _TriliumSubPage.custom => _buildCustomView(l10n),
                _TriliumSubPage.history => _buildHistoryView(l10n),
                _TriliumSubPage.none => const SizedBox.shrink(),
              },
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLanguageButton(AppLocalizations l10n) {
    final String current = (Util.getGlobal("locale") as String?) ?? "system";
    return PopupMenuButton<String>(
      tooltip: l10n.language,
      icon: const Icon(Icons.language),
      initialValue: current,
      onSelected: (value) {
        if (value == "system") {
          G.prefs.remove("locale");
          G.locale.value = null;
        } else {
          G.prefs.setString("locale", value);
          G.locale.value = Locale(value);
        }
        setState(() {});
      },
      itemBuilder: (context) => [
        CheckedPopupMenuItem<String>(
          value: "system",
          checked: current == "system",
          child: Text(l10n.systemDefault),
        ),
        CheckedPopupMenuItem<String>(
          value: "zh",
          checked: current == "zh",
          child: const Text("中文"),
        ),
        CheckedPopupMenuItem<String>(
          value: "en",
          checked: current == "en",
          child: const Text("English"),
        ),
      ],
    );
  }

  Widget _buildHeaderIcon() {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(
        _customView
            ? Icons.tune_rounded
            : (_historyView
                ? Icons.history_rounded
                : Icons.inventory_2_outlined),
        size: 20,
        color: colorScheme.onPrimaryContainer,
      ),
    );
  }

  Widget _buildHistoryView(AppLocalizations l10n) {
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          margin: const EdgeInsets.fromLTRB(16, 4, 16, 10),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: colorScheme.tertiaryContainer.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 16,
                color: colorScheme.onTertiaryContainer,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.historicalVersionsSubtitle,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.35,
                    color: colorScheme.onTertiaryContainer,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _buildVersionList(
            l10n,
            versions: D.triliumHistoricalVersions,
            historical: true,
          ),
        ),
      ],
    );
  }

  Widget _buildVersionList(
    AppLocalizations l10n, {
    List<Map<String, dynamic>> versions = D.triliumVersions,
    bool historical = false,
  }) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
      itemCount: versions.length,
      separatorBuilder: (_, __) => const SizedBox(height: 7),
      itemBuilder: (context, index) {
        return _buildVersionCard(
          l10n,
          versions[index],
          historical: historical,
        );
      },
    );
  }

  Widget _buildVersionCard(
    AppLocalizations l10n,
    Map<String, dynamic> ver, {
    required bool historical,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final bool isSelected = _isSelectedVersion(ver);
    final String lang = ver['lang'] as String? ?? 'multi';
    final String name = ver['name'] as String? ?? '';
    final String suffix =
        (ver['suffix'] as String? ?? '').replaceAll(RegExp(r'[()]'), '').trim();
    final Color langColor = _langBadgeColor(colorScheme, lang);

    final Color cardColor = isSelected
        ? Color.alphaBlend(
            colorScheme.primary.withValues(alpha: 0.12),
            colorScheme.surface,
          )
        : colorScheme.surfaceContainerHighest.withValues(alpha: 0.35);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isSelected
              ? colorScheme.primary
              : colorScheme.outlineVariant.withValues(alpha: 0.6),
          width: isSelected ? 1.6 : 1,
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _selectVersion(ver),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 10, 8),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: colorScheme.primary.withValues(
                      alpha: isSelected ? 0.16 : 0.08,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    historical
                        ? Icons.history_rounded
                        : Icons.cloud_download_outlined,
                    size: 20,
                    color: isSelected
                        ? colorScheme.primary
                        : colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.1,
                          color: isSelected
                              ? colorScheme.primary
                              : colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          _buildTag(
                            color: langColor,
                            label: Util._getLangLabel(lang, context),
                          ),
                          if (suffix.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Flexible(
                              child: _buildTag(
                                color: colorScheme.secondary,
                                label: suffix,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 150),
                  child: isSelected
                      ? Icon(
                          Icons.check_circle_rounded,
                          key: const ValueKey('selected'),
                          color: colorScheme.primary,
                          size: 22,
                        )
                      : Icon(
                          Icons.radio_button_unchecked_rounded,
                          key: const ValueKey('unselected'),
                          color: colorScheme.outlineVariant,
                          size: 20,
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTag({
    required Color color,
    required String label,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: color,
        ),
      ),
    );
  }

  Color _langBadgeColor(ColorScheme colorScheme, String lang) {
    switch (lang) {
      case 'zh-only':
        return colorScheme.error;
      case 'en-only':
        return colorScheme.tertiary;
      case 'multi':
      default:
        return colorScheme.primary;
    }
  }

  Widget _buildCustomView(AppLocalizations l10n) {
    final colorScheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.customTriliumSubtitle,
            style: TextStyle(fontSize: 12, color: colorScheme.outline),
          ),
          const SizedBox(height: 12),
          SegmentedButton<_CustomTriliumSource>(
            segments: [
              ButtonSegment<_CustomTriliumSource>(
                value: _CustomTriliumSource.file,
                icon: const Icon(Icons.folder_open),
                label: Text(l10n.customSourceLocal),
              ),
              ButtonSegment<_CustomTriliumSource>(
                value: _CustomTriliumSource.url,
                icon: const Icon(Icons.link),
                label: Text(l10n.customSourceUrl),
              ),
            ],
            selected: {_customSource},
            showSelectedIcon: false,
            onSelectionChanged: (values) {
              if (_importing) {
                return;
              }
              setState(() {
                _customSource = values.first;
                _errorText = null;
              });
            },
          ),
          const SizedBox(height: 16),
          if (_customSource == _CustomTriliumSource.url)
            TextField(
              controller: _urlController,
              enabled: !_importing,
              keyboardType: TextInputType.url,
              autocorrect: false,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: l10n.customTriliumUrl,
                hintText: l10n.customTriliumUrlHint,
                helperText: l10n.customTriliumUrlHelp,
                helperMaxLines: 3,
                prefixIcon: const Icon(Icons.link),
                border: const OutlineInputBorder(),
                errorText: _errorText,
              ),
              onChanged: (_) => setState(() => _errorText = null),
            )
          else
            _buildFilePicker(l10n),
          if (_customSource == _CustomTriliumSource.file && _errorText != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _errorText!,
                style: TextStyle(fontSize: 12, color: colorScheme.error),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFilePicker(AppLocalizations l10n) {
    final colorScheme = Theme.of(context).colorScheme;
    final bool hasFile = _pickedFilePath != null;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _importing ? null : _importFromPhone,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              if (_importing)
                const SizedBox(
                  width: 32,
                  height: 32,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              else
                Icon(
                  hasFile ? Icons.check_circle : Icons.upload_file,
                  size: 32,
                  color: hasFile ? Colors.green : colorScheme.primary,
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _importing
                          ? l10n.importingFile
                          : (_pickedFileName ?? l10n.selectPackageFile),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                      softWrap: true,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hasFile
                          ? l10n.tapToReselectFile
                          : l10n.selectPackageFileHint,
                      style:
                          TextStyle(fontSize: 12, color: colorScheme.outline),
                    ),
                  ],
                ),
              ),
              if (!_importing)
                Icon(Icons.chevron_right, color: colorScheme.outline),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildActions(AppLocalizations l10n) {
    if (_customView || _historyView) {
      final bool canConfirm =
          _customView ? _canConfirmCustom : _selected != null;
      return [
        TextButton(
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            visualDensity: VisualDensity.compact,
            textStyle: const TextStyle(fontSize: 13),
          ),
          onPressed: _importing ? null : _backToVersions,
          child: Text(l10n.back),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            visualDensity: VisualDensity.compact,
            textStyle: const TextStyle(fontSize: 13),
          ),
          onPressed: _importing || !canConfirm ? null : _confirm,
          child: Text(l10n.confirm),
        ),
      ];
    }
    return [
      Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildFooterAction(
                icon: Icons.tune_rounded,
                label: l10n.customTrilium,
                onPressed: _openCustomView,
              ),
              const SizedBox(height: 8),
              _buildFooterAction(
                icon: Icons.history_rounded,
                label: l10n.historicalVersions,
                onPressed: _openHistoryView,
              ),
            ],
          ),
          const Spacer(),
          FilledButton(
            style: FilledButton.styleFrom(
              padding:
                  const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              textStyle:
                  const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            onPressed: _selected == null ? null : _confirm,
            child: Text(l10n.confirm),
          ),
        ],
      ),
    ];
  }

  Widget _buildFooterAction({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    return FilledButton.tonal(
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        textStyle: const TextStyle(fontSize: 13),
      ),
      onPressed: onPressed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16),
          const SizedBox(width: 6),
          Text(label),
        ],
      ),
    );
  }
}