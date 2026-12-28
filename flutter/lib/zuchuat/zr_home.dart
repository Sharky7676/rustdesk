// Zuchuat IT & Cyber – fenêtre d'accueil de la personne dépannée.
//
// But : comprendre en trois secondes ce qu'il faut dicter au téléphone.
//  - le numéro (ID) en très grand, groupé par trois chiffres, avec « Copier » ;
//  - le code à usage unique, seulement si le mode de connexion l'utilise
//    (avec l'acceptation par clic imposée par zuchuat_branding.py, il n'y a
//    pas de code : la personne clique sur « Accepter ») ;
//  - un état clair et une phrase rassurante.
//
// Aucune logique de connexion ici : tout vient de ServerModel et des fonctions
// existantes (bind.*).

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/desktop/pages/desktop_tab_page.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/models/server_model.dart';
import 'package:flutter_hbb/models/state_model.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';

import 'zr_about.dart';
import 'zr_technician.dart';
import 'zr_theme.dart';
import 'zr_widgets.dart';

/// Choisit l'écran : accueil (par défaut) ou mode technicien.
class ZrHomeSwitcher extends StatelessWidget {
  final RxBool svcStopped;

  /// Cartes d'aide d'origine (installation, autorisations macOS, erreur système).
  final Widget helpCards;

  const ZrHomeSwitcher(
      {Key? key, required this.svcStopped, required this.helpCards})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    final canBeTechnician = !bind.isIncomingOnly();
    final canBeHelped = !bind.isOutgoingOnly();
    return ChangeNotifierProvider.value(
      value: gFFI.serverModel,
      child: ZrMainWindowListener(child: Obx(() {
        // Toujours lire la valeur observée (Obx l'exige), même si le mode
        // technicien n'est pas disponible dans cette variante.
        final wanted = ZrMode.technician.value;
        final technician = canBeTechnician && (wanted || !canBeHelped);
        return technician
            ? ZrTechnician(svcStopped: svcStopped, canLeave: canBeHelped)
            : ZrHome(
                svcStopped: svcStopped,
                helpCards: helpCards,
                showTechnicianButton: canBeTechnician,
              );
      })),
    );
  }
}

/// Reprend les réactions aux événements de la fenêtre principale que portait
/// ConnectionPage (qui n'est plus affichée) : fermeture, plein écran,
/// rafraîchissement après réduction sous Windows.
class ZrMainWindowListener extends StatefulWidget {
  final Widget child;
  const ZrMainWindowListener({Key? key, required this.child}) : super(key: key);

  @override
  State<ZrMainWindowListener> createState() => _ZrMainWindowListenerState();
}

class _ZrMainWindowListenerState extends State<ZrMainWindowListener>
    with WindowListener {
  bool _minimized = false;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
  }

  @override
  void onWindowEvent(String eventName) {
    super.onWindowEvent(eventName);
    if (eventName == 'minimize') {
      _minimized = true;
    } else if (eventName == 'maximize' || eventName == 'restore') {
      if (_minimized && isWindows) {
        // Windows ne redessine pas une fenêtre réduite.
        Get.forceAppUpdate();
      }
      _minimized = false;
    }
  }

  @override
  void onWindowEnterFullScreen() {
    stateGlobal.resizeEdgeSize.value = 0;
  }

  @override
  void onWindowLeaveFullScreen() {
    stateGlobal.resizeEdgeSize.value = stateGlobal.isMaximized.isTrue
        ? kMaximizeEdgeSize
        : windowResizeEdgeSize;
  }

  @override
  void onWindowClose() {
    super.onWindowClose();
    bind.mainOnMainWindowClose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class ZrHome extends StatelessWidget {
  final RxBool svcStopped;
  final Widget helpCards;
  final bool showTechnicianButton;

  const ZrHome(
      {Key? key,
      required this.svcStopped,
      required this.helpCards,
      required this.showTechnicianButton})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    final p = ZrPalette.of(context);
    return Container(
      color: p.bg,
      child: Column(
        children: [
          ZrBrandBar(
            caption: translate('zr_tagline'),
            actions: [
              if (showTechnicianButton) const ZrAccountButton(),
              const ZrLanguageMenu(),
            ],
          ),
          Expanded(
            child: LayoutBuilder(builder: (context, constraints) {
              return SingleChildScrollView(
                child: ConstrainedBox(
                  constraints:
                      BoxConstraints(minHeight: constraints.maxHeight),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 22, 24, 12),
                        child: _body(context, p),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
          _footer(context, p),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, ZrPalette p) {
    return Consumer<ServerModel>(builder: (context, model, child) {
      // Le code n'est affiché que s'il sert vraiment à se connecter.
      final showCode = model.approveMode != 'click' &&
          model.verificationMethod != kUsePermanentPassword;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            translate(showCode ? 'zr_home_title_code' : 'zr_home_title'),
            textAlign: TextAlign.center,
            style: ZrText.serif(showCode ? 22 : 25, p.title),
          ),
          SizedBox(height: showCode ? 12 : 16),
          ZrCard(
            padding: showCode
                ? const EdgeInsets.fromLTRB(22, 14, 22, 14)
                : const EdgeInsets.fromLTRB(22, 18, 22, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Avec le code, le numéro est un peu plus petit pour que tout
                // tienne sans défilement dans la fenêtre par défaut (800 × 600).
                _IdBlock(model: model, size: showCode ? 42 : 50),
                if (showCode) Divider(height: 26, color: p.border),
                if (showCode) _CodeBlock(model: model),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Center(child: ZrStatus(svcStopped: svcStopped)),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Icon(Icons.verified_user_outlined,
                    size: 19, color: p.accent),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  translate(showCode ? 'zr_reassure_code' : 'zr_reassure'),
                  style: ZrText.sans(15, p.text2, height: 1.4),
                ),
              ),
            ],
          ),
          helpCards,
        ],
      );
    });
  }

  Widget _footer(BuildContext context, ZrPalette p) {
    final linkStyle = TextButton.styleFrom(
      foregroundColor: p.text3,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      minimumSize: const Size(0, 32),
      textStyle: const TextStyle(
          fontFamily: kZrSans, fontSize: 13, fontWeight: FontWeight.w500),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
      child: Row(
        children: [
          if (showTechnicianButton)
            TextButton(
              style: linkStyle,
              onPressed: () => ZrMode.set(true),
              child: Text(translate('zr_technician_mode')),
            ),
          const Spacer(),
          if (!bind.isDisableSettings())
            TextButton(
              style: linkStyle,
              onPressed: DesktopTabPage.onAddSetting,
              child: Text(translate('Settings')),
            )
          else
            // Réglages désactivés (variante « client ») : « À propos » et les
            // licences open source restent accessibles d'ici.
            TextButton(
              style: linkStyle,
              onPressed: zrShowAboutDialog,
              child: Text(translate('About')),
            ),
        ],
      ),
    );
  }
}

class _IdBlock extends StatelessWidget {
  final ServerModel model;
  final double size;
  const _IdBlock({Key? key, required this.model, required this.size})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    final p = ZrPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(translate('zr_your_number').toUpperCase(),
            style: ZrText.overline(p.accent)),
        const SizedBox(height: 8),
        // L'ID tient toujours sur une ligne : 9 ou 10 chiffres, quelle que soit
        // la largeur de la fenêtre ou la mise à l'échelle de Windows.
        AnimatedBuilder(
          animation: model.serverId,
          builder: (context, _) => FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              model.serverId.text,
              maxLines: 1,
              style: ZrText.mono(size, p.title, spacing: 1),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: ZrCopyButton(value: () => model.serverId.text),
        ),
      ],
    );
  }
}

class _CodeBlock extends StatelessWidget {
  final ServerModel model;
  const _CodeBlock({Key? key, required this.model}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final p = ZrPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(translate('zr_code_label').toUpperCase(),
            style: ZrText.overline(p.accent)),
        const SizedBox(height: 8),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            zrGroupCode(model.serverPasswd.text),
            maxLines: 1,
            style: ZrText.mono(28, p.title, spacing: 1),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            ZrCopyButton(value: () => model.serverPasswd.text),
            OutlinedButton.icon(
              onPressed: () => bind.mainUpdateTemporaryPassword(),
              icon: Icon(Icons.refresh_rounded, size: 16, color: p.accent),
              label: Text(translate('zr_new_code')),
              style: OutlinedButton.styleFrom(
                foregroundColor: p.text,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                minimumSize: const Size(0, 40),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Affiche le code par groupes de quatre caractères (« k7m2 p9xd ») pour le
/// dicter plus facilement. La valeur copiée reste le code d'origine.
String zrGroupCode(String code) {
  if (code.length <= 4 || code.contains(' ')) return code;
  final parts = <String>[];
  for (var i = 0; i < code.length; i += 4) {
    parts.add(code.substring(i, i + 4 > code.length ? code.length : i + 4));
  }
  return parts.join(' ');
}
