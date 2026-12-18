const AuthService = require("../services/AuthService");

class AuthController {
  static login = async (req, res) => {
    try {
      const { email, password } = req.body;
      if (!email || !password) return res.status(400).json({ status: false, message: "Email dan password wajib diisi." });

      const { token, userData } = await AuthService.login(email, password);

      // Token langsung dilempar ke body JSON untuk ditangkap Flutter
      return res.status(200).json({ 
        status: true,
        message: "Login berhasil!", 
        token, 
        data: userData 
      });
    } catch (error) {
      if (error.message === "GOOGLE_LOGIN_REQUIRED") {
        return res.status(400).json({ status: false, message: "Silakan login menggunakan Google." });
      }
      if (error.message === "EMAIL_NOT_VERIFIED") {
        return res.status(403).json({ status: false, message: "Email belum diverifikasi. Silakan cek email Anda.", needsVerification: true });
      }
      if (error.message === "Kredensial tidak valid.") {
        return res.status(401).json({ status: false, message: error.message });
      }
      return res.status(500).json({ status: false, message: "Terjadi kesalahan pada server saat login.", error: error.message });
    }
  };

  static register = async (req, res) => {
    try {
      const { name, email, password } = req.body;
      if (!name || !email || !password) return res.status(400).json({ status: false, message: "Nama, email, dan password wajib diisi." });
      if (password.length < 6) return res.status(400).json({ status: false, message: "Password minimal 6 karakter." });

      const newUser = await AuthService.register(name, email, password);

      // 💡 GENERATE TOKEN LANGSUNG SETELAH REGISTER SUKSES
      const token = AuthService.generateToken(newUser);
      const {
        passwordHash: _passwordHash,
        verificationToken: _verificationToken,
        ...userData
      } = newUser; // bersihkan data sensitif dari objek

      return res.status(201).json({
        status: true,
        message: "Pendaftaran berhasil dan otomatis login!",
        token, // <-- Sekarang token dikirim, Flutter ga akan komplain lagi!
        data: userData
      });
    } catch (error) {
      if (error.code === "P2002") return res.status(409).json({ status: false, message: "Email sudah terdaftar." });
      console.error("Duh, error di backend:", error);
      return res.status(500).json({ status: false, message: "Terjadi kesalahan pada server saat pendaftaran.", error: error.message });
    }
  };

  static verifyEmail = async (req, res) => {
    try {
      const { token } = req.body;
      if (!token) return res.status(400).json({ status: false, message: "Token verifikasi diperlukan." });

      await AuthService.verifyEmail(token);
      return res.status(200).json({ status: true, message: "Email berhasil diverifikasi! Silakan login." });
    } catch (error) {
      return res.status(400).json({ status: false, message: error.message });
    }
  };

  static googleLogin = async (req, res) => {
    try {
      const { token } = req.body;
      if (!token) return res.status(400).json({ status: false, message: "Token Google diperlukan." });

      const { token: jwtToken, userData } = await AuthService.googleLogin(token);

      return res.status(200).json({ 
        status: true,
        message: "Login Google berhasil!", 
        token: jwtToken, 
        data: userData 
      });
    } catch (error) {
      return res.status(401).json({ status: false, message: "Token Google tidak valid.", error: error.message });
    }
  };

  static forgotPassword = async (req, res) => {
    try {
      const { email } = req.body;
      if (!email) return res.status(400).json({ status: false, message: "Email wajib diisi." });

      const { token, emailSent } = await AuthService.forgotPassword(email.trim());

      const payload = {
        status: true,
        message: "Jika email terdaftar, instruksi reset password telah dikirim.",
      };

      // Hanya untuk development tanpa SMTP, agar alur tetap bisa diuji.
      if (token && process.env.NODE_ENV !== "production") {
        payload.resetToken = token;
        payload.emailSent = emailSent;
      }

      return res.status(200).json(payload);
    } catch (error) {
      return res.status(500).json({ status: false, message: "Gagal memproses permintaan reset password.", error: error.message });
    }
  };

  static resetPassword = async (req, res) => {
    try {
      const { token, newPassword } = req.body;
      if (!token) return res.status(400).json({ status: false, message: "Token reset wajib diisi." });
      if (!newPassword || newPassword.length < 6) {
        return res.status(400).json({ status: false, message: "Password baru minimal 6 karakter." });
      }

      await AuthService.resetPassword(token, newPassword);
      return res.status(200).json({ status: true, message: "Password berhasil direset. Silakan login." });
    } catch (error) {
      if (error.message === "RESET_TOKEN_INVALID") {
        return res.status(400).json({ status: false, message: "Token reset tidak valid." });
      }
      if (error.message === "RESET_TOKEN_EXPIRED") {
        return res.status(400).json({ status: false, message: "Token reset sudah kedaluwarsa." });
      }
      return res.status(500).json({ status: false, message: "Gagal mereset password.", error: error.message });
    }
  };

  static changeEmail = async (req, res) => {
    try {
      const { newEmail, currentPassword } = req.body;
      if (!newEmail) return res.status(400).json({ status: false, message: "Email baru wajib diisi." });

      const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
      if (!emailRegex.test(newEmail.trim())) {
        return res.status(400).json({ status: false, message: "Format email tidak valid." });
      }

      const updatedUser = await AuthService.changeEmail(req.user.id, newEmail, currentPassword);
      return res.status(200).json({ status: true, message: "Email berhasil diperbarui.", data: updatedUser });
    } catch (error) {
      if (error.message === "EMAIL_SAMA") {
        return res.status(400).json({ status: false, message: "Email baru sama dengan email saat ini." });
      }
      if (error.message === "EMAIL_TERPAKAI") {
        return res.status(409).json({ status: false, message: "Email sudah digunakan akun lain." });
      }
      if (error.message === "PASSWORD_SALAH") {
        return res.status(401).json({ status: false, message: "Password saat ini salah." });
      }
      if (error.code === "P2002") {
        return res.status(409).json({ status: false, message: "Email sudah digunakan akun lain." });
      }
      return res.status(500).json({ status: false, message: "Gagal memperbarui email.", error: error.message });
    }
  };

  static getProfile = async (req, res) => {
    try {
      const userData = await AuthService.getProfile(req.user.id);
      return res.status(200).json({ status: true, message: "Data profil berhasil diambil.", data: userData });
    } catch (error) {
      return res.status(500).json({ status: false, message: "Gagal mengambil data profil.", error: error.message });
    }
  };

  static updateProfile = async (req, res) => {
    try {
      const userId = req.user.id;
      let { name, phone, notificationUpdates, notificationOrders } = req.body;

      if (!name) return res.status(400).json({ status: false, message: "Nama wajib diisi." });

      if (typeof notificationUpdates === 'string') notificationUpdates = notificationUpdates === 'true';
      if (typeof notificationOrders === 'string') notificationOrders = notificationOrders === 'true';

      const updateData = {
        name,
        phone,
        notificationUpdates: notificationUpdates !== undefined ? notificationUpdates : req.user.notificationUpdates,
        notificationOrders: notificationOrders !== undefined ? notificationOrders : req.user.notificationOrders,
      };

      if (req.file) {
        const protocol = req.protocol;
        const host = req.get('host');
        updateData.avatarUrl = `${protocol}://${host}/uploads/${req.file.filename}`;
      }

      const updatedUser = await AuthService.updateProfile(userId, updateData);
      return res.status(200).json({ status: true, message: "Profil berhasil diperbarui.", data: updatedUser });
    } catch (error) {
      return res.status(500).json({ status: false, message: "Gagal memperbarui profil.", error: error.message });
    }
  };

  static updatePassword = async (req, res) => {
    try {
      const userId = req.user.id;
      const { currentPassword, newPassword } = req.body;

      if (!newPassword || newPassword.length < 6) {
        return res.status(400).json({ status: false, message: "Password baru minimal 6 karakter." });
      }

      const result = await AuthService.updatePassword(userId, currentPassword, newPassword);
      return res.status(200).json({ status: true, ...result });
    } catch (error) {
      if (error.message === "Password lama salah.") return res.status(401).json({ status: false, message: error.message });
      return res.status(500).json({ status: false, message: "Gagal mengubah kata sandi.", error: error.message });
    }
  };

  static getAllUsers = async (req, res) => {
    try {
      const users = await AuthService.getAllUsers();
      return res.status(200).json({ status: true, message: "Daftar semua pengguna berhasil diambil.", data: users });
    } catch (error) {
      return res.status(500).json({ status: false, message: "Gagal mengambil daftar pengguna.", error: error.message });
    }
  };

  static updateRole = async (req, res) => {
    try {
      const userId = parseInt(req.params.id);
      const { newRole } = req.body;

      const validRoles = [
        "USER",
        "ADMIN",
        "SUPER_ADMIN",
        "PIMPINAN",
        "OPD",
        "PEMUNGUT",
        "ADMIN_BAPENDA",
        "PIMPINAN_BAPENDA",
        "BKAD",
        "SEKDA",
        "BUPATI",
        "WAKIL_BUPATI",
      ];
      // Aplikasi versi lama masih mengirim CUSTOMER/PEMILIK_PESTA.
      const requested = String(newRole || '').toUpperCase();
      const normalized = ["CUSTOMER", "PEMILIK_PESTA"].includes(requested) ? "USER" : requested;
      if (!newRole || !validRoles.includes(normalized)) {
        return res.status(400).json({ status: false, message: `Role tidak valid.` });
      }

      const updatedUser = await AuthService.updateRole(userId, normalized);
      return res.status(200).json({ status: true, message: `Peran pengguna berhasil diubah.`, data: updatedUser });
    } catch (error) {
      if (error.code === "P2025") return res.status(404).json({ status: false, message: "Pengguna tidak ditemukan." });
      return res.status(500).json({ status: false, message: "Gagal mengubah peran pengguna.", error: error.message });
    }
  };

  static updateWilayah = async (req, res) => {
    try {
      const userId = parseInt(req.params.id);
      const { kecamatan } = req.body || {};
      if (!Number.isInteger(userId)) {
        return res.status(400).json({ status: false, message: 'ID pengguna tidak valid.' });
      }
      if (!Array.isArray(kecamatan)) {
        return res.status(400).json({ status: false, message: 'kecamatan harus berupa array.' });
      }

      const updatedUser = await AuthService.setWilayah(userId, kecamatan);
      return res.status(200).json({
        status: true,
        message: 'Wilayah OPD berhasil disimpan.',
        data: updatedUser,
      });
    } catch (error) {
      if (error.message === 'USER_NOT_FOUND' || error.code === 'P2025') {
        return res.status(404).json({ status: false, message: 'Pengguna tidak ditemukan.' });
      }
      if (error.message === 'MAKSIMAL_20_KECAMATAN') {
        return res.status(400).json({ status: false, message: 'Maksimal 20 kecamatan per pengguna.' });
      }
      return res.status(500).json({ status: false, message: 'Gagal menyimpan wilayah.', error: error.message });
    }
  };

  static logout = async (req, res) => {
    // Di sisi Mobile API, logout cukup dilakukan dengan menghapus token dari Secure Storage di Flutter.
    // Endpoint ini disisakan jika nanti kamu butuh hit ke server untuk blacklisting token (opsional).
    return res.status(200).json({ status: true, message: "Silakan hapus token dari storage lokal perangkat." });
  };
}

module.exports = AuthController;