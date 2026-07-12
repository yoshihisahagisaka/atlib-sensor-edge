# Sensor Edge 機器管理システム — Apps Scriptソース

このディレクトリは、GWS（Google Workspace）上に構築する「Sensor Edge 機器管理台帳」スプレッドシート＋3フォームに紐付けるApps Scriptのソースコードを、リポジトリ側の正本として保管する場所。

セットアップ手順の全体（スプレッドシート・フォームの作成方法を含む）は `Sensor Edge/運用手順書_機器管理システム.md` を参照。日常運用（フォームへの入力方法等）は `Sensor Edge/実施手順_機器管理システム.md` を参照。

## ファイル対応

| ファイル | 紐付け先フォーム | 転記先タブ |
|---|---|---|
| `form1-device-registration.gs` | Sensor Edge機器登録フォーム（社内向け） | 機器台帳 |
| `form2-failure-report.gs` | 故障報告フォーム（社内向け） | 故障履歴 |
| `form3-inquiry.gs` | お問い合わせフォーム（顧客向け・公開） | 問い合わせ管理 |

各ファイルとも、GWS上のApps Scriptエディタに手動で貼り付けて使う（Apps Script APIでの自動デプロイは組織のOAuthポリシーにより断念し、手動セットアップ方式を採用した）。**このリポジトリのコードを直接編集してもGWS側には反映されない**。GWS側で修正した場合は、このリポジトリ側のファイルにも同じ内容を反映してコミットし、正本を一致させること。

各ファイル冒頭の`MASTER_SHEET_ID`は、実際に作成したスプレッドシートのIDに書き換える必要がある（スプレッドシートのURL `https://docs.google.com/spreadsheets/d/<ここがID>/edit` の該当部分）。
