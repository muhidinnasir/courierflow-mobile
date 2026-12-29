import 'dart:convert';

import '../features/auth/domain/user.dart';
import '../features/shipments/domain/shipment.dart';
import '../features/shipments/domain/shipment_status.dart';
import 'mock_assistant.dart';

class MockResponse {
  const MockResponse(this.statusCode, this.body, {this.headers = const {}});

  final int statusCode;

  /// A JSON value, or a list of raw SSE frames.
  final Object? body;
  final Map<String, String> headers;
}

/// An in-memory CourierFlow API.
///
/// It keeps the rules that shape the client: refresh-token rotation with reuse
/// detection, role checks, the state machine and idempotent creation. Demo mode
/// and the tests both talk to it over the real network stack, so the app code
/// under test is the code that ships.
class MockBackend {
  MockBackend({
    DateTime Function()? now,
    this.accessTokenTtl = const Duration(minutes: 15),
  }) : _now = now ?? DateTime.now;

  static const demoPassword = 'demo-password';

  final DateTime Function() _now;
  final Duration accessTokenTtl;

  final List<_Account> _accounts = [];
  final Map<String, _AccessToken> _accessTokens = {};
  final Map<String, _RefreshToken> _refreshTokens = {};
  final Map<String, Shipment> _shipments = {};
  final Map<String, (String, Shipment)> _idempotency = {};
  int _sequence = 0;

  DateTime get now => _now().toUtc();

  /// Newest first, as the API lists them.
  List<Shipment> get shipments =>
      _shipments.values.toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  String nextId(String prefix) => '$prefix-${++_sequence}';

  User addUser({
    required String email,
    required String fullName,
    required UserRole role,
    String password = demoPassword,
  }) {
    final user = User(
      id: nextId('user'),
      email: email,
      fullName: fullName,
      role: role,
    );
    _accounts.add(_Account(user, password));
    return user;
  }

  /// Creates a shipment as it was [age] ago.
  Shipment addShipment(
    User customer,
    ShipmentDraft draft, {
    Duration age = Duration.zero,
  }) {
    final createdAt = now.subtract(age);
    final number = ++_sequence;
    final day = createdAt.toIso8601String().substring(2, 10);
    final shipment = Shipment(
      id: 'shipment-$number',
      trackingNumber:
          'CF-${day.replaceAll('-', '')}-'
          '${(0x5C0A1000 + number * 0x01F3).toRadixString(16).toUpperCase()}',
      customerId: customer.id,
      status: ShipmentStatus.created,
      originCity: draft.originCity,
      destinationCity: draft.destinationCity,
      recipientName: draft.recipientName,
      recipientPhone: draft.recipientPhone,
      packageWeightKg: draft.packageWeightKg,
      declaredValueUsd: draft.declaredValueUsd,
      priority: draft.priority,
      slaDueAt: createdAt.add(draft.priority.sla),
      version: 1,
      notes: draft.notes,
      createdAt: createdAt,
      events: [
        ShipmentEvent(
          id: nextId('event'),
          newStatus: ShipmentStatus.created,
          actorId: customer.id,
          hubCity: draft.originCity,
          note: 'Shipment registered.',
          createdAt: createdAt,
        ),
      ],
    );
    return _shipments[shipment.id] = shipment;
  }

  /// Applies a change without role checks, as another client could have.
  Shipment moveShipment(
    String id,
    ShipmentStatus status, {
    required User actor,
    String? courierId,
    String? hubCity,
    String? note,
    Duration age = Duration.zero,
  }) {
    final current = _shipments[id]!;
    final moved = current.withEvent(
      ShipmentEvent(
        id: nextId('event'),
        previousStatus: current.status,
        newStatus: status,
        actorId: actor.id,
        hubCity: hubCity,
        note: note,
        createdAt: now.subtract(age),
      ),
    );
    final json = moved.toJson();
    if (courierId != null) json['assigned_courier_id'] = courierId;
    return _shipments[id] = Shipment.fromJson(json);
  }

  void expireAccessTokens() => _accessTokens.clear();

  MockResponse handle({
    required String method,
    required String path,
    Map<String, String> query = const {},
    Map<String, String> headers = const {},
    Map<String, dynamic> body = const {},
  }) {
    try {
      final segments = path.replaceFirst('/api/v1/', '').split('/');
      return switch ((method, segments)) {
        ('POST', ['auth', 'register']) => _register(body),
        ('POST', ['auth', 'login']) => _login(body),
        ('POST', ['auth', 'refresh']) => _refresh(body),
        ('POST', ['auth', 'logout']) => _logout(body),
        ('GET', ['tracking', final number]) => _track(number),
        ('GET', ['shipments']) => _list(_authenticate(headers), query),
        ('POST', ['shipments']) => _create(
          _authenticate(headers),
          body,
          headers['idempotency-key'],
        ),
        ('GET', ['shipments', final id]) => MockResponse(
          200,
          _visible(_authenticate(headers), id).toJson(),
        ),
        ('POST', ['shipments', final id, 'transitions']) => _transition(
          _authenticate(headers),
          id,
          body,
        ),
        ('POST', ['assistant', 'ask', 'stream']) => _ask(
          _authenticate(headers),
          body,
        ),
        _ => throw const _ApiError(404, 'HTTP_404', 'Not Found'),
      };
    } on _ApiError catch (error) {
      return MockResponse(error.statusCode, {
        'error': {
          'code': error.code,
          'message': error.message,
          'request_id': headers['x-request-id'],
          'details': error.details,
        },
      });
    }
  }

  User _authenticate(Map<String, String> headers) {
    final header = headers['authorization'];
    if (header == null || !header.startsWith('Bearer ')) {
      throw const _ApiError(
        401,
        'AUTHENTICATION_REQUIRED',
        'Missing or invalid Authorization header.',
      );
    }
    final token = _accessTokens[header.substring(7)];
    if (token == null || !token.expiresAt.isAfter(now)) {
      throw const _ApiError(401, 'TOKEN_EXPIRED', 'Access token has expired.');
    }
    return token.user;
  }

  MockResponse _register(Map<String, dynamic> body) {
    final email = (body['email'] as String).trim().toLowerCase();
    final role = UserRole.fromApi(body['role'] as String);
    final password = body['password'] as String;
    if (role.isOperations || password.length < 10) {
      throw const _ApiError(
        422,
        'VALIDATION_ERROR',
        'Request validation failed.',
      );
    }
    if (_accounts.any((account) => account.user.email == email)) {
      throw const _ApiError(
        409,
        'EMAIL_ALREADY_EXISTS',
        'An account with this email already exists.',
      );
    }
    final user = addUser(
      email: email,
      fullName: body['full_name'] as String,
      role: role,
      password: password,
    );
    return MockResponse(201, _issueTokens(user, nextId('family')));
  }

  MockResponse _login(Map<String, dynamic> body) {
    final email = (body['email'] as String).trim().toLowerCase();
    for (final account in _accounts) {
      if (account.user.email == email && account.password == body['password']) {
        return MockResponse(200, _issueTokens(account.user, nextId('family')));
      }
    }
    throw const _ApiError(
      401,
      'INVALID_CREDENTIALS',
      'Invalid email or password.',
    );
  }

  MockResponse _refresh(Map<String, dynamic> body) {
    final token = _refreshTokens[body['refresh_token']];
    if (token == null) {
      throw const _ApiError(
        401,
        'INVALID_REFRESH_TOKEN',
        'Refresh token is invalid.',
      );
    }
    if (token.revoked) {
      for (final other in _refreshTokens.values) {
        if (other.family == token.family) other.revoked = true;
      }
      throw const _ApiError(
        401,
        'REFRESH_TOKEN_REUSED',
        'Refresh token reuse detected. Session family has been revoked.',
      );
    }
    token.revoked = true;
    return MockResponse(200, _issueTokens(token.user, token.family));
  }

  MockResponse _logout(Map<String, dynamic> body) {
    _refreshTokens[body['refresh_token']]?.revoked = true;
    return const MockResponse(204, null);
  }

  Map<String, dynamic> _issueTokens(User user, String family) {
    final access = nextId('access');
    final refresh = nextId('refresh');
    _accessTokens[access] = _AccessToken(user, now.add(accessTokenTtl));
    _refreshTokens[refresh] = _RefreshToken(user, family);
    return {
      'access_token': access,
      'refresh_token': refresh,
      'token_type': 'bearer',
      'expires_in': accessTokenTtl.inSeconds,
      'user': user.toJson(),
    };
  }

  MockResponse _track(String number) {
    final wanted = number.trim().toUpperCase();
    for (final shipment in _shipments.values) {
      if (shipment.trackingNumber != wanted) continue;
      return MockResponse(200, {
        'tracking_number': shipment.trackingNumber,
        'status': shipment.status.apiValue,
        'origin_city': shipment.originCity,
        'destination_city': shipment.destinationCity,
        'priority': shipment.priority.name,
        'milestones': [
          for (final event in shipment.events)
            {
              'status': event.newStatus.apiValue,
              'hub_city': event.hubCity,
              'occurred_at': event.createdAt.toIso8601String(),
            },
        ],
      });
    }
    throw const _ApiError(
      404,
      'SHIPMENT_NOT_FOUND',
      'Tracking number not found.',
    );
  }

  MockResponse _list(User user, Map<String, String> query) {
    final limit = int.parse(query['limit'] ?? '20');
    final offset = int.parse(query['offset'] ?? '0');
    final visible = [
      for (final shipment in shipments)
        if (_mayView(user, shipment) &&
            (query['status'] == null ||
                shipment.status.apiValue == query['status']))
          shipment,
    ];
    return MockResponse(200, {
      'items': [
        for (final shipment in visible.skip(offset).take(limit))
          shipment.toJson(),
      ],
      'total': visible.length,
      'limit': limit,
      'offset': offset,
    });
  }

  MockResponse _create(User user, Map<String, dynamic> body, String? key) {
    if (!user.role.canCreateShipments) {
      throw const _ApiError(
        403,
        'FORBIDDEN',
        'Couriers cannot create new shipments.',
      );
    }
    final record = '${user.id}/$key';
    final payload = jsonEncode(body);
    if (key != null && _idempotency[record] != null) {
      final (savedPayload, shipment) = _idempotency[record]!;
      if (savedPayload != payload) {
        throw const _ApiError(
          409,
          'IDEMPOTENCY_KEY_CONFLICT',
          'Idempotency-Key was already used with a different request payload.',
        );
      }
      return MockResponse(
        201,
        shipment.toJson(),
        headers: const {'x-idempotent-replay': 'true'},
      );
    }
    final shipment = addShipment(user, ShipmentDraft.fromJson(body));
    if (key != null) _idempotency[record] = (payload, shipment);
    return MockResponse(201, shipment.toJson());
  }

  MockResponse _transition(User user, String id, Map<String, dynamic> body) {
    final shipment = _visible(user, id);
    final target = ShipmentStatus.fromApi(body['status'] as String);
    final role = user.role;
    final mayApply =
        role.isOperations ||
        (role == UserRole.customer) == (target == ShipmentStatus.cancelled);
    if (!mayApply) {
      throw _ApiError(
        403,
        'FORBIDDEN_TRANSITION',
        "Role '${role.name}' cannot transition a shipment "
            "to '${target.apiValue}'.",
      );
    }
    if (!shipment.status.canMoveTo(target)) {
      throw _ApiError(
        409,
        'INVALID_TRANSITION',
        "Cannot transition shipment from '${shipment.status.apiValue}' "
            "to '${target.apiValue}'.",
        details: {
          'allowed': [for (final next in shipment.status.next) next.apiValue],
        },
      );
    }
    final moved = moveShipment(
      id,
      target,
      actor: user,
      hubCity: body['hub_city'] as String?,
      note: body['note'] as String?,
    );
    return MockResponse(200, moved.toJson());
  }

  MockResponse _ask(User user, Map<String, dynamic> body) {
    if (!user.role.isOperations) {
      throw const _ApiError(
        403,
        'FORBIDDEN',
        'You do not have permission to perform this action.',
      );
    }
    return MockResponse(
      200,
      answerQuestion(
        question: body['question'] as String,
        shipments: _shipments.values,
        now: now,
      ),
      headers: const {'content-type': 'text/event-stream'},
    );
  }

  Shipment _visible(User user, String id) {
    final shipment = _shipments[id];
    if (shipment == null) {
      throw const _ApiError(404, 'SHIPMENT_NOT_FOUND', 'Shipment not found.');
    }
    if (!_mayView(user, shipment)) {
      throw const _ApiError(
        403,
        'FORBIDDEN',
        'You do not have permission to access this shipment.',
      );
    }
    return shipment;
  }

  bool _mayView(User user, Shipment shipment) => switch (user.role) {
    UserRole.admin || UserRole.dispatcher => true,
    UserRole.customer => shipment.customerId == user.id,
    UserRole.courier => shipment.assignedCourierId == user.id,
  };
}

class _Account {
  const _Account(this.user, this.password);

  final User user;
  final String password;
}

class _AccessToken {
  const _AccessToken(this.user, this.expiresAt);

  final User user;
  final DateTime expiresAt;
}

class _RefreshToken {
  _RefreshToken(this.user, this.family);

  final User user;
  final String family;
  bool revoked = false;
}

class _ApiError implements Exception {
  const _ApiError(
    this.statusCode,
    this.code,
    this.message, {
    this.details = const {},
  });

  final int statusCode;
  final String code;
  final String message;
  final Map<String, dynamic> details;
}
