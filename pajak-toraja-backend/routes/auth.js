const authRoute = require('express').Router()
const AuthController = require('../Controller/AuthController')
const { protect } = require('../middleware/authMiddleware')

authRoute.post('/login', AuthController.login)
authRoute.post('/register', AuthController.register)
authRoute.get('/me', protect, AuthController.getProfile)
authRoute.post('/verify-email', AuthController.verifyEmail)
authRoute.post('/forgot-password', AuthController.forgotPassword)
authRoute.post('/reset-password', AuthController.resetPassword)
authRoute.post('/google', AuthController.googleLogin)
authRoute.post('/logout', AuthController.logout)
// authRoute.post('/test-email', AuthController.testEmail)

module.exports = authRoute