// Sensor Edge機器登録フォーム（社内向け）
// 送信されたフォーム回答を「Sensor Edge 機器管理台帳」スプレッドシートの「機器台帳」タブへ転記する。
// フォームでは「顧客ID」のみを選択させ、「顧客名」は「顧客マスタ」タブから自動補完する
// （顧客名の重複入力・表記ゆれを防ぐため）。
//
// セットアップ手順（運用手順書_機器管理システム.md を参照）:
//   1. このファイルの中身を、機器登録フォームに紐付けたApps Scriptエディタに貼り付ける
//   2. 下の MASTER_SHEET_ID を実際のスプレッドシートIDに書き換えて保存する
//   3. 時計アイコン（トリガー）> トリガーを追加 > 実行する関数=onFormSubmit、
//      イベントの種類=フォーム送信時、を設定して保存する（初回は権限の承認が必要）
//
// 前提: フォームの「顧客ID」質問はプルダウンにし、選択肢は sync-dropdowns.gs の
// syncDeviceRegistrationFormDropdown() で「顧客マスタ」タブと同期させておくこと。

const MASTER_SHEET_ID = "PASTE_SPREADSHEET_ID_HERE";
const MASTER_TAB_NAME = "機器台帳";
const CUSTOMER_MASTER_TAB_NAME = "顧客マスタ";

function lookupCustomerName(customerId) {
  const master = SpreadsheetApp.openById(MASTER_SHEET_ID).getSheetByName(CUSTOMER_MASTER_TAB_NAME);
  const rows = master.getDataRange().getValues(); // 1行目はヘッダー（顧客ID / 顧客名 / ...）
  for (let i = 1; i < rows.length; i++) {
    if (String(rows[i][0]) === String(customerId)) {
      return rows[i][1]; // 顧客名列
    }
  }
  return ""; // 顧客マスタに未登録の場合は空欄（後で手動で埋める）
}

function onFormSubmit(e) {
  // フォーム自体に紐付けたインストール型トリガーのイベントには namedValues が無いため、
  // e.response.getItemResponses() から質問タイトル→回答のマップを組み立てる。
  const v = {};
  e.response.getItemResponses().forEach(function (ir) {
    v[ir.getItem().getTitle()] = ir.getResponse();
  });
  const get = (label) => v[label] || "";

  const sheet = SpreadsheetApp.openById(MASTER_SHEET_ID).getSheetByName(MASTER_TAB_NAME);
  const shippedDate = get("発送日");
  const customerId = get("顧客ID");
  const customerName = lookupCustomerName(customerId);

  // 列順は「機器台帳」タブのヘッダーと完全に一致させること:
  // シリアル番号 / 製造番号 / ホスト名 / ユーザー名 / SSH公開鍵識別子 / 顧客ID / 顧客名 /
  // ステータス / LANIPアドレス / CHISEL_PORT / ZabbixProxyID / PSKIdentity / 作成日 / 発送日 / 返却日 / 備考
  sheet.appendRow([
    get("シリアル番号"),
    get("製造番号"),
    get("ホスト名"),
    get("ユーザー名"),
    get("SSH公開鍵識別子"),
    customerId,
    customerName,
    "発送済み",
    "",
    "",
    "",
    "",
    shippedDate, // 手順1（ゴールデンイメージ作成）を省略する運用のため、作成日は発送日で代用する
    shippedDate,
    "",
    get("備考")
  ]);
}
