import 'address.dart';

class User {
  User({
    required this.id,
    required this.email,
    required this.displayName,
    this.phone,
    this.profileImagePath,
    this.role,
    this.addresses = const [],
  });
  
  final String id;
  final String email;
  final String displayName;
  final String? phone;
  final String? profileImagePath;
  final String? role; // 'admin', 'seller', 'customer' (null = customer)
  final List<Address> addresses;
  
  Map<String, dynamic> toJson() => {
    'id': id,
    'email': email,
    'displayName': displayName,
    'phone': phone,
    'profileImagePath': profileImagePath,
    'role': role,
    'addresses': addresses.map((a) => a.toJson()).toList(),
  };
  
  factory User.fromJson(Map<String, dynamic> json) => User(
    id: json['id'] as String,
    email: json['email'] as String,
    displayName: json['displayName'] as String? ?? '',
    phone: json['phone'] as String?,
    profileImagePath: json['profileImagePath'] as String?,
    role: json['role'] as String?,
    addresses:
        (json['addresses'] as List<dynamic>?)
            ?.map((e) => Address.fromJson(e as Map<String, dynamic>))
            .toList() ?? 
        [],
  );
  
  User copyWith({
    String? id,
    String? email,
    String? displayName,
    String? phone,
    String? profileImagePath,
    String? role,
    List<Address>? addresses,
  }) => User(
    id: id ?? this.id,
    email: email ?? this.email,
    displayName: displayName ?? this.displayName,
    phone: phone ?? this.phone,
    profileImagePath: profileImagePath ?? this.profileImagePath,
    role: role ?? this.role,
    addresses: addresses ?? this.addresses,
  );
  
  bool get isAdminOrSeller => role == 'admin' || role == 'seller';
}
