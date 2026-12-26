import 'package:flutter_test/flutter_test.dart';
import 'package:malachite_essential_ui/backend/backend_connection.dart';

void main() {
  test('paused controls are Disabled, not Live or a fake Offline', () {
    expect(
      MalachiteConnectionState.online.serviceLabel(enabled: false),
      'Disabled',
    );
    expect(MalachiteConnectionState.online.serviceLabel(enabled: true), 'Live');
    expect(
      MalachiteConnectionState.offline.serviceLabel(enabled: false),
      'Offline',
    );
    expect(
      MalachiteConnectionState.connecting.serviceLabel(enabled: false),
      'Connecting',
    );
  });
  test('only a successful handshake is Live', () {
    expect(MalachiteConnectionState.fromNative(1), MalachiteConnectionState.online);
    expect(MalachiteConnectionState.fromNative(1).badgeLabel, 'LIVE');
  });

  test('startup and a confirmed connection failure remain distinct', () {
    expect(
      MalachiteConnectionState.fromNative(-1),
      MalachiteConnectionState.connecting,
    );
    expect(MalachiteConnectionState.fromNative(-1).badgeLabel, 'CONNECTING');
    expect(MalachiteConnectionState.fromNative(0), MalachiteConnectionState.offline);
    expect(MalachiteConnectionState.fromNative(0).badgeLabel, 'OFFLINE');
  });
}
