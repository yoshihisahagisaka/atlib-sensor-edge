// Sensor Edge機器登録フォーム（社内向け）
// 送信されたフォーム回答を「Sensor Edge 機器管理台帳」スプレッドシートの「機器台帳」タブへ転記する。
//
// セットアップ手順（運用手順書_機器管理システム.md を参照）:
//   1. このファイルの中身を、機器登録フォームに紐付けたApps Scriptエディタに貼り付ける
//   2. 下の MASTER_SHEET_ID を実際のスプレッドシートIDに書き換えて保存する
//   3. 時計アイコン（トリガー）> トリガーを追加 > 実行する関数=onFormSubmit、
//      イベントの種類=フォーム送信時、を設定して保存する（初回は権限の承認が必要）

const MASTER_SHEET_ID = "PASTE_SPREADSHEET_ID_HERE";
const MASTER_TAB_NAME = "機器台帳";

function onFormSubmit(e) {
  const v = e.namedValues;
  const get = (label) => (v[label] && v[label][0]) ? v[label][0] : "";

  const sheet = SpreadsheetApp.openById(MASTER_SHEET_ID).getSheetByName(MASTER_TAB_NAME);
  const shippedDate = get("発送日");

  // 列順は「機器台帳」タブのヘッダーと完全に一致させること:
  // シリアル番号 / 封印シール番号 / ホスト名 / OSユーザー名 / SSH公開鍵識別子 / 顧客ID / 顧客名 /
  // ステータス / LANIPアドレス / CHISEL_PORT / ZabbixProxyID / PSKIdentity / 作成日 / 発送日 / 返却日 / 備考
  sheet.appendRow([
    get("シリアル番号"),
    get("封印シール番号"),
    get("ホスト名"),
    get("OSユーザー名"),
    get("SSH公開鍵識別子"),
    get("顧客ID"),
    get("顧客名"),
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
