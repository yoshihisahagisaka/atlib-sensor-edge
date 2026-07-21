@echo off
title InfraVision Remote Web Workspace Launcher

REM ここから3行だけ書き換える
REM 2026-07-21?: 手打ちせず「顧客追加ワークシート」タブの
REM 「【手順6】InfraVision_Launcher_Template.bat貼り付け用ブロック」列(AB列)を貼り付け推奨
SET CUSTOMER_ID=atLIB
SET CHISEL_PORT=20001
SET TARGET_URL=https://192.168.0.1

echo =======================================================
echo   atLIB InfraVision : リモートアクセスブラウザを起動します
echo   システムプロキシや通常業務のChromeには一切影響しません
echo =======================================================
echo.
echo IAPトンネルを別ウィンドウで起動しています...

start "InfraVision IAP Tunnel" gcloud compute start-iap-tunnel zabbix-server %CHISEL_PORT% --local-host-port=localhost:%CHISEL_PORT% --zone=asia-northeast1-a --project=msp-zabbix

echo トンネルの確立を待っています...
timeout /t 6 /nobreak > nul

echo.
echo [接続先情報]
echo IAPトンネル経由 : localhost:%CHISEL_PORT%
echo ターゲットURL    : %TARGET_URL%
echo.
echo tinyproxy認証を求められたら、1Passwordの「pj-infra vision」保管庫（顧客IDで検索）の値を入力してください
echo.
echo 隔離Chromeを起動中...

start chrome --proxy-server="http://localhost:%CHISEL_PORT%" --user-data-dir="%LOCALAPPDATA%\Google\Chrome\User Data\InfraVision_%CUSTOMER_ID%" "%TARGET_URL%"

echo.
echo つながらない場合は、数秒待ってからブラウザを再読み込みしてください
echo （IAPトンネルの確立に時間がかかっていることがあります）。
echo 「InfraVision IAP Tunnel」という別ウィンドウが開いています。
echo 作業が終わったらそのウィンドウを閉じてください。

exit

REM 参考 同じ経路でSSH接続する場合PuTTY
REM 事前にIAPトンネルを起動しておくこと
REM Session Host=対象機器IP Port=22
REM Connection - Proxy Proxy type=HTTP hostname=localhost Port=%CHISEL_PORT% Username/Password=1Passwordのpj-infra vision保管庫を参照
