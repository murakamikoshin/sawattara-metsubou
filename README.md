# 触ったら滅亡

勉強・作業の集中タイマー(iPhone)。時間を決めてスマホを置くと島が育ち、途中で触ると滅びる。

- `Core/` 判定。iOSに依存しない部分とテスト
- `App/` iPhoneアプリ
- `.github/workflows/check.yml` テストと署名なしビルド(pushのたび)
- `.github/workflows/testflight.yml` TestFlightへ送る(手動)

鍵や設定ファイルはリポジトリに置かず、GitHubのSecretsに入れる。
