@echo off
title InfraVision Remote Web Workspace Launcher

REM ここから5行だけ書き換える
SET CUSTOMER_ID=atLIB
SET CHISEL_PORT=20001
SET TINYPROXY_USER=infravision-eng
SET TINYPROXY_PASS=
SET TARGET_URL=https://192.168.0.1

REM 実行前に別ウィンドウでIAPトンネルを起動しておくこと
REM gcloud compute start-iap-tunnel zabbix-server %CHISEL_PORT% --local-host-port=localhost:%CHISEL_PORT% --zone=asia-northeast1-a --project=msp-zabbix

echo =======================================================
echo   atLIB InfraVision : リモートアクセスブラウザを起動します
echo   システムプロキシや通常業務のChromeには一切影響しません
echo =======================================================
echo.
echo [接続先情報]
echo IAPトンネル経由 : localhost:%CHISEL_PORT%
echo ターゲットURL    : %TARGET_URL%
echo.
echo [tinyproxy認証情報]
echo ユーザー名: %TINYPROXY_USER%
echo パスワード: 上のSET TINYPROXY_PASSに設定した値
echo.
echo 隔離Chromeを起動中...

start chrome --proxy-server="http://localhost:%CHISEL_PORT%" --user-data-dir="%LOCALAPPDATA%\Google\Chrome\User Data\InfraVision_%CUSTOMER_ID%" "%TARGET_URL%"

exit

REM 参考 同じ経路でSSH接続する場合PuTTY
REM 事前にIAPトンネルを起動しておくこと
REM Session Host=対象機器IP Port=22
REM Connection - Proxy Proxy type=HTTP hostname=localhost Port=%CHISEL_PORT% Username=%TINYPROXY_USER% Password=tinyproxyパスワード
