# Vibe Learning

> 繁體中文（台灣）版，fork 自 [Tasihi89/vibe-learning](https://github.com/Tasihi89/vibe-learning)。

想學什麼，寫一句話。AI 回答你的時候，會一邊講一邊把背後的道理畫成一張圖：有哪幾樣東西、它們怎麼連、背後是哪條規律。看懂了圖，你就能自己往下推。

它在你自己的電腦上執行（Mac 或 Windows），用你自己的 Claude Code。

![首頁：寫一句想學的](docs/images/home.png)

![一步步翻的圖：每頁出一個變化，講它的話就畫在旁邊](docs/images/step.png)

![翻到最後，整張圖連起來](docs/images/answer.png)

## 能做什麼

- **每個回答一張 AI 自己畫的圖**。圖上寫真名字（術語），每個跟一句大白話。講的是有先後的事，圖會一頁一頁翻：每頁出一個變化，講它的那句話就畫在旁邊，像老師在白板上邊講邊畫。
- **哪段沒看懂，選中它接著問**。問答掛在旁邊的備註裡，備註還能展開成一整頁，裡面再選中再問。
- **記著你一路是怎麼問下來的**。左邊的目錄、頂上的地圖，重點的頁可以標顏色。
- **複述**：想看看自己是不是真懂了，用自己的話講一遍。AI 把你講的畫出來，和正確的對比，改掉想錯的地方。改好的圖可以收進首頁的「思維模型」。
- **都在你自己的電腦上**：學習記錄存在本機，提問用的是你自己的 Claude Code 登入和額度。

## 安裝

需要一臺 Mac 或 Windows 10／11 的電腦，裝好並登入了 [Claude Code](https://claude.com/claude-code)。

**方法一（推薦）**：開啟 Claude Code，把這句話發給它：

```
幫我安裝 Vibe Learning：https://github.com/m89119/vibe-learning
```

一兩分鐘就裝好。裝好後瀏覽器會自己開啟首頁，桌面上多一個「Vibe Learning」圖示，Claude 會告訴你怎麼用。

**方法二**：自己貼一行命令。

Mac：開啟「終端」，貼上這一行，按 Return：

```
curl -fsSL https://raw.githubusercontent.com/m89119/vibe-learning/main/install.sh | bash
```

Windows：開啟「PowerShell」（在「開始」功能表搜尋 PowerShell），貼上這一行，按 Enter：

```
irm https://raw.githubusercontent.com/m89119/vibe-learning/main/install.ps1 | iex
```

### 給 Claude 看：幫使用者安裝時照這個做

1. Mac：在終端執行 `curl -fsSL https://raw.githubusercontent.com/m89119/vibe-learning/main/install.sh | bash`。Windows：執行 `powershell -NoProfile -ExecutionPolicy Bypass -Command "irm https://raw.githubusercontent.com/m89119/vibe-learning/main/install.ps1 | iex"`。它會確認裝了 Claude Code，把程式放到 `~/.claude/skills/vibe-learning/`（同時是一個 skill，以後使用者打 `/vibe-learning` 就能用），沒有 18 版以上的 Node 就下載一份只給它用的（放在 `~/.vibe-learning/_node/`），再做圖示（Mac 在「應用程式」裡，Windows 在「開始」功能表裡）、桌面放快捷方式、開啟首頁。不需要管理員密碼。
2. 中途出錯，照報錯的話處理。多半是網路：上 GitHub 或 nodejs.org 要開代理的，請使用者開啟代理再執行一次。
3. 跑完，把最後「裝好了」那一段原樣轉告使用者。

## 怎麼用

- **開啟**：點桌面上的「Vibe Learning」（Mac 的「應用程式」裡也有，可以拖到程式塢；Windows 的「開始」功能表裡也有，按右鍵可以釘選到工作列），或者在 Claude Code 裡打 `/vibe-learning`。
- **學**：在首頁寫一句想學的東西，按 Enter。有先後的事，圖會分幾頁，點「下一步」往下翻。
- **追問**：哪一段沒看懂，用滑鼠選中它，點「問 Claude」。
- **複述**：滑鼠移到回答上，點右上角的複述圖示，用自己的話講一遍。

## 要知道的

- **花的是你 Claude Code 的額度**。每個回答都用 Opus 認真想，一個回答一般要一兩分鐘，比平時聊天花得多。
- **學習記錄**存在 `~/.vibe-learning/`，只在你的電腦上。
- **AI 能碰什麼**：能上網查資料；只讀得到每個學習專案自己的資料夾；只能往專案的 `files/` 裡存東西；不能執行命令。想讓它講你電腦上的程式碼、軟體，在 Claude Code 裡說「讓 Vibe Learning 能讀我電腦上的檔案」（會先跟你說清楚風險）。
- 支援 Mac 和 Windows 10／11，頁面和回答都是中文。

## 更新和解除安裝

- **更新**：在 Claude Code 裡說「更新 Vibe Learning」，或者再執行一次上面那行安裝命令。學習記錄不動。
- **解除安裝**：在 Claude Code 裡說「解除安裝 Vibe Learning」。

## 想用 Codex 或別的 AI

現在只支援 Claude Code。整個程式只有一處在呼叫 Claude：`serve.mjs` 裡的 `startAgent()`。想換成 Codex 或別的命令列 AI，把這個倉庫交給你的 AI，讓它先讀 `AGENTS.md` 的「換成別的 AI」，照著改這一個函式就行。

## 它是怎麼運轉的

```
瀏覽器裡的頁面  ⇄  serve.mjs（本機的小服務，127.0.0.1:4178）  ⇄  claude -p（你自己的 Claude Code）
                         │
                  ~/.vibe-learning/<專案>/：問答、資料
```

頁面把問題和這一頁的來龍去脈發給本機的小服務，小服務呼叫你電腦上的 Claude Code，回答邊寫邊傳回頁面，頁面邊收邊畫。回答的格式和畫圖的規矩在 `answer-spec.md`，設計為什麼是現在這樣在 `docs/design.md`，改它之前先讀 `AGENTS.md`。

## 協議

[MIT](LICENSE)。頁面用到的開源庫（marked、DOMPurify、KaTeX）和它們的協議見 [`vendor/`](vendor/README.md)。
