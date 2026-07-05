/// mDNS auto-discovery — finds CtrlDeck hosts on the local network with zero
/// typing. Browses `_ctrldeck._tcp` (see shared/protocol.md).
library;

import 'dart:async';

import 'package:bonsoir/bonsoir.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class DiscoveredHost {
  const DiscoveredHost({required this.name, required this.host, required this.port});

  final String name;
  final String host;
  final int port;
}

final discoveredHostsProvider =
    StreamProvider.autoDispose<List<DiscoveredHost>>((ref) {
  final controller = StreamController<List<DiscoveredHost>>();
  final found = <String, DiscoveredHost>{};
  final discovery = BonsoirDiscovery(type: '_ctrldeck._tcp');
  StreamSubscription<BonsoirDiscoveryEvent>? sub;

  Future<void> run() async {
    await discovery.ready;
    sub = discovery.eventStream?.listen((event) {
      final service = event.service;
      if (service == null) return;
      switch (event.type) {
        case BonsoirDiscoveryEventType.discoveryServiceFound:
          // Resolution turns the advertisement into a host + port we can dial.
          service.resolve(discovery.serviceResolver);
        case BonsoirDiscoveryEventType.discoveryServiceResolved:
          if (service is ResolvedBonsoirService) {
            found[service.name] = DiscoveredHost(
              name: service.name,
              host: service.host ?? '',
              port: service.port,
            );
            controller.add(found.values.where((h) => h.host.isNotEmpty).toList());
          }
        case BonsoirDiscoveryEventType.discoveryServiceLost:
          found.remove(service.name);
          controller.add(found.values.toList());
        default:
          break;
      }
    });
    await discovery.start();
  }

  run();

  ref.onDispose(() {
    sub?.cancel();
    discovery.stop();
    controller.close();
  });

  return controller.stream;
});
