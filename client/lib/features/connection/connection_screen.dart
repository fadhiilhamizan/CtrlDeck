/// Connection flow — four ways in: Auto (mDNS), QR, Manual, USB.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/network/discovery_service.dart';
import '../../core/network/websocket_service.dart';
import '../../core/protocol/messages.dart';
import '../../core/storage/connection_cache.dart';
import '../../ui/theme.dart';

class ConnectionScreen extends ConsumerWidget {
  const ConnectionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final conn = ref.watch(connectionProvider);

    ref.listen(connectionProvider, (prev, next) {
      final error = next.error;
      if (error != null && prev?.error != error) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
            content: Text(error),
            backgroundColor: CtrlColors.panel,
          ));
      }
    });

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text.rich(
            TextSpan(children: [
              TextSpan(text: 'CTRL'),
              TextSpan(text: '·', style: TextStyle(color: CtrlColors.cyan)),
              TextSpan(text: 'DECK'),
            ]),
          ),
          bottom: const TabBar(tabs: [
            Tab(text: 'AUTO'),
            Tab(text: 'QR'),
            Tab(text: 'MANUAL'),
            Tab(text: 'USB'),
          ]),
        ),
        body: Stack(
          children: [
            const TabBarView(
              children: [_AutoTab(), _QrTab(), _ManualTab(), _UsbTab()],
            ),
            if (conn.status == ConnectionStatus.connecting)
              Container(
                color: Colors.black54,
                alignment: Alignment.center,
                child: const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: CtrlColors.cyan),
                    SizedBox(height: 16),
                    Text('LINKING…',
                        style: TextStyle(letterSpacing: 3, color: CtrlColors.cyan)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// AUTO — mDNS discovery
// ---------------------------------------------------------------------------

class _AutoTab extends ConsumerWidget {
  const _AutoTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hosts = ref.watch(discoveredHostsProvider);

    return hosts.when(
      loading: () => const _Scanning(),
      error: (e, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('discovery unavailable: $e',
              style: const TextStyle(color: CtrlColors.dim)),
        ),
      ),
      data: (list) => list.isEmpty
          ? const _Scanning()
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: list.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final h = list[i];
                return _NeonTile(
                  icon: Icons.desktop_windows,
                  title: h.name,
                  subtitle: '${h.host}:${h.port}',
                  onTap: () =>
                      ref.read(connectionProvider.notifier).connect(h.host, h.port),
                );
              },
            ),
    );
  }
}

class _Scanning extends StatelessWidget {
  const _Scanning();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 56,
            height: 56,
            child: CircularProgressIndicator(
                color: CtrlColors.cyan, strokeWidth: 1.5),
          ),
          SizedBox(height: 20),
          Text('SCANNING NETWORK…',
              style: TextStyle(letterSpacing: 3, color: CtrlColors.dim)),
          SizedBox(height: 8),
          Text('start the CtrlDeck host on your PC\n(same Wi-Fi network)',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: CtrlColors.dim)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// QR — scan the code shown by the host window
// ---------------------------------------------------------------------------

class _QrTab extends ConsumerStatefulWidget {
  const _QrTab();

  @override
  ConsumerState<_QrTab> createState() => _QrTabState();
}

class _QrTabState extends ConsumerState<_QrTab> {
  bool _handled = false;

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw == null) continue;
      final uri = Uri.tryParse(raw);
      // Expected: ctrldeck://<ip>:<port>?token=<t>
      if (uri == null || uri.scheme != 'ctrldeck' || uri.host.isEmpty) continue;
      _handled = true;
      final port = uri.hasPort ? uri.port : defaultPort;
      ref
          .read(connectionProvider.notifier)
          .connect(uri.host, port, token: uri.queryParameters['token'])
          .whenComplete(() => _handled = false);
      break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        MobileScanner(onDetect: _onDetect),
        // Neon viewfinder frame
        IgnorePointer(
          child: Container(
            width: 240,
            height: 240,
            decoration: BoxDecoration(
              border: Border.all(color: CtrlColors.cyan, width: 1.5),
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: CtrlColors.cyan.withOpacity(0.25),
                  blurRadius: 24,
                ),
              ],
            ),
          ),
        ),
        const Positioned(
          bottom: 40,
          child: Text('scan the QR in the host window',
              style: TextStyle(color: CtrlColors.dim, fontSize: 12)),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// MANUAL — type ip:port
// ---------------------------------------------------------------------------

class _ManualTab extends ConsumerStatefulWidget {
  const _ManualTab();

  @override
  ConsumerState<_ManualTab> createState() => _ManualTabState();
}

class _ManualTabState extends ConsumerState<_ManualTab> {
  final _host = TextEditingController();
  final _port = TextEditingController(text: '$defaultPort');

  @override
  void initState() {
    super.initState();
    ConnectionCache.load().then((last) {
      if (last != null && mounted && _host.text.isEmpty) {
        setState(() {
          _host.text = last.$1;
          _port.text = '${last.$2}';
        });
      }
    });
  }

  @override
  void dispose() {
    _host.dispose();
    _port.dispose();
    super.dispose();
  }

  void _connect() {
    final host = _host.text.trim();
    final port = int.tryParse(_port.text.trim()) ?? defaultPort;
    if (host.isEmpty) return;
    ref.read(connectionProvider.notifier).connect(host, port);
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const SizedBox(height: 12),
        const Text('DIRECT LINK',
            style: TextStyle(letterSpacing: 3, color: CtrlColors.cyan, fontSize: 12)),
        const SizedBox(height: 6),
        const Text('The host window shows its IP and port.',
            style: TextStyle(color: CtrlColors.dim, fontSize: 12)),
        const SizedBox(height: 20),
        TextField(
          controller: _host,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(labelText: 'HOST IP  (e.g. 192.168.1.20)'),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _port,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'PORT'),
        ),
        const SizedBox(height: 24),
        _NeonButton(label: 'CONNECT', onTap: _connect),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// USB — adb reverse over the cable
// ---------------------------------------------------------------------------

class _UsbTab extends ConsumerWidget {
  const _UsbTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const steps = [
      '1.  Enable Developer options + USB debugging on this phone',
      '2.  Plug the USB cable into your PC',
      '3.  On the PC: tray icon → "Enable USB mode"\n     (or run: adb reverse tcp:3838 tcp:3838)',
      '4.  Tap CONNECT below',
    ];

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const SizedBox(height: 12),
        const Text('WIRED · ZERO LATENCY · OFFLINE',
            style: TextStyle(letterSpacing: 3, color: CtrlColors.cyan, fontSize: 12)),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            border: Border.all(color: CtrlColors.line),
            borderRadius: BorderRadius.circular(12),
            color: CtrlColors.panel,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final s in steps)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(s,
                      style: const TextStyle(
                          color: CtrlColors.text, fontSize: 12, height: 1.5)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        _NeonButton(
          label: 'CONNECT VIA USB',
          onTap: () => ref
              .read(connectionProvider.notifier)
              .connect('127.0.0.1', defaultPort),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Shared bits
// ---------------------------------------------------------------------------

class _NeonTile extends StatelessWidget {
  const _NeonTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: CtrlColors.panel,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            border: Border.all(color: CtrlColors.cyan.withOpacity(0.35)),
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(color: CtrlColors.cyan.withOpacity(0.08), blurRadius: 16),
            ],
          ),
          child: Row(
            children: [
              const Icon(Icons.desktop_windows, color: CtrlColors.cyan),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            color: CtrlColors.text,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1)),
                    const SizedBox(height: 3),
                    Text(subtitle,
                        style:
                            const TextStyle(color: CtrlColors.dim, fontSize: 11)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: CtrlColors.dim),
            ],
          ),
        ),
      ),
    );
  }
}

class _NeonButton extends StatelessWidget {
  const _NeonButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            border: Border.all(color: CtrlColors.cyan.withOpacity(0.6)),
            borderRadius: BorderRadius.circular(10),
            boxShadow: [
              BoxShadow(color: CtrlColors.cyan.withOpacity(0.12), blurRadius: 18),
            ],
          ),
          child: Text(label,
              style: const TextStyle(
                  color: CtrlColors.cyan,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 3)),
        ),
      ),
    );
  }
}
