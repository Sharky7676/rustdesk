// Zuchuat IT & Cyber – fenêtre d'acceptation et de session en cours (côté
// personne dépannée). Remplace l'en-tête, la grille d'autorisations et les
// boutons d'origine de server_page.dart, sans toucher à la logique :
//  - « Accepter » appelle ServerModel.sendLoginResponse(client, true) ;
//  - « Refuser » et « Arrêter la session » appellent bind.cmCloseConnection ;
//  - chaque clic passe par checkClickTime(), la protection d'origine qui
//    empêche le technicien distant de cliquer lui-même sur ces boutons.
//
// Différence voulue avec l'original : la fenêtre ne se réduit plus après
// « Accepter ». Elle reste visible pendant toute la session, avec le bouton
// rouge « Arrêter la session ».

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/desktop/pages/server_page.dart';
import 'package:flutter_hbb/models/chat_model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/server_model.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';

import 'zr_theme.dart';

class ZrCmCard extends StatefulWidget {
  final Client client;
  const ZrCmCard({Key? key, required this.client}) : super(key: key);

  @override
  State<ZrCmCard> createState() => _ZrCmCardState();
}

class _ZrCmCardState extends State<ZrCmCard>
    with AutomaticKeepAliveClientMixin {
  Client get client => widget.client;

  final _seconds = 0.obs;
  Timer? _timer;

  // macOS : autorisations du système encore manquantes (vrai = accordée).
  bool _macScreen = true;
  bool _macControl = true;

  @override
  bool get wantKeepAlive => true;

  /// macOS peut refuser l'écran ou la souris même après « Accepter ».
  void _checkMac() {
    if (!isMacOS || !mounted || !_isRemote) return;
    if (!client.authorized || client.disconnected) return;
    final screen = bind.mainIsCanScreenRecording(prompt: false);
    final control = bind.mainIsProcessTrusted(prompt: false);
    if (screen != _macScreen || control != _macControl) {
      setState(() {
        _macScreen = screen;
        _macControl = control;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (client.authorized && !client.disconnected) {
        _seconds.value = _seconds.value + 1;
        if (_seconds.value % 2 == 1) _checkMac();
      }
    });
    // Comme l'en-tête d'origine : signale l'onglet sélectionné après la
    // première image (le rappel peut appeler setState).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      gFFI.serverModel.tabController.onSelected?.call(client.id.toString());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  bool get _isRemote => client.type_() == ClientType.remote;

  // ---------------------------------------------------------------- actions

  void _guard(VoidCallback action) => checkClickTime(client.id, action);

  void _accept({bool elevate = false}) {
    final model = Provider.of<ServerModel>(context, listen: false);
    _guard(() {
      model.sendLoginResponse(client, true);
      if (elevate) {
        model.setShowElevation(false);
        bind.cmElevatePortable(connId: client.id);
      }
    });
  }

  void _elevate() {
    final model = Provider.of<ServerModel>(context, listen: false);
    _guard(() {
      model.setShowElevation(false);
      bind.cmElevatePortable(connId: client.id);
    });
  }

  void _stop() => _guard(() => bind.cmCloseConnection(connId: client.id));

  void _close() => _guard(() async {
        await bind.cmRemoveDisconnectedConnection(connId: client.id);
        if (await bind.cmGetClientsLength() == 0) {
          windowManager.close();
        }
      });

  void _setPermission(String name, bool enabled, void Function() apply) {
    _guard(() {
      bind.cmSwitchPermission(connId: client.id, name: name, enabled: enabled);
      setState(apply);
    });
  }

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final p = ZrPalette.of(context);
    final model = Provider.of<ServerModel>(context);
    final Widget state;
    final Widget actions;
    if (!client.authorized) {
      state = _requestLine(p);
      actions = _requestActions(p, model);
    } else if (client.disconnected) {
      state = _banner(p, p.text2, p.bg, translate('zr_cm_ended'), null);
      actions = _bigButton(
          label: translate('Close'),
          background: p.accent,
          foreground: p.onAccent,
          onTap: _close);
    } else {
      state = _banner(
        p,
        p.ok,
        p.okBg,
        translate('zr_cm_in_progress'),
        Obx(() => Text(
              formatDurationToTime(Duration(seconds: _seconds.value)),
              style: ZrText.mono(13, p.ok),
            )),
      );
      actions = _sessionActions(p, model);
    }
    final showPermissions = _isRemote && !client.disconnected;
    return Container(
      color: p.surface,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(p),
          const SizedBox(height: 8),
          state,
          const SizedBox(height: 8),
          if (client.authorized &&
              !client.disconnected &&
              (!_macScreen || !_macControl))
            _macNotice(p),
          Expanded(
            child: showPermissions
                ? _permissions(p)
                : const SizedBox.shrink(),
          ),
          const SizedBox(height: 8),
          actions,
        ],
      ),
    );
  }

  Widget _header(ZrPalette p) {
    final initial = client.name.isNotEmpty ? client.name[0].toUpperCase() : '?';
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
              color: ZrColors.night, shape: BoxShape.circle),
          child: Text(initial, style: ZrText.serif(22, ZrColors.white)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                client.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ZrText.serif(19, p.title),
              ),
              const SizedBox(height: 2),
              Text(
                formatIdForDisplay(client.peerId),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ZrText.mono(13, p.text2, weight: FontWeight.w400),
              ),
            ],
          ),
        ),
        if (client.authorized && !client.disconnected && _isRemote)
          IconButton(
            tooltip: translate('Chat'),
            splashRadius: kDesktopIconButtonSplashRadius,
            icon: Icon(Icons.chat_bubble_outline_rounded,
                size: 20, color: p.text2),
            onPressed: () => _guard(() => gFFI.chatModel
                .toggleCMChatPage(MessageKey(client.peerId, client.id))),
          ),
      ],
    );
  }

  Widget _requestLine(ZrPalette p) {
    final String key;
    switch (client.type_()) {
      case ClientType.remote:
        key = 'zr_cm_ask_screen';
        break;
      case ClientType.file:
        key = 'zr_cm_ask_files';
        break;
      default:
        key = 'Request access to your device';
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(translate(key),
            style:
                ZrText.sans(15, p.text, weight: FontWeight.w500, height: 1.3)),
        const SizedBox(height: 6),
        // Rappel de prudence : on n'accepte que si l'on attend cet appel.
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
          decoration: BoxDecoration(
              color: p.warnBg, borderRadius: BorderRadius.circular(8)),
          child: Text(translate('zr_cm_phone_only'),
              style: ZrText.sans(12.5, p.warn,
                  weight: FontWeight.w500, height: 1.3)),
        ),
      ],
    );
  }

  /// Autorisation macOS manquante : l'écran d'abord, puis la souris.
  Widget _macNotice(ZrPalette p) {
    final screenMissing = !_macScreen;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
      decoration: BoxDecoration(
          color: p.warnBg, borderRadius: BorderRadius.circular(8)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(translate(screenMissing ? 'zr_mac_screen' : 'zr_mac_control'),
              style: ZrText.sans(12.5, p.warn,
                  weight: FontWeight.w500, height: 1.3)),
          TextButton(
            style: TextButton.styleFrom(
                foregroundColor: p.warn,
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 30)),
            onPressed: () => _guard(() {
              if (screenMissing) {
                bind.mainIsCanScreenRecording(prompt: true);
              } else {
                bind.mainIsProcessTrusted(prompt: true);
              }
            }),
            child: Text(translate('zr_mac_open')),
          ),
        ],
      ),
    );
  }

  Widget _banner(
      ZrPalette p, Color fg, Color bg, String label, Widget? trailing) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
      child: Row(
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ZrText.sans(14.5, fg, weight: FontWeight.w600)),
          ),
          if (trailing != null) trailing,
        ],
      ),
    );
  }

  // --- ce que le technicien peut faire (interrupteurs d'origine) -------------

  Widget _permissions(ZrPalette p) {
    final canModify =
        bind.mainGetBuildinOption(key: kOptionEnablePermChangeInAcceptWindow) !=
            'N';
    Widget row(IconData icon, String label, bool value, String name,
        void Function(bool) apply) {
      // 24 px par ligne. Pendant la demande, la liste défile si les huit lignes
      // (Windows) ne tiennent pas au-dessus de « Accepter » et « Refuser ».
      return SizedBox(
        height: 24,
        child: Row(
          children: [
            Icon(icon, size: 17, color: value ? p.accent : p.text3),
            const SizedBox(width: 9),
            Expanded(
              child: Text(translate(label),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ZrText.sans(13.5, value ? p.text : p.text3)),
            ),
            SizedBox(
              height: 22,
              child: FittedBox(
                fit: BoxFit.fitHeight,
                child: Switch(
                  value: value,
                  onChanged: canModify
                      ? (v) => _setPermission(name, v, () => apply(v))
                      : null,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          translate(client.authorized ? 'zr_cm_can_now' : 'zr_cm_will_can')
              .toUpperCase(),
          style: ZrText.overline(p.text3),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              row(Icons.mouse_outlined, 'zr_perm_keyboard', client.keyboard,
                  'keyboard', (v) => client.keyboard = v),
              row(Icons.content_paste_rounded, 'zr_perm_clipboard',
                  client.clipboard, 'clipboard', (v) => client.clipboard = v),
              row(Icons.volume_up_outlined, 'zr_perm_audio', client.audio,
                  'audio', (v) => client.audio = v),
              row(Icons.upload_file_outlined, 'zr_perm_file', client.file,
                  'file', (v) => client.file = v),
              row(Icons.restart_alt_rounded, 'zr_perm_restart', client.restart,
                  'restart', (v) => client.restart = v),
              row(Icons.videocam_outlined, 'zr_perm_recording',
                  client.recording, 'recording', (v) => client.recording = v),
              if (isWindows)
                row(Icons.block, 'zr_perm_block_input', client.blockInput,
                    'block_input', (v) => client.blockInput = v),
              if (bind.mainSupportedPrivacyModeImpls() != '[]')
                row(
                    Icons.visibility_off_outlined,
                    'zr_perm_privacy',
                    client.privacyMode,
                    'privacy_mode',
                    (v) => client.privacyMode = v),
            ],
          ),
        ),
      ],
    );
  }

  // --- boutons ----------------------------------------------------------------

  Widget _bigButton(
      {required String label,
      required Color background,
      required Color foreground,
      required VoidCallback onTap,
      IconData? icon,
      Color? border,
      double height = 48}) {
    return SizedBox(
      height: height,
      child: Material(
        color: background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: border == null ? BorderSide.none : BorderSide(color: border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) Icon(icon, size: 19, color: foreground),
                if (icon != null) const SizedBox(width: 8),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(label,
                        maxLines: 1,
                        style: ZrText.sans(height >= 40 ? 17 : 14, foreground,
                            weight: FontWeight.w600)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _smallButton(ZrPalette p, String label, VoidCallback onTap,
      {IconData? icon}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: _bigButton(
          label: translate(label),
          background: p.surface,
          foreground: p.text,
          border: p.border,
          icon: icon,
          height: 34,
          onTap: onTap),
    );
  }

  Widget _requestActions(ZrPalette p, ServerModel model) {
    final showAccept = model.approveMode != 'password';
    final showElevation = bind.cmCanElevate() &&
        model.showElevation &&
        _isRemote &&
        bind.mainGetBuildinOption(
                key: kOptionHideElevateButtonInAcceptWindow) !=
            'Y';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showAccept && showElevation)
          Tooltip(
            message: translate('accept_and_elevate_btn_tooltip'),
            child: _smallButton(p, 'Accept and Elevate',
                () => _accept(elevate: true),
                icon: Icons.security_rounded),
          ),
        if (showAccept)
          _bigButton(
              label: translate('Accept'),
              icon: Icons.check_rounded,
              background: p.accent,
              foreground: p.onAccent,
              height: 48,
              onTap: _accept),
        if (showAccept) const SizedBox(height: 8),
        _bigButton(
            label: translate('zr_cm_refuse'),
            background: p.surface,
            foreground: p.text,
            border: p.border,
            height: 40,
            onTap: _stop),
      ],
    );
  }

  Widget _sessionActions(ZrPalette p, ServerModel model) {
    final showElevation =
        bind.cmCanElevate() && model.showElevation && _isRemote;
    final autoEnd = mainGetBoolOptionSync(kOptionAllowAutoDisconnect);
    final minutes = bind.mainGetOptionSync(key: kOptionAutoDisconnectTimeout);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (client.incomingVoiceCall)
          Row(
            children: [
              Expanded(
                child: _smallButton(
                    p,
                    'Accept',
                    () => _guard(() => bind.cmHandleIncomingVoiceCall(
                        id: client.id, accept: true)),
                    icon: Icons.call_rounded),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _smallButton(
                    p,
                    'Dismiss',
                    () => _guard(() => bind.cmHandleIncomingVoiceCall(
                        id: client.id, accept: false)),
                    icon: Icons.phone_disabled_rounded),
              ),
            ],
          ),
        if (client.inVoiceCall)
          _smallButton(p, 'Stop voice call',
              () => _guard(() => bind.cmCloseVoiceCall(id: client.id)),
              icon: Icons.call_end_rounded),
        if (client.fromSwitch)
          _smallButton(p, 'Switch Sides',
              () => _guard(() => bind.cmSwitchBack(connId: client.id)),
              icon: Icons.reply),
        if (showElevation)
          _smallButton(p, 'Elevate', _elevate, icon: Icons.security_rounded),
        if (autoEnd && minutes.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              translate('zr_cm_auto_end').replaceAll('%1', minutes),
              textAlign: TextAlign.center,
              style: ZrText.sans(12, p.text3),
            ),
          ),
        _bigButton(
            label: translate('zr_cm_stop'),
            icon: Icons.stop_circle_outlined,
            background: p.stop,
            foreground: ZrColors.white,
            height: 54,
            onTap: _stop),
      ],
    );
  }
}

/// « 123456789 » → « 123 456 789 » ; un identifiant non numérique est laissé tel quel.
String formatIdForDisplay(String id) {
  final digits = id.replaceAll(' ', '');
  if (digits.isEmpty || int.tryParse(digits) == null) return id;
  final out = StringBuffer();
  final first = digits.length % 3 == 0 ? 3 : digits.length % 3;
  out.write(digits.substring(0, first));
  for (var i = first; i < digits.length; i += 3) {
    out.write(' ');
    out.write(digits.substring(i, i + 3));
  }
  return out.toString();
}
