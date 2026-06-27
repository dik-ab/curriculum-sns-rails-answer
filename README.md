# SNS Rails Answer

React共通フロントエンドで動かす、SNS基礎カリキュラムのRails解答実装です。

## 実装範囲

- Rails 8.1 / Active Record / SQLite
- HttpOnly Cookie `sns_session` によるログイン
- メール確認トークン
- 投稿、タイムライン、いいね、削除
- ユーザープロフィール、フォロー
- 会話、メッセージ履歴
- Faye WebSocket middlewareによるリアルタイムDM
- Minitest integration testとGitHub Actions CI

## セットアップ

```bash
bundle install
bin/rails db:prepare
```

## 起動

APIサーバーとWebSocketは同じRailsプロセスで起動します。

```bash
bin/rails server -b 127.0.0.1 -p 8012
```

共通React側の環境変数:

```bash
VITE_API_URL=http://127.0.0.1:8012
VITE_SOCKET_URL=ws://127.0.0.1:8012
VITE_REALTIME_DRIVER=websocket
```

## テスト

```bash
bin/rails test
bin/rails zeitwerk:check
bin/rails routes
```

## 認証方式

ログイン成功時にランダムなセッショントークンを発行し、DBにはSHA-256ハッシュだけを保存します。ブラウザにはHttpOnly Cookieとして平文トークンを保存し、REST APIとWebSocket middlewareは同じCookieを使ってユーザーを復元します。

開発用のメール確認URLは、`POST /auth/register` のレスポンスにも含めています。本番ではAction MailerやSESに置き換えてください。
