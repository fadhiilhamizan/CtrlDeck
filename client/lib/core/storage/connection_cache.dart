/// Remembers the last successful connection for instant reconnects.
library;

import 'package:shared_preferences/shared_preferences.dart';

class ConnectionCache {
  static const _kHost = 'last_host';
  static const _kPort = 'last_port';

  static Future<void> save(String host, int port) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kHost, host);
    await prefs.setInt(_kPort, port);
  }

  static Future<(String, int)?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final host = prefs.getString(_kHost);
    final port = prefs.getInt(_kPort);
    if (host == null || port == null) return null;
    return (host, port);
  }
}
