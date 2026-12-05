class UserModel {
  const UserModel({
    required this.id,
    required this.email,
    this.name,
    this.phone,
    this.role = 'CUSTOMER',
    this.status = 'ACTIVE',
    this.avatarUrl,
    this.isVerified = true,
    this.notificationUpdates = true,
    this.notificationOrders = true,
    this.createdAt,
    this.totalSpent,
    this.wilayah = const [],
  });

  final int id;
  final String email;
  final String? name;
  final String? phone;
  final String role;
  final String status;
  final String? avatarUrl;
  final bool isVerified;
  final bool notificationUpdates;
  final bool notificationOrders;
  final DateTime? createdAt;
  final double? totalSpent;

  /// Kecamatan yang ditugaskan untuk role OPD.
  final List<String> wilayah;

  bool get isAdmin {
    final value = role.toUpperCase();
    return value == 'ADMIN' || value == 'SUPER_ADMIN';
  }

  bool get isStaff {
    const staff = {'ADMIN', 'SUPER_ADMIN', 'PEMUNGUT'};
    return staff.contains(role.toUpperCase());
  }

  bool get isPimpinan => role.toUpperCase() == 'PIMPINAN';

  bool get isOpd => role.toUpperCase() == 'OPD';

  bool get isPemilikPesta => role.toUpperCase() == 'PEMILIK_PESTA';

  /// Pimpinan/OPD boleh membaca laporan, tetapi tidak boleh membuat data.
  bool get canViewLaporan => isStaff || isPimpinan || isOpd;

  /// Role yang hanya boleh melihat data operasional.
  bool get isReadOnlyRole => isPimpinan || isOpd || isPemilikPesta;

  String get displayName {
    final value = name?.trim() ?? '';
    if (value.isEmpty) return email.split('@').first;
    return value;
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: _asInt(json['id']) ?? 0,
      email: json['email'] as String? ?? '',
      name: json['name'] as String?,
      phone: json['phone'] as String?,
      role: (json['role'] as String?)?.toUpperCase() ?? 'CUSTOMER',
      status: json['status'] as String? ?? 'ACTIVE',
      avatarUrl: json['avatarUrl'] as String?,
      isVerified: json['isVerified'] as bool? ?? true,
      notificationUpdates: json['notificationUpdates'] as bool? ?? true,
      notificationOrders: json['notificationOrders'] as bool? ?? true,
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
      totalSpent: _asDouble(json['totalSpent']),
      wilayah: _asWilayah(json['wilayah']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'email': email,
      'name': name,
      'phone': phone,
      'role': role,
      'status': status,
      'avatarUrl': avatarUrl,
      'isVerified': isVerified,
      'notificationUpdates': notificationUpdates,
      'notificationOrders': notificationOrders,
      'createdAt': createdAt?.toIso8601String(),
      'totalSpent': totalSpent,
      'wilayah': wilayah,
    };
  }

  UserModel copyWith({
    String? name,
    String? phone,
    String? avatarUrl,
    bool? notificationUpdates,
    bool? notificationOrders,
  }) {
    return UserModel(
      id: id,
      email: email,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      role: role,
      status: status,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      isVerified: isVerified,
      notificationUpdates: notificationUpdates ?? this.notificationUpdates,
      notificationOrders: notificationOrders ?? this.notificationOrders,
      createdAt: createdAt,
      totalSpent: totalSpent,
      wilayah: wilayah,
    );
  }

  static int? _asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '');
  }

  static List<String> _asWilayah(dynamic value) {
    if (value is! List) return const [];
    return value
        .map((item) {
          if (item is Map) return item['kecamatan']?.toString() ?? '';
          return item?.toString() ?? '';
        })
        .where((item) => item.trim().isNotEmpty)
        .toList();
  }

  static double? _asDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }
}
