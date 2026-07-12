// お問い合わせフォーム（顧客向け・公開）
// 送信されたフォーム回答を「Sensor Edge 機器管理台帳」スプレッドシートの「問い合わせ管理」タブへ転記し、
// 担当者へ通知メールを送る。
//
// セットアップ手順（運用手順書_機器管理システム.md を参照）:
//   1. このファイルの中身を、お問い合わせフォームに紐付けたApps Scriptエディタに貼り付ける
//   2. 下の MASTER_SHEET_ID を実際のスプレッドシートIDに書き換えて保存する
//   3. 時計アイコン（トリガー）> トリガーを追加 > 実行する関数=onFormSubmit、
//      イベントの種類=フォーム送信時、を設定して保存する（初回は権限の承認が必要）

const MASTER_SHEET_ID = "PASTE_SPREADSHEET_ID_HERE";
const MASTER_TAB_NAME = "問い合わせ管理";
const NOTIFY_EMAIL = "yoshihisa.hagisaka@atlib.jp";

function onFormSubmit(e) {
  const v = e.namedValues;
  const get = (label) => (v[label] && v[label][0]) ? v[label][0] : "";

  const inquiryId = "I-" + new Date().getTime();
  const company = get("会社名");
  const email = get("連絡先メールアドレス");
  const subject = get("件名");
  const content = get("内容");

  const sheet = SpreadsheetApp.openById(MASTER_SHEET_ID).getSheetByName(MASTER_TAB_NAME);

  // 列順は「問い合わせ管理」タブのヘッダーと完全に一致させること:
  // 問い合わせID / 受付日時 / 会社名 / 連絡先メールアドレス / 件名 / 内容 / ステータス /
  // 対応者 / 対応内容 / 完了日時 / 関連シリアル番号
  sheet.appendRow([
    inquiryId,
    new Date(),
    company,
    email,
    subject,
    content,
    "未対応",
    "",
    "",
    "",
    ""
  ]);

  MailApp.sendEmail({
    to: NOTIFY_EMAIL,
    subject: "[お問い合わせ] " + subject + " - " + company,
    body: "新しいお問い合わせが届きました。\n\n" +
      "会社名: " + company + "\n" +
      "連絡先: " + email + "\n" +
      "件名: " + subject + "\n" +
      "内容:\n" + content + "\n\n" +
      "スプレッドシートで詳細・対応状況の更新を行ってください: " +
      "https://docs.google.com/spreadsheets/d/" + MASTER_SHEET_ID
  });
}
