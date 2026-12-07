import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:smartsol_mobile/screens/hosted_account_dialog.dart';
import 'package:smartsol_mobile/services/backend_client.dart';
import 'package:smartsol_mobile/services/backend_config.dart';
import 'package:smartsol_mobile/services/hosted_account.dart';
import 'package:smartsol_mobile/services/session_backend_mapper.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'support/session_fixture.dart';

Session sessionExpiringIn(int seconds) {
  final expires = DateTime.now().millisecondsSinceEpoch ~/ 1000 + seconds;
  final payload = base64Url
      .encode(utf8.encode(jsonEncode({'exp': expires})))
      .replaceAll('=', '');
  return Session(
    accessToken: 'e30.$payload.synthetic',
    tokenType: 'bearer',
    user: User.fromJson({'id': 'synthetic-user', 'created_at': ''})!,
  );
}

class FakeAuth extends GoTrueClient {
  FakeAuth(this.session) : super(autoRefreshToken: false);
  Session? session;
  int refreshCalls = 0;
  final renewal = Completer<Session>();

  @override
  Session? get currentSession => session;

  @override
  Future<AuthResponse> refreshSession([String? refreshToken]) async {
    refreshCalls++;
    final updated = await renewal.future;
    session = updated;
    return AuthResponse(session: updated);
  }
}

void main() {
  testWidgets('signup shows actionable guidance for a rejected password', (
    tester,
  ) async {
    var signups = 0;
    final auth = GoTrueClient(
      url: 'https://auth.example.invalid',
      autoRefreshToken: false,
      flowType: AuthFlowType.implicit,
      httpClient: MockClient((request) async {
        expect(request.url.path, '/signup');
        signups++;
        return http.Response(
          '{"error_code":"weak_password","msg":"private service wording",'
          '"weak_password":{"reasons":["characters"]}}',
          422,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    addTearDown(auth.dispose);
    await tester.pumpWidget(
      MaterialApp(home: HostedAccountDialog(account: HostedAccount(auth))),
    );
    final hint = find.textContaining('a lowercase letter, an uppercase letter');
    expect(find.byType(TextField), findsNothing);
    expect(hint, findsNothing);
    expect(find.text('Sign in to an existing account'), findsOneWidget);
    await tester.tap(find.text('Register a new account'));
    await tester.pumpAndSettle();
    expect(hint, findsOneWidget);
    await tester.enterText(
      find.byType(TextField).at(0),
      'fixture@example.invalid',
    );
    await tester.enterText(find.byType(TextField).at(1), 'test123456');
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
    expect(signups, 1);
    expect(
      find.text('That password didn’t meet the requirements above.'),
      findsOneWidget,
    );
    expect(find.textContaining('private service wording'), findsNothing);
  });

  testWidgets('existing users can sign in without registration rules', (
    tester,
  ) async {
    final session = sessionExpiringIn(1800);
    var calls = 0;
    final auth = GoTrueClient(
      url: 'https://auth.example.invalid',
      autoRefreshToken: false,
      flowType: AuthFlowType.implicit,
      httpClient: MockClient((request) async {
        calls++;
        expect(request.url.path, '/token');
        expect(request.url.queryParameters['grant_type'], 'password');
        expect(jsonDecode(request.body)['password'], 'existing-test-password');
        return http.Response(
          jsonEncode(session.toJson()),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    addTearDown(auth.dispose);
    await _openAccountDialog(tester, auth);
    await tester.tap(find.text('Sign in to an existing account'));
    await tester.pumpAndSettle();
    expect(find.text('Password requirements'), findsNothing);
    await tester.enterText(
      find.byType(TextField).first,
      'fixture@example.invalid',
    );
    await tester.enterText(
      find.byType(TextField).last,
      'existing-test-password',
    );
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(
      tester.widget<TextField>(find.byType(TextField).last).obscureText,
      isFalse,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(find.byType(HostedAccountDialog), findsNothing);
  });

  testWidgets('registration confirmation routes back to a clean sign-in form', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(360, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final auth = GoTrueClient(
      url: 'https://auth.example.invalid',
      autoRefreshToken: false,
      flowType: AuthFlowType.implicit,
      httpClient: MockClient((request) async {
        expect(request.url.path, '/signup');
        return http.Response(
          '{"id":"synthetic-user","created_at":"","email":"fixture@example.invalid"}',
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    addTearDown(auth.dispose);
    await _openAccountDialog(tester, auth);
    await tester.tap(find.text('Register a new account'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.enterText(
      find.byType(TextField).first,
      'fixture@example.invalid',
    );
    await tester.enterText(find.byType(TextField).last, 'Registration1!');
    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await tester.pumpAndSettle();
    expect(find.text('Check your email'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.text('Go to sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Password requirements'), findsNothing);
    expect(
      tester.widget<TextField>(find.byType(TextField).first).controller?.text,
      'fixture@example.invalid',
    );
    expect(
      tester.widget<TextField>(find.byType(TextField).last).controller?.text,
      isEmpty,
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Register a new account'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test(
    'expired sessions share one SDK refresh before returning a new token',
    () async {
      final auth = FakeAuth(sessionExpiringIn(-60));
      addTearDown(auth.dispose);
      final account = HostedAccount(auth);
      final first = account.accessToken();
      final second = account.accessToken();
      expect(auth.refreshCalls, 1);
      final renewed = sessionExpiringIn(1800);
      auth.renewal.complete(renewed);
      expect(await Future.wait([first, second]), [
        renewed.accessToken,
        renewed.accessToken,
      ]);
    },
  );

  test('absent session produces no token and no refresh', () async {
    final auth = FakeAuth(null);
    addTearDown(auth.dispose);
    expect(await HostedAccount(auth).accessToken(), isNull);
    expect(auth.refreshCalls, 0);
  });

  final payload = const SessionBackendMapper().map(simulatedSession());
  const hosted = BackendConfig(
    hosted: true,
    baseUrl: 'https://staging.example.test',
  );

  test(
    'hosted POST sends bearer and refuses redirects; health omits bearer',
    () async {
      final client = BackendClient(
        config: hosted,
        accessToken: () async => 'test-token',
        httpClient: MockClient((request) async {
          if (request.method == 'GET') {
            expect(request.headers['authorization'], isNull);
            return http.Response(
              '{"status":"ok","service":"smartsol-backend","mode":"offline"}',
              200,
            );
          }
          expect(request.headers['authorization'], 'Bearer test-token');
          expect(request.followRedirects, isFalse);
          expect(jsonDecode(request.body).containsKey('frames'), isFalse);
          return http.Response('{"detail":"Valid sign-in required."}', 401);
        }),
      );
      expect((await client.checkHealth()).status, 'ok');
      await expectLater(
        client.analyzeSession(payload),
        throwsA(
          isA<BackendResponseException>().having(
            (e) => e.statusCode,
            'status',
            401,
          ),
        ),
      );
    },
  );

  test(
    'missing access token or failed refresh never sends a session',
    () async {
      for (final token in <Future<String?> Function()>[
        () async => null,
        () async => throw StateError('synthetic private text'),
      ]) {
        final client = BackendClient(
          config: hosted,
          accessToken: token,
          httpClient: MockClient(
            (_) async => throw StateError('Unexpected outbound POST'),
          ),
        );
        await expectLater(
          client.analyzeSession(payload),
          throwsA(
            isA<BackendResponseException>()
                .having((e) => e.statusCode, 'status', 401)
                .having(
                  (e) => e.message.contains('synthetic private text'),
                  'redaction',
                  false,
                ),
          ),
        );
      }
    },
  );

  test('hosted mode rejects cleartext before asking for credentials', () async {
    final client = BackendClient(
      config: const BackendConfig(
        hosted: true,
        baseUrl: 'http://staging.example.test',
      ),
      accessToken: () async =>
          throw StateError('Token should not be requested'),
      httpClient: MockClient(
        (_) async => throw StateError('Unexpected outbound POST'),
      ),
    );
    await expectLater(
      client.analyzeSession(payload),
      throwsA(isA<BackendConnectionException>()),
    );
  });
}

Future<void> _openAccountDialog(WidgetTester tester, GoTrueClient auth) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              barrierDismissible: false,
              builder: (_) => HostedAccountDialog(account: HostedAccount(auth)),
            ),
            child: const Text('Open account dialog'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open account dialog'));
  await tester.pumpAndSettle();
}
