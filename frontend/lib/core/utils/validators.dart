class Validators {
  static String? email(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'Email wajib diisi.';
    final regex = RegExp(r'^[\w.+-]+@[\w-]+\.[\w.-]+$');
    if (!regex.hasMatch(email)) return 'Format email tidak valid.';
    return null;
  }

  static String? password(String? value) {
    final password = value ?? '';
    if (password.isEmpty) return 'Password wajib diisi.';
    if (password.length < 6) return 'Password minimal 6 karakter.';
    return null;
  }

  static String? required(String? value, {String label = 'Kolom'}) {
    if (value == null || value.trim().isEmpty) return '$label wajib diisi.';
    return null;
  }
}
