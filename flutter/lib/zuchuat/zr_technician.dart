// Zuchuat IT & Cyber – mode technicien.
//
// Écran de travail du technicien, dans la même application que l'accueil :
//  - saisir l'ID d'un poste, « Se connecter », « Transfert de fichiers » ;
//  - « Mes clients » (carnet lié au compte) ou « Connexions récentes » (local) ;
//  - compte dans le bandeau : connexion et déconnexion (création : page web du serveur).
//
// Tout passe par le code existant : connect(), AbModel, UserModel, loginDialog().
// Le serveur de compte n'est appelé que depuis cet écran (voir aussi
// src/hbbs_http/sync.rs : heartbeat et sysinfo sont coupés).
// Aucun mot de passe ni hash de poste client n'est enregistré dans le carnet.

import 'dart:async';

import 'package:bot_toast/bot_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/formatter/id_formatter.dart';
import 'package:flutter_hbb/common/widgets/login.dart';
import 'package:flutter_hbb/models/peer_model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/server_model.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';

import 'zr_theme.dart';
import 'zr_widgets.dart';

/// Séparateur entre le nom du client et le nom du poste dans l'alias
/// (« Exemple SA – PC comptabilité »).
const String kZrAliasSeparator = ' – ';

String zrJoinAlias(String customer, String station) {
  final c = customer.trim();
  final s = station.trim();
  if (c.isEmpty) return s;
  if (s.isEmpty) return c;
  return '$c$kZrAliasSeparator$s';
}

List<String> zrSplitAlias(String alias) {
  final i = alias.indexOf(kZrAliasSeparator);
  if (i < 0) return [alias.trim(), ''];
  return [
    alias.substring(0, i).trim(),
    alias.substring(i + kZrAliasSeparator.length).trim()
  ];
}

bool zrAccountAvailable() => !bind.isDisableAccount() && !bind.isDisableAb();

/// Compte, dans le bandeau, à gauche des langues.
///  - déconnecté : bouton « Me connecter », qui ouvre directement la connexion ;
///  - connecté : nom du compte, avec « Me déconnecter » dans le menu.
class ZrAccountButton extends StatelessWidget {
  const ZrAccountButton({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (!zrAccountAvailable()) return const SizedBox.shrink();
    return Obx(() {
      final user = gFFI.userModel;
      final name = user.userName.value;
      if (name.isEmpty) {
        return Padding(
          padding: const EdgeInsets.only(right: 6),
          child: ElevatedButton.icon(
            onPressed: () => loginDialog(),
            icon: const Icon(Icons.person_outline_rounded,
                size: 17, color: ZrColors.night),
            label: Text(translate('zr_sign_in'),
                style: ZrText.sans(13, ZrColors.night,
                    weight: FontWeight.w600)),
            style: ElevatedButton.styleFrom(
              backgroundColor: ZrColors.mint,
              foregroundColor: ZrColors.night,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              minimumSize: const Size(0, 36),
            ),
          ),
        );
      }
      return PopupMenuButton<String>(
        tooltip: translate('zr_my_account'),
        onSelected: (_) => logOutConfirmDialog(),
        itemBuilder: (context) => [
          PopupMenuItem<String>(
            value: 'logout',
            height: 36,
            child: Text(translate('zr_sign_out'),
                style: const TextStyle(fontSize: 14)),
          ),
        ],
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.account_circle, size: 17, color: ZrColors.mint),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 140),
                child: Text(user.displayNameOrUserName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ZrText.sans(13, ZrColors.givre,
                        weight: FontWeight.w600)),
              ),
              const Icon(Icons.arrow_drop_down,
                  size: 18, color: ZrColors.givre),
            ],
          ),
        ),
      );
    });
  }
}

class ZrTechnician extends StatefulWidget {
  final RxBool svcStopped;

  /// Faux pour la variante « sortante seulement » : pas d'accueil où revenir.
  final bool canLeave;

  const ZrTechnician(
      {Key? key, required this.svcStopped, required this.canLeave})
      : super(key: key);

  @override
  State<ZrTechnician> createState() => _ZrTechnicianState();
}

class _ZrTechnicianState extends State<ZrTechnician> {
  final _id = IDTextEditingController();
  final _search = TextEditingController();
  final _dismissed = <String>{};
  String _query = '';
  bool _showRecents = false;
  Timer? _timer;
  int _tick = 0;

  @override
  void initState() {
    super.initState();
    // Comme ConnectionPage : connect() met à jour ce champ avec l'ID appelé.
    Get.put<IDTextEditingController>(_id);
    bind.mainLoadRecentPeers();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _refresh());
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _ensureWideWindow();
      final last = await bind.mainGetLastRemoteId();
      if (mounted && _id.text.isEmpty && last.isNotEmpty) {
        _id.id = last;
      }
      _refresh();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (Get.isRegistered<IDTextEditingController>()) {
      Get.delete<IDTextEditingController>();
    }
    _id.dispose();
    _search.dispose();
    super.dispose();
  }

  /// L'écran technicien a besoin de largeur ; l'accueil, lui, reste compact.
  Future<void> _ensureWideWindow() async {
    try {
      if (await windowManager.isMaximized()) return;
      final size = await windowManager.getSize();
      if (size.width < 900 || size.height < 600) {
        await windowManager.setSize(Size(
            size.width < 900 ? 960 : size.width,
            size.height < 600 ? 640 : size.height));
      }
    } catch (e) {
      debugPrint('ZrTechnician: $e');
    }
  }

  /// Recharge les connexions récentes (toutes les 10 s) et demande l'état en
  /// ligne des postes affichés (toutes les 5 s), comme la vue d'origine.
  void _refresh() {
    if (!mounted) return;
    _tick++;
    if (_tick % 2 == 0) bind.mainLoadRecentPeers();
    final ids = <String>{
      ...gFFI.recentPeersModel.peers.map((e) => e.id),
      ...gFFI.abModel.currentAbPeers.map((e) => e.id),
    }.toList();
    if (ids.isNotEmpty) bind.queryOnlines(ids: ids);
  }

  void _connect({bool files = false}) {
    final id = _id.id;
    if (id.isEmpty) return;
    connect(context, id, isFileTransfer: files);
  }

  bool get _loggedIn => zrAccountAvailable() && gFFI.userModel.isLogin;

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    final p = ZrPalette.of(context);
    return Container(
      color: p.bg,
      child: Column(
        children: [
          ZrBrandBar(
            caption: translate('zr_technician_mode'),
            actions: [
              const ZrAccountButton(),
              const ZrLanguageMenu(),
              if (widget.canLeave)
                ZrBarButton(
                  icon: Icons.arrow_back_rounded,
                  label: translate('zr_back_home'),
                  onTap: () => ZrMode.set(false),
                ),
            ],
          ),
          Expanded(
            child: LayoutBuilder(builder: (context, constraints) {
              final wide = constraints.maxWidth >= 820;
              if (wide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: 312,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(16, 16, 8, 16),
                        child: _leftColumn(p, showStation: true),
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(8, 16, 16, 16),
                        child: _peersPanel(p),
                      ),
                    ),
                  ],
                );
              }
              return SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _leftColumn(p, showStation: false),
                    const SizedBox(height: 12),
                    SizedBox(height: 460, child: _peersPanel(p)),
                  ],
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _leftColumn(ZrPalette p, {required bool showStation}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _connectCard(p),
        if (zrAccountAvailable()) _accountError(p),
        if (showStation && widget.canLeave) const SizedBox(height: 12),
        if (showStation && widget.canLeave) _stationCard(p),
      ],
    );
  }

  Widget _connectCard(ZrPalette p) {
    return ZrCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(translate('zr_connect_title').toUpperCase(),
              style: ZrText.overline(p.accent)),
          const SizedBox(height: 10),
          TextField(
            controller: _id,
            autocorrect: false,
            enableSuggestions: false,
            keyboardType: TextInputType.visiblePassword,
            maxLines: 1,
            inputFormatters: [IDTextInputFormatter()],
            style: ZrText.mono(22, p.title),
            cursorColor: p.accent,
            decoration: InputDecoration(
              hintText: translate('zr_id_hint'),
              hintStyle: ZrText.sans(15, p.text3),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
            ),
            onSubmitted: (_) => _connect(),
          ).workaroundFreezeLinuxMint(),
          const SizedBox(height: 10),
          SizedBox(
            height: 46,
            child: ElevatedButton.icon(
              onPressed: _connect,
              icon: const Icon(Icons.desktop_windows_outlined, size: 18),
              label: Text(translate('Connect'),
                  style: const TextStyle(fontSize: 15.5)),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 40,
            child: OutlinedButton.icon(
              onPressed: () => _connect(files: true),
              icon: Icon(Icons.folder_copy_outlined, size: 17, color: p.accent),
              label: Text(translate('Transfer file')),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stationCard(ZrPalette p) {
    final model = Provider.of<ServerModel>(context, listen: false);
    return ZrCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(translate('zr_my_station').toUpperCase(),
              style: ZrText.overline(p.text3)),
          const SizedBox(height: 8),
          AnimatedBuilder(
            animation: model.serverId,
            builder: (context, _) => FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(model.serverId.text,
                  maxLines: 1, style: ZrText.mono(20, p.title)),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: ZrStatus(svcStopped: widget.svcStopped, compact: true),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------------------- compte

  /// La connexion se fait dans le bandeau (ZrAccountButton). Cette carte ne
  /// s'affiche que si le serveur de compte ne répond pas.
  Widget _accountError(ZrPalette p) {
    return Obx(() {
      final user = gFFI.userModel;
      final error = user.networkError.value;
      final fromServer = user.networkErrorFromServer.value;
      if (error.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: ZrCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(translate('zr_my_account').toUpperCase(),
                  style: ZrText.overline(p.text3)),
              const SizedBox(height: 8),
              Text(fromServer ? error : translate('zr_server_unreachable'),
                  style: ZrText.sans(13.5, p.danger, weight: FontWeight.w500)),
              const SizedBox(height: 6),
              Text(translate('zr_offline_hint'),
                  style: ZrText.sans(13, p.text2)),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: user.refreshCurrentUser,
                child: Text(translate('Retry')),
              ),
            ],
          ),
        ),
      );
    });
  }

  // ------------------------------------------------------- liste des postes

  Widget _peersPanel(ZrPalette p) {
    return ZrCard(
      padding: EdgeInsets.zero,
      child: Obx(() {
        // Lecture des valeurs observées : compte, carnet courant, erreurs.
        final loggedIn = _loggedIn;
        final abPeers = gFFI.abModel.currentAbPeers.toList();
        final abLoading = gFFI.abModel.currentAbLoading.value;
        final abError = gFFI.abModel.abPullError.value;
        final showClients = loggedIn && !_showRecents;
        return AnimatedBuilder(
          animation: Listenable.merge(
              [gFFI.recentPeersModel, gFFI.abModel.peersModel]),
          builder: (context, _) {
            final recents = gFFI.recentPeersModel.peers;
            final source = showClients ? abPeers : recents;
            final rows = _filter(source);
            final unknown = _unknownRecent(recents, abPeers, loggedIn);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _panelHeader(p, loggedIn, showClients),
                Divider(height: 1, color: p.border),
                if (unknown != null) _unknownBanner(p, unknown, loggedIn),
                if (showClients && abError.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: Text(abError,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: ZrText.sans(13, p.danger)),
                  ),
                Expanded(
                  child: rows.isEmpty
                      ? _empty(p, showClients, abLoading)
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          itemCount: rows.length,
                          separatorBuilder: (_, __) => Divider(
                              height: 1,
                              indent: 16,
                              endIndent: 16,
                              color: p.border.withOpacity(0.6)),
                          itemBuilder: (context, i) =>
                              _peerRow(p, rows[i], showClients),
                        ),
                ),
              ],
            );
          },
        );
      }),
    );
  }

  List<Peer> _filter(List<Peer> peers) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return peers;
    final qId = q.replaceAll(' ', '');
    return peers.where((e) {
      return e.alias.toLowerCase().contains(q) ||
          e.id.toLowerCase().contains(qId) ||
          e.hostname.toLowerCase().contains(q) ||
          e.username.toLowerCase().contains(q) ||
          e.note.toLowerCase().contains(q) ||
          e.tags.any((t) => t.toString().toLowerCase().contains(q));
    }).toList();
  }

  /// Dernier poste dépanné qui n'a pas encore de nom : on propose de l'enregistrer.
  Peer? _unknownRecent(List<Peer> recents, List<Peer> abPeers, bool loggedIn) {
    // Seul le poste le plus récent est proposé.
    if (recents.isEmpty) return null;
    final r = recents.first;
    if (_dismissed.contains(r.id)) return null;
    if (loggedIn) {
      return abPeers.any((e) => e.id == r.id) ? null : r;
    }
    return r.alias.isEmpty ? r : null;
  }

  Widget _panelHeader(ZrPalette p, bool loggedIn, bool showClients) {
    Widget tab(String label, bool selected, VoidCallback? onTap) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Text(
            translate(label),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: selected
                ? ZrText.serif(20, p.title)
                : ZrText.sans(14, p.text3, weight: FontWeight.w500),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Row(
        children: [
          if (loggedIn)
            Flexible(
              child: tab('zr_my_clients', showClients,
                  () => setState(() => _showRecents = false)),
            ),
          if (loggedIn) const SizedBox(width: 10),
          Flexible(
            child: tab('Recent sessions', !showClients,
                loggedIn ? () => setState(() => _showRecents = true) : null),
          ),
          const SizedBox(width: 12),
          const Spacer(),
          SizedBox(
            width: 190,
            height: 36,
            child: TextField(
              controller: _search,
              style: ZrText.sans(14, p.text),
              decoration: InputDecoration(
                hintText: translate('Search'),
                prefixIcon: Icon(Icons.search, size: 18, color: p.text3),
                prefixIconConstraints:
                    const BoxConstraints(minWidth: 36, minHeight: 36),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              ),
              onChanged: (v) => setState(() => _query = v),
            ).workaroundFreezeLinuxMint(),
          ),
          if (showClients) const SizedBox(width: 8),
          if (showClients)
            SizedBox(
              height: 36,
              child: ElevatedButton.icon(
                onPressed: () => zrEditPeerDialog(inAb: true),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(translate('Add')),
              ),
            ),
        ],
      ),
    );
  }

  Widget _unknownBanner(ZrPalette p, Peer peer, bool loggedIn) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 2),
      padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
      decoration: BoxDecoration(
          color: p.accentTint, borderRadius: BorderRadius.circular(8)),
      child: Row(
        children: [
          Icon(Icons.bookmark_add_outlined, size: 18, color: p.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${translate('zr_unknown_pc')} ${formatID(peer.id)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ZrText.sans(13.5, p.text, weight: FontWeight.w500),
            ),
          ),
          TextButton(
            onPressed: () => zrEditPeerDialog(peer: peer, inAb: loggedIn),
            child: Text(translate('zr_save_pc')),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: p.text3),
            onPressed: () => setState(() => _dismissed.add(peer.id)),
            child: Text(translate('zr_later')),
          ),
        ],
      ),
    );
  }

  Widget _empty(ZrPalette p, bool showClients, bool loading) {
    if (showClients && loading) {
      return const Center(
          child: SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2)));
    }
    final String key;
    if (_query.trim().isNotEmpty) {
      key = 'zr_no_result';
    } else if (showClients) {
      key = 'zr_no_client';
    } else {
      key = 'zr_no_recent';
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(translate(key),
            textAlign: TextAlign.center, style: ZrText.sans(14, p.text3)),
      ),
    );
  }

  Widget _peerRow(ZrPalette p, Peer peer, bool inAb) {
    final names = zrSplitAlias(peer.alias);
    final String title;
    final String station;
    if (peer.alias.isNotEmpty) {
      title = names[0];
      station = names[1];
    } else {
      title = peer.hostname.isNotEmpty ? peer.hostname : formatID(peer.id);
      station = '';
    }
    final details = <String>[
      if (peer.platform.isNotEmpty) peer.platform,
      if (peer.note.isNotEmpty) peer.note,
    ].join(' · ');
    Widget iconButton(IconData icon, String tip, VoidCallback onTap,
        {Color? color}) {
      return IconButton(
        tooltip: translate(tip),
        splashRadius: 18,
        constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
        padding: EdgeInsets.zero,
        icon: Icon(icon, size: 18, color: color ?? p.text2),
        onPressed: onTap,
      );
    }

    return InkWell(
      onDoubleTap: () => connect(context, peer.id),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 9, 8, 9),
        child: Row(
          children: [
            Tooltip(
              message: translate(peer.online ? 'Online' : 'Offline'),
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: peer.online ? p.ok : Colors.transparent,
                  border: Border.all(
                      color: peer.online ? p.ok : p.text3, width: 1.5),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text.rich(
                    TextSpan(children: [
                      TextSpan(
                          text: title,
                          style: ZrText.sans(14.5, p.title,
                              weight: FontWeight.w600)),
                      if (station.isNotEmpty)
                        TextSpan(
                            text: '$kZrAliasSeparator$station',
                            style: ZrText.sans(14.5, p.text2)),
                    ]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Text.rich(
                    TextSpan(children: [
                      TextSpan(
                          text: formatID(peer.id),
                          style: ZrText.mono(12.5, p.text2,
                              weight: FontWeight.w400)),
                      if (details.isNotEmpty)
                        TextSpan(
                            text: '   $details',
                            style: ZrText.sans(12.5, p.text3)),
                    ]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            for (final t in peer.tags.take(2))
              Container(
                margin: const EdgeInsets.only(left: 6),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                constraints: const BoxConstraints(maxWidth: 110),
                decoration: BoxDecoration(
                  color: p.bg,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: p.border),
                ),
                child: Text(t.toString(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ZrText.sans(12, p.text2, weight: FontWeight.w500)),
              ),
            const SizedBox(width: 10),
            SizedBox(
              height: 32,
              // Bouton en contour : une liste de boutons pleins serait trop chargée.
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                    foregroundColor: p.accent,
                    side: BorderSide(color: p.accent),
                    padding: const EdgeInsets.symmetric(horizontal: 12)),
                onPressed: () => connect(context, peer.id),
                child: Text(translate('Connect')),
              ),
            ),
            const SizedBox(width: 2),
            iconButton(Icons.folder_copy_outlined, 'Transfer file',
                () => connect(context, peer.id, isFileTransfer: true),
                color: p.accent),
            iconButton(Icons.edit_outlined, 'Edit',
                () => zrEditPeerDialog(peer: peer, inAb: inAb, edit: true)),
            iconButton(Icons.delete_outline_rounded, 'Delete',
                () => zrDeletePeerDialog(peer, inAb)),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- dialogues

/// Ajoute ou modifie un poste.
///  - [inAb] vrai : carnet « Mes clients » du compte (nom, étiquette, note) ;
///  - [inAb] faux : nom enregistré localement sur ce poste (sans compte).
/// Aucun champ de mot de passe : rien de tel n'est enregistré.
void zrEditPeerDialog({Peer? peer, required bool inAb, bool edit = false}) {
  if (inAb && !edit && gFFI.abModel.isCurrentAbFull(true)) return;
  final names = zrSplitAlias(peer?.alias ?? '');
  final idCtrl = IDTextEditingController(text: formatID(peer?.id ?? ''));
  final customerCtrl = TextEditingController(text: names[0]);
  final stationCtrl = TextEditingController(text: names[1]);
  final noteCtrl = TextEditingController(text: peer?.note ?? '');
  final oldTags = (peer?.tags ?? []).map((e) => e.toString()).toList();
  final tagCtrl = TextEditingController(text: oldTags.join(', '));
  final idFixed = peer != null;
  String? errorMsg;
  var busy = false;

  gFFI.dialogManager.show((setState, close, context) {
    final p = ZrPalette.of(context);

    Future<void> submit() async {
      if (busy) return;
      final id = idCtrl.id;
      final alias = zrJoinAlias(customerCtrl.text, stationCtrl.text);
      if (id.isEmpty) {
        setState(() => errorMsg = translate('zr_id_required'));
        return;
      }
      if (alias.isEmpty) {
        setState(() => errorMsg = translate('zr_name_required'));
        return;
      }
      setState(() {
        busy = true;
        errorMsg = null;
      });
      String? err;
      try {
        if (!inAb) {
          await bind.mainSetPeerAlias(id: id, alias: alias);
          bind.mainLoadRecentPeers();
        } else {
          final tags = tagCtrl.text
              .split(',')
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty)
              .toSet()
              .toList();
          final missing = tags
              .where((t) => !gFFI.abModel.currentAbTags.contains(t))
              .toList();
          if (missing.isNotEmpty) {
            await gFFI.abModel.addTags(missing);
          }
          final note = noteCtrl.text.trim();
          if (edit) {
            if (alias != (peer?.alias ?? '')) {
              await gFFI.abModel.changeAlias(id: id, alias: alias);
            }
            if (note != (peer?.note ?? '')) {
              await gFFI.abModel.changeNote(id: id, note: note);
            }
            if (tags.join('\n') != oldTags.join('\n')) {
              await gFFI.abModel.changeTagForPeers([id], tags);
            }
          } else if (gFFI.abModel.idContainByCurrent(id)) {
            err = translate('ID already exists');
          } else {
            // Ni « password » ni « hash » : seulement l'identité du poste.
            final map = <String, dynamic>{
              'id': id,
              'alias': alias,
              'tags': tags,
              if (note.isNotEmpty) 'note': note,
              if (peer != null && peer.username.isNotEmpty)
                'username': peer.username,
              if (peer != null && peer.hostname.isNotEmpty)
                'hostname': peer.hostname,
              if (peer != null && peer.platform.isNotEmpty)
                'platform': peer.platform,
            };
            err = await gFFI.abModel
                .addPeersTo([map], gFFI.abModel.currentName.value);
          }
        }
      } catch (e) {
        err = e.toString();
      }
      if (err != null) {
        setState(() {
          busy = false;
          errorMsg = err;
        });
        return;
      }
      close();
    }

    Widget field(String label, TextEditingController c,
        {bool enabled = true,
        bool mono = false,
        bool autofocus = false,
        int maxLines = 1,
        String? hint}) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(translate(label),
                style: ZrText.sans(13, p.text2, weight: FontWeight.w500)),
            const SizedBox(height: 5),
            TextField(
              controller: c,
              enabled: enabled,
              autofocus: autofocus,
              maxLines: maxLines,
              inputFormatters: mono ? [IDTextInputFormatter()] : null,
              style: mono ? ZrText.mono(17, p.title) : ZrText.sans(15, p.text),
              decoration: InputDecoration(
                hintText: hint == null ? null : translate(hint),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              ),
            ).workaroundFreezeLinuxMint(),
          ],
        ),
      );
    }

    return CustomAlertDialog(
      title: Text(
        translate(edit ? 'zr_edit_pc' : 'zr_save_pc'),
        style: ZrText.serif(21, p.title),
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            field('zr_customer', customerCtrl,
                autofocus: true, hint: 'zr_customer_hint'),
            field('zr_station', stationCtrl, hint: 'zr_station_hint'),
            field('ID', idCtrl, enabled: !idFixed, mono: true),
            if (inAb) field('zr_tag', tagCtrl, hint: 'zr_tag_hint'),
            if (inAb) field('Note', noteCtrl, maxLines: 2),
            if (!inAb)
              Text(translate('zr_local_only'),
                  style: ZrText.sans(12.5, p.text3)),
            if (errorMsg != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child:
                    Text(errorMsg!, style: ZrText.sans(13.5, p.danger)),
              ),
          ],
        ),
      ),
      actions: [
        dialogButton('Cancel', onPressed: close, isOutline: true),
        dialogButton('Save', onPressed: busy ? null : submit),
      ],
      onSubmit: submit,
      onCancel: close,
    );
  });
}

/// Suppression confirmée d'un poste (carnet du compte ou liste locale).
void zrDeletePeerDialog(Peer peer, bool inAb) {
  final label = peer.alias.isNotEmpty ? peer.alias : formatID(peer.id);
  gFFI.dialogManager.show((setState, close, context) {
    final p = ZrPalette.of(context);
    Future<void> submit() async {
      close();
      if (inAb) {
        final ok = await gFFI.abModel.deletePeers([peer.id]);
        if (!ok) {
          BotToast.showText(
              contentColor: Colors.red, text: translate('Failed'));
        }
      } else {
        await bind.mainRemovePeer(id: peer.id);
        bind.mainLoadRecentPeers();
      }
    }

    return CustomAlertDialog(
      title: Text(translate('zr_delete_pc'), style: ZrText.serif(21, p.title)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: ZrText.sans(15, p.title, weight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(translate(inAb ? 'zr_delete_hint_ab' : 'zr_delete_hint_local'),
              style: ZrText.sans(14, p.text2)),
        ],
      ),
      actions: [
        dialogButton('Cancel', onPressed: close, isOutline: true),
        dialogButton('Delete',
            onPressed: submit,
            buttonStyle: ElevatedButton.styleFrom(
                backgroundColor: p.stop, foregroundColor: ZrColors.white)),
      ],
      onSubmit: submit,
      onCancel: close,
    );
  });
}
