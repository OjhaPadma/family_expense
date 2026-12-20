import 'package:family_expense/app/router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _family = AsyncValue<Map<String, dynamic>?>.data({'id': 'f1'});
const _noFamily = AsyncValue<Map<String, dynamic>?>.data(null);
const _loading = AsyncValue<Map<String, dynamic>?>.loading();
final _failed = AsyncValue<Map<String, dynamic>?>.error(StateError('x'), StackTrace.empty);

String? go(String location, {bool signedIn = true, AsyncValue<Map<String, dynamic>?> family = _family}) =>
    redirectFor(location: location, signedIn: signedIn, family: family);

void main() {
  test('the splash screen is never redirected', () {
    expect(go('/', signedIn: false), isNull);
    expect(go('/', family: _noFamily), isNull);
  });

  group('signed out', () {
    test('can stay on login and signup', () {
      expect(go('/login', signedIn: false), isNull);
      expect(go('/signup', signedIn: false), isNull);
    });

    test('everything else goes to login', () {
      for (final l in ['/home', '/transactions', '/reports', '/settings', '/family-setup', '/expenses/new', '/budgets', '/income']) {
        expect(go(l, signedIn: false), '/login', reason: l);
      }
    });
  });

  group('signed in', () {
    test('login and signup go home', () {
      expect(go('/login'), '/home');
      expect(go('/signup', family: _noFamily), '/home');
    });

    test('with a family, the app screens stay', () {
      for (final l in ['/home', '/transactions', '/reports', '/settings', '/expenses/new', '/expenses/e1/edit', '/budgets', '/income', '/income/new']) {
        expect(go(l), isNull, reason: l);
      }
    });

    test('with a family, family setup goes home', () {
      expect(go('/family-setup'), '/home');
    });

    test('without a family, everything goes to family setup', () {
      for (final l in ['/home', '/transactions', '/reports', '/settings', '/budgets', '/income']) {
        expect(go(l, family: _noFamily), '/family-setup', reason: l);
      }
      expect(go('/family-setup', family: _noFamily), isNull);
    });

    test('while the family is loading or failed, stay put', () {
      for (final f in [_loading, _failed]) {
        expect(go('/home', family: f), isNull);
        expect(go('/family-setup', family: f), isNull);
      }
    });
  });
}
