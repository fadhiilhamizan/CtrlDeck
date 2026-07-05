/// Profile / deck data structures.
/// Mirrors shared/protocol.md §3–§4 — keep in sync with
/// host/src/main/protocol/deck.ts.
library;

class Deck {
  Deck({required this.version, required this.profiles, required this.settings});

  int version;
  List<Profile> profiles;
  DeckSettings settings;

  factory Deck.fromJson(Map<String, dynamic> json) => Deck(
        version: (json['version'] as num?)?.toInt() ?? 1,
        profiles: ((json['profiles'] as List?) ?? [])
            .map((p) => Profile.fromJson(p as Map<String, dynamic>))
            .toList(),
        settings: DeckSettings.fromJson(
            (json['settings'] as Map<String, dynamic>?) ?? const {}),
      );

  Map<String, dynamic> toJson() => {
        'version': version,
        'profiles': profiles.map((p) => p.toJson()).toList(),
        'settings': settings.toJson(),
      };

  /// Deep clone via JSON round-trip — used for immutable state updates.
  Deck clone() => Deck.fromJson(toJson());
}

class DeckSettings {
  DeckSettings({this.activeProfileId});

  String? activeProfileId;

  factory DeckSettings.fromJson(Map<String, dynamic> json) =>
      DeckSettings(activeProfileId: json['activeProfileId'] as String?);

  Map<String, dynamic> toJson() => {
        if (activeProfileId != null) 'activeProfileId': activeProfileId,
      };
}

class Profile {
  Profile({
    required this.id,
    required this.name,
    this.matchAppExe,
    required this.grid,
    required this.pages,
  });

  String id;
  String name;
  String? matchAppExe;
  GridSize grid;
  List<DeckPage> pages;

  factory Profile.fromJson(Map<String, dynamic> json) => Profile(
        id: json['id'] as String,
        name: json['name'] as String? ?? 'Profile',
        matchAppExe: json['matchAppExe'] as String?,
        grid: GridSize.fromJson((json['grid'] as Map<String, dynamic>?) ?? const {}),
        pages: ((json['pages'] as List?) ?? [])
            .map((p) => DeckPage.fromJson(p as Map<String, dynamic>))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        if (matchAppExe != null) 'matchAppExe': matchAppExe,
        'grid': grid.toJson(),
        'pages': pages.map((p) => p.toJson()).toList(),
      };
}

class GridSize {
  GridSize({required this.cols, required this.rows});

  int cols;
  int rows;

  factory GridSize.fromJson(Map<String, dynamic> json) => GridSize(
        cols: (json['cols'] as num?)?.toInt() ?? 3,
        rows: (json['rows'] as num?)?.toInt() ?? 3,
      );

  Map<String, dynamic> toJson() => {'cols': cols, 'rows': rows};
}

class DeckPage {
  DeckPage({required this.id, required this.name, required this.buttons});

  String id;
  String name;
  List<ButtonConfig> buttons;

  factory DeckPage.fromJson(Map<String, dynamic> json) => DeckPage(
        id: json['id'] as String,
        name: json['name'] as String? ?? 'Page',
        buttons: ((json['buttons'] as List?) ?? [])
            .map((b) => ButtonConfig.fromJson(b as Map<String, dynamic>))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'buttons': buttons.map((b) => b.toJson()).toList(),
      };
}

class ButtonConfig {
  ButtonConfig({
    required this.id,
    required this.pos,
    this.label,
    this.icon,
    required this.style,
    required this.action,
  });

  String id;
  GridPos pos;
  String? label;
  IconSpec? icon;
  DeckButtonStyle style;
  MacroDef action;

  factory ButtonConfig.fromJson(Map<String, dynamic> json) => ButtonConfig(
        id: json['id'] as String,
        pos: GridPos.fromJson((json['pos'] as Map<String, dynamic>?) ?? const {}),
        label: json['label'] as String?,
        icon: json['icon'] == null
            ? null
            : IconSpec.fromJson(json['icon'] as Map<String, dynamic>),
        style: DeckButtonStyle.fromJson(
            (json['style'] as Map<String, dynamic>?) ?? const {}),
        action: MacroDef.fromJson(
            (json['action'] as Map<String, dynamic>?) ?? const {}),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'pos': pos.toJson(),
        if (label != null) 'label': label,
        if (icon != null) 'icon': icon!.toJson(),
        'style': style.toJson(),
        'action': action.toJson(),
      };
}

class GridPos {
  GridPos({required this.col, required this.row});

  int col;
  int row;

  factory GridPos.fromJson(Map<String, dynamic> json) => GridPos(
        col: (json['col'] as num?)?.toInt() ?? 0,
        row: (json['row'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {'col': col, 'row': row};
}

class IconSpec {
  IconSpec({required this.kind, required this.ref});

  String kind; // builtin | png | svg
  String ref;

  factory IconSpec.fromJson(Map<String, dynamic> json) => IconSpec(
        kind: json['kind'] as String? ?? 'builtin',
        ref: json['ref'] as String? ?? '',
      );

  Map<String, dynamic> toJson() => {'kind': kind, 'ref': ref};
}

class DeckButtonStyle {
  DeckButtonStyle({this.bg, this.gradient, this.fg, this.glow = false});

  String? bg;
  List<String>? gradient; // [from, to] — overrides bg
  String? fg;
  bool glow;

  factory DeckButtonStyle.fromJson(Map<String, dynamic> json) => DeckButtonStyle(
        bg: json['bg'] as String?,
        gradient:
            (json['gradient'] as List?)?.map((e) => e as String).toList(),
        fg: json['fg'] as String?,
        glow: json['glow'] as bool? ?? false,
      );

  Map<String, dynamic> toJson() => {
        if (bg != null) 'bg': bg,
        if (gradient != null) 'gradient': gradient,
        if (fg != null) 'fg': fg,
        'glow': glow,
      };
}

class MacroDef {
  MacroDef({required this.steps});

  List<ActionStep> steps;

  factory MacroDef.fromJson(Map<String, dynamic> json) => MacroDef(
        steps: ((json['steps'] as List?) ?? [])
            .map((s) => ActionStep.fromJson(s as Map<String, dynamic>))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'steps': steps.map((s) => s.toJson()).toList(),
      };
}

/// Generic step: `kind` + flat params, exactly like the wire format.
/// Kinds: hotkey(keys), text(text), delay(ms), launch(target), url(url),
/// media(key), mouse(button, action) — see shared/protocol.md §4.
class ActionStep {
  ActionStep({required this.kind, Map<String, dynamic>? params})
      : params = params ?? {};

  String kind;
  Map<String, dynamic> params;

  factory ActionStep.fromJson(Map<String, dynamic> json) {
    final params = Map<String, dynamic>.from(json)..remove('kind');
    return ActionStep(kind: json['kind'] as String? ?? 'delay', params: params);
  }

  Map<String, dynamic> toJson() => {'kind': kind, ...params};

  /// Human-readable one-liner for list UIs.
  String describe() {
    switch (kind) {
      case 'hotkey':
        return 'Hotkey: ${((params['keys'] as List?) ?? []).join(' + ')}';
      case 'text':
        return 'Type: "${params['text'] ?? ''}"';
      case 'delay':
        return 'Wait ${params['ms'] ?? 0} ms';
      case 'launch':
        return 'Launch: ${params['target'] ?? ''}';
      case 'url':
        return 'Open: ${params['url'] ?? ''}';
      case 'media':
        return 'Media: ${params['key'] ?? ''}';
      case 'mouse':
        return 'Mouse: ${params['button']} ${params['action']}';
      default:
        return kind;
    }
  }
}
