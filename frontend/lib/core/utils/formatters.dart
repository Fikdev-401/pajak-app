String formatRupiah(num value) {
  final digits = value.round().abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
    buffer.write(digits[i]);
  }
  return '${value < 0 ? '-' : ''}Rp $buffer';
}

String formatRupiahLengkap(num value) => '${formatRupiah(value)},-';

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

String formatRentangTanggal(DateTime? mulai, DateTime? selesai) {
  if (mulai == null && selesai == null) return '-';
  if (mulai == null) return formatTanggal(selesai);
  if (selesai == null) return formatTanggal(mulai);
  final start = mulai.toLocal();
  final end = selesai.toLocal();
  if (start.year == end.year &&
      start.month == end.month &&
      start.day == end.day) {
    return formatTanggal(mulai);
  }
  return '${formatTanggal(mulai)} – ${formatTanggal(selesai)}';
}

int hitungHariRentang(DateTime mulai, DateTime selesai) {
  final m = mulai.toLocal();
  final s = selesai.toLocal();
  final start = DateTime(m.year, m.month, m.day);
  final end = DateTime(s.year, s.month, s.day);
  final diff = end.difference(start);
  return diff.inDays < 0 ? 1 : diff.inDays + 1;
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
