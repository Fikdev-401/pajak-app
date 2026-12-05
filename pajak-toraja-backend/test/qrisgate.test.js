const test = require('node:test');
const assert = require('node:assert/strict');
const crypto = require('crypto');

const { verifyWebhookSignature, REPLAY_WINDOW_SECONDS } = require('../lib/qrisgate');

const SECRET = 'whsec_test_rahasia';
const NOW = 1_700_000_000;

function sign(timestamp, body, secret = SECRET) {
    return crypto
        .createHmac('sha256', secret)
        .update(`${timestamp}.${body}`)
        .digest('hex');
}

const body = Buffer.from(JSON.stringify({ event: 'payment.paid', external_order_id: 'INV-1' }));

test('menerima signature yang valid', () => {
    const timestamp = String(NOW);
    const result = verifyWebhookSignature({
        rawBody: body,
        timestamp,
        signature: sign(timestamp, body.toString('utf8')),
        secret: SECRET,
        nowSeconds: NOW,
    });
    assert.deepEqual(result, { ok: true });
});

test('menerima prefix sha256=', () => {
    const timestamp = String(NOW);
    const result = verifyWebhookSignature({
        rawBody: body,
        timestamp,
        signature: `sha256=${sign(timestamp, body.toString('utf8'))}`,
        secret: SECRET,
        nowSeconds: NOW,
    });
    assert.equal(result.ok, true);
});

test('menolak body yang diubah', () => {
    const timestamp = String(NOW);
    const signature = sign(timestamp, body.toString('utf8'));
    const tampered = Buffer.from(body.toString('utf8').replace('INV-1', 'INV-2'));
    const result = verifyWebhookSignature({
        rawBody: tampered,
        timestamp,
        signature,
        secret: SECRET,
        nowSeconds: NOW,
    });
    assert.equal(result.ok, false);
    assert.equal(result.reason, 'invalid-signature');
});

test('menolak secret yang salah', () => {
    const timestamp = String(NOW);
    const result = verifyWebhookSignature({
        rawBody: body,
        timestamp,
        signature: sign(timestamp, body.toString('utf8'), 'secret-lain'),
        secret: SECRET,
        nowSeconds: NOW,
    });
    assert.equal(result.ok, false);
    assert.equal(result.reason, 'invalid-signature');
});

test('menolak timestamp kedaluwarsa (anti-replay)', () => {
    const timestamp = String(NOW);
    const result = verifyWebhookSignature({
        rawBody: body,
        timestamp,
        signature: sign(timestamp, body.toString('utf8')),
        secret: SECRET,
        nowSeconds: NOW + REPLAY_WINDOW_SECONDS + 1,
    });
    assert.equal(result.ok, false);
    assert.equal(result.reason, 'stale-timestamp');
});

test('menolak header yang hilang', () => {
    assert.equal(verifyWebhookSignature({ rawBody: body, secret: SECRET, nowSeconds: NOW }).reason, 'missing-headers');
});

test('menolak bila secret belum diset', () => {
    const result = verifyWebhookSignature({
        rawBody: body,
        timestamp: String(NOW),
        signature: 'abc',
        secret: '',
        nowSeconds: NOW,
    });
    assert.equal(result.reason, 'secret-missing');
});
