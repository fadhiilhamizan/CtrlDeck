/// WebSocket message envelope.
/// Mirrors shared/protocol.md §1–§2 — keep in sync with
/// host/src/main/protocol/messages.ts.
library;

import 'dart:convert';

import 'package:uuid/uuid.dart';

const defaultPort = 3838;
const _uuid = Uuid();

class WsMessage {
  WsMessage({
    required this.type,
    required this.id,
    required this.ts,
    required this.payload,
  });

  final String type;
  final String id;
  final int ts;
  final Map<String, dynamic> payload;

  factory WsMessage.make(String type, Map<String, dynamic> payload) => WsMessage(
        type: type,
        id: _uuid.v4(),
        ts: DateTime.now().millisecondsSinceEpoch,
        payload: payload,
      );

  static WsMessage? decode(String raw) {
    try {
      final json = jsonDecode(raw);
      if (json is! Map<String, dynamic>) return null;
      return WsMessage(
        type: json['type'] as String? ?? '',
        id: json['id'] as String? ?? '',
        ts: (json['ts'] as num?)?.toInt() ?? 0,
        payload: (json['payload'] as Map<String, dynamic>?) ?? const {},
      );
    } catch (_) {
      return null;
    }
  }

  String encode() => jsonEncode({
        'type': type,
        'id': id,
        'ts': ts,
        'payload': payload,
      });
}
