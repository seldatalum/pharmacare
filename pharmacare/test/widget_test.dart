import 'package:flutter_test/flutter_test.dart';
import 'package:pharmacare/core/constants/app_constants.dart';

void main() {
  test('API address includes the version exactly once', () {
    final uri = Uri.parse(AppConstants.baseUrl);
    expect(uri.scheme, anyOf('http', 'https'));
    expect(uri.host, isNotEmpty);
    expect(uri.userInfo, isEmpty);
    expect(uri.path, '/api/v1');
  });
}
