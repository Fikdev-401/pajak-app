import 'pembayaran_model.dart';

class TransaksiModel {
  const TransaksiModel({
    required this.id,
    required this.kodeStruk,
    required this.pestaId,
    required this.jenisHewan,
    required this.nominal,
    required this.metode,
    required this.status,
    this.paidAt,
    this.createdAt,
    this.voidReason,
    this.namaPesta,
    this.namaPemilik,
    this.kecamatan,
    this.lembang,
    this.pembayaran,
  });

  final int id;
  final String kodeStruk;
  final int pestaId;
  final String jenisHewan;
  final int nominal;
  final String metode;
  final String status;
  final DateTime? paidAt;
  final DateTime? createdAt;
  final String? voidReason;
  final String? namaPesta;
  final String? namaPemilik;
  final String? kecamatan;
  final String? lembang;

  /// Sesi pembayaran QRISGate terakhir untuk transaksi ini (bila ada).
  final PembayaranModel? pembayaran;

  bool get isLunas => status == 'LUNAS';
  bool get isVoid => status == 'VOID';

  factory TransaksiModel.fromJson(Map<String, dynamic> json) {
    final pesta = json['pesta'];
    Map<String, dynamic>? pestaMap;
    if (pesta is Map) pestaMap = Map<String, dynamic>.from(pesta);

    final pembayaran = json['pembayaran'];
    PembayaranModel? pembayaranModel;
    if (pembayaran is Map) {
      pembayaranModel = PembayaranModel.fromJson(
        Map<String, dynamic>.from(pembayaran),
      );
    }

    return TransaksiModel(
      id: _asInt(json['id']) ?? 0,
      kodeStruk: json['kodeStruk'] as String? ?? '',
      pestaId: _asInt(json['pestaId']) ?? 0,
      jenisHewan: json['jenisHewan'] as String? ?? '',
      nominal: _asInt(json['nominal']) ?? 0,
      metode: json['metode'] as String? ?? '',
      status: json['status'] as String? ?? 'PENDING',
      paidAt: DateTime.tryParse(json['paidAt']?.toString() ?? ''),
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
      voidReason: json['voidReason'] as String?,
      namaPesta: pestaMap?['namaPesta'] as String?,
      namaPemilik: pestaMap?['namaPemilik'] as String?,
      kecamatan: pestaMap?['kecamatan'] as String?,
      lembang: pestaMap?['lembang'] as String?,
      pembayaran: pembayaranModel,
    );
  }
}

int? _asInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '');
}
