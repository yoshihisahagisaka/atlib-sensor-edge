@echo off
chcp 65001 > nul
title InfraVision Remote Web Workspace Launcher

:: =================================================================
:: 📥 1. 【運用者が書き換える可変項目】
:: ※ 台帳(customer_ledger.csv)の割当に基づき、ここだけを書き換えます。
:: =================================================================
SET CUSTOMER_ID=atLIB
SET CHISEL_PORT=20001
SET TARGET_URL=https://192.168.0.1

:: =================================================================
:: ⚙️ 2. 【自動実行処理】（ここは一切触らずにそのまま実行）
:: =================================================================
echo =======================================================
echo   atLIB InfraVision : リモートアクセスブラウザを起動します
echo   (※システムプロキシや通常業務のChromeには一切影響しません)
echo =======================================================
echo.
echo [接続先情報]
echo ・中継サーバー     : zabbix.atlib.jp
echo ・ターゲットポート : %CHISEL_PORT%
echo ・ターゲットURL    : %TARGET_URL%
echo.
echo -------------------------------------------------------
echo 隔離Chromeを起動中... このウィンドウは自動的に閉じます。
echo -------------------------------------------------------

:: 🎯 完全に隔離された検証専用ブラウザをプロキシ経由でバックグラウンド起動
:: Sensor Edge側のtinyproxy(8888)がHTTP CONNECTを192.168.0.1へ中継します。
start chrome --proxy-server="http://zabbix.atlib.jp:%CHISEL_PORT%" --user-data-dir="%LOCALAPPDATA%\Google\Chrome\User Data\InfraVision_%CUSTOMER_ID%" "%TARGET_URL%"

:: バッチファイル自体の黒い画面はスマートに自動消滅させます
exit

:: =================================================================
:: 参考: 同じ経路でSSH接続する場合（PuTTY）
:: Session      : Host=対象機器IP, Port=22
:: Connection>Proxy: Proxy type=HTTP, hostname=zabbix.atlib.jp, Port=%CHISEL_PORT%
:: =================================================================
