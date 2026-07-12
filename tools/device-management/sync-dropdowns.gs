// プルダウン同期スクリプト（スプレッドシート本体に紐付ける。各フォームではない）
//
// 「Sensor Edge機器登録フォーム」の「顧客ID」プルダウンを「顧客マスタ」タブの内容と、
// 「故障報告フォーム」の「対象シリアル番号」プルダウンを「機器台帳」タブの内容と同期する。
//
// セットアップ手順（運用手順書_機器管理システム.md を参照）:
//   1. スプレッドシートの拡張機能 > Apps Script を開き、このファイルの中身を貼り付ける
//   2. 下の MASTER_SHEET_ID・FORM1_ID・FORM2_ID を実際の値に書き換えて保存する
//   3. 時計アイコン（トリガー）> トリガーを追加 > 実行する関数=syncAllDropdowns、
//      イベントのソース=時間主導型、時間の間隔=日タイマー、を設定して保存する（自動同期・初回は権限の承認が必要）
//   4. スプレッドシートを再読み込みすると、メニューに「機器管理システム」>「プルダウンを今すぐ同期」が
//      追加される（手動同期はここから、いつでも実行できる）

const MASTER_SHEET_ID = "PASTE_SPREADSHEET_ID_HERE";
const FORM1_ID = "PASTE_DEVICE_REGISTRATION_FORM_ID_HERE"; // Sensor Edge機器登録フォーム
const FORM2_ID = "PASTE_FAILURE_REPORT_FORM_ID_HERE"; // 故障報告フォーム

function onOpen(e) {
  SpreadsheetApp.getUi()
    .createMenu("機器管理システム")
    .addItem("プルダウンを今すぐ同期", "syncAllDropdowns")
    .addToUi();
}

function getColumnValues(tabName, columnIndex) {
  const sheet = SpreadsheetApp.openById(MASTER_SHEET_ID).getSheetByName(tabName);
  const rows = sheet.getDataRange().getValues(); // 1行目はヘッダー
  const values = [];
  for (let i = 1; i < rows.length; i++) {
    const v = rows[i][columnIndex];
    if (v !== "" && v !== null) values.push(String(v));
  }
  return values;
}

function setDropdownChoices(formId, questionTitle, choices) {
  const form = FormApp.openById(formId);
  const items = form.getItems();
  for (let i = 0; i < items.length; i++) {
    if (items[i].getTitle() === questionTitle) {
      // 選択肢が0件だとフォームが送信不可になるため、最低1件のダミーを入れておく
      items[i].asListItem().setChoiceValues(choices.length > 0 ? choices : ["（未登録）"]);
      return;
    }
  }
  throw new Error("質問「" + questionTitle + "」が見つかりません。フォームの質問文言を確認してください。");
}

function syncDeviceRegistrationFormDropdown() {
  const customerIds = getColumnValues("顧客マスタ", 0); // 顧客ID列
  setDropdownChoices(FORM1_ID, "顧客ID", customerIds);
}

function syncFailureReportFormDropdown() {
  const serials = getColumnValues("機器台帳", 0); // シリアル番号列
  setDropdownChoices(FORM2_ID, "対象シリアル番号", serials);
}

function syncAllDropdowns() {
  syncDeviceRegistrationFormDropdown();
  syncFailureReportFormDropdown();
}
