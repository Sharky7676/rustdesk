// Zuchuat IT & Cyber – page « À propos » et fenêtre « Licences open source ».
//
// La page « À propos » est au nom de Zuchuat IT & Cyber. Les mentions légales
// exigées par la licence AGPL-3.0 (origine RustDesk, copyright de Purslane Tech
// Pte. Ltd., absence de garantie, texte de la licence, lien vers le code source)
// restent accessibles en un clic par le lien « Licences open source ».
// Ne jamais retirer ce lien ni cette fenêtre.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/formatter/id_formatter.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:url_launcher/url_launcher_string.dart';

import 'zr_theme.dart';
import 'zr_widgets.dart';

const String kZrCustomizationYear = '2026';

class ZrAbout extends StatelessWidget {
  /// Vrai dans une fenêtre de dialogue : la carte seule, sans défilement propre.
  final bool embedded;
  const ZrAbout({Key? key, this.embedded = false}) : super(key: key);

  Future<Map<String, String>> _load() async {
    return {
      'version': await bind.mainGetVersion(),
      'buildDate': await bind.mainGetBuildDate(),
      'fingerprint': await bind.mainGetFingerprint(),
      'myId': await bind.mainGetMyId(),
    };
  }

  @override
  Widget build(BuildContext context) {
    final p = ZrPalette.of(context);
    return FutureBuilder<Map<String, String>>(
      future: _load(),
      builder: (context, snapshot) {
        final d = snapshot.data ?? const <String, String>{};
        Widget line(String label, String? value, {bool mono = false}) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 150,
                  child: Text(translate(label),
                      style: ZrText.sans(13.5, p.text3)),
                ),
                Expanded(
                  child: SelectableText(
                    value ?? '…',
                    style: mono
                        ? ZrText.mono(13, p.text, weight: FontWeight.w400)
                        : ZrText.sans(13.5, p.text),
                  ),
                ),
              ],
            ),
          );
        }

        Widget link(String label, VoidCallback onTap) {
          return InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                label,
                style: ZrText.sans(14, p.accent, weight: FontWeight.w500)
                    .copyWith(decoration: TextDecoration.underline),
              ),
            ),
          );
        }

        final card = ZrCard(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        const ZrShield(size: 56),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(kZrProductName,
                                  style: ZrText.serif(26, p.title)),
                              const SizedBox(height: 2),
                              Text(translate('zr_tagline'),
                                  style: ZrText.sans(14, p.text2)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    line('Version', d['version']),
                    line('Build Date', d['buildDate']),
                    line('ID', formatID(d['myId'] ?? '…'), mono: true),
                    line('Fingerprint', d['fingerprint'], mono: true),
                    Divider(height: 28, color: p.border),
                    Text('${translate('zr_published_by')} $kZrPublisher',
                        style: ZrText.sans(14, p.text)),
                    const SizedBox(height: 3),
                    Text(
                        '${translate('zr_customization')} © $kZrCustomizationYear $kZrPublisher',
                        style: ZrText.sans(14, p.text)),
                    const SizedBox(height: 8),
                    link(translate('Website'),
                        () => launchUrlString(kZrWebsite)),
                    Divider(height: 28, color: p.border),
                    link(translate('zr_open_source_licences'),
                        zrShowLicencesDialog),
                  ],
                ),
        );
        if (embedded) return card;
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(15, 15, 15, 15),
          child: Align(
            alignment: Alignment.topLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 540),
              child: card,
            ),
          ),
        );
      },
    );
  }
}

/// « À propos » dans une fenêtre : utilisé depuis l'accueil quand la page
/// Réglages est désactivée (variante « client »), pour que les mentions légales
/// restent à portée de clic.
void zrShowAboutDialog() {
  gFFI.dialogManager.show((setState, close, context) {
    return CustomAlertDialog(
      contentBoxConstraints: const BoxConstraints(maxWidth: 540),
      content: const SizedBox(width: 540, child: ZrAbout(embedded: true)),
      actions: [dialogButton('Close', onPressed: close)],
      onSubmit: close,
      onCancel: close,
    );
  });
}

/// Mentions légales : origine, copyright, licence, absence de garantie, code
/// source, licences des polices. Les textes de licence restent dans leur
/// version officielle (en anglais).
void zrShowLicencesDialog() {
  const texts = <List<String>>[
    ['GNU AGPL-3.0', 'assets/zuchuat/AGPL-3.0.txt'],
    ['OFL 1.1 – Source Serif 4', 'assets/zuchuat/OFL-SourceSerif4.txt'],
    ['OFL 1.1 – IBM Plex', 'assets/zuchuat/OFL-IBMPlex.txt'],
  ];
  var selected = 0;
  final cache = <int, Future<String>>{};
  Future<String> load(int i) =>
      cache.putIfAbsent(i, () => rootBundle.loadString(texts[i][1]));
  final scroll = ScrollController();

  gFFI.dialogManager.show((setState, close, context) {
    final p = ZrPalette.of(context);
    Widget para(String key) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(translate(key),
              style: ZrText.sans(13.5, p.text, height: 1.4)),
        );
    return CustomAlertDialog(
      title: Text(translate('zr_open_source_licences'),
          style: ZrText.serif(21, p.title)),
      contentBoxConstraints: const BoxConstraints(maxWidth: 620),
      content: SizedBox(
        width: 620,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            para('zr_lic_based_on'),
            para('zr_lic_agpl'),
            para('zr_lic_warranty'),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              children: [
                Text(translate('zr_lic_source'),
                    style: ZrText.sans(13.5, p.text)),
                InkWell(
                  onTap: () => launchUrlString(kZrSourceUrl),
                  child: Text(
                    kZrSourceUrl,
                    style: ZrText.mono(12.5, p.accent,
                            weight: FontWeight.w400)
                        .copyWith(decoration: TextDecoration.underline),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            para('zr_lic_fonts'),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (var i = 0; i < texts.length; i++)
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      backgroundColor:
                          i == selected ? p.accentTint : p.surface,
                      foregroundColor: p.text,
                      side: BorderSide(
                          color: i == selected ? p.accent : p.border),
                    ),
                    onPressed: () => setState(() => selected = i),
                    child: Text(texts[i][0]),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              height: 230,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: p.field,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: p.border),
              ),
              child: FutureBuilder<String>(
                future: load(selected),
                builder: (context, snapshot) {
                  return Scrollbar(
                    controller: scroll,
                    child: SingleChildScrollView(
                      controller: scroll,
                      child: SelectableText(
                        snapshot.data ?? '…',
                        style: ZrText.mono(11.5, p.text2,
                            weight: FontWeight.w400),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [dialogButton('Close', onPressed: close)],
      onSubmit: close,
      onCancel: close,
    );
  });
}
