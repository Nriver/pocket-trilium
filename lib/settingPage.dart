import 'package:flutter/material.dart';
import 'package:clipboard/clipboard.dart';
import 'package:network_info_plus/network_info_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'constants/defaults.dart';
import 'core/etapi_token_dialog.dart';
import 'l10n/app_localizations.dart';
import 'workflow.dart';

class SettingPage extends StatefulWidget {
  const SettingPage({super.key});

  @override
  State<SettingPage> createState() => _SettingPageState();
}

class _SettingPageState extends State<SettingPage> {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader(context, l10n.upgradeReinstallGroup, Icons.system_update_alt),
        _buildUpgradeReinstallSettings(context, l10n),
        const Divider(),
        _buildSectionHeader(context, l10n.triliumSettings, Icons.note_alt_outlined),
        _buildTriliumSettings(context, l10n),
        const Divider(),
        _buildSectionHeader(context, l10n.privacySettings, Icons.security),
        _buildPrivacySettings(context, l10n),
        const Divider(),
        _buildSectionHeader(context, l10n.advancedSettings, Icons.settings_applications),
        _buildAdvancedSettings(context, l10n),
        const Divider(),
        _buildSectionHeader(context, l10n.lanAccess, Icons.lan),
        _buildLanAccessSettings(context, l10n),
        const Divider(),
        _buildSectionHeader(context, l10n.terminal, Icons.terminal),
        _buildTerminalSettings(context, l10n),
        const Divider(),
        _buildSectionHeader(context, l10n.globalSettings, Icons.settings),
        _buildGlobalSettings(context, l10n),
        const Divider(),
        _buildSectionHeader(context, l10n.maintenanceToolsGroup, Icons.build),
        _buildMaintenanceTools(context, l10n),
      ],
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 8),
          Text(
            title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTriliumSettings(BuildContext context, AppLocalizations l10n) {
    return Column(
      children: [
        SwitchListTile(
          secondary: const Icon(Icons.keyboard_return),
          title: Text(l10n.backButtonClosePopups),
          subtitle: Text(l10n.backButtonClosePopupsSubtitle),
          value: Util.getGlobal("isBackButtonCloseEnabled") as bool,
          onChanged: (value) async {
            G.prefs.setBool("isBackButtonCloseEnabled", value);
            if (mounted) {
              setState(() {});
            }
            await Util.applyBackButtonCloseConfig();
          },
        ),
        ListTile(
          isThreeLine: true,
          leading: const Icon(Icons.photo_size_select_large),
          title: Text(l10n.imageQuality),
          subtitle: Text(
            '${l10n.currentSelection(_imageQualityLabel(l10n, Util.getGlobal("imageCompressMode") as int))}\n'
            '${l10n.imageQualitySubtitle}\n'
            '${l10n.imageQualityIndependent}\n'
            '${l10n.imageQualityOrder}',
          ),
          trailing: const Icon(Icons.edit_outlined),
          onTap: () => _showImageQualityPicker(context, l10n),
        ),
        ListTile(
          isThreeLine: true,
          leading: const Icon(Icons.swap_horiz),
          title: Text(l10n.imageFormat),
          subtitle: Text(
            '${l10n.currentSelection(_imageFormatLabel(l10n, Util.getGlobal("imageFormat") as int))}\n'
            '${l10n.imageFormatSubtitle}',
          ),
          trailing: const Icon(Icons.edit_outlined),
          onTap: () => _showImageFormatPicker(context, l10n),
        ),
        ListTile(
          leading: const Icon(Icons.vpn_key_outlined),
          title: Text(l10n.etapiToken),
          subtitle: Text(
            '${Util.getCurrentProp("etapiToken") == "" ? l10n.etapiTokenNotSet : _maskToken(Util.getCurrentProp("etapiToken") as String)}\n'
            '${l10n.etapiTokenSubtitle}',
          ),
          trailing: const Icon(Icons.edit_outlined),
          onTap: () async {
            final bool saved = await showEtapiTokenDialog(context);
            if (saved && mounted) {
              setState(() {});
            }
          },
        ),
        ListTile(
          isThreeLine: true,
          leading: const Icon(Icons.content_cut_outlined),
          title: Text(l10n.shareClipModeDefault),
          subtitle: Text(
            '${l10n.currentSelection(_shareClipModeDefaultLabel(l10n, Util.getGlobal("shareClipModeDefault") as int))}\n'
            '${l10n.shareClipModeDefaultSubtitle}',
          ),
          trailing: const Icon(Icons.edit_outlined),
          onTap: () => _showShareClipModePicker(context, l10n),
        ),
      ],
    );
  }

  String _shareClipModeDefaultLabel(AppLocalizations l10n, int mode) {
    switch (mode) {
      case 1:
        return l10n.shareClipModeFullPage;
      case 2:
        return l10n.shareClipModeRememberLast;
      case 0:
      default:
        return l10n.shareClipModeLink;
    }
  }

  Future<void> _showShareClipModePicker(
    BuildContext context,
    AppLocalizations l10n,
  ) async {
    final options = <int, String>{
      0: l10n.shareClipModeLink,
      1: l10n.shareClipModeFullPage,
      2: l10n.shareClipModeRememberLast,
    };
    final current = Util.getGlobal("shareClipModeDefault") as int;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(l10n.shareClipModeDefault),
          contentPadding: const EdgeInsets.symmetric(vertical: 8),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: options.entries.map((e) {
              final selected = e.key == current;
              return ListTile(
                title: Text(e.value),
                trailing: selected
                    ? Icon(Icons.check, color: Theme.of(dialogContext).colorScheme.primary)
                    : null,
                onTap: () {
                  Navigator.of(dialogContext).pop();
                  G.prefs.setInt("shareClipModeDefault", e.key);
                  setState(() {});
                },
              );
            }).toList(),
          ),
        );
      },
    );
  }

  String _maskToken(String token) {
    if (token.length <= 8) return '••••••••';
    return '••••••••${token.substring(token.length - 4)}';
  }

  Widget _buildPrivacySettings(BuildContext context, AppLocalizations l10n) {
    return Column(
      children: [
        SwitchListTile(
          secondary: const Icon(Icons.blur_on),
          title: Text(l10n.privacyBlur),
          subtitle: Text(l10n.privacyBlurSubtitle),
          value: Util.getGlobal("isPrivacyBlurEnabled") as bool,
          onChanged: (value) {
            G.prefs.setBool("isPrivacyBlurEnabled", value);
            setState(() {});
          },
        ),
        SwitchListTile(
          secondary: const Icon(Icons.fingerprint),
          title: Text(l10n.biometricUnlock),
          subtitle: Text(l10n.biometricUnlockSubtitle),
          value: Util.getGlobal("isBiometricUnlockEnabled") as bool,
          onChanged: (value) async {
            if (value) {
              bool authenticated = await Util.authenticate();
              if (authenticated) {
                G.prefs.setBool("isBiometricUnlockEnabled", true);
              } else {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(l10n.biometricUnlockFailed))
                  );
                }
              }
            } else {
              G.prefs.setBool("isBiometricUnlockEnabled", false);
            }
            setState(() {});
          },
        ),
        if (Util.getGlobal("isBiometricUnlockEnabled") as bool)
          SwitchListTile(
            secondary: const Icon(Icons.timer_outlined),
            title: Text(l10n.biometricOnlyOnStart),
            subtitle: Text(l10n.biometricOnlyOnStartSubtitle),
            value: Util.getGlobal("isBiometricOnlyOnStart") as bool,
            onChanged: (value) {
              G.prefs.setBool("isBiometricOnlyOnStart", value);
              setState(() {});
            },
          ),
      ],
    );
  }

  Widget _buildTerminalSettings(BuildContext context, AppLocalizations l10n) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: TextFormField(
            autovalidateMode: AutovalidateMode.onUserInteraction,
            initialValue: (Util.getGlobal("termMaxLines") as int).toString(),
            decoration: InputDecoration(
              icon: const Icon(Icons.format_list_numbered),
              border: const OutlineInputBorder(),
              labelText: l10n.terminalMaxLines,
            ),
            keyboardType: TextInputType.number,
            validator: (value) {
              return Util.validateBetween(value, 1024, 2147483647, () async {
                await G.prefs.setInt("termMaxLines", int.parse(value!));
              });
            },
          ),
        ),
        SwitchListTile(
          secondary: const Icon(Icons.edit_note),
          title: Text(l10n.enableTerminal),
          value: Util.getGlobal("isTerminalWriteEnabled") as bool,
          onChanged: (value) {
            G.prefs.setBool("isTerminalWriteEnabled", value);
            setState(() {});
          },
        ),
        SwitchListTile(
          secondary: const Icon(Icons.animation),
          title: Text(l10n.terminalMaskDefault),
          subtitle: Text(l10n.terminalMaskDefaultSubtitle),
          value: Util.getGlobal("isTerminalMaskEnabled") as bool,
          onChanged: (value) {
            G.prefs.setBool("isTerminalMaskEnabled", value);
            setState(() {});
          },
        ),
        SwitchListTile(
          secondary: const Icon(Icons.keyboard_alt_outlined),
          title: Text(l10n.enableTerminalKeypad),
          value: Util.getGlobal("isTerminalCommandsEnabled") as bool,
          onChanged: (value) {
            G.prefs.setBool("isTerminalCommandsEnabled", value);
            setState(() {
              G.terminalPageChange.value = !G.terminalPageChange.value;
            });
          },
        ),
        SwitchListTile(
          secondary: const Icon(Icons.ads_click),
          title: Text(l10n.terminalStickyKeys),
          value: Util.getGlobal("isStickyKey") as bool,
          onChanged: (value) {
            G.prefs.setBool("isStickyKey", value);
            setState(() {});
          },
        ),
      ],
    );
  }

  Future<void> _editAppStartCommand(BuildContext context, AppLocalizations l10n) async {
    final String? command = await showDialog<String>(
      context: context,
      builder: (dialogContext) => _AppStartCommandDialog(l10n: l10n),
    );
    if (command != null) {
      await Util.setCurrentProp("appStartCommand", command);
    }
  }

  Widget _buildAdvancedSettings(BuildContext context, AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.terminal),
            title: Text(l10n.triliumStartupCommand),
            subtitle: Text(l10n.restartAfterChange),
            trailing: const Icon(Icons.edit_outlined),
            onTap: () => _editAppStartCommand(context, l10n),
          ),
          const SizedBox(height: 16),
          TextFormField(
            maxLines: null,
            initialValue: Util.getCurrentProp("webUrl"),
            decoration: InputDecoration(
              icon: const Icon(Icons.open_in_new),
              border: const OutlineInputBorder(),
              labelText: l10n.webRedirectUrl,
            ),
            onChanged: (value) async {
              await Util.setCurrentProp("webUrl", value);
            },
          ),
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 16),
          Row(
            children: [
              Icon(Icons.science_outlined, size: 14, color: Theme.of(context).hintColor),
              const SizedBox(width: 4),
              Text(l10n.experimentalFeature, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: Theme.of(context).dividerColor),
              borderRadius: BorderRadius.circular(12),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                _buildActionItem(
                  context: context,
                  icon: Icons.multiple_stop,
                  title: l10n.autoSwitchPortTitle,
                  description: l10n.autoPortTemplateDescription,
                  control: FilledButton.tonal(
                    onPressed: () => _applyStartCommandPreset(
                      confirmTitle: l10n.autoPortTemplateCommand,
                      confirmContent: l10n.confirmApplyAutoPortTemplate,
                      command: D.triliumStartCommandAutoPort,
                      successMessage: l10n.autoPortTemplateApplied,
                      enableAutoDetectPort: true,
                    ),
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(l10n.apply),
                  ),
                ),
                Divider(height: 1, color: Theme.of(context).dividerColor),
                _buildActionItem(
                  context: context,
                  icon: Icons.radar,
                  title: l10n.autoDetectPort,
                  description: l10n.autoDetectPortSubtitle,
                  control: Switch(
                    value: Util.getGlobal("autoDetectPort") as bool,
                    onChanged: (value) {
                      G.prefs.setBool("autoDetectPort", value);
                      setState(() {});
                      if (value) {
                        _showAutoDetectPortHint(context);
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _buildLanAccessSettings(BuildContext context, AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.shareUsageHint, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          _buildActionItem(
            context: context,
            icon: Icons.share_outlined,
            title: l10n.copyShareLink,
            iconBadge: false,
            control: FilledButton.tonal(
              onPressed: () async {
                String? ip;
                try {
                  ip = await NetworkInfo().getWifiIP();
                } catch (_) {}
                if (!context.mounted) return;
                final host = (ip == null || ip.isEmpty) ? "127.0.0.1" : _asciiDigits(ip);
                final shareUrl = Uri.parse(Workflow.resolveWebUrl()).replace(host: host).toString();
                FlutterClipboard.copy(shareUrl).then((value) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(l10n.shareLinkCopied))
                  );
                });
              },
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(l10n.copy),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGlobalSettings(BuildContext context, AppLocalizations l10n) {
    return Column(
      children: [
        ListTile(
          leading: const Icon(Icons.language),
          title: Text(l10n.language),
          trailing: DropdownButton<String?>(
            value: Util.getGlobal("locale"),
            items: [
              DropdownMenuItem(value: null, child: Text(l10n.systemDefault)),
              const DropdownMenuItem(value: "zh", child: Text("中文")),
              const DropdownMenuItem(value: "en", child: Text("English")),
            ],
            onChanged: (value) {
              if (value == null) {
                G.prefs.remove("locale");
                G.locale.value = null;
              } else {
                G.prefs.setString("locale", value);
                G.locale.value = Locale(value);
              }
              setState(() {});
            },
          ),
        ),
        ListTile(
          leading: const Icon(Icons.color_lens_outlined),
          title: Text(l10n.statusBarColor),
          subtitle: Text(l10n.statusBarColorSubtitle),
          trailing: DropdownButton<String>(
            value: G.statusBarColorMode.value,
            items: [
              DropdownMenuItem(
                  value: StatusBarMode.system,
                  child: Text(l10n.systemDefault)),
              DropdownMenuItem(
                  value: StatusBarMode.light,
                  child: Text(l10n.statusBarLight)),
              DropdownMenuItem(
                  value: StatusBarMode.dark,
                  child: Text(l10n.statusBarDark)),
              DropdownMenuItem(
                  value: StatusBarMode.custom,
                  child: Text(l10n.statusBarCustom)),
            ],
            onChanged: (value) async {
              if (value == null) return;
              await Util.setStatusBarColorMode(value);
              if (!context.mounted) return;
              setState(() {});
              if (value == StatusBarMode.custom) {
                await _showStatusBarColorPicker(context, l10n);
              }
            },
          ),
        ),
        if (G.statusBarColorMode.value == StatusBarMode.custom)
          ListTile(
            leading: const Icon(Icons.palette_outlined),
            title: Text(l10n.statusBarCustom),
            subtitle: Text(l10n.statusBarCustomHint),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: Color(G.statusBarCustomColor.value),
                    shape: BoxShape.circle,
                    border: Border.all(color: Theme.of(context).dividerColor),
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.edit_outlined),
              ],
            ),
            onTap: () => _showStatusBarColorPicker(context, l10n),
          ),
        SwitchListTile(
          secondary: const Icon(Icons.visibility_off_outlined),
          title: Text(l10n.statusBarHideText),
          subtitle: Text(l10n.statusBarHideTextSubtitle),
          value: G.statusBarHideText.value,
          onChanged: (value) async {
            await Util.setStatusBarHideText(value);
            if (mounted) {
              setState(() {});
            }
          },
        ),
        SwitchListTile(
          secondary: const Icon(Icons.wb_sunny_outlined),
          title: Text(l10n.keepScreenOn),
          value: Util.getGlobal("wakelock") as bool,
          onChanged: (value) {
            G.prefs.setBool("wakelock", value);
            WakelockPlus.toggle(enable: value);
            setState(() {});
          },
        ),
        SwitchListTile(
          secondary: const Icon(Icons.rocket_launch_outlined),
          title: Text(l10n.startWithGUI),
          value: Util.getGlobal("autoLaunchGUI") as bool,
          onChanged: (value) {
            G.prefs.setBool("autoLaunchGUI", value);
            setState(() {});
          },
        ),
      ],
    );
  }

  Future<void> _showStatusBarColorPicker(
    BuildContext context,
    AppLocalizations l10n,
  ) async {
    final Color? color = await showDialog<Color>(
      context: context,
      builder: (dialogContext) => _StatusBarColorDialog(
        l10n: l10n,
        initialColor: Color(G.statusBarCustomColor.value),
      ),
    );
    if (color != null) {
      await Util.setStatusBarCustomColor(color);
      if (mounted) {
        setState(() {});
      }
    }
  }

  String _imageQualityLabel(AppLocalizations l10n, int mode) {
    switch (mode) {
      case 0:
        return l10n.imageQualityOriginal;
      case 2:
        return l10n.imageQualitySmall;
      case 1:
      default:
        return l10n.imageQualityStandard;
    }
  }

  Future<void> _showImageQualityPicker(BuildContext context, AppLocalizations l10n) async {
    final options = <int, String>{
      0: l10n.imageQualityOriginal,
      1: l10n.imageQualityStandard,
      2: l10n.imageQualitySmall,
    };
    final current = Util.getGlobal("imageCompressMode") as int;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(l10n.imageQuality),
          contentPadding: const EdgeInsets.symmetric(vertical: 8),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: options.entries.map((e) {
              final selected = e.key == current;
              return ListTile(
                title: Text(e.value),
                trailing: selected
                    ? Icon(Icons.check, color: Theme.of(dialogContext).colorScheme.primary)
                    : null,
                onTap: () {
                  Navigator.of(dialogContext).pop();
                  G.prefs.setInt("imageCompressMode", e.key);
                  Util.applyImageCompressConfig();
                  setState(() {});
                },
              );
            }).toList(),
          ),
        );
      },
    );
  }

  String _imageFormatLabel(AppLocalizations l10n, int format) {
    switch (format) {
      case 1:
        return l10n.imageFormatWebp;
      case 0:
      default:
        return l10n.imageFormatJpeg;
    }
  }

  Future<void> _showImageFormatPicker(BuildContext context, AppLocalizations l10n) async {
    final options = <int, String>{
      0: l10n.imageFormatJpeg,
      1: l10n.imageFormatWebp,
    };
    final current = Util.getGlobal("imageFormat") as int;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(l10n.imageFormat),
          contentPadding: const EdgeInsets.symmetric(vertical: 8),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: options.entries.map((e) {
              final selected = e.key == current;
              return ListTile(
                title: Text(e.value),
                trailing: selected
                    ? Icon(Icons.check, color: Theme.of(dialogContext).colorScheme.primary)
                    : null,
                onTap: () {
                  Navigator.of(dialogContext).pop();
                  G.prefs.setInt("imageFormat", e.key);
                  Util.applyImageCompressConfig();
                  setState(() {});
                },
              );
            }).toList(),
          ),
        );
      },
    );
  }

  Widget _buildActionItem({
    required BuildContext context,
    required IconData icon,
    required String title,
    String? description,
    bool iconBadge = true,
    required Widget control,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final Widget? subtitleText = description == null
        ? null
        : Text(
            description,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
          );
    if (!iconBadge) {
      return ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(icon),
        title: Text(title),
        subtitle: subtitleText,
        trailing: control,
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 20, color: colorScheme.onPrimaryContainer),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                if (subtitleText != null) ...[
                  const SizedBox(height: 2),
                  subtitleText,
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          control,
        ],
      ),
    );
  }

  // Pre-API 31 network_info_plus formats the IP with the device's locale,
  // so Arabic/Persian locales can return non-ASCII digits.
  String _asciiDigits(String input) {
    final buffer = StringBuffer();
    for (final rune in input.runes) {
      if (rune >= 0x0660 && rune <= 0x0669) {
        buffer.write(rune - 0x0660); // Arabic-Indic
      } else if (rune >= 0x06F0 && rune <= 0x06F9) {
        buffer.write(rune - 0x06F0); // Extended Arabic-Indic (Persian)
      } else {
        buffer.writeCharCode(rune);
      }
    }
    return buffer.toString();
  }

  //手动开启「自动选择启动后访问地址」时的提示
  //通过「自动切换可用端口」模板触发时不弹窗
  Future<void> _showAutoDetectPortHint(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    await showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.autoDetectPort),
        content: Text(l10n.autoDetectPortManualHint),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(AppLocalizations.of(context)!.confirm),
          ),
        ],
      ),
    );
  }

  Future<void> _applyStartCommandPreset({
    required String confirmTitle,
    required String confirmContent,
    required String command,
    required String successMessage,
    bool enableAutoDetectPort = false,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (confirmContext) => AlertDialog(
        title: Text(confirmTitle),
        content: Text(confirmContent),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(confirmContext).pop(false),
            child: Text(AppLocalizations.of(context)!.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(confirmContext).pop(true),
            child: Text(AppLocalizations.of(context)!.confirm),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await Util.setCurrentProp("appStartCommand", command);
      if (enableAutoDetectPort) {
        await G.prefs.setBool("autoDetectPort", true);
      }
      if (mounted) {
        setState(() {});
        messenger.showSnackBar(
            SnackBar(content: Text(successMessage))
        );
      }
    }
  }

  Widget _buildUpgradeReinstallSettings(BuildContext context, AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            l10n.restartRequiredHint,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
        ),
        SwitchListTile(
          secondary: const Icon(Icons.system_update),
          title: Text(l10n.reinstallTrilium),
          value: Util.getGlobal("reinstallTrilium") as bool,
          onChanged: (value) {
            G.prefs.setBool("reinstallTrilium", value);
            setState(() {});
          },
        ),
        SwitchListTile(
          secondary: const Icon(Icons.restart_alt),
          title: Text(l10n.reinstallBootPackage),
          value: Util.getGlobal("reinstallBootstrap") as bool,
          onChanged: (value) {
            G.prefs.setBool("reinstallBootstrap", value);
            setState(() {});
          },
        ),
        SwitchListTile(
          secondary: const Icon(Icons.storage),
          title: Text(l10n.reinstallRootfs),
          value: G.prefs.getBool("reinstallRootfs") ?? false,
          onChanged: (value) {
            G.prefs.setBool("reinstallRootfs", value);
            setState(() {});
          },
        ),
      ],
    );
  }

  Widget _buildMaintenanceTools(BuildContext context, AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildActionButton(context, l10n.ignoreBatteryOptimization, Icons.battery_saver_outlined, () {
              Permission.ignoreBatteryOptimizations.request();
            }),
            const SizedBox(width: 8),
            _buildActionButton(context, l10n.clearAppCache, Icons.cleaning_services_outlined, () async {
              await Util.clearAppCache();
            }),
            const SizedBox(width: 8),
            _buildActionButton(context, l10n.signal9ErrorPage, Icons.bug_report_outlined, () async {
              await D.androidChannel.invokeMethod("launchSignal9Page", {});
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton(BuildContext context, String label, IconData icon, VoidCallback onPressed) {
    final colorScheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Material(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 24, color: colorScheme.primary),
                const SizedBox(height: 6),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, height: 1.2, color: colorScheme.onSurface),
                ),
              ],
            ),
          ),
        ),
       ),
     );
   }
}

class _AppStartCommandDialog extends StatefulWidget {
  final AppLocalizations l10n;

  const _AppStartCommandDialog({required this.l10n});

  @override
  State<_AppStartCommandDialog> createState() => _AppStartCommandDialogState();
}

class _AppStartCommandDialogState extends State<_AppStartCommandDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: Util.getCurrentProp("appStartCommand"));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.triliumStartupCommand,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            Expanded(
              child: TextField(
                controller: _controller,
                autofocus: true,
                expands: true,
                minLines: null,
                maxLines: null,
                keyboardType: TextInputType.multiline,
                textAlignVertical: TextAlignVertical.top,
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  labelText: l10n.triliumStartupCommand,
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  icon: const Icon(Icons.restore, size: 18),
                  label: Text(l10n.reset),
                  onPressed: () async {
                    final bool? confirm = await showDialog<bool>(
                      context: context,
                      builder: (confirmContext) => AlertDialog(
                        title: Text(l10n.resetDefaultStartupCommand),
                        content: Text(l10n.confirmResetToDefaultTriliumStartCommand),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(confirmContext).pop(false),
                            child: Text(l10n.cancel),
                          ),
                          TextButton(
                            onPressed: () => Navigator.of(confirmContext).pop(true),
                            child: Text(l10n.confirm),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true && mounted) {
                      setState(() { _controller.text = D.triliumStartCommand; });
                    }
                  },
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(l10n.cancel),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(_controller.text),
                      child: Text(l10n.confirm),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusBarColorDialog extends StatefulWidget {
  final AppLocalizations l10n;
  final Color initialColor;

  const _StatusBarColorDialog({required this.l10n, required this.initialColor});

  @override
  State<_StatusBarColorDialog> createState() => _StatusBarColorDialogState();
}

class _StatusBarColorDialogState extends State<_StatusBarColorDialog> {
  static const List<Color> _presetColors = [
    Color(0xFF000000),
    Color(0xFF212121),
    Color(0xFF424242),
    Color(0xFF616161),
    Color(0xFF795548),
    Color(0xFF3F51B5),
    Color(0xFF2196F3),
    Color(0xFF03A9F4),
    Color(0xFF00BCD4),
    Color(0xFF009688),
    Color(0xFF4CAF50),
    Color(0xFF8BC34A),
    Color(0xFFFFC107),
    Color(0xFFFF9800),
    Color(0xFFFF5722),
    Color(0xFFF44336),
    Color(0xFFE91E63),
    Color(0xFF9C27B0),
    Color(0xFF673AB7),
    Color(0xFF607D8B),
    Color(0xFF9E9E9E),
    Color(0xFFBDBDBD),
    Color(0xFFE0E0E0),
    Color(0xFFFFFFFF),
  ];

  late Color _color = widget.initialColor;
  late final TextEditingController _controller =
      TextEditingController(text: _toHex(widget.initialColor));
  String? _error;

  static String _toHex(Color color) {
    return color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase();
  }

  static Color? _parseColor(String input) {
    String text = input.trim().replaceAll('#', '');
    if (text.length == 8) {
      text = text.substring(2);
    }
    if (text.length != 6) {
      return null;
    }
    final int? value = int.tryParse(text, radix: 16);
    return value == null ? null : Color(0xFF000000 | value);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _selectColor(Color color) {
    setState(() {
      _color = color;
      _controller.text = _toHex(color);
      _error = null;
    });
  }

  void _onHexChanged(String value) {
    final Color? parsed = _parseColor(value);
    setState(() {
      _error = parsed == null ? widget.l10n.statusBarInvalidColor : null;
      if (parsed != null) {
        _color = parsed;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(widget.l10n.statusBarPickColor),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 48,
              decoration: BoxDecoration(
                color: _color,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _presetColors.map((preset) {
                final bool selected = preset.toARGB32() == _color.toARGB32();
                return InkWell(
                  onTap: () => _selectColor(preset),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: preset,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: selected ? colorScheme.primary : colorScheme.outlineVariant,
                        width: selected ? 3 : 1,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _controller,
              maxLength: 8,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                labelText: widget.l10n.statusBarHexColor,
                prefixText: '#',
                border: const OutlineInputBorder(),
                errorText: _error,
                errorMaxLines: 2,
              ),
              onChanged: _onHexChanged,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(widget.l10n.cancel),
        ),
        TextButton(
          onPressed: () {
            final Color? parsed = _parseColor(_controller.text);
            if (parsed == null) {
              setState(() {
                _error = widget.l10n.statusBarInvalidColor;
              });
              return;
            }
            Navigator.of(context).pop(parsed);
          },
          child: Text(widget.l10n.confirm),
        ),
      ],
    );
  }
}