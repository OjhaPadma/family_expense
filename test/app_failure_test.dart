import 'package:family_expense/core/app_failure.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' show ClientException;
import 'package:supabase_flutter/supabase_flutter.dart';

AppFailure _fail(Object error) =>
    AppFailure.from(error, fallback: 'fallback message');

void main() {
  group('AppFailure.from', () {
    test('maps known auth error codes to specific messages', () {
      expect(
        _fail(const AuthApiException('x', statusCode: '400', code: 'email_not_confirmed')).message,
        contains('confirm your email'),
      );
      expect(
        _fail(const AuthApiException('x', statusCode: '400', code: 'invalid_credentials')).message,
        'Wrong email or password.',
      );
      expect(
        _fail(const AuthApiException('x', statusCode: '422', code: 'user_already_exists')).message,
        contains('already registered'),
      );
      expect(
        _fail(const AuthApiException('x', statusCode: '429', code: 'over_email_send_rate_limit')).message,
        contains('Wait a minute'),
      );
    });

    test('maps an offline database or function call to a connection message', () {
      expect(
        _fail(ClientException('Failed host lookup')).message,
        contains('No connection'),
      );
    });

    test('maps a network failure to a connection message', () {
      expect(
        _fail(AuthRetryableFetchException(message: 'offline')).message,
        contains('No connection'),
      );
    });

    test('uses the fallback for unknown codes and non-auth errors', () {
      expect(
        _fail(const AuthApiException('x', statusCode: '500', code: 'something_new')).message,
        'fallback message',
      );
      expect(_fail(StateError('boom')).message, 'fallback message');
    });

    test('decides by code, not by message text', () {
      expect(
        _fail(const AuthApiException('Email not confirmed', statusCode: '400')).message,
        'fallback message',
      );
    });
  });

  group('AppFailure database errors', () {
    test('maps row-security and check violations', () {
      expect(
        _fail(const PostgrestException(message: 'x', code: '42501')).message,
        contains("don't have permission"),
      );
      expect(
        _fail(const PostgrestException(message: 'x', code: '23514')).message,
        contains('not allowed'),
      );
    });

    test('maps an unknown invite code by SQLSTATE, not message text', () {
      expect(
        AppFailure.fromJoinFamily(
          const PostgrestException(message: 'whatever', code: 'P0001'),
        ).message,
        contains('Invalid invite code'),
      );
      expect(
        AppFailure.fromJoinFamily(
          const PostgrestException(message: 'Invalid invite code', code: '99999'),
        ).message,
        'Could not join the family. Try again.',
      );
    });
  });
}
