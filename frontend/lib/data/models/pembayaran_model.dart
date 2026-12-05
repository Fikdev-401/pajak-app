class PembayaranModel {
  const PembayaranModel({
    required this.externalOrderId,
    required this.status,
    required this.baseAmount,
    this.transactionId,
    this.paymentMethod,
    this.uniqueCode,
    this.totalAmount,
    this.qrString,
    this.checkoutUrl,
    this.expiresAt,
    this.paidAt,
    this.transaksiId,
    this.kodeStruk,
    this.transaksiStatus,
  });

  final String externalOrderId;
  final String status;
  final int baseAmount;
  final String? transactionId;
  final String? paymentMethod;
  final int? uniqueCode;
  final int? totalAmount;
  final String? qrString;
  final String? checkoutUrl;
  final DateTime? expiresAt;
  final DateTime? paidAt;
  final int? transaksiId;
  final String? kodeStruk;
  final String? transaksiStatus;

  /// Status sesi masih menunggu pembayaran.
  bool get isPending => status == 'PENDING';

  bool get isPaid => status == 'PAID';

  /// Sesi tidak bisa dilanjutkan: kedaluwarsa, dibatalkan, gagal, atau nominal tidak cocok.
  bool get isClosed =>
      status == 'EXPIRED' ||
      status == 'CANCELLED' ||
      status == 'FAILED' ||
      status == 'MISMATCH';

  /// Total yang harus dibayar wajib pajak (nominal pajak + kode unik).
  int get totalDibayar => totalAmount ?? baseAmount;

  /// Instruksi QRISGate berumur ±15 menit; status lokal bisa masih PENDING.
  bool get kedaluwarsaLokal =>
      isPending && expiresAt != null && expiresAt!.isBefore(DateTime.now());

  String get statusLabel {
    if (kedaluwarsaLokal) return 'QRIS kedaluwarsa';
    switch (status) {
      case 'PAID':
        return 'QRIS lunas';
      case 'PENDING':
        return 'QRIS menunggu bayar';
      case 'EXPIRED':
        return 'QRIS kedaluwarsa';
      case 'CANCELLED':
        return 'QRIS dibatalkan';
      case 'FAILED':
        return 'QRIS gagal';
      case 'MISMATCH':
        return 'QRIS perlu dicek';
      default:
        return status;
    }
  }

  factory PembayaranModel.fromJson(Map<String, dynamic> json) {
    return PembayaranModel(
      externalOrderId: json['externalOrderId'] as String? ?? '',
      status: json['status'] as String? ?? 'PENDING',
      baseAmount: _asInt(json['baseAmount']) ?? 0,
      transactionId: json['transactionId'] as String?,
      paymentMethod: json['paymentMethod'] as String?,
      uniqueCode: _asInt(json['uniqueCode']),
      totalAmount: _asInt(json['totalAmount']),
      qrString: json['qrString'] as String?,
      checkoutUrl: json['checkoutUrl'] as String?,
      expiresAt: DateTime.tryParse(json['expiresAt']?.toString() ?? ''),
      paidAt: DateTime.tryParse(json['paidAt']?.toString() ?? ''),
      transaksiId: _asInt(json['transaksiId']),
      kodeStruk: json['kodeStruk'] as String?,
      transaksiStatus: json['transaksiStatus'] as String?,
    );
  }
}

int? _asInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '');
}
