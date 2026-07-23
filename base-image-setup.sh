#!/bin/bash
# Sensor Edge ベースイメージ構築スクリプト
#
# 対象: Raspberry Pi Imagerで「Ubuntu Server 24.04 LTS (64-bit)」を書き込んだ直後の、
#       まっさらな1台（基準機）。詳細settingsでatLIBの管理用SSH公開鍵のみを登録し、
#       Wi-Fiは設定しない（1-1と同じ）。
#
# 目的: 全台共通のパッケージ・設定をこのスクリプトで1回だけ投入し、完了後にSDカードを
#       Win32DiskImagerで.img化してベースイメージとする（運用手順書_ベースイメージ作成.md参照）。
#       台ごとに異なる値（ホスト名・chiselポート・認証情報等）は一切含めない。
#       それらの投入は、新しいSDカードに複製した後、kitting-script.shで行う。
#
# 前提: 鍵認証でログインできる状態であること（パスワードでログインできないことを事前に確認）。
set -e

echo "=== 1. パッケージインストール ==="
sudo apt-get update
sudo apt-get install -y tinyproxy overlayroot rfkill curl gnupg

# Zabbix公式リポジトリ登録（7.0 / Ubuntu 24.04 noble arm64）
# バージョン番号入りのrelease .debファイル名は変動するため、公式鍵＋リポジトリ行を直接登録する方式にする
# （実機atlib-proxy-01の/etc/apt/sources.list.d/zabbix.listで確認済みのリポジトリ行と同一）
curl -fsSL https://repo.zabbix.com/zabbix-official-repo.key | sudo gpg --dearmor -o /usr/share/keyrings/zabbix-official-repo.gpg
sudo tee /etc/apt/sources.list.d/zabbix.list > /dev/null << 'EOF'
deb [arch=all signed-by=/usr/share/keyrings/zabbix-official-repo.gpg] https://repo.zabbix.com/zabbix-tools/debian-ubuntu noble main
deb [signed-by=/usr/share/keyrings/zabbix-official-repo.gpg] https://repo.zabbix.com/zabbix/7.0/ubuntu-arm64 noble main
EOF
sudo apt-get update
sudo apt-get install -y zabbix-proxy-sqlite3

# chisel（GitHub公式リリースバイナリ、バージョン固定。稼働中のatlib-proxy-01と同じv1.10.0）
CHISEL_VERSION="1.10.0"
curl -fsSL -o /tmp/chisel.gz \
  "https://github.com/jpillora/chisel/releases/download/v${CHISEL_VERSION}/chisel_${CHISEL_VERSION}_linux_arm64.gz"
gunzip -f /tmp/chisel.gz
sudo mv /tmp/chisel /usr/local/bin/chisel
sudo chmod +x /usr/local/bin/chisel
chisel --version

echo "=== 2. chisel-client.service（EnvironmentFileの値を正しく参照する形で新規作成） ==="
# 過去のパイロット機では --auth がExecStartに直書きされ、/etc/default/chisel-clientの値が
# 無視される不具合があった（2026-07-13発覚）。原因の再発を避けるため、複数語をまとめた1つの
# 変数（旧CHISEL_ARGS）をシェル経由で展開する方式は採らず、CUSTOMER_PORTと同様に
# 「スペースを含まない単一トークンの変数」だけをsystemdのネイティブ${VAR}置換で直接参照する
# （シェルラッパーを挟まない分、置換の挙動が単純で確実）。
sudo tee /etc/systemd/system/chisel-client.service > /dev/null << 'UNIT'
[Unit]
Description=Chisel Reverse Tunnel Client for InfraVision
After=network.target tinyproxy.service
Wants=tinyproxy.service

[Service]
Type=simple
EnvironmentFile=/etc/default/chisel-client
ExecStart=/usr/local/bin/chisel client --auth ${CHISEL_AUTH} http://zabbix.atlib.jp:8080 R:${CUSTOMER_PORT}:127.0.0.1:8888
Restart=always
RestartSec=10
User=root

[Install]
WantedBy=multi-user.target
UNIT

# プレースホルダーの環境ファイル（kitting-script.shが実値に置き換える。値は__REPLACE_ME__で統一し、
# 置き換え忘れをkitting-script.sh末尾の検証ステップで確実に検知できるようにする）
# CHISEL_AUTHは "username:password" の1トークン（スペースを含まない）にすること。
sudo tee /etc/default/chisel-client > /dev/null << 'ENVFILE'
CUSTOMER_PORT=__REPLACE_ME__
CHISEL_AUTH=__REPLACE_ME__:__REPLACE_ME__
ENVFILE
sudo chmod 600 /etc/default/chisel-client

echo "=== 3. tinyproxy.conf（宛先ポート制限・BasicAuthプレースホルダーを設定） ==="
sudo sed -i -e '/^Allow /d' -e '/^ConnectPort /d' -e '/^BasicAuth /d' /etc/tinyproxy/tinyproxy.conf
sudo tee -a /etc/tinyproxy/tinyproxy.conf > /dev/null << 'TPCONF'
Allow 127.0.0.1
ConnectPort 443
ConnectPort 22
BasicAuth __REPLACE_ME__ __REPLACE_ME__
TPCONF

# logrotateのreloadシグナルでtinyproxyのワーカーが枯渇する既知障害の恒久対策（2026-07-02対応済みの内容を移植）
sudo sed -i 's/^\s*reload\b/restart/' /etc/logrotate.d/tinyproxy 2>/dev/null || true

echo "=== 3.5. Zabbix Proxy固定設定（全台共通の値のみ。台固有の値はkitting-script.shで投入） ==="
# 【2026-07-14の実機検証で判明した不備】パッケージ既定のzabbix_proxy.confには以下の問題があり、
# どれもkitting-script.shのsedでは補えない（コメント行やデフォルト値を書き換えず素通りするため）:
#  - DBNameが相対パスのままで、/var/lib/zabbixディレクトリも存在せず、SQLite DB作成に失敗する
#  - TLSConnect/TLSAccept/TLSPSKFileがコメントアウトされたままで、PSK暗号化が有効にならない
#  - Server=127.0.0.1のまま（実際のZabbix Serverのアドレスに向いていない）
# これらは顧客ごとに変わらない値のため、ここでベースイメージに焼き込む。
sudo mkdir -p /var/lib/zabbix
sudo chown zabbix:zabbix /var/lib/zabbix
sudo sed -i 's#^DBName=.*#DBName=/var/lib/zabbix/zabbix_proxy.db#' /etc/zabbix/zabbix_proxy.conf
sudo sed -i 's/^Server=.*/Server=zabbix.atlib.jp/' /etc/zabbix/zabbix_proxy.conf
sudo sed -i 's/^# TLSConnect=unencrypted/TLSConnect=psk/' /etc/zabbix/zabbix_proxy.conf
sudo sed -i 's/^# TLSAccept=unencrypted/TLSAccept=psk/' /etc/zabbix/zabbix_proxy.conf
sudo sed -i 's|^# TLSPSKFile=|TLSPSKFile=/etc/zabbix/zabbix_proxy.psk|' /etc/zabbix/zabbix_proxy.conf
# Hostname・TLSPSKIdentityは台ごとに異なる値のため、プレースホルダーとして明示的に設定する
# （Hostnameはパッケージ既定で非コメットのため素通りしやすく、置き換え忘れをkitting-script.shの
# 検証ステップで確実に検知できるよう、ここで__REPLACE_ME__にしておく）
sudo sed -i 's/^Hostname=.*/Hostname=__REPLACE_ME__/' /etc/zabbix/zabbix_proxy.conf
sudo sed -i 's/^# TLSPSKIdentity=.*/TLSPSKIdentity=__REPLACE_ME__/' /etc/zabbix/zabbix_proxy.conf

echo "=== 4. SSHハードニング（鍵認証のみ許可、ssh.socketとの重複を解消） ==="
# 【2026-07-14の実機検証で判明】Ubuntu 24.04のopenssh-serverはssh.service（直接listen）と
# ssh.socket（ソケットアクティベーション）の両方が既定でenabledになっており、両立できず
# ポート22を取り合って片方が"Address already in use"で失敗する（結果としてdpkgの設定処理も
# 失敗する）。ssh.socketを無効化し、ssh.serviceのみで動かす。
sudo systemctl disable --now ssh.socket 2>/dev/null || true
sudo systemctl reset-failed ssh.socket 2>/dev/null || true
sudo tee /etc/ssh/sshd_config.d/99-hardening.conf > /dev/null << 'SSHCONF'
PasswordAuthentication no
PermitRootLogin no
SSHCONF
sudo systemctl restart ssh

echo "=== 5. 物理ハードニング（シリアル/Wi-Fi/Bluetooth/HDMI/USB無効化） ==="
sudo sed -i "s/^enable_uart=1/enable_uart=0/" /boot/firmware/config.txt
sudo systemctl mask serial-getty@ttyAMA0.service serial-getty@ttyS0.service >/dev/null 2>&1 || true
sudo tee -a /boot/firmware/config.txt > /dev/null << 'BOOTCFG'
dtoverlay=disable-wifi
dtoverlay=disable-bt
BOOTCFG
sudo systemctl disable wpa_supplicant.service >/dev/null 2>&1 || true
sudo sed -i "/^dtoverlay=vc4-kms-v3d/d;/^dtoverlay=dwc2/d" /boot/firmware/config.txt

echo "=== 6. overlayrootパッケージのみインストール（有効化はしない） ==="
# 【重要】overlayrootの有効化(overlayroot.confへのtmpfs設定書き込み)は、ここでは行わない。
# 2026-07-14の実機検証で判明: overlayrootは/etc配下を含むルート全体をtmpfsの上に被せるため、
# ここで有効化すると、次回起動以降にkitting-script.shが書き込む台ごとの設定
# （chisel認証情報・tinyproxy BasicAuth・Zabbix PSK・SSHホスト鍵等）が、再起動のたびに
# 消えてしまう（tmpfsは再起動でクリアされるため）。overlayrootの有効化は、台ごとの設定が
# すべて完了した後、kitting-script.shの最後のステップとして行う（元のconfig.txtのB8が
# 最終rebootの直前に置かれていたのと同じ順序に合わせている）。

echo "=== 7. ネットワーク設定（DHCP固定、全台共通のため一括投入） ==="
sudo tee /etc/netplan/01-netcfg.yaml > /dev/null << 'NETCFG'
network:
  version: 2
  renderer: networkd
  ethernets:
    eth0:
      dhcp4: true
      dhcp4-overrides:
        use-dns: false
      dhcp6-overrides:
        use-dns: false
      nameservers:
        addresses: [8.8.8.8, 1.1.1.1]
NETCFG
sudo chmod 600 /etc/netplan/01-netcfg.yaml

echo "=== 7.5. systemd-resolvedのDNSスタブリスナーを無効化（_gateway合成レコード対策） ==="
# 【2026-07-23発覚】上記7のnameservers指定により、systemd-resolvedがスタブリスナー
# （127.0.0.53、/etc/resolv.confが指す先）を経由するようになる。このスタブは、Zabbixが
# 監視対象機器のホスト名を調べるために行う逆引きDNSクエリに対し、対象IPがこの機体自身の
# デフォルトゲートウェイ（＝顧客のルーター）と一致する場合、実際のDNS名の代わりに
# "_gateway" という合成レコードを返す（systemd標準機能）。Zabbixサーバーはこれを
# 無効なホスト名として拒否し、そのIPのディスカバリ結果ごと（SNMP等で正常応答していても）
# 破棄してしまうため、顧客のルーターだけが自動検出されなくなる不具合が発生していた
# （実機tcpdump・Zabbixサーバーログの process_discovery_data_contents() エラーで確認済み）。
# DNSStubListener=noにより、/etc/resolv.confが上記nameservers（8.8.8.8/1.1.1.1）を
# 直接指すようになり、プライベートIPの逆引きは単に「見つからない」という通常の結果になる
# （Zabbixは他の機器と同様、IPアドレスへのフォールバック名を使う）。
sudo sed -i 's/^#DNSStubListener=yes/DNSStubListener=no/' /etc/systemd/resolved.conf
grep -q '^DNSStubListener=no' /etc/systemd/resolved.conf || { echo "[エラー] DNSStubListenerの無効化に失敗しました"; exit 1; }

echo "=== 8. SSHホスト鍵・machine-idの一意性はkitting-script.sh側で保証する ==="
# 【重要】以前はここでsystemdのConditionFirstBoot=yesを使った「初回起動時にSSH鍵を自動再生成する
# oneshotサービス」を仕込んでいたが、2026-07-14の実機検証でConditionFirstBoot=yesが期待通りに
# 発火しないケースが確認された（overlayroot環境下での挙動が不安定）。より確実な方式として、
# SSHホスト鍵・machine-idの再生成は、kitting-script.shで台ごとに明示的なコマンドとして
# 実行する方式に変更した（EEPROM設定と同様、「台ごとに必ず1回実行する手動ステップ」として扱う）。
# このためベースイメージ側では何もしない。

echo "=== 9. サービスをenableのみ行う（start/restartはkitting-script.sh側で実値投入後に行う） ==="
sudo systemctl daemon-reload
sudo systemctl enable chisel-client tinyproxy zabbix-proxy
sudo systemctl stop chisel-client zabbix-proxy >/dev/null 2>&1 || true
# tinyproxyはBasicAuthがプレースホルダーのままでも害はないため動かしたままでよいが、
# 念のため他の2つと合わせて明示的な状態にしておく

echo ""
echo "=== ベースイメージ用セットアップ完了 ==="
echo "以降は手動で実施すること（このスクリプトはここで終了）:"
echo "1. sudo shutdown -h now"
echo "2. SDカードを取り出し、Win32DiskImagerで.img化する（運用手順書_ベースイメージ作成.md 参照）"
echo ""
echo "※ machine-id/SSHホスト鍵のクリア、overlayrootの有効化はこのスクリプトでは行わない。"
echo "   台ごとにkitting-script.shの中で実施する（2026-07-14の実機検証で、overlayroot有効化前に"
echo "   完了させる必要があると判明したため）。"
