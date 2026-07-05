/// WebSocket connection + deck state (Riverpod).
/// Handshake: connect → hello → welcome → profiles (shared/protocol.md §2).
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../protocol/messages.dart';
import '../protocol/models.dart';
import '../storage/connection_cache.dart';

enum ConnectionStatus { disconnected, connecting, connected }

class ConnectionState {
  const ConnectionState({
    this.status = ConnectionStatus.disconnected,
    this.serverName,
    this.host,
    this.port,
    this.error,
  });

  final ConnectionStatus status;
  final String? serverName;
  final String? host;
  final int? port;
  final String? error;

  ConnectionState copyWith({
    ConnectionStatus? status,
    String? serverName,
    String? host,
    int? port,
    String? error,
  }) =>
      ConnectionState(
        status: status ?? this.status,
        serverName: serverName ?? this.serverName,
        host: host ?? this.host,
        port: port ?? this.port,
        error: error,
      );
}

class ActionResultEvent {
  const ActionResultEvent({required this.buttonId, required this.ok, this.error});

  final String buttonId;
  final bool ok;
  final String? error;
}

final connectionProvider =
    NotifierProvider<ConnectionController, ConnectionState>(ConnectionController.new);

/// Live deck config, pushed by the host (source of truth).
final deckProvider = NotifierProvider<DeckController, Deck?>(DeckController.new);

/// Transient action results — drives success/error haptics + button flashes.
final actionResultsProvider = StreamProvider<ActionResultEvent>(
  (ref) => ref.watch(connectionProvider.notifier).results,
);

class DeckController extends Notifier<Deck?> {
  @override
  Deck? build() => null;

  void setDeck(Deck deck) => state = deck;

  void clear() => state = null;

  /// Insert or replace a button, then emit a new state object.
  void upsertButton(String profileId, String pageId, ButtonConfig button) {
    final deck = state?.clone();
    if (deck == null) return;
    final page = _page(deck, profileId, pageId);
    if (page == null) return;
    final i = page.buttons.indexWhere((b) => b.id == button.id);
    if (i >= 0) {
      page.buttons[i] = button;
    } else {
      page.buttons.add(button);
    }
    state = deck;
  }

  void removeButton(String profileId, String pageId, String buttonId) {
    final deck = state?.clone();
    if (deck == null) return;
    _page(deck, profileId, pageId)?.buttons.removeWhere((b) => b.id == buttonId);
    state = deck;
  }

  DeckPage? _page(Deck deck, String profileId, String pageId) {
    for (final p in deck.profiles) {
      if (p.id != profileId) continue;
      for (final page in p.pages) {
        if (page.id == pageId) return page;
      }
    }
    return null;
  }
}

class ConnectionController extends Notifier<ConnectionState> {
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _sub;
  final _results = StreamController<ActionResultEvent>.broadcast();

  Stream<ActionResultEvent> get results => _results.stream;

  @override
  ConnectionState build() {
    ref.onDispose(() {
      _sub?.cancel();
      _channel?.sink.close();
      _results.close();
    });
    return const ConnectionState();
  }

  Future<void> connect(String host, int port, {String? token}) async {
    await disconnect();
    state = ConnectionState(status: ConnectionStatus.connecting, host: host, port: port);

    try {
      final channel = WebSocketChannel.connect(Uri.parse('ws://$host:$port'));
      await channel.ready.timeout(const Duration(seconds: 6));
      _channel = channel;

      _sub = channel.stream.listen(
        _onFrame,
        onDone: _onClosed,
        onError: (Object e) {
          state = ConnectionState(
            status: ConnectionStatus.disconnected,
            error: 'connection lost: $e',
          );
        },
      );

      _send('hello', {
        'deviceId': Platform.localHostname,
        'name': Platform.localHostname,
        'platform': 'android',
        if (token != null) 'token': token,
      });
    } catch (e) {
      state = ConnectionState(
        status: ConnectionStatus.disconnected,
        error: 'could not reach $host:$port — $e',
      );
    }
  }

  Future<void> disconnect() async {
    await _sub?.cancel();
    _sub = null;
    await _channel?.sink.close();
    _channel = null;
    ref.read(deckProvider.notifier).clear();
    if (state.status != ConnectionStatus.disconnected) {
      state = const ConnectionState();
    }
  }

  void pressButton(String profileId, String pageId, String buttonId) {
    _send('button_press', {
      'profileId': profileId,
      'pageId': pageId,
      'buttonId': buttonId,
    });
  }

  void saveDeck(Deck deck) => _send('save_profiles', deck.toJson());

  void _send(String type, Map<String, dynamic> payload) {
    _channel?.sink.add(WsMessage.make(type, payload).encode());
  }

  void _onFrame(dynamic raw) {
    final m = WsMessage.decode(raw is String ? raw : String.fromCharCodes(raw as List<int>));
    if (m == null) return;

    switch (m.type) {
      case 'welcome':
        state = state.copyWith(
          status: ConnectionStatus.connected,
          serverName: m.payload['serverName'] as String? ?? 'CtrlDeck',
        );
        if (state.host != null && state.port != null) {
          ConnectionCache.save(state.host!, state.port!);
        }
      case 'profiles':
        ref.read(deckProvider.notifier).setDeck(Deck.fromJson(m.payload));
      case 'action_result':
        _results.add(ActionResultEvent(
          buttonId: m.payload['buttonId'] as String? ?? '',
          ok: m.payload['ok'] as bool? ?? false,
          error: m.payload['error'] as String?,
        ));
      case 'profile_switch':
        // Phase 3 (app-aware profiles): payload = {profileId}.
        break;
      case 'ping':
        _channel?.sink
            .add(WsMessage(type: 'pong', id: m.id, ts: DateTime.now().millisecondsSinceEpoch, payload: const {}).encode());
      default:
        break; // Unknown types are ignored (forward compatibility).
    }
  }

  void _onClosed() {
    ref.read(deckProvider.notifier).clear();
    state = const ConnectionState(status: ConnectionStatus.disconnected, error: 'server closed the connection');
  }
}
