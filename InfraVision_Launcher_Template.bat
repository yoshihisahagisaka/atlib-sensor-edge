@echo off
chcp 65001 > nul
title InfraVision Remote Web Workspace Launcher

:: =================================================================
:: 📥 1. 【運用者が書き換える可変項目】
:: ※ 台帳(customer_ledger.csv)の割当・add_customer.shの払い出しに基づき、ここだけを書き換えます。
:: =================================================================
SET CUSTOMER_ID=atLIB
SET CHISEL_PORT=20001
SET TINYPROXY_USER=infravision-eng
SET TINYPROXY_PASS=
SET TARGET_URL=https://192.168.0.1

:: =================================================================
:: ⚠️ 事前準備（2026-07-13より必須）
:: 20001-30000番ポートはCloud IAP経由でのみアクセス可能になったため、このbatを実行する前に
:: 別ウィンドウ（PowerShell）で以下を実行し、開いたままにしておくこと:
::   gcloud compute start-iap-tunnel zabbix-server %CHISEL_PORT% --local-host-port=localhost:%CHISEL_PORT% --zone=asia-northeast1-a --project=msp-zabbix
:: =================================================================

:: =================================================================
:: ⚙️ 2. 【自動実行処理】（ここは一切触らずにそのまま実行）
:: =================================================================
echo =======================================================
echo   atLIB InfraVision : リモートアクセスブラウザを起動します
echo   (※システムプロキシや通常業務のChromeには一切影響しません)
echo =======================================================
echo.
echo [接続先情報]
echo ・IAPトンネル経由 : localhost:%CHISEL_PORT%（別ウィンドウでstart-iap-tunnelが起動中であること）
echo ・ターゲットURL    : %TARGET_URL%
echo.
echo [tinyproxy認証情報（Chromeでプロキシ認証を求められたら入力）]
echo ・ユーザー名: %TINYPROXY_USER%
echo ・パスワード: 上のSET TINYPROXY_PASSに設定した値（画面には表示しません）
echo.
echo -------------------------------------------------------
echo 隔離Chromeを起動中... このウィンドウは自動的に閉じます。
echo -------------------------------------------------------

:: 🎯 完全に隔離された検証専用ブラウザをプロキシ経由でバックグラウンド起動
:: 接続先はIAPトンネルのローカル待受(localhost)。Sensor Edge側のtinyproxy(8888)がBasicAuth認証の上で
:: HTTP CONNECTを%TARGET_URL%へ中継します（ConnectPortは443/22のみに制限済み）。
:: ChromeはURL埋め込みのプロキシ認証情報を無視するため、初回接続時にユーザー名/パスワードの入力を
:: 求めるダイアログが出ます。上記の認証情報を入力してください。
start chrome --proxy-server="http://localhost:%CHISEL_PORT%" --user-data-dir="%LOCALAPPDATA%\Google\Chrome\User Data\InfraVision_%CUSTOMER_ID%" "%TARGET_URL%"

:: バッチファイル自体の黒い画面はスマートに自動消滅させます
exit

:: =================================================================
:: 参考: 同じ経路でSSH接続する場合（PuTTY）
:: 事前にIAPトンネルを起動しておくこと（上記参照）
:: Session      : Host=対象機器IP, Port=22
:: Connection>Proxy: Proxy type=HTTP, hostname=localhost, Port=%CHISEL_PORT%,
::                   Username=%TINYPROXY_USER%, Password=<tinyproxy password>
:: =================================================================
