import 'dart:convert';
import 'dart:io';

import 'package:chronoapp/core/push/push_device_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _anna = 'anna';
const _ben = 'ben';

String _sessionJson(String userId) {
  String part(Map<String, Object> value) =>
      base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
  final expiresAt =
      DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/
      1000;
  return jsonEncode({
    'access_token':
        '${part({'alg': 'HS256', 'typ': 'JWT'})}.'
        '${part({'sub': userId, 'exp': expiresAt})}.c2ln',
    'token_type': 'bearer',
    'refresh_token': 'refresh',
    'user': {
      'id': userId,
      'aud': 'authenticated',
      'app_metadata': <String, Object>{},
      'user_metadata': <String, Object>{},
      'created_at': '2026-01-01T00:00:00Z',
    },
  });
}

void main() {
  late List<http.Request> requests;
  late bool online;
  late int tokenDeletions;
  late SupabaseClient client;
  late PushDeviceRepository repository;

  Future<void> signIn(String userId) =>
      client.auth.setInitialSession(_sessionJson(userId));

  /// Ohne Netz entfernt `signOut` die Sitzung und wirft erst danach.
  Future<void> signOut() async {
    try {
      await client.auth.signOut();
    } on AuthRetryableFetchException {
      expect(online, isFalse);
    }
    expect(client.auth.currentUser, isNull);
  }

  Future<void> deleteToken() async {
    if (!online) throw const SocketException('offline');
    tokenDeletions++;
  }

  Future<void> revoke() => repository.revokeOrphanedRegistration(deleteToken);

  Future<void> createRepository([
    Map<String, Object> preferences = const {},
  ]) async {
    SharedPreferences.setMockInitialValues(preferences);
    repository = PushDeviceRepository(client: client, platform: 'ios');
  }

  setUp(() async {
    requests = [];
    online = true;
    tokenDeletions = 0;
    client = SupabaseClient(
      'http://localhost',
      'anon',
      authOptions: const AuthClientOptions(
        autoRefreshToken: false,
        authFlowType: AuthFlowType.implicit,
      ),
      httpClient: MockClient((request) async {
        if (!online) throw const SocketException('offline');
        if (request.url.path.startsWith('/rest/')) requests.add(request);
        return http.Response('', 204, request: request);
      }),
    );
    await createRepository();
  });

  tearDown(() => client.dispose());

  test('online sign-out deletes the row and keeps the token', () async {
    await signIn(_anna);
    await repository.saveToken('token');
    expect(
      requests.last.url.queryParameters['on_conflict'],
      'user_id,device_id',
    );

    await repository.clearTokenForCurrentDevice();
    expect(requests.last.method, 'DELETE');
    expect(requests.last.url.queryParameters['user_id'], 'eq.$_anna');

    await signOut();
    await revoke();
    expect(tokenDeletions, 0);
  });

  test('offline sign-out revokes the token once the network is back', () async {
    await signIn(_anna);
    await repository.saveToken('token');

    online = false;
    await repository.clearTokenForCurrentDevice();
    await signOut();
    await revoke();
    expect(tokenDeletions, 0);
    expect(await repository.hasOrphanedRegistration(), isTrue);

    online = true;
    await revoke();
    await revoke();
    expect(tokenDeletions, 1);
  });

  test('a session that ends without sign-out is revoked as well', () async {
    await signIn(_anna);
    await repository.saveToken('token');
    await signOut();

    await revoke();
    expect(tokenDeletions, 1);
  });

  test('the next account does not inherit the old token', () async {
    await signIn(_anna);
    await repository.saveToken('token');
    online = false;
    await repository.clearTokenForCurrentDevice();
    await signOut();
    online = true;

    await signIn(_ben);
    await revoke();
    expect(tokenDeletions, 1);

    await repository.saveToken('token-2');
    await revoke();
    expect(tokenDeletions, 1);
  });

  test('the same account signing in again keeps its token', () async {
    await signIn(_anna);
    await repository.saveToken('token');
    online = false;
    await repository.clearTokenForCurrentDevice();
    await signOut();
    online = true;

    await signIn(_anna);
    await revoke();
    expect(tokenDeletions, 0);
  });

  test('clearing for a new account keeps the old one marked', () async {
    await createRepository({
      PushDeviceRepository.registeredUserPrefsKey: _anna,
    });
    await signIn(_ben);
    await repository.clearTokenForCurrentDevice();
    await signOut();

    expect(await repository.hasOrphanedRegistration(), isTrue);
  });

  group('installations from before the marker existed', () {
    test('signed out: token is revoked once', () async {
      await createRepository({'push_device_install_id': 'device'});
      await revoke();
      await revoke();
      expect(tokenDeletions, 1);
    });

    test('signed in: token is kept', () async {
      await createRepository({'push_device_install_id': 'device'});
      await signIn(_anna);
      await revoke();
      expect(tokenDeletions, 0);
    });

    test('never registered: nothing to revoke', () async {
      await revoke();
      expect(tokenDeletions, 0);
    });
  });
}
