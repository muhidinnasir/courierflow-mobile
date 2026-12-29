/// Roles defined by the CourierFlow API.
enum UserRole {
  customer,
  courier,
  dispatcher,
  admin;

  static UserRole fromApi(String value) => values.byName(value);

  /// Dispatchers and admins see every shipment and can use the assistant.
  bool get isOperations => this == dispatcher || this == admin;

  /// Couriers move parcels; they never register them.
  bool get canCreateShipments => this != courier;

  String get label => switch (this) {
    customer => 'Customer',
    courier => 'Courier',
    dispatcher => 'Dispatcher',
    admin => 'Admin',
  };
}

class User {
  const User({
    required this.id,
    required this.email,
    required this.fullName,
    required this.role,
  });

  factory User.fromJson(Map<String, dynamic> json) => User(
    id: json['id'] as String,
    email: json['email'] as String,
    fullName: json['full_name'] as String,
    role: UserRole.fromApi(json['role'] as String),
  );

  final String id;
  final String email;
  final String fullName;
  final UserRole role;

  Map<String, dynamic> toJson() => {
    'id': id,
    'email': email,
    'full_name': fullName,
    'role': role.name,
  };
}
