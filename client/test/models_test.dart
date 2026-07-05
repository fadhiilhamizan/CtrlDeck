import 'package:flutter_test/flutter_test.dart';

import 'package:ctrldeck/core/protocol/models.dart';

void main() {
  final sample = {
    'version': 1,
    'settings': {'activeProfileId': 'p1'},
    'profiles': [
      {
        'id': 'p1',
        'name': 'Default',
        'grid': {'cols': 3, 'rows': 3},
        'pages': [
          {
            'id': 'pg1',
            'name': 'Main',
            'buttons': [
              {
                'id': 'b1',
                'pos': {'col': 0, 'row': 0},
                'label': 'COPY',
                'icon': {'kind': 'builtin', 'ref': 'copy'},
                'style': {'bg': '#101826', 'fg': '#00E5FF', 'glow': true},
                'action': {
                  'steps': [
                    {
                      'kind': 'hotkey',
                      'keys': ['ctrl', 'c']
                    },
                    {'kind': 'delay', 'ms': 250},
                  ]
                }
              }
            ]
          }
        ]
      }
    ]
  };

  test('Deck JSON roundtrip preserves the wire format', () {
    final deck = Deck.fromJson(sample);

    expect(deck.version, 1);
    expect(deck.settings.activeProfileId, 'p1');
    expect(deck.profiles, hasLength(1));

    final profile = deck.profiles.first;
    expect(profile.grid.cols, 3);
    final button = profile.pages.first.buttons.first;
    expect(button.label, 'COPY');
    expect(button.style.glow, isTrue);
    expect(button.action.steps, hasLength(2));

    // Steps keep kind + flat params exactly as sent.
    final hotkey = button.action.steps.first;
    expect(hotkey.kind, 'hotkey');
    expect(hotkey.params['keys'], ['ctrl', 'c']);
    expect(hotkey.toJson(), {
      'kind': 'hotkey',
      'keys': ['ctrl', 'c']
    });

    // Full roundtrip.
    final json = deck.toJson();
    final again = Deck.fromJson(json);
    expect(again.toJson(), json);
  });

  test('clone() is a deep copy', () {
    final deck = Deck.fromJson(sample);
    final copy = deck.clone();
    copy.profiles.first.pages.first.buttons.first.label = 'CHANGED';
    expect(deck.profiles.first.pages.first.buttons.first.label, 'COPY');
  });
}
