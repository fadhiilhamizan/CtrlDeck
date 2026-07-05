/// The deck — a scalable grid (3×3 … 8×8) of tactile macro buttons.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/websocket_service.dart';
import '../../core/protocol/models.dart';
import '../../ui/haptics.dart';
import '../../ui/theme.dart';
import '../editor/button_editor_sheet.dart';
import 'deck_button.dart';

class DeckScreen extends ConsumerStatefulWidget {
  const DeckScreen({super.key});

  @override
  ConsumerState<DeckScreen> createState() => _DeckScreenState();
}

class _DeckScreenState extends ConsumerState<DeckScreen> {
  String? _profileId;
  String? _pageId;

  /// buttonId → success? — transient action_result flashes.
  final Map<String, bool> _flashes = {};
  final Map<String, Timer> _flashTimers = {};

  @override
  void dispose() {
    for (final t in _flashTimers.values) {
      t.cancel();
    }
    super.dispose();
  }

  void _flash(String buttonId, bool ok) {
    _flashTimers[buttonId]?.cancel();
    setState(() => _flashes[buttonId] = ok);
    _flashTimers[buttonId] = Timer(const Duration(milliseconds: 650), () {
      if (mounted) setState(() => _flashes.remove(buttonId));
    });
  }

  @override
  Widget build(BuildContext context) {
    final deck = ref.watch(deckProvider);
    final conn = ref.watch(connectionProvider);

    ref.listen(actionResultsProvider, (prev, next) {
      next.whenData((ev) {
        ev.ok ? Haptics.success() : Haptics.error();
        _flash(ev.buttonId, ev.ok);
        if (!ev.ok && ev.error != null) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(ev.error!)));
        }
      });
    });

    if (deck == null || deck.profiles.isEmpty) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: CtrlColors.cyan)),
      );
    }

    final profile = deck.profiles.firstWhere(
      (p) => p.id == (_profileId ?? deck.settings.activeProfileId),
      orElse: () => deck.profiles.first,
    );
    final page = profile.pages.firstWhere(
      (p) => p.id == _pageId,
      orElse: () => profile.pages.first,
    );

    final byCell = <(int, int), ButtonConfig>{
      for (final b in page.buttons) (b.pos.col, b.pos.row): b,
    };

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _topBar(deck, profile, conn),
            if (profile.pages.length > 1) _pageChips(profile),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: GridView.builder(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: profile.grid.cols,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                  ),
                  itemCount: profile.grid.cols * profile.grid.rows,
                  itemBuilder: (context, i) {
                    final col = i % profile.grid.cols;
                    final row = i ~/ profile.grid.cols;
                    final config = byCell[(col, row)];
                    if (config == null) {
                      return EmptyCell(
                        onTap: () => showButtonEditor(
                          context,
                          ref,
                          profileId: profile.id,
                          pageId: page.id,
                          pos: GridPos(col: col, row: row),
                        ),
                      );
                    }
                    return DeckButton(
                      config: config,
                      flash: _flashes[config.id],
                      onPressed: () => ref
                          .read(connectionProvider.notifier)
                          .pressButton(profile.id, page.id, config.id),
                      onLongPress: () => showButtonEditor(
                        context,
                        ref,
                        profileId: profile.id,
                        pageId: page.id,
                        pos: config.pos,
                        existing: config,
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _topBar(Deck deck, Profile profile, ConnectionState conn) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 4),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: CtrlColors.green,
              boxShadow: [
                BoxShadow(color: CtrlColors.green.withOpacity(0.7), blurRadius: 8),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: deck.profiles.length > 1
                ? DropdownButton<String>(
                    value: profile.id,
                    isDense: true,
                    underline: const SizedBox.shrink(),
                    dropdownColor: CtrlColors.panel,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      color: CtrlColors.text,
                      letterSpacing: 2,
                      fontWeight: FontWeight.w700,
                    ),
                    items: [
                      for (final p in deck.profiles)
                        DropdownMenuItem(value: p.id, child: Text(p.name.toUpperCase())),
                    ],
                    onChanged: (id) => setState(() {
                      _profileId = id;
                      _pageId = null;
                    }),
                  )
                : Text(
                    '${conn.serverName ?? 'CTRLDECK'} · ${profile.name}'.toUpperCase(),
                    style: const TextStyle(
                      letterSpacing: 2,
                      fontWeight: FontWeight.w700,
                      color: CtrlColors.text,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
          ),
          IconButton(
            tooltip: 'Disconnect',
            icon: const Icon(Icons.link_off, color: CtrlColors.dim, size: 20),
            onPressed: () => ref.read(connectionProvider.notifier).disconnect(),
          ),
        ],
      ),
    );
  }

  Widget _pageChips(Profile profile) {
    return SizedBox(
      height: 42,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: [
          for (final page in profile.pages)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(page.name.toUpperCase(),
                    style: const TextStyle(fontSize: 11, letterSpacing: 1.5)),
                selected: page.id == (_pageId ?? profile.pages.first.id),
                selectedColor: CtrlColors.cyan.withOpacity(0.15),
                backgroundColor: CtrlColors.panel,
                side: const BorderSide(color: CtrlColors.line),
                onSelected: (_) => setState(() => _pageId = page.id),
              ),
            ),
        ],
      ),
    );
  }
}
