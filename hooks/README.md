# Hooks 配線ガイド

hooks は「AIへのお願い」ではなく「環境の強制力」。プロンプトで頼むと守られたり守られなかったりするが、フックは毎回必ず実行される。

## settings.json への配線

`.claude/settings.json` の `hooks` に以下を追加します（`presets/settings.dev.json` と組み合わせてOK）:

```json
{
  "hooks": {
    "PreToolUse": [
      {
        "matcher": "Bash",
        "hooks": [
          { "type": "command", "command": "$CLAUDE_PROJECT_DIR/.claude/hooks/guard-dangerous-bash.sh" }
        ]
      }
    ]
  }
}
```

## 仕組みの要点（ここを知らないとハマる）

- フックには **stdin から JSON** が渡される。Bash なら `tool_input.command` を jq / python で抜く
- **exit 0 = 通過 / exit 2 = ブロック**。exit 2 のとき stderr の内容が Claude に渡り、Claude は理由を読んで別の手を考える
- `matcher` はツール名の正規表現。`Edit|Write` のように OR できる
- `$CLAUDE_PROJECT_DIR` はプロジェクトルートに展開される（相対パスはカレントディレクトリ依存になるので使わない）
- フックスクリプトには実行権限が必要: `chmod +x .claude/hooks/*.sh`

## デバッグ

- `claude --debug` で起動するとフックの実行と exit code がログに出る
- フック単体テスト:
  ```bash
  echo '{"tool_input":{"command":"sudo rm -rf /"}}' | .claude/hooks/guard-dangerous-bash.sh; echo $?
  # → 2 が返れば正常
  ```

## このフックがブロックするもの

`guard-dangerous-bash.sh` は permissions の deny と二重化する「最後の砦」です。以下を検知して `exit 2` します:

- ルート / ホーム配下の再帰削除（`rm -rf /`・`rm -rf ~`・`rm -rf $HOME`）
- `sudo`（特権操作は人間が実行する運用に寄せる）
- force push（`git push --force` / `git push -f`）
- 全開放 chmod（`chmod -R 777`）
- デバイス直接操作（`> /dev/sda`・`mkfs.*`）

自分の運用に合わせて `case` 文にパターンを足していけます。
