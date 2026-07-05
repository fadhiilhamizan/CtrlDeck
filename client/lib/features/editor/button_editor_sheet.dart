/// Button editor — label, color, icon, and the multi-action macro chain.
/// Edits are applied locally, then round-tripped to the host via
/// `save_profiles` (the host persists and stays the source of truth).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/network/websocket_service.dart';
import '../../core/protocol/models.dart';
import '../../ui/icons.dart';
import '../../ui/theme.dart';

const _kinds = ['hotkey', 'text', 'delay', 'launch', 'url', 'media', 'mouse'];
const _mediaKeys = ['playpause', 'next', 'prev', 'volup', 'voldown', 'mute'];

Future<void> showButtonEditor(
  BuildContext context,
  WidgetRef ref, {
  required String profileId,
  required String pageId,
  required GridPos pos,
  ButtonConfig? existing,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: CtrlColors.panel,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: _EditorSheet(
        profileId: profileId,
        pageId: pageId,
        pos: pos,
        existing: existing,
      ),
    ),
  );
}

class _EditorSheet extends ConsumerStatefulWidget {
  const _EditorSheet({
    required this.profileId,
    required this.pageId,
    required this.pos,
    this.existing,
  });

  final String profileId;
  final String pageId;
  final GridPos pos;
  final ButtonConfig? existing;

  @override
  ConsumerState<_EditorSheet> createState() => _EditorSheetState();
}

class _EditorSheetState extends ConsumerState<_EditorSheet> {
  late final TextEditingController _label;
  late String _bg;
  late String _iconRef;
  late List<ActionStep> _steps;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _label = TextEditingController(text: e?.label ?? '');
    _bg = e?.style.bg ?? hexFromColor(CtrlColors.swatches.first);
    _iconRef = e?.icon?.ref ?? 'bolt';
    _steps = e == null
        ? [
            ActionStep(kind: 'hotkey', params: {
              'keys': ['ctrl', 'c']
            })
          ]
        : e.action.steps
            .map((s) => ActionStep.fromJson(s.toJson()))
            .toList(); // deep copy
  }

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  void _save() {
    final button = ButtonConfig(
      id: widget.existing?.id ?? 'btn-${const Uuid().v4()}',
      pos: widget.pos,
      label: _label.text.trim().isEmpty ? null : _label.text.trim(),
      icon: IconSpec(kind: 'builtin', ref: _iconRef),
      style: DeckButtonStyle(
        bg: _bg,
        fg: widget.existing?.style.fg ?? hexFromColor(CtrlColors.cyan),
        glow: widget.existing?.style.glow ?? true,
      ),
      action: MacroDef(steps: _steps),
    );

    final deckCtl = ref.read(deckProvider.notifier);
    deckCtl.upsertButton(widget.profileId, widget.pageId, button);
    final deck = ref.read(deckProvider);
    if (deck != null) {
      ref.read(connectionProvider.notifier).saveDeck(deck);
    }
    Navigator.of(context).pop();
  }

  void _delete() {
    final deckCtl = ref.read(deckProvider.notifier);
    deckCtl.removeButton(widget.profileId, widget.pageId, widget.existing!.id);
    final deck = ref.read(deckProvider);
    if (deck != null) {
      ref.read(connectionProvider.notifier).saveDeck(deck);
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      builder: (context, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        children: [
          Center(
            child: Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: CtrlColors.line,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            widget.existing == null ? 'NEW BUTTON' : 'EDIT BUTTON',
            style: const TextStyle(
                color: CtrlColors.cyan, letterSpacing: 3, fontSize: 12),
          ),
          const SizedBox(height: 18),

          TextField(
            controller: _label,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'LABEL'),
          ),
          const SizedBox(height: 18),

          const _SectionTitle('COLOR'),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final c in CtrlColors.swatches)
                GestureDetector(
                  onTap: () => setState(() => _bg = hexFromColor(c)),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: c,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: _bg == hexFromColor(c)
                            ? CtrlColors.cyan
                            : CtrlColors.line,
                        width: _bg == hexFromColor(c) ? 2 : 1,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),

          const _SectionTitle('ICON'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final name in builtinIconNames)
                GestureDetector(
                  onTap: () => setState(() => _iconRef = name),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: CtrlColors.bg,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: _iconRef == name ? CtrlColors.cyan : CtrlColors.line,
                        width: _iconRef == name ? 2 : 1,
                      ),
                    ),
                    child: Icon(builtinIcon(name),
                        size: 20,
                        color:
                            _iconRef == name ? CtrlColors.cyan : CtrlColors.dim),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),

          const _SectionTitle('MACRO CHAIN'),
          for (var i = 0; i < _steps.length; i++)
            _StepEditor(
              key: ValueKey('step-$i-${_steps[i].kind}'),
              index: i,
              step: _steps[i],
              onKindChanged: (kind) => setState(() {
                _steps[i] = ActionStep(kind: kind, params: _defaultParams(kind));
              }),
              onRemove: () => setState(() => _steps.removeAt(i)),
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => setState(() =>
                _steps.add(ActionStep(kind: 'delay', params: {'ms': 500}))),
            icon: const Icon(Icons.add, size: 16, color: CtrlColors.cyan),
            label: const Text('ADD STEP',
                style: TextStyle(color: CtrlColors.cyan, letterSpacing: 2)),
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: CtrlColors.cyan.withOpacity(0.4)),
            ),
          ),
          const SizedBox(height: 24),

          Row(
            children: [
              if (widget.existing != null)
                Expanded(
                  child: OutlinedButton(
                    onPressed: _delete,
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: CtrlColors.red),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: const Text('DELETE',
                        style:
                            TextStyle(color: CtrlColors.red, letterSpacing: 2)),
                  ),
                ),
              if (widget.existing != null) const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: _steps.isEmpty ? null : _save,
                  style: FilledButton.styleFrom(
                    backgroundColor: CtrlColors.cyan,
                    foregroundColor: CtrlColors.bg,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Text('SAVE',
                      style: TextStyle(
                          fontWeight: FontWeight.w700, letterSpacing: 3)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Map<String, dynamic> _defaultParams(String kind) {
    switch (kind) {
      case 'hotkey':
        return {
          'keys': ['ctrl', 'c']
        };
      case 'text':
        return {'text': ''};
      case 'delay':
        return {'ms': 500};
      case 'launch':
        return {'target': 'notepad.exe'};
      case 'url':
        return {'url': 'https://'};
      case 'media':
        return {'key': 'playpause'};
      case 'mouse':
        return {'button': 'left', 'action': 'click'};
      default:
        return {};
    }
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(text,
          style: const TextStyle(
              color: CtrlColors.dim, letterSpacing: 2.5, fontSize: 11)),
    );
  }
}

/// One row of the macro chain: kind selector + kind-specific parameters.
class _StepEditor extends StatelessWidget {
  const _StepEditor({
    super.key,
    required this.index,
    required this.step,
    required this.onKindChanged,
    required this.onRemove,
  });

  final int index;
  final ActionStep step;
  final ValueChanged<String> onKindChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: CtrlColors.bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: CtrlColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('${index + 1}',
                  style: const TextStyle(
                      color: CtrlColors.magenta,
                      fontWeight: FontWeight.w700,
                      fontSize: 12)),
              const SizedBox(width: 12),
              DropdownButton<String>(
                value: step.kind,
                isDense: true,
                underline: const SizedBox.shrink(),
                dropdownColor: CtrlColors.panel,
                style: const TextStyle(
                    fontFamily: 'monospace',
                    color: CtrlColors.cyan,
                    fontSize: 13,
                    letterSpacing: 1),
                items: [
                  for (final k in _kinds)
                    DropdownMenuItem(value: k, child: Text(k.toUpperCase())),
                ],
                onChanged: (k) {
                  if (k != null && k != step.kind) onKindChanged(k);
                },
              ),
              const Spacer(),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close, size: 16, color: CtrlColors.dim),
                onPressed: onRemove,
              ),
            ],
          ),
          const SizedBox(height: 8),
          _params(),
        ],
      ),
    );
  }

  Widget _params() {
    switch (step.kind) {
      case 'hotkey':
        return TextFormField(
          initialValue: ((step.params['keys'] as List?) ?? []).join(' + '),
          decoration:
              const InputDecoration(labelText: 'KEYS  (e.g. ctrl + shift + s)'),
          onChanged: (v) => step.params['keys'] = v
              .split('+')
              .map((k) => k.trim())
              .where((k) => k.isNotEmpty)
              .toList(),
        );
      case 'text':
        return TextFormField(
          initialValue: step.params['text'] as String? ?? '',
          decoration: const InputDecoration(labelText: 'TEXT TO TYPE'),
          onChanged: (v) => step.params['text'] = v,
        );
      case 'delay':
        return TextFormField(
          initialValue: '${step.params['ms'] ?? 500}',
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'WAIT (MS)'),
          onChanged: (v) => step.params['ms'] = int.tryParse(v) ?? 0,
        );
      case 'launch':
        return TextFormField(
          initialValue: step.params['target'] as String? ?? '',
          decoration: const InputDecoration(
              labelText: 'PROGRAM  (e.g. notepad.exe or full path)'),
          onChanged: (v) => step.params['target'] = v,
        );
      case 'url':
        return TextFormField(
          initialValue: step.params['url'] as String? ?? '',
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(labelText: 'URL'),
          onChanged: (v) => step.params['url'] = v,
        );
      case 'media':
        return _InlineDropdown(
          value: step.params['key'] as String? ?? 'playpause',
          options: _mediaKeys,
          onChanged: (v) => step.params['key'] = v,
        );
      case 'mouse':
        return Row(
          children: [
            _InlineDropdown(
              value: step.params['button'] as String? ?? 'left',
              options: const ['left', 'right', 'middle'],
              onChanged: (v) => step.params['button'] = v,
            ),
            const SizedBox(width: 16),
            _InlineDropdown(
              value: step.params['action'] as String? ?? 'click',
              options: const ['click', 'double'],
              onChanged: (v) => step.params['action'] = v,
            ),
          ],
        );
      default:
        return const SizedBox.shrink();
    }
  }
}

class _InlineDropdown extends StatefulWidget {
  const _InlineDropdown({
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String value;
  final List<String> options;
  final ValueChanged<String> onChanged;

  @override
  State<_InlineDropdown> createState() => _InlineDropdownState();
}

class _InlineDropdownState extends State<_InlineDropdown> {
  late String _value = widget.value;

  @override
  Widget build(BuildContext context) {
    return DropdownButton<String>(
      value: _value,
      isDense: true,
      dropdownColor: CtrlColors.panel,
      style: const TextStyle(
          fontFamily: 'monospace', color: CtrlColors.text, fontSize: 13),
      items: [
        for (final o in widget.options)
          DropdownMenuItem(value: o, child: Text(o.toUpperCase())),
      ],
      onChanged: (v) {
        if (v == null) return;
        setState(() => _value = v);
        widget.onChanged(v);
      },
    );
  }
}
