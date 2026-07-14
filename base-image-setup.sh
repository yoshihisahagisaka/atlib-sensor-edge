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

echo "=== 4. SSHハードニング（鍵認証のみ許可） ==="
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

echo "=== 6. overlayroot（読み取り専用ルートファイルシステム） ==="
sudo sed -i "s/^#*overlayroot=.*/overlayroot=tmpfs/" /etc/overlayroot.conf 2>/dev/null || \
  sudo sh -c "echo 'overlayroot=\"tmpfs\"' >> /etc/overlayroot.conf"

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

echo "=== 8. 初回起動時のSSHホスト鍵再生成サービス（イメージ複製後の1台ごとの一意性を保証） ==="
sudo tee /etc/systemd/system/regenerate-ssh-host-keys.service > /dev/null << 'UNIT'
[Unit]
Description=Regenerate SSH host keys on first boot after image cloning
Before=ssh.service
ConditionFirstBoot=yes

[Service]
Type=oneshot
ExecStart=/bin/sh -c "rm -f /etc/ssh/ssh_host_*_key* && ssh-keygen -A"
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
UNIT
sudo systemctl enable regenerate-ssh-host-keys.service
# ConditionFirstBoot=yes は /etc/machine-id が空/未設定の状態で起動した場合にのみ真になる
# （systemd標準の「複製後の初回起動」検知の仕組み）。machine-idを空にする手順は本スクリプトの
# 最後（imaging前のクリーンアップ）で行う。ここではユニットの設置・enableのみ行う。

echo "=== 9. サービスをenableのみ行う（start/restartはkitting-script.sh側で実値投入後に行う） ==="
sudo systemctl daemon-reload
sudo systemctl enable chisel-client tinyproxy zabbix-proxy
sudo systemctl stop chisel-client zabbix-proxy >/dev/null 2>&1 || true
# tinyproxyはBasicAuthがプレースホルダーのままでも害はないため動かしたままでよいが、
# 念のため他の2つと合わせて明示的な状態にしておく

echo ""
echo "=== ベースイメージ用セットアップ完了 ==="
echo "以降は手動で実施すること（このスクリプトはここで終了）:"
echo "1. rpi-eeprom-config --edit でBOOT_ORDERを内蔵ストレージのみに変更したい場合は、"
echo "   ここで実施してよい（EEPROM設定はSDカードの複製に含まれないため、本来は台ごとに必要。"
echo "   詳細は運用手順書_ベースイメージ作成.md 参照）"
echo "2. sudo truncate -s 0 /etc/machine-id"
echo "3. sudo rm -f /etc/ssh/ssh_host_*_key*"
echo "4. sudo shutdown -h now"
echo "5. SDカードを取り出し、Win32DiskImagerで.img化する（運用手順書_ベースイメージ作成.md 参照）"
