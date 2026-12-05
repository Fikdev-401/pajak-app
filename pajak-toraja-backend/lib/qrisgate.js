const crypto = require('crypto');

const BASE_URL = (process.env.QRISGATE_BASE_URL || 'https://qrisgate.web.id').replace(/\/+$/, '');
const REPLAY_WINDOW_SECONDS = 300;

class QrisGateError extends Error {
    constructor(message, status = 502, body = null) {
        super(message);
        this.name = 'QrisGateError';
        this.status = status;
        this.body = body;
    }
}

function apiKey() {
    const key = process.env.QRISGATE_API_KEY;
    if (!key) throw new QrisGateError('QRISGATE_API_KEY belum diset di environment', 500);
    return key;
}

async function request(path, options = {}) {
    const res = await fetch(`${BASE_URL}${path}`, {
        ...options,
        headers: {
            Authorization: `Bearer ${apiKey()}`,
            'Content-Type': 'application/json',
            ...(options.headers || {}),
        },
    });

    const json = await res.json().catch(() => null);

    if (!res.ok) {
        // 402 = saldo kredit merchant habis, 429 = rate limit.
        throw new QrisGateError(
            (json && (json.message || json.error)) || `QRISGate HTTP ${res.status}`,
            res.status,
            json,
        );
    }

    return json;
}

/**
 * Membuat sesi pembayaran QRIS dinamis.
 * `amount` HARUS integer Rupiah dan berasal dari database, bukan dari client.
 * Kode unik dialokasikan QRISGate — jangan pernah dihitung sendiri.
 */
async function createTransaction({
    externalOrderId,
    amount,
    customerName,
    returnUrl,
    paymentMethod,
    bankCode,
    includeQrImage = false,
}) {
    if (!externalOrderId) throw new QrisGateError('external_order_id wajib diisi', 400);
    if (!Number.isInteger(amount) || amount < 1) {
        throw new QrisGateError('amount harus integer Rupiah minimal 1', 400);
    }

    const body = {
        external_order_id: externalOrderId,
        amount,
        customer_name: customerName || 'Pelanggan',
        return_url: returnUrl || process.env.QRISGATE_RETURN_URL || process.env.FRONTEND_URL || 'https://localhost',
    };
    if (paymentMethod) body.payment_method = paymentMethod;
    if (bankCode) body.bank_code = bankCode;
    if (includeQrImage) body.include_qr_image = true;

    const json = await request('/api/v1/transactions', {
        method: 'POST',
        body: JSON.stringify(body),
    });

    return json.data;
}

async function getTransaction(transactionId) {
    if (!transactionId) throw new QrisGateError('transaction_id wajib diisi', 400);
    const json = await request(`/api/v1/transactions/${encodeURIComponent(transactionId)}`);
    return json.data || json;
}

const PAID_STATUSES = new Set(['paid', 'success', 'settled', 'completed']);

/** Status gateway dianggap lunas bila ada paid_at atau statusnya termasuk status lunas. */
function isPaidStatus(data) {
    if (!data) return false;
    if (data.paid_at) return true;
    const status = String(data.status || data.payment_status || '').toLowerCase();
    return PAID_STATUSES.has(status);
}

/**
 * Verifikasi webhook QRISGate.
 * Signature resmi: HMAC_SHA256(timestamp + "." + rawBody), hex.
 * Body harus byte mentah — jangan hasil JSON.stringify ulang.
 */
function verifyWebhookSignature({
    rawBody,
    timestamp,
    signature,
    secret = process.env.QRISGATE_WEBHOOK_SECRET,
    nowSeconds = Math.floor(Date.now() / 1000),
}) {
    if (!secret) return { ok: false, reason: 'secret-missing' };
    if (!timestamp || !signature) return { ok: false, reason: 'missing-headers' };

    const ts = Number(timestamp);
    if (!Number.isFinite(ts)) return { ok: false, reason: 'invalid-timestamp' };
    if (Math.abs(nowSeconds - ts) > REPLAY_WINDOW_SECONDS) {
        return { ok: false, reason: 'stale-timestamp' };
    }

    if (!rawBody) return { ok: false, reason: 'empty-body' };
    const payload = Buffer.isBuffer(rawBody) ? rawBody.toString('utf8') : String(rawBody);

    const expected = crypto
        .createHmac('sha256', secret)
        .update(`${timestamp}.${payload}`)
        .digest('hex');

    const provided = String(signature).replace(/^sha256=/, '').toLowerCase();
    const expectedBuf = Buffer.from(expected, 'hex');
    const providedBuf = Buffer.from(provided, 'hex');

    if (providedBuf.length !== expectedBuf.length) {
        return { ok: false, reason: 'invalid-signature' };
    }
    if (!crypto.timingSafeEqual(expectedBuf, providedBuf)) {
        return { ok: false, reason: 'invalid-signature' };
    }

    return { ok: true };
}

module.exports = {
    QrisGateError,
    REPLAY_WINDOW_SECONDS,
    createTransaction,
    getTransaction,
    isPaidStatus,
    verifyWebhookSignature,
};
