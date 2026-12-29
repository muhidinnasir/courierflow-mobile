import 'package:courierflow_mobile/core/config/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  AppConfig config(String url, {bool mock = false}) =>
      AppConfig(apiBaseUrl: url, useMockData: mock);

  test('release builds refuse a plain http API', () {
    expect(
      () => config('http://api.example.com').validate(isRelease: true),
      throwsStateError,
    );
    config('https://api.example.com').validate(isRelease: true);
  });

  test('development may use http, but never a broken URL', () {
    config('http://10.0.2.2:8000').validate(isRelease: false);
    expect(
      () => config('not a url').validate(isRelease: false),
      throwsStateError,
    );
  });

  test('demo mode needs no server', () {
    config('', mock: true).validate(isRelease: true);
  });
}
