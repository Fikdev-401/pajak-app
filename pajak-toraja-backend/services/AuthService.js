const prisma = require("../db");
const bcrypt = require("bcrypt");
const jwt = require("jsonwebtoken");
const crypto = require("crypto");
const nodemailer = require("nodemailer");
const { OAuth2Client } = require("google-auth-library");

const transporter = nodemailer.createTransport({
  host: process.env.SMTP_HOST || "mail.thenatapals.web.id",
  port: 587,
  secure: false,
  auth: {
    user: process.env.SMTP_EMAIL ? process.env.SMTP_EMAIL.trim() : "",
    pass: process.env.SMTP_PASSWORD ? process.env.SMTP_PASSWORD.trim() : "",
  },
  tls: {
    rejectUnauthorized: false
  }
});

const googleClient = new OAuth2Client(process.env.GOOGLE_CLIENT_ID);

class AuthService {
  static sendVerificationEmail = async (email, token) => {
    const verificationUrl = `${process.env.FRONTEND_URL || 'http://localhost:3000'}/verify-email?token=${token}`;

    const mailOptions = {
      from: process.env.SMTP_EMAIL,
      to: email,
      subject: "Verifikasi Email - Ruang Ayah",
      html: `
        <div style="font-family: Arial, sans-serif; max-width: 600px; margin: 0 auto; padding: 20px; background-color: #f9f9f9;">
          <div style="background-color: #ffffff; padding: 30px; border-radius: 12px; box-shadow: 0 4px 6px rgba(0,0,0,0.05);">
            <h1 style="color: #1a1a1a; text-align: center;">Ruang Ayah</h1>
            <p style="text-align: center; color: #666666;">Komunitas Ayah Hebat</p>
            <hr style="border: 0; border-top: 1px solid #eee; margin: 20px 0;">
            <p style="font-size: 16px; color: #333;">Silakan verifikasi akun Anda dengan menekan tombol di bawah:</p>
            <div style="text-align: center; margin: 30px 0;">
              <a href="${verificationUrl}" style="background-color: #1a1a1a; color: #ffffff; padding: 12px 24px; text-decoration: none; border-radius: 25px; font-weight: bold;">Verifikasi Sekarang</a>
            </div>
            <p style="font-size: 12px; color: #999; text-align: center;">&copy; ${new Date().getFullYear()} Ruang Ayah.</p>
          </div>
        </div>
      `,
    };
    await transporter.sendMail(mailOptions);
  };

  static generateToken = (user) => {
    return jwt.sign(
      { id: user.id, name: user.name, role: user.role },
      process.env.JWT_SECRET,
      { expiresIn: "30d" } // Untuk mobile, biasanya token dibuat lebih lama (misal 30 hari) biar user ga sering re-login
    );
  };

  static login = async (email, password) => {
    const user = await prisma.user.findUnique({ where: { email } });
    if (!user) throw new Error("Kredensial tidak valid.");

    if (!user.passwordHash && user.googleId) {
      throw new Error("GOOGLE_LOGIN_REQUIRED");
    }

    const isPasswordValid = await bcrypt.compare(password, user.passwordHash);
    if (!isPasswordValid) throw new Error("Kredensial tidak valid.");

    if (!user.isVerified) {
      throw new Error("EMAIL_NOT_VERIFIED");
    }

    const token = this.generateToken(user);
    const { passwordHash, ...userData } = user;

    return { token, userData };
  };

  // backend/Controller/AuthController.js
static register = async (name, email, password) => {
  try {
    const hashedPassword = await bcrypt.hash(password, 10);

    const newUser = await prisma.user.create({
      data: {
        name: name,
        email: email,
        passwordHash: hashedPassword,
        role: "USER",
        isVerified: true, 
        verificationToken: null,
      },
    });

    return newUser;
  } catch (error) {
    console.error("Error didalam Prisma Create User:", error);
    throw error;
  }
};

  static verifyEmail = async (token) => {
    const user = await prisma.user.findFirst({ where: { verificationToken: token } });
    if (!user) throw new Error("Token verifikasi tidak valid.");

    await prisma.user.update({
      where: { id: user.id },
      data: { isVerified: true, verificationToken: null },
    });
  };

  static googleLogin = async (idToken) => {
    const ticket = await googleClient.verifyIdToken({
      idToken,
      audience: process.env.GOOGLE_CLIENT_ID,
    });
    const { name, email, sub: googleId, picture } = ticket.getPayload();

    let user = await prisma.user.findUnique({ where: { email } });

    if (user) {
      if (!user.googleId) {
        user = await prisma.user.update({
          where: { email },
          data: { googleId, avatarUrl: picture, isVerified: true }
        });
      }
    } else {
      user = await prisma.user.create({
        data: { name, email, googleId, avatarUrl: picture, passwordHash: "", isVerified: true }
      });
    }

    const token = this.generateToken(user);
    const { passwordHash, ...userData } = user;
    return { token, userData };
  };

  static getProfile = async (userId) => {
    const totalSpentAggregate = await prisma.order.aggregate({
      where: { userId, paymentStatus: 'COMPLETED' },
      _sum: { totalAmount: true }
    });

    const totalSpent = totalSpentAggregate._sum.totalAmount || 0;
    const userDB = await prisma.user.findUnique({ where: { id: userId } });
    if (!userDB) throw new Error("Pengguna tidak ditemukan.");

    const userData = { ...userDB, totalSpent: Number(totalSpent) };
    delete userData.passwordHash;

    return userData;
  };

  static updateProfile = async (userId, updateData) => {
    return await prisma.user.update({
      where: { id: userId },
      data: updateData,
      select: {
        id: true, name: true, email: true, phone: true,
        notificationUpdates: true, notificationOrders: true,
        createdAt: true, avatarUrl: true, isVerified: true,
      },
    });
  };

  static updatePassword = async (userId, currentPassword, newPassword) => {
    const user = await prisma.user.findUnique({ where: { id: userId } });
    if (!user) throw new Error("Pengguna tidak ditemukan.");

    if (!user.passwordHash) {
      const newPasswordHash = await bcrypt.hash(newPassword, 10);
      await prisma.user.update({
        where: { id: userId },
        data: { passwordHash: newPasswordHash },
      });
      return { message: "Password berhasil dibuat." };
    }

    const isPasswordValid = await bcrypt.compare(currentPassword, user.passwordHash);
    if (!isPasswordValid) throw new Error("Password lama salah.");

    const newPasswordHash = await bcrypt.hash(newPassword, 10);
    await prisma.user.update({
      where: { id: userId },
      data: { passwordHash: newPasswordHash },
    });

    return { message: "Kata sandi berhasil diubah." };
  };

  static sendPasswordResetEmail = async (email, token) => {
    const resetUrl = `${process.env.FRONTEND_URL || 'http://localhost:3000'}/reset-password?token=${token}`;

    await transporter.sendMail({
      from: process.env.SMTP_EMAIL,
      to: email,
      subject: "Reset Password - Pajak Toraja",
      html: `
        <div style="font-family: Arial, sans-serif; max-width: 600px; margin: 0 auto; padding: 20px;">
          <h1 style="font-size: 20px;">Reset Password</h1>
          <p>Kami menerima permintaan untuk mereset password akun Anda. Klik tombol di bawah (berlaku 1 jam):</p>
          <p style="margin: 24px 0;">
            <a href="${resetUrl}" style="background-color: #1a1a1a; color: #ffffff; padding: 12px 24px; text-decoration: none; border-radius: 25px; font-weight: bold;">Reset Password</a>
          </p>
          <p style="font-size: 12px; color: #999;">Abaikan email ini jika Anda tidak meminta reset password.</p>
        </div>
      `,
    });
  };

  static forgotPassword = async (email) => {
    const user = await prisma.user.findUnique({ where: { email } });
    // Jangan bocorkan apakah email terdaftar atau tidak.
    if (!user) return { token: null, emailSent: false };

    const token = crypto.randomBytes(32).toString('hex');
    const expires = new Date(Date.now() + 60 * 60 * 1000); // 1 jam

    await prisma.user.update({
      where: { id: user.id },
      data: { resetPasswordToken: token, resetPasswordExpires: expires },
    });

    let emailSent = false;
    const smtpConfigured = Boolean(process.env.SMTP_EMAIL && process.env.SMTP_PASSWORD);

    if (smtpConfigured) {
      try {
        await this.sendPasswordResetEmail(user.email, token);
        emailSent = true;
      } catch (error) {
        console.error('Gagal mengirim email reset password:', error.message);
      }
    } else {
      // SMTP belum dikonfigurasi: token dikembalikan ke controller untuk mode development.
      console.warn('SMTP belum dikonfigurasi, email reset password tidak dikirim.');
    }

    return { token, emailSent };
  };

  static resetPassword = async (token, newPassword) => {
    const user = await prisma.user.findFirst({ where: { resetPasswordToken: token } });
    if (!user) throw new Error('RESET_TOKEN_INVALID');

    if (!user.resetPasswordExpires || user.resetPasswordExpires.getTime() < Date.now()) {
      throw new Error('RESET_TOKEN_EXPIRED');
    }

    const passwordHash = await bcrypt.hash(newPassword, 10);
    await prisma.user.update({
      where: { id: user.id },
      data: { passwordHash, resetPasswordToken: null, resetPasswordExpires: null },
    });
  };

  static changeEmail = async (userId, newEmail, currentPassword) => {
    const email = newEmail.trim().toLowerCase();
    const user = await prisma.user.findUnique({ where: { id: userId } });
    if (!user) throw new Error('USER_NOT_FOUND');

    if (user.email.toLowerCase() === email) throw new Error('EMAIL_SAMA');

    const existing = await prisma.user.findUnique({ where: { email } });
    if (existing) throw new Error('EMAIL_TERPAKAI');

    // Akun Google tanpa password tidak perlu verifikasi password lama.
    if (user.passwordHash) {
      const isValid = await bcrypt.compare(currentPassword || '', user.passwordHash);
      if (!isValid) throw new Error('PASSWORD_SALAH');
    }

    return await prisma.user.update({
      where: { id: userId },
      data: { email },
      select: {
        id: true, name: true, email: true, phone: true, role: true, status: true,
        avatarUrl: true, isVerified: true, notificationUpdates: true, notificationOrders: true,
        createdAt: true,
      },
    });
  };

  static getAllUsers = async () => {
    return await prisma.user.findMany({
      select: {
        id: true, name: true, email: true, role: true, status: true,
        createdAt: true, updatedAt: true, isVerified: true, googleId: true,
        wilayah: { select: { kecamatan: true }, orderBy: { kecamatan: 'asc' } },
      },
      orderBy: { createdAt: "asc" },
    });
  };

  static setWilayah = async (userId, kecamatan) => {
    const list = [...new Set(
      (Array.isArray(kecamatan) ? kecamatan : [])
        .map((item) => String(item || '').trim())
        .filter(Boolean)
    )];
    if (list.length > 20) throw new Error('MAKSIMAL_20_KECAMATAN');

    const user = await prisma.user.findUnique({ where: { id: userId } });
    if (!user) throw new Error('USER_NOT_FOUND');

    const operations = [prisma.userWilayah.deleteMany({ where: { userId } })];
    if (list.length) {
      operations.push(
        prisma.userWilayah.createMany({
          data: list.map((kecamatan) => ({ userId, kecamatan })),
        })
      );
    }
    await prisma.$transaction(operations);

    return prisma.user.findUnique({
      where: { id: userId },
      select: {
        id: true, name: true, email: true, role: true, status: true,
        createdAt: true, updatedAt: true, isVerified: true,
        wilayah: { select: { kecamatan: true }, orderBy: { kecamatan: 'asc' } },
      },
    });
  };

  static updateRole = async (userId, newRole) => {
    return await prisma.user.update({
      where: { id: userId },
      data: { role: newRole.toUpperCase() },
      select: {
        id: true, name: true, email: true, role: true, updatedAt: true,
        wilayah: { select: { kecamatan: true }, orderBy: { kecamatan: 'asc' } },
      },
    });
  };
}

module.exports = AuthService;