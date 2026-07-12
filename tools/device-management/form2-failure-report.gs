// 故障報告フォーム（社内向け）
// 送信されたフォーム回答を「Sensor Edge 機器管理台帳」スプレッドシートの「故障履歴」タブへ転記し、
// 担当者へ通知メールを送る。フォームでは「対象シリアル番号」のみを選択させ、「顧客ID」「顧客名」は
// 「機器台帳」タブから自動補完する（顧客情報の重複入力・機器と顧客の不一致を防ぐため）。
//
// セットアップ手順（運用手順書_機器管理システム.md を参照）:
//   1. このファイルの中身を、故障報告フォームに紐付けたApps Scriptエディタに貼り付ける
//   2. 下の MASTER_SHEET_ID を実際のスプレッドシートIDに書き換えて保存する
//   3. 時計アイコン（トリガー）> トリガーを追加 > 実行する関数=onFormSubmit、
//      イベントの種類=フォーム送信時、を設定して保存する（初回は権限の承認が必要）
//
// 前提: フォームの「対象シリアル番号」質問はプルダウンにし、選択肢は sync-dropdowns.gs の
// syncFailureReportFormDropdown() で「機器台帳」タブと同期させておくこと。

const MASTER_SHEET_ID = "PASTE_SPREADSHEET_ID_HERE";
const MASTER_TAB_NAME = "故障履歴";
const DEVICE_MASTER_TAB_NAME = "機器台帳";
const NOTIFY_EMAIL = "yoshihisa.hagisaka@atlib.jp";

function lookupCustomerBySerial(serial) {
  const master = SpreadsheetApp.openById(MASTER_SHEET_ID).getSheetByName(DEVICE_MASTER_TAB_NAME);
  const rows = master.getDataRange().getValues(); // 1行目はヘッダー
  // 列順: シリアル番号(0) / 製造番号(1) / ホスト名(2) / ユーザー名(3) / SSH公開鍵識別子(4) /
  //       顧客ID(5) / 顧客名(6) / ...
  for (let i = 1; i < rows.length; i++) {
    if (String(rows[i][0]) === String(serial)) {
      return { customerId: rows[i][5], customerName: rows[i][6] };
    }
  }
  return { customerId: "", customerName: "" }; // 機器台帳に未登録の場合は空欄
}

function onFormSubmit(e) {
  // フォーム自体に紐付けたインストール型トリガーのイベントには namedValues が無いため、
  // e.response.getItemResponses() から質問タイトル→回答のマップを組み立てる。
  const v = {};
  e.response.getItemResponses().forEach(function (ir) {
    v[ir.getItem().getTitle()] = ir.getResponse();
  });
  const get = (label) => v[label] || "";

  const recordId = "F-" + new Date().getTime();
  const target = get("対象シリアル番号");
  const customer = lookupCustomerBySerial(target);
  const occurredAt = get("発生日");
  const symptom = get("症状・内容");
  const responder = get("対応者");

  const sheet = SpreadsheetApp.openById(MASTER_SHEET_ID).getSheetByName(MASTER_TAB_NAME);

  // 列順は「故障履歴」タブのヘッダーと完全に一致させること:
  // 記録ID / 対象シリアル番号 / 顧客ID / 発生日 / 症状内容 / 原因 / 対応内容 / 対応者 / ステータス / 解決日時
  sheet.appendRow([
    recordId,
    target,
    customer.customerId,
    occurredAt,
    symptom,
    "",
    get("対応内容"),
    responder,
    "対応中",
    ""
  ]);

  MailApp.sendEmail({
    to: NOTIFY_EMAIL,
    subject: "[故障報告] " + target + " - " + customer.customerName,
    body: "新しい故障報告が記録されました。\n\n" +
      "対象シリアル番号: " + target + "\n" +
      "顧客ID: " + customer.customerId + "\n" +
      "顧客名: " + customer.customerName + "\n" +
      "発生日: " + occurredAt + "\n" +
      "症状・内容: " + symptom + "\n" +
      "対応者: " + responder + "\n\n" +
      "スプレッドシートで詳細・対応状況の更新を行ってください: " +
      "https://docs.google.com/spreadsheets/d/" + MASTER_SHEET_ID
  });
}
