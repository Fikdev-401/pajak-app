class TarifModel {
  const TarifModel({required this.jenisHewan, required this.nominal});

  final String jenisHewan;
  final int nominal;

  factory TarifModel.fromJson(Map<String, dynamic> json) {
    return TarifModel(
      jenisHewan: json['jenisHewan'] as String? ?? '',
      nominal: _asInt(json['nominal']) ?? 0,
    );
  }
}

int? _asInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '');
}
