String formatRupiah(num value) {
  final digits = value.round().abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
    buffer.write(digits[i]);
  }
  return '${value < 0 ? '-' : ''}Rp $buffer';
}

const _bulan = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

String formatTanggal(DateTime? date) {
  if (date == null) return '-';
  final local = date.toLocal();
  return '${local.day} ${_bulan[local.month - 1]} ${local.year}';
}

String formatTanggalJam(DateTime? date) {
  if (date == null) return '-';
  final local = date.toLocal();
  final jam = local.hour.toString().padLeft(2, '0');
  final menit = local.minute.toString().padLeft(2, '0');
  return '${formatTanggal(local)} $jam:$menit';
}

String formatIsoDate(DateTime date) {
  final local = date.toLocal();
  final bulanValue = local.month.toString().padLeft(2, '0');
  final hari = local.day.toString().padLeft(2, '0');
  return '${local.year}-$bulanValue-$hari';
}
