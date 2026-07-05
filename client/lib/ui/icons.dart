/// Builtin icon names → Material icons (shared/protocol.md §5).
/// Unknown refs fall back to a generic tile — never an error.
library;

import 'package:flutter/material.dart';

const Map<String, IconData> _builtin = {
  'copy': Icons.copy,
  'paste': Icons.content_paste,
  'cut': Icons.content_cut,
  'camera': Icons.photo_camera,
  'terminal': Icons.terminal,
  'globe': Icons.public,
  'play': Icons.play_arrow,
  'next': Icons.skip_next,
  'prev': Icons.skip_previous,
  'volume_up': Icons.volume_up,
  'volume_down': Icons.volume_down,
  'mute': Icons.volume_off,
  'note': Icons.description,
  'bolt': Icons.bolt,
  'keyboard': Icons.keyboard,
  'rocket': Icons.rocket_launch,
  'code': Icons.code,
  'mic': Icons.mic,
  'video': Icons.videocam,
  'folder': Icons.folder,
  'search': Icons.search,
  'settings': Icons.settings,
  'star': Icons.star,
  'heart': Icons.favorite,
};

List<String> get builtinIconNames => _builtin.keys.toList();

IconData builtinIcon(String? ref) => _builtin[ref] ?? Icons.apps;
