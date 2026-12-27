import 'package:family_expense/features/expense/expense_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// The real repository against a fake HTTP client: checks the query it sends.
void main() {
  late Uri sent;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://localhost',
      publishableKey: 'test',
      authOptions: const FlutterAuthClientOptions(
        localStorage: EmptyLocalStorage(),
        detectSessionInUri: false,
      ),
      httpClient: MockClient((request) async {
        sent = request.url;
        return Response(
          '[]',
          200,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }),
    );
  });

  Future<Map<String, String>> query(List<String> categoryIds) async {
    await ExpenseRepository().search(familyId: 'f1', categoryIds: categoryIds);
    return sent.queryParameters;
  }

  test('category filter, with and without "Uncategorized"', () async {
    expect((await query(['c1']))['category_id'], startsWith('in.'));
    expect((await query([uncategorizedId]))['category_id'], 'is.null');
    final both = await query(['c1', uncategorizedId]);
    expect(both['or'], '(category_id.is.null,category_id.in.(c1))');
    expect(both.containsKey('category_id'), isFalse);
  });
}
