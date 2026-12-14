#!/bin/bash
# Vibe Learning：安裝，或者更新到最新（只支援 Mac）。
#
#   curl -fsSL https://raw.githubusercontent.com/m89119/vibe-learning/main/install.sh | bash
#
# 做的事：
#   1. 確認這臺 Mac 上裝了 Claude Code
#   2. 把程式放到 ~/.claude/skills/vibe-learning/（它同時是一個 Claude Code skill，打 /vibe-learning 就能用）
#   3. 找一個 18 版以上的 Node；沒有就下載官方的一份，只放在 ~/.vibe-learning/_node/，不動系統
#   4. 執行 setup.mjs：在「應用程式」裡做 Vibe Learning 圖示、桌面放一個快捷方式、開啟首頁
# 學習記錄在 ~/.vibe-learning/，更新時不動。
#
# 測試用的環境變數（平時不用）：VIBE_LEARNING_SOURCE（從本地資料夾裝，不下載）、VIBE_LEARNING_DIR（裝到哪）、
# VIBE_LEARNING_HOME（資料目錄）、VIBE_LEARNING_APP_DIR、VIBE_LEARNING_DESKTOP、VIBE_LEARNING_NO_OPEN、VIBE_LEARNING_NODE_DOWNLOAD
set -euo pipefail

# 整個指令碼包在 main 裡：用 curl … | bash 執行時，bash 先讀完整個指令碼再執行
main() {

  REPO="m89119/vibe-learning"
  BRANCH="main"
  DIR="${VIBE_LEARNING_DIR:-$HOME/.claude/skills/vibe-learning}"
  DATA="${VIBE_LEARNING_HOME:-$HOME/.vibe-learning}"
  NODE_MAJOR=22

  step() { printf '\n▶ %s\n' "$*"; }
  fail() { printf '\n✗ 沒裝好：%s\n' "$*" >&2; exit 1; }

  [ "$(uname -s)" = "Darwin" ] || fail "Vibe Learning 目前只支援 Mac。"

  # ---------- 1. Claude Code ----------
  step "檢查 Claude Code"
  CLAUDE="$(command -v claude 2>/dev/null || true)"
  for c in "$HOME/.local/bin/claude" "$HOME/.claude/local/claude" /opt/homebrew/bin/claude /usr/local/bin/claude; do
    if [ -z "$CLAUDE" ] && [ -x "$c" ]; then CLAUDE="$c"; fi
  done
  [ -n "$CLAUDE" ] || fail "這臺電腦上找不到 Claude Code。先裝好它並登入（https://claude.com/claude-code），再執行一次。"
  # 圖示會記下現在的 PATH，確保裡面有 claude
  export PATH="$(dirname "$CLAUDE"):$PATH"
  echo "  找到了：$CLAUDE"

  # ---------- 2. 程式 ----------
  step "下載 Vibe Learning"
  mkdir -p "$(dirname "$DIR")"
  if [ -e "$DIR" ] && [ ! -f "$DIR/serve.mjs" ]; then
    fail "$DIR 已經有別的東西了（不是 Vibe Learning）。挪走它再執行一次。"
  fi
  can_git() { /usr/bin/xcode-select -p >/dev/null 2>&1 && command -v git >/dev/null 2>&1; }
  if [ -n "${VIBE_LEARNING_SOURCE:-}" ]; then
    mkdir -p "$DIR"
    rsync -a --delete --exclude .git --exclude local "$VIBE_LEARNING_SOURCE/" "$DIR/"
    echo "  從 $VIBE_LEARNING_SOURCE 複製好了"
  elif [ -d "$DIR/.git" ] && can_git; then
    git -C "$DIR" pull --ff-only --quiet || fail "$DIR 裡的檔案改過，沒法自動更新。用 git 自己合併一下，或者刪掉這個資料夾再裝。"
    echo "  更新好了"
  elif [ ! -e "$DIR" ] && can_git; then
    git clone --quiet --depth 1 -b "$BRANCH" "https://github.com/$REPO.git" "$DIR" || fail "下載失敗，看看網路（上 GitHub 要開代理的話，先開啟代理）。"
    echo "  下載好了"
  else
    # 沒有 git（新 Mac 上常見）：下載壓縮包
    TMP="$(mktemp -d)"
    trap 'rm -rf "$TMP"' EXIT
    curl -fsSL "https://codeload.github.com/$REPO/tar.gz/refs/heads/$BRANCH" | tar -xz -C "$TMP" \
      || fail "下載失敗，看看網路（上 GitHub 要開代理的話，先開啟代理）。"
    SRC="$(find "$TMP" -mindepth 1 -maxdepth 1 -type d | head -n 1)"
    [ -f "$SRC/serve.mjs" ] || fail "下載下來的東西不對。"
    mkdir -p "$DIR"
    rsync -a --delete --exclude .git --exclude local "$SRC/" "$DIR/"
    echo "  下載好了"
  fi

  # ---------- 3. Node ----------
  step "檢查 Node"
  node_ok() { [ -x "$1" ] && [ "$("$1" -p 'process.versions.node.split(".")[0]' 2>/dev/null || echo 0)" -ge 18 ]; }
  NODE=""
  # VIBE_LEARNING_NODE_DOWNLOAD=1：測試用，不管有沒有 Node 都下載一份
  if [ -z "${VIBE_LEARNING_NODE_DOWNLOAD:-}" ]; then
    for n in "$DATA/_node/bin/node" "$(command -v node 2>/dev/null || true)" /opt/homebrew/bin/node /usr/local/bin/node; do
      if [ -z "$NODE" ] && [ -n "$n" ] && node_ok "$n"; then NODE="$n"; fi
    done
  fi
  if [ -z "$NODE" ]; then
    case "$(uname -m)" in arm64) ARCH=arm64 ;; x86_64) ARCH=x64 ;; *) fail "不認識這臺 Mac 的晶片：$(uname -m)" ;; esac
    TMPN="$(mktemp -d)"
    got=""
    # 官方源連不上時，換國內的映象（內容一樣，下面會對校驗碼）
    for base in "https://nodejs.org/dist/latest-v$NODE_MAJOR.x" "https://npmmirror.com/mirrors/node/latest-v$NODE_MAJOR.x"; do
      echo "  沒有合適的 Node，從 $(echo "$base" | cut -d/ -f3) 下載一份（只給 Vibe Learning 用）"
      sums="$(curl -fsSL --retry 3 --retry-delay 2 --retry-all-errors --max-time 60 "$base/SHASUMS256.txt")" || continue
      file="$(printf '%s\n' "$sums" | awk -v a="darwin-$ARCH.tar.gz" '$2 ~ a"$" {print $2; exit}')"
      want="$(printf '%s\n' "$sums" | awk -v f="$file" '$2 == f {print $1; exit}')"
      [ -n "$file" ] && [ -n "$want" ] || continue
      curl -fsSL --retry 3 --retry-delay 2 --retry-all-errors --max-time 900 -o "$TMPN/$file" "$base/$file" || continue
      [ "$(shasum -a 256 "$TMPN/$file" | awk '{print $1}')" = "$want" ] || { echo "  校驗碼對不上，換一個源"; continue; }
      got="$TMPN/$file"; break
    done
    [ -n "$got" ] || fail "Node 下載失敗，看看網路。也可以自己從 https://nodejs.org 裝好 Node，再執行一次。"
    rm -rf "$DATA/_node"; mkdir -p "$DATA/_node"
    tar -xzf "$got" -C "$DATA/_node" --strip-components 1
    rm -rf "$TMPN"
    NODE="$DATA/_node/bin/node"
    node_ok "$NODE" || fail "Node 裝上了卻執行不了：$NODE"
  fi
  echo "  用這個：${NODE}（$("$NODE" -v)）"

  # ---------- 4. 圖示、快捷方式、開啟 ----------
  step "做圖示，開啟首頁"
  "$NODE" "$DIR/setup.mjs"
}

main "$@"
