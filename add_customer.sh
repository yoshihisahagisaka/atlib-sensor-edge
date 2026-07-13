#!/bin/bash
# 配置場所: zabbix.atlib.jp の /etc/chisel/add_customer.sh （本ファイルはローカル保管用のコピー）
# Usage: add_customer.sh <customer_id>
# 20001-30000の範囲から空きポートを自動採番し、顧客専用PSK（Chisel認証情報）と
# tinyproxy用BasicAuth認証情報を生成、台帳(customer_ledger.csv)とChiselのusers.jsonに追記する。
# tinyproxy用認証情報は台帳に記録するのみで、Sensor Edge側のtinyproxy.confへの設定は
# キッティングスクリプト側で行う（本スクリプトはzabbix-server側の払い出しのみ担当）。
set -e

LEDGER=/etc/chisel/customer_ledger.csv
USERS_JSON=/etc/chisel/users.json
PORT_MIN=20001
PORT_MAX=30000

if [ -z "$1" ]; then
  echo "Usage: $0 <customer_id>"
  exit 1
fi
CUSTOMER_ID="$1"

if grep -q "^${CUSTOMER_ID}," "$LEDGER" 2>/dev/null; then
  echo "ERROR: customer_id '${CUSTOMER_ID}' already exists in ledger"
  exit 1
fi

USED_PORTS=$(awk -F, 'NR>1{print $2}' "$LEDGER")
NEXT_PORT=$PORT_MIN
while echo "$USED_PORTS" | grep -qx "$NEXT_PORT"; do
  NEXT_PORT=$((NEXT_PORT+1))
done
if [ "$NEXT_PORT" -gt "$PORT_MAX" ]; then
  echo "ERROR: port pool exhausted (${PORT_MIN}-${PORT_MAX})"
  exit 1
fi

USERNAME="${CUSTOMER_ID}-user"
PASSWORD=$(openssl rand -base64 24 | tr -dc 'A-Za-z0-9' | head -c 24)
TINYPROXY_USER="${CUSTOMER_ID}-tp"
TINYPROXY_PASS=$(openssl rand -base64 24 | tr -dc 'A-Za-z0-9' | head -c 24)
TODAY=$(date +%Y-%m-%d)

echo "${CUSTOMER_ID},${NEXT_PORT},${USERNAME},${PASSWORD},${TODAY},active,${TINYPROXY_USER},${TINYPROXY_PASS}" | sudo tee -a "$LEDGER" > /dev/null

sudo python3 - "$USERS_JSON" "$USERNAME" "$PASSWORD" "$NEXT_PORT" <<'PYEOF'
import json, sys
path, username, password, port = sys.argv[1:5]
with open(path) as f:
    data = json.load(f)
data[f"{username}:{password}"] = [f"^R:0\\.0\\.0\\.0:{port}$"]
with open(path, "w") as f:
    json.dump(data, f, indent=2)
PYEOF

echo "=== New customer provisioned ==="
echo "customer_id:    $CUSTOMER_ID"
echo "port:           $NEXT_PORT"
echo "chisel username: $USERNAME"
echo "chisel password: $PASSWORD"
echo "tinyproxy username: $TINYPROXY_USER"
echo "tinyproxy password: $TINYPROXY_PASS"
echo
echo "Next steps:"
echo "1. Apply the new credential: sudo systemctl restart chisel-server"
echo "   (existing customers reconnect automatically within ~1s)"
echo "2. キッティングスクリプト実行時、以下をSensor Edge側に投入する:"
echo "   /etc/default/chisel-client: CUSTOMER_PORT=${NEXT_PORT} / CHISEL_ARGS の --auth を ${USERNAME}:${PASSWORD} に"
echo "   /etc/tinyproxy/tinyproxy.conf: BasicAuth ${TINYPROXY_USER} ${TINYPROXY_PASS}"
echo "3. Generate the Windows launcher .bat with CHISEL_PORT=${NEXT_PORT} and the tinyproxy credentials above"
