#!/usr/bin/env bash
# PreToolUse (Bash) フック: 危険コマンドをブロックする最後の砦
# permissions の deny と二重にしておく — 無人運転では「二重の壁」が前提。
# exit 2 = ブロック（stderr の内容が Claude にフィードバックされ、別の手を考えさせられる）
set -u

INPUT="$(cat)"

# jq があれば jq、なければ python3 でコマンド文字列を抽出
if command -v jq >/dev/null 2>&1; then
  CMD="$(printf '%s' "$INPUT" | jq -r '.tool_input.command // empty')"
else
  CMD="$(printf '%s' "$INPUT" | python3 -c 'import json,sys; print(json.load(sys.stdin).get("tool_input",{}).get("command",""))')"
fi

[ -z "$CMD" ] && exit 0

block() {
  echo "BLOCKED by guard-dangerous-bash.sh: $1" >&2
  echo "コマンド: $CMD" >&2
  exit 2
}

case "$CMD" in
  *"rm -rf /"*|*"rm -rf ~"*|*"rm -rf \$HOME"*) block "ルート/ホーム配下の再帰削除" ;;
  *"sudo "*)                                    block "sudo は人間が実行する運用" ;;
  *"git push --force"*|*"git push -f"*)         block "force push 禁止" ;;
  *"chmod -R 777"*)                             block "全開放 chmod 禁止" ;;
  *"> /dev/sda"*|*"mkfs."*)                     block "デバイス直接操作禁止" ;;
esac

exit 0
