import 'dart:convert';

// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
// ignore: depend_on_referenced_packages
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Eine an den Fake-Server gestellte HTTP-Anfrage.
class RecordedRequest {
  RecordedRequest(this.method, this.url, this.body);

  final String method;
  final Uri url;
  final String body;

  Object? get json => body.isEmpty ? null : jsonDecode(body);
}

/// Supabase-Client ohne Netzwerk: [respond] beantwortet jede Anfrage, alle
/// Anfragen landen in [requests]. Angemeldet ist, wer [userId] mitgibt.
class FakeSupabase {
  FakeSupabase({
    this.userId,
    this.userExtras = const {},
    http.Response Function(http.Request request)? respond,
  }) : respond = respond ?? ((_) => http.Response('[]', 200)) {
    client = SupabaseClient(
      'http://supabase.test',
      'anon-key',
      httpClient: MockClient((request) async {
        requests.add(
          RecordedRequest(request.method, request.url, request.body),
        );
        // Postgrest liest die Anfrage aus der Antwort, daher mitgeben.
        final reply = this.respond(request);
        return http.Response(
          reply.body,
          reply.statusCode,
          headers: reply.headers,
          request: request,
        );
      }),
      authOptions: const AuthClientOptions(
        autoRefreshToken: false,
        authFlowType: AuthFlowType.implicit,
      ),
    );
  }

  final String? userId;

  /// Zusaetzliche Nutzerfelder (E-Mail, Identitaeten, Metadaten).
  final Map<String, dynamic> userExtras;
  final http.Response Function(http.Request request) respond;
  final requests = <RecordedRequest>[];
  late final SupabaseClient client;

  /// Meldet [userId] mit einer nicht abgelaufenen Sitzung an.
  Future<SupabaseClient> signedIn() async {
    final id = userId;
    if (id != null) {
      final expiresAt = DateTime.now().add(const Duration(hours: 1));
      await client.auth.recoverSession(
        jsonEncode({
          'access_token': 'test-access',
          'refresh_token': 'test-refresh',
          'token_type': 'bearer',
          'expires_in': 3600,
          'expires_at': expiresAt.millisecondsSinceEpoch ~/ 1000,
          'user': {
            'id': id,
            'aud': 'authenticated',
            'app_metadata': <String, dynamic>{},
            'user_metadata': <String, dynamic>{},
            'created_at': '2026-01-01T00:00:00Z',
            ...userExtras,
          },
        }),
      );
      requests.clear();
    }
    return client;
  }

  static http.Response jsonResponse(Object body, [int status = 200]) =>
      http.Response(
        jsonEncode(body),
        status,
        headers: {'content-type': 'application/json'},
      );

  void dispose() => client.dispose();
}
