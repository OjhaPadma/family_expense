import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' show ClientException;
import 'package:supabase_flutter/supabase_flutter.dart';

/// A user-facing error. Screens render [message]; they do not parse
/// exception text. Map known Supabase error codes here, and give each caller a
/// [fallback] for anything unrecognised.
class AppFailure {
  const AppFailure(this.message);

  final String message;

  factory AppFailure.from(Object error, {required String fallback}) {
    // No network: Supabase's auth client reports AuthRetryableFetchException;
    // database and function calls surface the HTTP client's ClientException
    // (or the SocketException under it).
    if (error is AuthRetryableFetchException ||
        error is ClientException ||
        error is SocketException ||
        error is TimeoutException) {
      return const AppFailure(
        'No connection. Check your internet and try again.',
      );
    }
    if (error is PostgrestException) {
      switch (error.code) {
        case '42501':
          return const AppFailure("You don't have permission to do that.");
        case '23514':
          return const AppFailure(
            'One of the values is not allowed. Check it and try again.',
          );
      }
    }
    if (error is AuthException) {
      switch (error.code) {
        case 'email_not_confirmed':
          return const AppFailure(
            'Please confirm your email first. Check your inbox and spam folder for the link.',
          );
        case 'invalid_credentials':
          return const AppFailure('Wrong email or password.');
        case 'user_already_exists':
        case 'email_exists':
          return const AppFailure(
            'This email is already registered. Try signing in instead.',
          );
        case 'weak_password':
          return const AppFailure('Choose a stronger password.');
        case 'over_request_rate_limit':
        case 'over_email_send_rate_limit':
          return const AppFailure(
            'Too many attempts. Wait a minute and try again.',
          );
      }
    }
    return AppFailure(fallback);
  }

  /// Failures from the `join_family` RPC. The function raises a plain
  /// exception (SQLSTATE `P0001`) only for an unknown invite code, so that code
  /// maps to a specific message. Everything else goes through [AppFailure.from].
  factory AppFailure.fromJoinFamily(Object error) {
    if (error is PostgrestException && error.code == 'P0001') {
      return const AppFailure('Invalid invite code. Check it and try again.');
    }
    return AppFailure.from(
      error,
      fallback: 'Could not join the family. Try again.',
    );
  }
}
