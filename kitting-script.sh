#!/bin/bash
# Sensor Edge 初回起動キッティングスクリプト（ベースイメージ複製後、台ごとに実行）
#
# 前提:
#  1. ベースイメージ（base-image-setup.sh適用済みの.img）をWin32DiskImagerで新しいSDカードに
#     書き込み、対象のラズパイで起動済みであること
#  2. zabbix.atlib.jp上で sudo /etc/chisel/add_customer.sh <顧客ID> を実行し、
#     port / chisel username / chisel password / tinyproxy username / tinyproxy password の
#     払い出しを受けていること（運用手順書_顧客追加フロー.md 手順2）
#  3. 鍵認証でこのラズパイにログインできること（ベースイメージの時点でパスワード認証は無効）
#
# このスクリプト自体は台ごとに毎回実行するが、内容はconfig.txt(旧版)のC〜Iに相当する部分のみ。
# SSHホスト鍵の再生成・SSHパスワード認証無効化・物理無効化・overlayroot化はベースイメージ側で
# 完了済みのため、このスクリプトには含まれない。
set -e

# =================================================================
# 📥 【運用者が書き換える可変項目】 - add_customer.shの出力をそのまま転記する
# =================================================================
export NEW_HOSTNAME="atlib-proxy-01"
export NEW_PSK_ID="PSK-CUSTOMER-01"
export CHISEL_PORT="20001"
export CHISEL_USER="__REPLACE_ME__"
export CHISEL_PASS="__REPLACE_ME__"
export TINYPROXY_USER="__REPLACE_ME__"
export TINYPROXY_PASS="__REPLACE_ME__"

# =================================================================
# ⚙️ 以下は自動実行（書き換え不要）
# =================================================================

if echo "$CHISEL_USER$CHISEL_PASS$TINYPROXY_USER$TINYPROXY_PASS" | grep -q "__REPLACE_ME__"; then
  echo "ERROR: 上の可変項目が __REPLACE_ME__ のままです。add_customer.shの出力で書き換えてから再実行してください。"
  exit 1
fi

echo "=== A) Chiselクライアント設定 ==="
sudo tee /etc/default/chisel-client > /dev/null << EOF
CUSTOMER_PORT=${CHISEL_PORT}
CHISEL_AUTH=${CHISEL_USER}:${CHISEL_PASS}
EOF
sudo chmod 600 /etc/default/chisel-client

echo "=== B) tinyproxy BasicAuth設定 ==="
sudo sed -i "/^BasicAuth /d" /etc/tinyproxy/tinyproxy.conf
echo "BasicAuth ${TINYPROXY_USER} ${TINYPROXY_PASS}" | sudo tee -a /etc/tinyproxy/tinyproxy.conf > /dev/null

echo "=== C) Zabbix Proxy設定 ==="
sudo sed -i "s/Hostname=.*/Hostname=${NEW_HOSTNAME}/g" /etc/zabbix/zabbix_proxy.conf
sudo sed -i "s/TLSPSKIdentity=.*/TLSPSKIdentity=${NEW_PSK_ID}/g" /etc/zabbix/zabbix_proxy.conf
sudo sh -c "openssl rand -hex 32 > /etc/zabbix/zabbix_proxy.psk"
sudo chown zabbix:zabbix /etc/zabbix/zabbix_proxy.psk
sudo chmod 600 /etc/zabbix/zabbix_proxy.psk

echo "=== D) 台ごとの設定に残プレースホルダーが無いか最終検証 ==="
if sudo grep -rl "__REPLACE_ME__" /etc/default/chisel-client /etc/tinyproxy/tinyproxy.conf /etc/zabbix/zabbix_proxy.conf 2>/dev/null; then
  echo "ERROR: 上記ファイルに __REPLACE_ME__ が残っています。投入を中止しました。原因を確認してください。"
  exit 1
fi

echo "=== E) サービス起動 ==="
sudo systemctl restart tinyproxy
sudo systemctl restart chisel-client
sudo systemctl restart zabbix-proxy

echo ""
echo "=== 【設定完了】以下の情報を中央のZabbix Serverへ登録してください ==="
echo "■ Hostname: ${NEW_HOSTNAME}"
echo "■ PSK Identity: ${NEW_PSK_ID}"
echo "■ Assigned Chisel Port: ${CHISEL_PORT}"
echo -n "■ PSK Key: " && sudo cat /etc/zabbix/zabbix_proxy.psk
echo "■ tinyproxy BasicAuth username: ${TINYPROXY_USER}（.batの起動テンプレートに設定する。パスワードは払い出し時のメモを参照）"
echo "=================================================================="

echo "=== F) Chiselトンネル接続確認（Connected と出れば正常） ==="
sleep 2
sudo journalctl -u chisel-client -n 5 --no-pager

echo ""
echo "次の手順（このスクリプトの範囲外）:"
echo "1. rpi-eeprom-config --edit でBOOT_ORDERを内蔵ストレージのみに変更（対話・台ごとに必須。"
echo "   EEPROM設定はSDカード複製に含まれないため毎回必要）"
echo "2. ip -brief link で eth0がUP・DHCP取得済み、wlan0が存在しないことを確認してreboot"
echo "3. reboot後、鍵認証でSSHログインできること・chisel-client/zabbix-proxyが正常稼働していることを確認"
echo "4. 運用手順書_顧客追加フロー.md 手順5〜8（Zabbix登録・起動batファイル作成・封印/資産記録・発送）へ"
