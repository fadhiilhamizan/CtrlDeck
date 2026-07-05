import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/network/websocket_service.dart';
import 'features/connection/connection_screen.dart';
import 'features/deck/deck_screen.dart';
import 'ui/haptics.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Haptics.init();
  runApp(const ProviderScope(child: CtrlDeckApp()));
}

class CtrlDeckApp extends ConsumerWidget {
  const CtrlDeckApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final connected = ref.watch(
      connectionProvider.select((s) => s.status == ConnectionStatus.connected),
    );
    return MaterialApp(
      title: 'CtrlDeck',
      debugShowCheckedModeBanner: false,
      theme: buildCtrlTheme(),
      home: connected ? const DeckScreen() : const ConnectionScreen(),
    );
  }
}
