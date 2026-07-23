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
# このスクリプト自体は台ごとに毎回実行する。SSHパスワード認証無効化・シリアル/Wi-Fi/Bluetooth/
# HDMI/USB無効化はベースイメージ側で完了済みだが、SSHホスト鍵・machine-idの再生成と
# overlayrootの有効化は台ごとに本スクリプトの中で行う（2026-07-14の実機検証で判明した設計変更。
# overlayroot有効化後は/etc配下への書き込みが再起動で消えるため、必ず全設定投入の後・
# 最後のステップとして行うこと。base-image-setup.shの時点で有効化してはいけない）。
#
# 2026-07-21〜: 下の7行は手打ちせず、「Sensor Edge 機器管理台帳」スプレッドシートの
# 「顧客追加ワークシート」タブの「【手順3】kitting-script.sh貼り付け用ブロック」列（N列）を
# そのまま貼り付けるのが推奨（転記ミス防止）。詳細は実施手順_顧客追加フロー.md手順3を参照。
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

echo "=== G) SSHホスト鍵・machine-idの再生成（この台固有の値にする） ==="
sudo rm -f /etc/ssh/ssh_host_*_key*
sudo ssh-keygen -A
sudo systemctl restart ssh
sudo rm -f /etc/machine-id
sudo systemd-machine-id-setup
echo "新しいSSHホスト鍵の指紋（他の台と異なることを確認してください）:"
ssh-keygen -l -f /etc/ssh/ssh_host_ed25519_key.pub

echo "=== G.5) systemd-resolvedのDNSスタブリスナー無効化（_gateway合成レコード対策） ==="
# 2026-07-14のbase-image-setup.sh変更（DNSサーバー明示設定）以降に作られたベースイメージから
# 複製した機体はこの対策が未適用のため、ここで台ごとに確実に適用する
# （base-image-setup.sh側にも同じ対策を追加済みだが、既に作成済みの.imgファイルには
# 反映されないため、当面はここでの適用が必須）。詳細はbase-image-setup.shのコメント参照。
sudo sed -i 's/^#DNSStubListener=yes/DNSStubListener=no/' /etc/systemd/resolved.conf
grep -q '^DNSStubListener=no' /etc/systemd/resolved.conf || { echo "[エラー] DNSStubListenerの無効化に失敗しました"; exit 1; }
sudo systemctl restart systemd-resolved
echo "確認: /etc/resolv.conf が127.0.0.53ではなく実際のDNSサーバーを指しているか"
cat /etc/resolv.conf | grep nameserver

echo "=== H) overlayroot有効化（読み取り専用ルートファイルシステム化） ==="
# 【重要】この時点までに投入したすべての設定（chisel/tinyproxy/Zabbix/SSH鍵/machine-id）が
# 確定した後の、必ず最後のステップとして実行すること。この後に/etc配下へ書き込んでも、
# 次回起動時には失われる。
sudo sed -i "s/^#*overlayroot=.*/overlayroot=tmpfs/" /etc/overlayroot.conf 2>/dev/null || \
  sudo sh -c "echo 'overlayroot=\"tmpfs\"' >> /etc/overlayroot.conf"
sudo sync

echo ""
echo "次の手順（このスクリプトの範囲外）:"
echo "1. rpi-eeprom-config --edit でBOOT_ORDERを内蔵ストレージのみに変更（対話・台ごとに必須。"
echo "   EEPROM設定はSDカード複製に含まれないため毎回必要）"
echo "2. ip -brief link で eth0がUP・DHCP取得済み、wlan0が存在しないことを確認してreboot"
echo "3. reboot後、（ホスト鍵が変わったという警告が出るはずなので、新しい鍵として承認した上で）"
echo "   鍵認証でSSHログインできること・chisel-client/zabbix-proxyが正常稼働していることを確認"
echo "4. 運用手順書_顧客追加フロー.md 手順5〜8（Zabbix登録・起動batファイル作成・封印/資産記録・発送）へ"
