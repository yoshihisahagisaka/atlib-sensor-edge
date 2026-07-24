/**
 * 「顧客追加ワークシート」タブを、既存の「Sensor Edge 機器管理台帳」スプレッドシートに
 * 新規作成する。1回だけ実行するセットアップ用スクリプト（既にタブがあれば何もしない）。
 *
 * 使い方:
 *   1. 対象スプレッドシートを開く（Sensor Edge 機器管理台帳）
 *   2. 拡張機能 > Apps Script を開く
 *   3. 新しいスクリプトファイルを追加し、このファイルの内容を貼り付ける
 *   4. 関数選択で createOnboardingWorksheet を選び、実行ボタンをクリック
 *   5. 初回は権限の承認画面が出るので許可する
 *
 * 2026-07-22追加: このコードにはカスタムメニュー（onOpen）も含まれる。既存のタブを
 * 作り直さず、既にあるスクリプトをこのファイルの内容で上書き保存した場合は、
 * スプレッドシートを一度リロードするか、Apps ScriptエディタでonOpen関数を手動実行すると
 * 「顧客追加ワークシート」メニューがすぐに表示される。
 */
function createOnboardingWorksheet() {
  const ss = SpreadsheetApp.getActiveSpreadsheet();
  const sheetName = '顧客追加ワークシート';

  if (ss.getSheetByName(sheetName)) {
    SpreadsheetApp.getUi().alert('「' + sheetName + '」は既に存在します。処理を中止しました。');
    return;
  }

  const sheet = ss.insertSheet(sheetName);

  const headers = [
    '顧客ID', '会社名', '連絡先メールアドレス', 'プラン名', 'IPレンジ',
    'NEW_HOSTNAME', 'NEW_PSK_ID',
    '【手順2-2】add_customer.sh実行コマンド',
    'port', 'chisel_username', 'chisel_password', 'tinyproxy_username', 'tinyproxy_password',
    '【手順3】kitting-script.sh貼り付け用ブロック',
    '1Password登録タイトル',
    'Hostname(echo値)', 'Hostname一致チェック',
    'PSK Identity(echo値)', 'PSK Identity一致チェック',
    'PSK Key(64桁)',
    'tinyproxy username(echo値)', 'tinyproxy username一致チェック',
    '【手順9-2】ssコマンド', '【手順9-3】journalctlコマンド',
    'proxyid',
    '【手順2(portal)】npm run onboardコマンド',
    'TARGET_URL',
    '【手順6】InfraVision_Launcher_Template.bat貼り付け用ブロック',
    '【手順10】users.json削除コマンド',
    '【契約終了】ポータル停止SQLコマンド',
  ];

  sheet.getRange(1, 1, 1, headers.length).setValues([headers]);
  sheet.setFrozenRows(1);
  sheet.getRange(1, 1, 1, headers.length).setFontWeight('bold').setBackground('#e8eaed');

  // 列番号は1始まり。ヘッダー配列のインデックス+1と一致する。
  const col = {};
  headers.forEach((h, i) => { col[h] = i + 1; });

  const R = 2; // テンプレート行

  function setFormula(header, formula) {
    sheet.getRange(R, col[header]).setFormula(formula);
  }

  const A = 'A' + R, B = 'B' + R, C = 'C' + R, D = 'D' + R, E = 'E' + R,
        F = 'F' + R, G = 'G' + R, I = 'I' + R, J = 'J' + R, K = 'K' + R,
        L = 'L' + R, M = 'M' + R, P = 'P' + R, Q_ = 'Q' + R, RR = 'R' + R,
        T = 'T' + R, U = 'U' + R, Y = 'Y' + R, AA = 'AA' + R;

  // 会社名・連絡先メールアドレスは顧客マスタから自動補完
  setFormula('会社名',
    '=IFERROR(VLOOKUP($' + A + ',顧客マスタ!$A:$B,2,FALSE),"")');
  setFormula('連絡先メールアドレス',
    '=IFERROR(VLOOKUP($' + A + ',顧客マスタ!$A:$C,3,FALSE),"")');

  // 手順2-2: add_customer.sh 実行コマンド
  setFormula('【手順2-2】add_customer.sh実行コマンド',
    '=IF(OR($' + A + '="",' + F + '="",' + G + '=""),' +
    '"⚠ 顧客ID・NEW_HOSTNAME・NEW_PSK_IDを先に入力してください",' +
    '"sudo /etc/chisel/add_customer.sh "&$' + A + '&" "&' + F + '&" "&' + G + ')');

  // 手順3: kitting-script.sh 貼り付け用ブロック（冒頭7行を丸ごと置き換える）
  setFormula('【手順3】kitting-script.sh貼り付け用ブロック',
    '=IF(COUNTBLANK(' + F + ':' + M + ')>0,"⚠ NEW_HOSTNAME〜tinyproxy_passwordの列に未入力があります",' +
    'TEXTJOIN(CHAR(10),FALSE,' +
    '"export NEW_HOSTNAME="&CHAR(34)&' + F + '&CHAR(34),' +
    '"export NEW_PSK_ID="&CHAR(34)&' + G + '&CHAR(34),' +
    '"export CHISEL_PORT="&CHAR(34)&' + I + '&CHAR(34),' +
    '"export CHISEL_USER="&CHAR(34)&' + J + '&CHAR(34),' +
    '"export CHISEL_PASS="&CHAR(34)&' + K + '&CHAR(34),' +
    '"export TINYPROXY_USER="&CHAR(34)&' + L + '&CHAR(34),' +
    '"export TINYPROXY_PASS="&CHAR(34)&' + M + '&CHAR(34)))');

  // 1Password登録タイトル
  setFormula('1Password登録タイトル', '="InfraVision - "&$' + A);

  // 一致チェック（NEW_HOSTNAME/NEW_PSK_ID/tinyproxy usernameの3箇所手打ちミス対策）
  setFormula('Hostname一致チェック',
    '=IF(' + P + '="","",IF(' + P + '=' + F + ',"OK","⚠ MISMATCH: NEW_HOSTNAME列と不一致"))');
  setFormula('PSK Identity一致チェック',
    '=IF(' + RR + '="","",IF(' + RR + '=' + G + ',"OK","⚠ MISMATCH: NEW_PSK_ID列と不一致"))');
  setFormula('tinyproxy username一致チェック',
    '=IF(' + U + '="","",IF(' + U + '=' + L + ',"OK","⚠ MISMATCH: tinyproxy_username列と不一致"))');

  // 手順9: 疎通確認コマンド
  setFormula('【手順9-2】ssコマンド', '="sudo ss -tlnp | grep :"&' + I);
  setFormula('【手順9-3】journalctlコマンド',
    '="sudo journalctl -u chisel-server --since "&CHAR(34)&"10 min ago"&CHAR(34)&" | grep "&CHAR(34)&"R:"&' + I + '&CHAR(34)');

  // 手順2(portal): npm run onboard コマンド
  setFormula('【手順2(portal)】npm run onboardコマンド',
    '=IF(OR($' + A + '="",' + B + '="",' + C + '="",' + E + '="",' + Y + '=""),' +
    '"⚠ 未入力の項目があります",' +
    'TEXTJOIN(CHAR(10),FALSE,' +
    '"npm run onboard -- \\",' +
    '"  --code "&$' + A + '&" \\",' +
    '"  --name "&CHAR(34)&' + B + '&CHAR(34)&" \\",' +
    '"  --email "&' + C + '&" \\",' +
    '"  --proxy-id "&' + Y + '&" \\",' +
    '"  --ip-range "&' + E + '))');

  // 手順6: InfraVision_Launcher_Template.bat 貼り付け用ブロック
  setFormula('【手順6】InfraVision_Launcher_Template.bat貼り付け用ブロック',
    '=IF(OR($' + A + '="",' + I + '="",' + AA + '=""),' +
    '"⚠ 顧客ID・port・TARGET_URLを入力してください",' +
    'TEXTJOIN(CHAR(10),FALSE,' +
    '"SET CUSTOMER_ID="&$' + A + ',' +
    '"SET CHISEL_PORT="&' + I + ',' +
    '"SET TARGET_URL="&' + AA + '))');

  // 手順10: users.json 削除用ヘアドキュメント
  setFormula('【手順10】users.json削除コマンド',
    '=TEXTJOIN(CHAR(10),FALSE,' +
    '"sudo python3 << ' + "'PYEOF'" + '",' +
    '"import json",' +
    '"p = "&CHAR(34)&"/etc/chisel/users.json"&CHAR(34),' +
    '"d = json.load(open(p))",' +
    '"d = {k: v for k, v in d.items() if not k.startswith("&CHAR(34)&$' + A + '&"-user:"&CHAR(34)&")}",' +
    '"json.dump(d, open(p, "&CHAR(34)&"w"&CHAR(34)&"), indent=2)",' +
    '"PYEOF",' +
    '"sudo systemctl restart chisel-server")');

  // 契約終了時: ポータルDBの顧客ステータスをsuspendedにするSQL
  // （msp-customer-portal/docs/実施手順_顧客オンボーディング統合フロー.md 手順6-1で使用）
  setFormula('【契約終了】ポータル停止SQLコマンド',
    '=IF($' + A + '="","⚠ 顧客IDを先に入力してください",' +
    '"UPDATE customers SET status = "&CHAR(39)&"suspended"&CHAR(39)&", updated_at = now() WHERE customer_code = "&CHAR(39)&$' + A + '&CHAR(39)&";")');

  // 顧客IDのデータ入力規則（顧客マスタからのドロップダウン）
  const custMaster = ss.getSheetByName('顧客マスタ');
  if (custMaster) {
    const lastRow = custMaster.getLastRow();
    if (lastRow >= 2) {
      const rule = SpreadsheetApp.newDataValidation()
        .requireValueInRange(custMaster.getRange('A2:A' + lastRow), true)
        .setAllowInvalid(false)
        .build();
      sheet.getRange(2, col['顧客ID'], 200, 1).setDataValidation(rule);
    }
  }

  // MISMATCH警告セルの条件付き書式（赤背景）
  const checkCols = ['Hostname一致チェック', 'PSK Identity一致チェック', 'tinyproxy username一致チェック'];
  const rules = sheet.getConditionalFormatRules();
  checkCols.forEach((h) => {
    const range = sheet.getRange(2, col[h], 200, 1);
    rules.push(
      SpreadsheetApp.newConditionalFormatRule()
        .whenTextContains('MISMATCH')
        .setBackground('#f4c7c3')
        .setRanges([range])
        .build()
    );
  });
  sheet.setConditionalFormatRules(rules);

  // 見やすさのための列幅調整（生成コマンド列は広めに）
  const wideCols = [
    '【手順2-2】add_customer.sh実行コマンド',
    '【手順3】kitting-script.sh貼り付け用ブロック',
    '【手順2(portal)】npm run onboardコマンド',
    '【手順6】InfraVision_Launcher_Template.bat貼り付け用ブロック',
    '【手順10】users.json削除コマンド',
    '【契約終了】ポータル停止SQLコマンド',
  ];
  wideCols.forEach((h) => sheet.setColumnWidth(col[h], 320));

  // 複数行を生成する列は折り返し表示にし、行の高さも広げる（セル内で全文が見えるように）
  const multilineCols = [
    '【手順3】kitting-script.sh貼り付け用ブロック',
    '【手順2(portal)】npm run onboardコマンド',
    '【手順6】InfraVision_Launcher_Template.bat貼り付け用ブロック',
    '【手順10】users.json削除コマンド',
    '【契約終了】ポータル停止SQLコマンド',
  ];
  multilineCols.forEach((h) => {
    sheet.getRange(2, col[h], 200, 1).setWrap(true).setVerticalAlignment('top');
  });
  sheet.setRowHeightsForced(2, 200, 140);

  SpreadsheetApp.getUi().alert(
    '「' + sheetName + '」タブを作成しました。2行目に数式のテンプレートが入っています。\n' +
    '3行目以降は2行目をコピーして使ってください（Google Sheetsでは行コピーで数式内のセル参照が自動的にずれます）。\n' +
    '複数行のコマンドをまとめてコピーしたい場合は、対象の行を選択した状態でメニューの' +
    '「顧客追加ワークシート」>「選択行のコマンドをまとめて表示」を使ってください。'
  );
}

/**
 * 【2026-07-24追加】既に作成済みの「顧客追加ワークシート」タブに、
 * 「【契約終了】ポータル停止SQLコマンド」列だけを追加で差し込む。
 * createOnboardingWorksheetは既存タブがあれば何もしないため、
 * 既に運用中のワークシートにこの新しい列を反映するには本関数を実行する
 * （実行方法はcreateOnboardingWorksheetと同じ。関数選択でaddContractTerminationColumnを選ぶ）。
 * 既にこの列が存在する場合は何もしない（再実行しても安全）。
 */
function addContractTerminationColumn() {
  const ss = SpreadsheetApp.getActiveSpreadsheet();
  const sheet = ss.getSheetByName('顧客追加ワークシート');
  if (!sheet) {
    SpreadsheetApp.getUi().alert('「顧客追加ワークシート」タブが見つかりません。先にcreateOnboardingWorksheetを実行してください。');
    return;
  }

  const header = '【契約終了】ポータル停止SQLコマンド';
  const lastCol = sheet.getLastColumn();
  const headerRow = sheet.getRange(1, 1, 1, lastCol).getValues()[0];
  if (headerRow.indexOf(header) !== -1) {
    SpreadsheetApp.getUi().alert('「' + header + '」列は既に存在します。何もしませんでした。');
    return;
  }

  const newCol = lastCol + 1;
  sheet.getRange(1, newCol).setValue(header).setFontWeight('bold').setBackground('#e8eaed');
  sheet.getRange(2, newCol).setFormula(
    '=IF($A2="","⚠ 顧客IDを先に入力してください",' +
    '"UPDATE customers SET status = "&CHAR(39)&"suspended"&CHAR(39)&", updated_at = now() WHERE customer_code = "&CHAR(39)&$A2&CHAR(39)&";")'
  );
  sheet.setColumnWidth(newCol, 320);
  sheet.getRange(2, newCol, 200, 1).setWrap(true).setVerticalAlignment('top');

  SpreadsheetApp.getUi().alert(
    '「' + header + '」列を追加しました（' + newCol + '列目）。\n' +
    '3行目以降、既存の他の生成列と同様に2行目の数式をコピーして使ってください。'
  );
}

/**
 * スプレッドシートを開いたときにカスタムメニューを追加する（Apps Scriptの自動トリガー）。
 */
function onOpen() {
  SpreadsheetApp.getUi()
    .createMenu('顧客追加ワークシート')
    .addItem('選択行のコマンドをまとめて表示', 'showRowCommandsAsText')
    .addToUi();
}

/**
 * 「顧客追加ワークシート」タブで選択中の行にある生成済みコマンドを、
 * 手順順にラベル付きでまとめ、選択してコピーしやすいダイアログで表示する。
 */
function showRowCommandsAsText() {
  const ss = SpreadsheetApp.getActiveSpreadsheet();
  const sheet = ss.getSheetByName('顧客追加ワークシート');
  if (!sheet) {
    SpreadsheetApp.getUi().alert('「顧客追加ワークシート」タブが見つかりません。');
    return;
  }
  const active = sheet.getActiveCell();
  const row = active.getRow();
  if (row < 2) {
    SpreadsheetApp.getUi().alert('2行目以降の、値が入っている行を選択してから実行してください。');
    return;
  }

  const headerRow = sheet.getRange(1, 1, 1, sheet.getLastColumn()).getValues()[0];
  const col = {};
  headerRow.forEach((h, i) => { col[h] = i + 1; });

  const sections = [
    ['顧客ID', '顧客ID'],
    ['【手順2-2】add_customer.sh実行コマンド', '手順2-2: add_customer.sh実行コマンド'],
    ['【手順3】kitting-script.sh貼り付け用ブロック', '手順3: kitting-script.sh貼り付け用ブロック'],
    ['1Password登録タイトル', '1Password登録タイトル'],
    ['【手順9-2】ssコマンド', '手順9-2: ssコマンド'],
    ['【手順9-3】journalctlコマンド', '手順9-3: journalctlコマンド'],
    ['【手順2(portal)】npm run onboardコマンド', '手順2(portal): npm run onboardコマンド'],
    ['【手順6】InfraVision_Launcher_Template.bat貼り付け用ブロック', '手順6: bat貼り付け用ブロック'],
    ['【手順10】users.json削除コマンド', '手順10: users.json削除コマンド'],
    ['【契約終了】ポータル停止SQLコマンド', '契約終了: ポータル停止SQLコマンド'],
  ];

  let html = '<div style="font-family: monospace; font-size: 12px;">';
  sections.forEach(([header, label]) => {
    if (!col[header]) return;
    const value = sheet.getRange(row, col[header]).getDisplayValue();
    html += '<div style="margin-bottom: 14px;">';
    html += '<div style="font-weight: bold; font-family: sans-serif; margin-bottom: 4px;">' + label + '</div>';
    html += '<textarea readonly rows="' + Math.min(10, Math.max(1, (value.match(/\n/g) || []).length + 1)) +
      '" style="width: 100%; box-sizing: border-box; font-family: monospace; font-size: 12px;" ' +
      'onclick="this.select()">' + value.replace(/&/g, '&amp;').replace(/</g, '&lt;') + '</textarea>';
    html += '</div>';
  });
  html += '</div>';

  const output = HtmlService.createHtmlOutput(html).setWidth(600).setHeight(600);
  SpreadsheetApp.getUi().showModalDialog(output, '行' + row + ' のコマンド一覧（クリックで全選択）');
}
