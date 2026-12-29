import 'package:dio/dio.dart';

import '../../../core/network/api_exception.dart';
import '../domain/shipment.dart';
import '../domain/shipment_status.dart';

/// The shipment endpoints of the API.
class ShipmentApi {
  const ShipmentApi(this._dio);

  /// The largest page the API serves, and how many of them are kept offline.
  static const pageSize = 100;
  static const maxPages = 5;

  final Dio _dio;

  /// The newest shipments this user may see, with their full history.
  Future<List<Shipment>> fetchRecent() async {
    // Keyed by ID, because a new shipment shifts the pages while they load.
    final shipments = <String, Shipment>{};
    for (var page = 0; page < maxPages; page++) {
      final json = await _json(
        () => _dio.get(
          '/shipments',
          queryParameters: {'limit': pageSize, 'offset': page * pageSize},
        ),
      );
      final items = json['items'] as List<dynamic>;
      for (final item in items) {
        final shipment = Shipment.fromJson(item as Map<String, dynamic>);
        shipments[shipment.id] = shipment;
      }
      if (items.length < pageSize) break;
    }
    return shipments.values.toList();
  }

  Future<Shipment> fetch(String id) async =>
      Shipment.fromJson(await _json(() => _dio.get('/shipments/$id')));

  Future<Shipment> create(
    ShipmentDraft draft, {
    required String idempotencyKey,
  }) async => Shipment.fromJson(
    await _json(
      () => _dio.post(
        '/shipments',
        data: draft.toJson(),
        options: Options(headers: {'Idempotency-Key': idempotencyKey}),
      ),
    ),
  );

  Future<Shipment> transition(String id, TransitionRequest request) async =>
      Shipment.fromJson(
        await _json(
          () => _dio.post('/shipments/$id/transitions', data: request.toJson()),
        ),
      );

  Future<Map<String, dynamic>> _json(
    Future<Response<Map<String, dynamic>>> Function() request,
  ) async => (await mapApiErrors(request)).data!;
}

class TransitionRequest {
  const TransitionRequest({required this.status, this.hubCity, this.note});

  factory TransitionRequest.fromJson(Map<String, dynamic> json) =>
      TransitionRequest(
        status: ShipmentStatus.fromApi(json['status'] as String),
        hubCity: json['hub_city'] as String?,
        note: json['note'] as String?,
      );

  final ShipmentStatus status;
  final String? hubCity;
  final String? note;

  Map<String, dynamic> toJson() => {
    'status': status.apiValue,
    'hub_city': hubCity,
    'note': note,
  };
}
