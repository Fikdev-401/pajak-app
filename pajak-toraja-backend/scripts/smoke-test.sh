#!/usr/bin/env bash
# Uji semua endpoint API dengan curl.
# Pemakaian: ./scripts/smoke-test.sh [BASE_URL]
# Default: http://127.0.0.1:3001/api
set -uo pipefail

BASE="${1:-http://127.0.0.1:3001/api}"
ROOT="${BASE%/api}"
BODY="$(mktemp)"
PASS=0
FAIL=0

json_get() {
  node -e '
    let raw = "";
    process.stdin.on("data", (c) => (raw += c)).on("end", () => {
      try {
        const keys = process.argv[1].split(".");
        let value = JSON.parse(raw);
        for (const key of keys) value = value == null ? undefined : value[key];
        process.stdout.write(value == null ? "" : String(value));
      } catch (_) {
        process.stdout.write("");
      }
    });
  ' "$1"
}

check() {
  local name="$1" expected="$2" actual="$3"
  if [[ "$actual" == "$expected" ]]; then
    echo "PASS [$actual] $name"
    PASS=$((PASS + 1))
  else
    echo "FAIL [$actual, harap $expected] $name"
    echo "     body: $(tr -d '\n' <"$BODY" | cut -c1-300)"
    FAIL=$((FAIL + 1))
  fi
}

call() { # method path token json-body
  local method="$1" path="$2" token="${3:-}" data="${4:-}"
  local args=(-s -o "$BODY" -w '%{http_code}' -X "$method" "$BASE$path")
  [[ -n "$token" ]] && args+=(-H "Authorization: Bearer $token")
  [[ -n "$data" ]] && args+=(-H 'Content-Type: application/json' -d "$data")
  curl "${args[@]}"
}

echo "== Base URL: $BASE =="
TS="$(date +%s)"
EMAIL="smoke+$TS@pajaktoraja.local"
EMAIL2="smoke+$TS-updated@pajaktoraja.local"

# --- AUTH ---
CODE=$(call POST /auth/login "" '{"email":"admin@pajaktoraja.local","password":"password123"}')
check "POST /auth/login (admin seed)" 200 "$CODE"
ADMIN_TOKEN=$(json_get token <"$BODY")

CODE=$(call POST /auth/login "" '{"email":"user@pajaktoraja.local","password":"password123"}')
check "POST /auth/login (user seed)" 200 "$CODE"

CODE=$(call POST /auth/login "" '{"email":"admin@pajaktoraja.local","password":"salah"}')
check "POST /auth/login password salah" 401 "$CODE"

CODE=$(call POST /auth/register "" "{\"name\":\"Smoke Test\",\"email\":\"$EMAIL\",\"password\":\"password123\"}")
check "POST /auth/register" 201 "$CODE"
TOKEN=$(json_get token <"$BODY")
USER_ID=$(json_get data.id <"$BODY")

CODE=$(call POST /auth/register "" "{\"name\":\"Dup\",\"email\":\"$EMAIL\",\"password\":\"password123\"}")
check "POST /auth/register email duplikat" 409 "$CODE"

CODE=$(call POST /auth/register "" "{\"name\":\"Pendek\",\"email\":\"short+$TS@pajaktoraja.local\",\"password\":\"123\"}")
check "POST /auth/register password < 6" 400 "$CODE"

CODE=$(call POST /auth/verify-email "" '{"token":"token-palsu"}')
check "POST /auth/verify-email token palsu" 400 "$CODE"

CODE=$(call POST /auth/google "" '{"token":"id-token-palsu"}')
check "POST /auth/google token palsu" 401 "$CODE"

# --- USER PROFILE ---
CODE=$(call GET /users/profile)
check "GET /users/profile tanpa token" 401 "$CODE"

CODE=$(call GET /users/profile "$TOKEN")
check "GET /users/profile" 200 "$CODE"
[[ "$(json_get data.email <"$BODY")" == "$EMAIL" ]] \
  && echo "PASS email profil sesuai" && PASS=$((PASS + 1)) \
  || { echo "FAIL email profil tidak sesuai"; FAIL=$((FAIL + 1)); }

AVATAR_FILE="$(ls public/uploads/*.png 2>/dev/null | head -1)"
CODE=$(curl -s -o "$BODY" -w '%{http_code}' -X PUT "$BASE/users/profile" \
  -H "Authorization: Bearer $TOKEN" \
  -F "name=Smoke Test Updated" \
  -F "phone=081234567890" \
  -F "notificationUpdates=false" \
  -F "notificationOrders=true" \
  -F "avatar=@${AVATAR_FILE}")
check "PUT /users/profile (multipart + avatar)" 200 "$CODE"
AVATAR_URL=$(json_get data.avatarUrl <"$BODY")
[[ "$(json_get data.phone <"$BODY")" == "081234567890" ]] \
  && echo "PASS phone tersimpan" && PASS=$((PASS + 1)) \
  || { echo "FAIL phone tidak tersimpan"; FAIL=$((FAIL + 1)); }
if [[ -n "$AVATAR_URL" ]]; then
  CODE=$(curl -s -o /dev/null -w '%{http_code}' "$AVATAR_URL")
  check "GET file avatar ($AVATAR_URL)" 200 "$CODE"
fi

# --- CHANGE EMAIL ---
CODE=$(call PUT /users/email "$TOKEN" "{\"newEmail\":\"$EMAIL2\",\"currentPassword\":\"salah\"}")
check "PUT /users/email password salah" 401 "$CODE"

CODE=$(call PUT /users/email "$TOKEN" '{"newEmail":"user@pajaktoraja.local","currentPassword":"password123"}')
check "PUT /users/email sudah dipakai" 409 "$CODE"

CODE=$(call PUT /users/email "$TOKEN" "{\"newEmail\":\"bukan-email\",\"currentPassword\":\"password123\"}")
check "PUT /users/email format salah" 400 "$CODE"

CODE=$(call PUT /users/email "$TOKEN" "{\"newEmail\":\"$EMAIL2\",\"currentPassword\":\"password123\"}")
check "PUT /users/email" 200 "$CODE"
[[ "$(json_get data.email <"$BODY")" == "$EMAIL2" ]] \
  && echo "PASS email terbarui" && PASS=$((PASS + 1)) \
  || { echo "FAIL email tidak terbarui"; FAIL=$((FAIL + 1)); }

# --- CHANGE PASSWORD ---
CODE=$(call PUT /users/password "$TOKEN" '{"currentPassword":"salah","newPassword":"newpassword1"}')
check "PUT /users/password password lama salah" 401 "$CODE"

CODE=$(call PUT /users/password "$TOKEN" '{"currentPassword":"password123","newPassword":"123"}')
check "PUT /users/password password baru < 6" 400 "$CODE"

CODE=$(call PUT /users/password "$TOKEN" '{"currentPassword":"password123","newPassword":"newpassword1"}')
check "PUT /users/password" 200 "$CODE"

CODE=$(call POST /auth/login "" "{\"email\":\"$EMAIL2\",\"password\":\"newpassword1\"}")
check "POST /auth/login password baru" 200 "$CODE"
TOKEN=$(json_get token <"$BODY")

CODE=$(call POST /auth/login "" "{\"email\":\"$EMAIL2\",\"password\":\"password123\"}")
check "POST /auth/login password lama ditolak" 401 "$CODE"

# --- FORGOT / RESET PASSWORD ---
CODE=$(call POST /auth/forgot-password "" "{\"email\":\"$EMAIL2\"}")
check "POST /auth/forgot-password" 200 "$CODE"
RESET_TOKEN=$(json_get resetToken <"$BODY")
[[ -n "$RESET_TOKEN" ]] \
  && echo "PASS resetToken tersedia di mode development" && PASS=$((PASS + 1)) \
  || { echo "FAIL resetToken tidak ada (SMTP aktif?)"; FAIL=$((FAIL + 1)); }

CODE=$(call POST /auth/forgot-password "" '{"email":"tidak-ada@pajaktoraja.local"}')
check "POST /auth/forgot-password email tak terdaftar" 200 "$CODE"

CODE=$(call POST /auth/reset-password "" "{\"token\":\"$RESET_TOKEN\",\"newPassword\":\"resetpass1\"}")
check "POST /auth/reset-password" 200 "$CODE"

CODE=$(call POST /auth/login "" "{\"email\":\"$EMAIL2\",\"password\":\"resetpass1\"}")
check "POST /auth/login setelah reset" 200 "$CODE"
TOKEN=$(json_get token <"$BODY")

CODE=$(call POST /auth/reset-password "" "{\"token\":\"$RESET_TOKEN\",\"newPassword\":\"resetpass2\"}")
check "POST /auth/reset-password token terpakai" 400 "$CODE"

CODE=$(call POST /auth/reset-password "" '{"token":"palsu","newPassword":"resetpass2"}')
check "POST /auth/reset-password token palsu" 400 "$CODE"

# --- ADMIN ---
CODE=$(call GET /admin/users "$ADMIN_TOKEN")
check "GET /admin/users (ADMIN)" 200 "$CODE"
COUNT=$(json_get data.length <"$BODY")
[[ -n "$COUNT" && "$COUNT" -ge 3 ]] \
  && echo "PASS daftar admin berisi $COUNT pengguna" && PASS=$((PASS + 1)) \
  || { echo "FAIL daftar admin kosong"; FAIL=$((FAIL + 1)); }

CODE=$(call GET /admin/users "$TOKEN")
check "GET /admin/users (CUSTOMER) ditolak" 403 "$CODE"

CODE=$(call PUT "/admin/users/$USER_ID/role" "$ADMIN_TOKEN" '{"newRole":"MODERATOR"}')
check "PUT /admin/users/:id/role -> MODERATOR" 200 "$CODE"
[[ "$(json_get data.role <"$BODY")" == "MODERATOR" ]] \
  && echo "PASS role berubah" && PASS=$((PASS + 1)) \
  || { echo "FAIL role tidak berubah"; FAIL=$((FAIL + 1)); }

CODE=$(call PUT "/admin/users/$USER_ID/role" "$ADMIN_TOKEN" '{"newRole":"SUPERUSER"}')
check "PUT /admin/users/:id/role tidak valid" 400 "$CODE"

CODE=$(call PUT "/admin/users/$USER_ID/role" "$ADMIN_TOKEN" '{"newRole":"CUSTOMER"}')
check "PUT /admin/users/:id/role kembali CUSTOMER" 200 "$CODE"

CODE=$(call PUT /admin/users/99999999/role "$ADMIN_TOKEN" '{"newRole":"ADMIN"}')
check "PUT /admin/users/:id/role user tidak ada" 404 "$CODE"

# --- LOGOUT ---
CODE=$(call POST /auth/logout "$TOKEN")
check "POST /auth/logout" 200 "$CODE"

echo
echo "== Hasil: $PASS passed, $FAIL failed =="
rm -f "$BODY"
[[ "$FAIL" -eq 0 ]]
