-- menu.lua：選單（戰鬥指令、招式、背包、是／否……）
--
-- 用法：
--   local m = menu_new({ items = { "戰鬥", "野伴", "背包", "逃跑" }, cols = 2, x = 180, y = 184 })
--   _update 裡：local r = menu_update(m)
--     r == nil：還在選
--     r >= 1  ：選了第 r 項（按 A）
--     r == 0  ：取消（按 B；cancel = false 的選單按 B 沒反應）
--   _draw 裡：menu_draw(m)
--
-- 每個選單是一個獨立的表格，畫面上可以同時有好幾個（例如戰鬥指令＋招式清單）。

local ROW_H = 16      -- 一行的高度（字高 14 + 間隔 2）
local PAD = 9         -- 框到內容的距離
local CURSOR_W = 10   -- 游標佔的寬度（小三角形 4 像素 + 間隔）
local COL_GAP = 12    -- 兩欄之間的距離

-- opts：items（選項文字的陣列）、cols（幾欄，預設 1）、x、y（框的左上角）、
--       cancel（按 B 能不能取消，預設 true）、index（游標一開始在第幾項，預設 1）、
--       max_rows（最多顯示幾列，超過就捲動；預設是從 y 到畫面底部放得下的列數）
--
-- 捲動（2026-12-09 總檢查）：背包、商店的「賣」項目一多就跑出畫面或被說明框蓋住。
-- 做法：只畫 top 開始的 max_rows 列，游標移出可見範圍時 top 跟著移；上下還有東西時畫小三角形提示
function menu_new(opts)
  local m = {
    items = opts.items,
    cols = opts.cols or 1,
    x = opts.x, y = opts.y,
    cancel = opts.cancel ~= false,
    index = opts.index or 1,
    top = 0,                -- 可見範圍的第一列（從 0 數）
  }
  -- 每一格的寬度 = 最長的選項 + 游標
  local widest = 0
  for _, s in ipairs(m.items) do widest = math.max(widest, textw(s)) end
  m.cell_w = CURSOR_W + widest
  m.rows = (#m.items + m.cols - 1) // m.cols          -- 無條件進位：5 項 2 欄 = 3 列
  -- 放得下幾列：沒指定就算到畫面底部（留 4 像素）
  m.max_rows = opts.max_rows or math.max(1, (SCREEN_H - 4 - m.y - PAD * 2 + 2) // ROW_H)
  m.vis = math.min(m.rows, m.max_rows)                -- 實際畫幾列
  m.w = PAD * 2 + m.cols * m.cell_w + (m.cols - 1) * COL_GAP
  m.h = PAD * 2 + m.vis * ROW_H - 2
  menu_scroll(m)
  return m
end

-- 讓游標所在的那一列在可見範圍裡
function menu_scroll(m)
  local row = (m.index - 1) // m.cols
  if row < m.top then m.top = row end
  if row >= m.top + m.vis then m.top = row - m.vis + 1 end
end

-- 第 i 項畫在框裡的第幾列（從 0 數）；不在可見範圍回傳 nil。給在選單旁邊多畫東西的畫面用（例如價錢）
function menu_row_of(m, i)
  local r = (i - 1) // m.cols - m.top
  if r < 0 or r >= m.vis then return nil end
  return r
end

-- 第 i 項在第幾列、第幾欄（從 0 數）
local function cell(m, i)
  return (i - 1) // m.cols, (i - 1) % m.cols
end

function menu_update(m)
  local row, col = cell(m, m.index)
  local new_row, new_col = row, col
  if pressed_repeat(UP)    then new_row = row - 1 end
  if pressed_repeat(DOWN)  then new_row = row + 1 end
  if pressed_repeat(LEFT)  then new_col = col - 1 end
  if pressed_repeat(RIGHT) then new_col = col + 1 end

  -- 移到的位置要在範圍內、而且那一格有選項（最後一列可能沒排滿）；不行就不動
  local i = new_row * m.cols + new_col + 1
  if new_row >= 0 and new_col >= 0 and new_col < m.cols and i >= 1 and i <= #m.items then
    if i ~= m.index then snd("cursor") end
    m.index = i
    menu_scroll(m)
  end

  if pressed(A) then snd("select") return m.index end
  if pressed(B) and m.cancel then snd("cancel") return 0 end
  return nil
end

function menu_draw(m)
  camera()
  ui_box(m.x, m.y, m.w, m.h)
  for i, s in ipairs(m.items) do
    local row, col = cell(m, i)
    row = row - m.top
    if row >= 0 and row < m.vis then
      local x = m.x + PAD + col * (m.cell_w + COL_GAP)
      local y = m.y + PAD + row * ROW_H
      if i == m.index then ui_arrow_right(x, y + 4, 0) end
      text(s, x + CURSOR_W, y, 0)
    end
  end
  -- 上面、下面還有沒畫出來的項目：框的右上、右下畫小三角形
  if m.top > 0 then
    for i = 0, 3 do rect(m.x + m.w - 14 + i, m.y + 6 - i, 7 - i * 2, 1, 5) end
  end
  if m.top + m.vis < m.rows then ui_arrow_down(m.x + m.w - 14, m.y + m.h - 8, 5) end
end
