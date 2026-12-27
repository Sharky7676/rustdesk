// Zuchuat IT & Cyber – petits composants partagés par les écrans ZuchuatRemote.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/state_model.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';

import 'zr_theme.dart';

/// Langues proposées, dans l'ordre d'affichage (même liste que ZUCHUAT_LANGS
/// dans src/lang.rs).
const List<List<String>> kZrLangs = [
  ['fr', 'Français'],
  ['de', 'Deutsch'],
  ['it', 'Italiano'],
  ['en', 'English'],
];

/// Langue courante : toujours l'une des quatre, français par défaut.
String zrCurrentLang() {
  final saved = bind.mainGetLocalOption(key: kCommConfKeyLang).toLowerCase();
  for (final l in kZrLangs) {
    if (l[0] == saved) return saved;
  }
  return 'fr';
}

/// Langue des textes fournis par Flutter lui-même (menus copier/coller,
/// infobulles système) : celle de l'application, pas celle du système.
Locale zrLocale() => Locale(zrCurrentLang());

/// Enregistre la langue et recharge toutes les fenêtres (même séquence que le
/// réglage « Langue » d'origine).
Future<void> zrSetLang(String lang) async {
  await bind.mainSetLocalOption(key: kCommConfKeyLang, value: lang);
  await reloadAllWindows();
  bind.mainChangeLanguage(lang: lang);
}

/// Mode technicien. La variante « technicien » s'ouvre toujours sur l'écran
/// technicien ; « Accueil » ne vaut que jusqu'à la fermeture du programme.
/// La variante « client » (conn-type incoming) n'a pas de mode technicien :
/// ZrHomeSwitcher ne construit jamais cet écran, quelle que soit cette valeur.
class ZrMode {
  ZrMode._();

  static final RxBool technician = true.obs;

  static Future<void> set(bool on) async {
    technician.value = on;
  }
}

/// Écusson Zuchuat IT & Cyber (fichier vectoriel de la charte, non redessiné).
class ZrShield extends StatelessWidget {
  final double size;
  const ZrShield({Key? key, this.size = 40}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      'assets/zuchuat/ecusson.svg',
      height: size,
      width: size * 120 / 130,
    );
  }
}

/// Bandeau nuit en tête des écrans : écusson, nom, mention, et actions à droite.
class ZrBrandBar extends StatelessWidget {
  final String caption;
  final List<Widget> actions;
  const ZrBrandBar({Key? key, required this.caption, this.actions = const []})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      color: ZrColors.night,
      padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
      child: Row(
        children: [
          const ZrShield(size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  kZrPublisher,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ZrText.serif(19, ZrColors.white),
                ),
                const SizedBox(height: 2),
                Text(
                  caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ZrText.sans(12.5, ZrColors.mint,
                      weight: FontWeight.w500),
                ),
              ],
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}

/// Bouton discret posé sur le bandeau nuit.
class ZrBarButton extends StatelessWidget {
  final IconData? icon;
  final String label;
  final VoidCallback onTap;
  const ZrBarButton(
      {Key? key, this.icon, required this.label, required this.onTap})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: ZrColors.givre,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        minimumSize: const Size(0, 36),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) Icon(icon, size: 16, color: ZrColors.givre),
          if (icon != null) const SizedBox(width: 6),
          Text(label,
              style: ZrText.sans(13, ZrColors.givre, weight: FontWeight.w500)),
        ],
      ),
    );
  }
}

/// Sélecteur de langue discret (bandeau nuit) : FR, DE, IT, EN.
class ZrLanguageMenu extends StatelessWidget {
  const ZrLanguageMenu({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final current = zrCurrentLang();
    return PopupMenuButton<String>(
      tooltip: translate('Language'),
      initialValue: current,
      onSelected: (lang) {
        if (lang != current) zrSetLang(lang);
      },
      itemBuilder: (context) => [
        for (final l in kZrLangs)
          PopupMenuItem<String>(
            value: l[0],
            height: 36,
            child: Text(l[1], style: const TextStyle(fontSize: 14)),
          ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.language, size: 16, color: ZrColors.givre),
            const SizedBox(width: 6),
            Text(current.toUpperCase(),
                style: ZrText.sans(13, ZrColors.givre,
                    weight: FontWeight.w600)),
            const Icon(Icons.arrow_drop_down, size: 18, color: ZrColors.givre),
          ],
        ),
      ),
    );
  }
}

/// Carte : fond de surface, filet, coins de 12.
class ZrCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const ZrCard(
      {Key? key,
      required this.child,
      this.padding = const EdgeInsets.all(20)})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    final p = ZrPalette.of(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.border),
      ),
      child: child,
    );
  }
}

/// Bouton « Copier » avec libellé.
class ZrCopyButton extends StatelessWidget {
  final String Function() value;
  const ZrCopyButton({Key? key, required this.value}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final p = ZrPalette.of(context);
    return OutlinedButton.icon(
      onPressed: () {
        Clipboard.setData(ClipboardData(text: value()));
        showToast(translate('Copied'));
      },
      icon: Icon(Icons.copy_rounded, size: 16, color: p.accent),
      label: Text(translate('Copy')),
      style: OutlinedButton.styleFrom(
        foregroundColor: p.text,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        minimumSize: const Size(0, 40),
      ),
    );
  }
}

/// État du service, avec une pastille : « Prêt », « Connexion au réseau… »,
/// « Pas d'Internet », ou service arrêté. Interroge l'état toutes les secondes,
/// comme le faisait OnlineStatusWidget.
class ZrStatus extends StatefulWidget {
  final RxBool svcStopped;
  final bool compact;
  const ZrStatus({Key? key, required this.svcStopped, this.compact = false})
      : super(key: key);

  @override
  State<ZrStatus> createState() => _ZrStatusState();
}

class _ZrStatusState extends State<ZrStatus> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _update();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _update());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _update() async {
    try {
      final status =
          jsonDecode(await bind.mainGetConnectStatus()) as Map<String, dynamic>;
      final statusNum = status['status_num'] as int;
      if (statusNum == 0) {
        stateGlobal.svcStatus.value = SvcStatus.connecting;
      } else if (statusNum == 1) {
        stateGlobal.svcStatus.value = SvcStatus.ready;
      } else {
        stateGlobal.svcStatus.value = SvcStatus.notReady;
      }
      try {
        stateGlobal.videoConnCount.value = status['video_conn_count'] as int;
      } catch (_) {}
    } catch (e) {
      debugPrint('ZrStatus: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = ZrPalette.of(context);
    return Obx(() {
      final stopped = widget.svcStopped.value;
      final status = stateGlobal.svcStatus.value;
      Color fg;
      Color bg;
      String label;
      if (stopped) {
        fg = p.warn;
        bg = p.warnBg;
        label = translate('zr_status_stopped');
      } else if (status == SvcStatus.ready) {
        fg = p.ok;
        bg = p.okBg;
        label = translate('Ready');
      } else if (status == SvcStatus.connecting) {
        fg = p.warn;
        bg = p.warnBg;
        label = translate('zr_status_connecting');
      } else {
        fg = p.danger;
        bg = p.dangerBg;
        label = translate('zr_status_offline');
      }
      final pill = Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ZrText.sans(widget.compact ? 13 : 14.5, fg,
                    weight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );
      if (!stopped) return pill;
      return Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 10,
        runSpacing: 6,
        children: [
          pill,
          TextButton(
            onPressed: () async {
              await start_service(true);
            },
            child: Text(translate('zr_start')),
          ),
        ],
      );
    });
  }
}
