// 故障報告フォーム（社内向け）
// 送信されたフォーム回答を「Sensor Edge 機器管理台帳」スプレッドシートの「故障履歴」タブへ転記し、
// 担当者へ通知メールを送る。
//
// セットアップ手順（運用手順書_機器管理システム.md を参照）:
//   1. このファイルの中身を、故障報告フォームに紐付けたApps Scriptエディタに貼り付ける
//   2. 下の MASTER_SHEET_ID を実際のスプレッドシートIDに書き換えて保存する
//   3. 時計アイコン（トリガー）> トリガーを追加 > 実行する関数=onFormSubmit、
//      イベントの種類=フォーム送信時、を設定して保存する（初回は権限の承認が必要）

const MASTER_SHEET_ID = "PASTE_SPREADSHEET_ID_HERE";
const MASTER_TAB_NAME = "故障履歴";
const NOTIFY_EMAIL = "yoshihisa.hagisaka@atlib.jp";

function onFormSubmit(e) {
  const v = e.namedValues;
  const get = (label) => (v[label] && v[label][0]) ? v[label][0] : "";

  const recordId = "F-" + new Date().getTime();
  const target = get("対象シリアル番号");
  const customer = get("顧客ID");
  const occurredAt = get("発生日時");
  const symptom = get("症状・内容");
  const responder = get("対応者");

  const sheet = SpreadsheetApp.openById(MASTER_SHEET_ID).getSheetByName(MASTER_TAB_NAME);

  // 列順は「故障履歴」タブのヘッダーと完全に一致させること:
  // 記録ID / 対象シリアル番号 / 顧客ID / 発生日時 / 症状内容 / 原因 / 対応内容 / 対応者 / ステータス / 解決日時
  sheet.appendRow([
    recordId,
    target,
    customer,
    occurredAt,
    symptom,
    "",
    get("対応内容（現時点で分かれば）"),
    responder,
    "対応中",
    ""
  ]);

  MailApp.sendEmail({
    to: NOTIFY_EMAIL,
    subject: "[故障報告] " + target + " - " + customer,
    body: "新しい故障報告が記録されました。\n\n" +
      "対象シリアル番号: " + target + "\n" +
      "顧客ID: " + customer + "\n" +
      "発生日時: " + occurredAt + "\n" +
      "症状・内容: " + symptom + "\n" +
      "対応者: " + responder + "\n\n" +
      "スプレッドシートで詳細・対応状況の更新を行ってください: " +
      "https://docs.google.com/spreadsheets/d/" + MASTER_SHEET_ID
  });
}
