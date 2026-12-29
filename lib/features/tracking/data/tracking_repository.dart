import 'package:dio/dio.dart';

import '../../../core/network/api_exception.dart';
import '../domain/public_tracking.dart';

class TrackingRepository {
  const TrackingRepository(this._publicDio);

  static final _format = RegExp(r'^CF-\d{6}-[0-9A-F]{8}$');

  /// The client without a token: this lookup is public, also when signed in.
  final Dio _publicDio;

  /// Cleans up what people paste, or returns null when it cannot be a number.
  static String? normalize(String input) {
    final number = input.replaceAll(RegExp(r'\s'), '').toUpperCase();
    return _format.hasMatch(number) ? number : null;
  }

  Future<PublicTracking> track(String trackingNumber) async {
    final response = await mapApiErrors(
      () => _publicDio.get<Map<String, dynamic>>('/tracking/$trackingNumber'),
    );
    return PublicTracking.fromJson(response.data!);
  }
}
