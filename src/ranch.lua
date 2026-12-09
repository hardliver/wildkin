-- ranch.lua：營地的牧場（2026-12-09 總檢查）
--
-- 問題：以前牧場（RANCH）只進不出。隊伍滿了抓到的野伴、工廠救回來的野伴都住在牧場，
-- 但遊戲裡沒有把牠們帶回隊伍的地方；只能「派去設施再叫回來」，偏偏只會採礦、灌溉、搬運、偵察的野伴
-- 和雲根沒有設施可以派 → 永遠拿不出來。隊伍 6 隻都派不出去時，新抓的燈蛾直接進牧場，社長室的電梯就搭不上（卡關）。
-- 牧場也沒有上限、不能放生：抓到 100 隻左右，存檔會超過引擎一個欄位 16 KB 的上限。
--
-- 做法：
--   地圖物件 type = "ranch"（營地的柵欄，x、y 是左端，w 是幾格寬）。面對柵欄按 A → 牧場畫面：
--     左邊是隊伍、右邊是牧場（多的捲動），左右鍵換邊、上下選
--     隊伍的野伴：送去牧場（隊伍至少留一隻）
--     牧場的野伴：帶進隊伍（隊伍滿了 → 選一隻交換）、放生（問兩次，放了就沒了）
--   牧場最多 RANCH_MAX 隻：滿了而且隊伍也滿了，戰鬥中不能丟球（screens.lua 的背包會擋）
--
-- 為什麼是 50：一隻野伴存檔約 150 bytes，隊伍 6＋牧場 50＋設施工作的最多 15 隻，加上旗標、手冊、背包，
-- 大約 12 KB，離 16 KB 留了餘裕；主機 RAM 上每隻約 0.6～0.8 KB，50 隻約 35 KB，也還放得下。
-- 考慮過但沒用：存檔超過時自動丟掉最舊的野伴（玩家會莫名其妙少一隻）、改用兩個存檔欄位（讀寫都變複雜）。

RANCH = RANCH or {}
RANCH_MAX = 50

local fences = {}   -- 這張地圖的牧場柵欄：{ cx, cy, w }

function ranch_load()
  fences = {}
  for _, o in ipairs(world.objects) do
    if o.type == "ranch" then fences[#fences + 1] = { cx = o.x, cy = o.y, w = o.w or 1 } end
  end
end

-- 世界座標 (px, py) 這一點是不是牧場的柵欄
function ranch_at(px, py)
  local cx, cy = px // TILE, py // TILE
  for _, f in ipairs(fences) do
    if cy == f.cy and cx >= f.cx and cx < f.cx + f.w then return f end
  end
  return nil
end

-- 隊伍、牧場都滿了：不能再抓
function ranch_full()
  return #party >= 6 and #RANCH >= RANCH_MAX
end

-- 一行野伴：小圖示、名字、Lv。selected：游標在這一行；marked：交換時先選的那一隻（底色變灰）
local ROW_H = 22
local function kin_row(k, x, y, w, selected, marked)
  if marked then rect(x + 2, y - 3, w - 4, ROW_H - 2, 6) end
  if selected then ui_arrow_right(x + 4, y + 5, 0) end
  kin_icon_draw(k.no, x + 12, y, false, 0, true, k.shiny)
  text(kin_name(k), x + 32, y + 1, k.hp > 0 and 0 or 5)
  local lv = "Lv" .. k.level
  text(lv, x + w - 8 - textw(lv), y + 1, 5)
end

function ranch_open()
  local ROWS = 7          -- 牧場那一欄一次顯示幾隻
  local screen = { side = (#RANCH > 0) and 2 or 1, index = { 1, 1 }, top = 1, swap = nil, art = true }

  local function list(side) return side == 1 and party or RANCH end
  local function fix(self)   -- 清單變了（送走、帶回、放生）：游標不要指到不存在的位置
    for side = 1, 2 do
      local n = #list(side)
      self.index[side] = clamp(self.index[side], 1, math.max(n, 1))
    end
    if #RANCH == 0 then self.side = 1 end
    local i = self.index[2]
    if i < self.top then self.top = i end
    if i >= self.top + ROWS then self.top = i - ROWS + 1 end
    if self.top > math.max(#RANCH - ROWS + 1, 1) then self.top = math.max(#RANCH - ROWS + 1, 1) end
  end

  -- 牧場的第 r 隻和隊伍的第 p 隻交換
  local function swap(self, r, p)
    local k = RANCH[r]
    RANCH[r] = party[p]
    party[p] = k
    dialog_open(kin_name(k) .. "加入了隊伍。\n" .. kin_name(RANCH[r]) .. "回到牧場休息。")
  end

  local function party_action(self, i)
    local k = party[i]
    ui_small_menu({ "送去牧場", "能力", "取消" }, function(r)
      if r == 2 then summary_open(i) return end
      ui_pop()
      if #party <= 1 then dialog_open("隊伍裡至少要留一隻野伴。") return end
      if #RANCH >= RANCH_MAX then dialog_open("牧場滿了（最多 " .. RANCH_MAX .. " 隻）。") return end
      table.remove(party, i)
      RANCH[#RANCH + 1] = k
      fix(self)
      dialog_open(kin_name(k) .. "到牧場去了。")
    end)
  end

  local function ranch_action(self, i)
    local k = RANCH[i]
    ui_small_menu({ "帶進隊伍", "能力", "放生", "取消" }, function(r)
      if r == 2 then summary_open(i, RANCH) return end
      ui_pop()
      if r == 1 then
        if #party < 6 then
          table.remove(RANCH, i)
          party[#party + 1] = k
          fix(self)
          dialog_open(kin_name(k) .. "加入了隊伍！")
        else
          -- 隊伍滿了：換到左邊選一隻交換
          self.swap = i
          self.side = 1
        end
      elseif r == 3 then
        dialog_ask("要放生" .. kin_name(k) .. "嗎？\n牠會回到野外，不會再回來了。", { "放生", "不要" }, function(c)
          if c ~= 1 then return end
          table.remove(RANCH, i)
          fix(self)
          dialog_open(kin_name(k) .. "回頭看了" .. PLAYER_NAME .. "一眼，\n慢慢走進了草叢裡。")
        end)
      end
    end)
  end

  function screen.update(self)
    if pressed(B) then
      if self.swap then self.swap = nil; self.side = 2 return end
      ui_pop()
      return
    end
    if not self.swap then   -- 左：隊伍、右：牧場
      local want = pressed(LEFT) and 1 or (pressed(RIGHT) and 2 or nil)
      if want and want ~= self.side and #list(want) > 0 then self.side = want; snd("cursor") end
    end
    local n = #list(self.side)
    if n == 0 then return end
    local i = self.index[self.side]
    if pressed_repeat(UP) then i = (i - 2) % n + 1 end
    if pressed_repeat(DOWN) then i = i % n + 1 end
    if i ~= self.index[self.side] then snd("cursor") end
    self.index[self.side] = i
    fix(self)
    if not pressed(A) then return end
    snd("select")
    if self.swap then
      local r = self.swap
      self.swap = nil
      self.side = 2
      swap(self, r, i)
      return
    end
    if self.side == 1 then party_action(self, i) else ranch_action(self, i) end
  end

  function screen.draw(self)
    ui_box(4, 4, 312, 232)
    text("牧場", 14, 10, 0)
    local count = "牧場 " .. #RANCH .. "/" .. RANCH_MAX .. "　隊伍 " .. #party .. "/6"
    text(count, 306 - textw(count), 10, 5)
    rect(10, 27, 300, 1, 5)
    -- 左：隊伍
    local lx, rx, cw, y0 = 10, 162, 148, 34
    text("隊伍", lx + 12, y0, 5)
    for i, k in ipairs(party) do
      kin_row(k, lx, y0 + 18 + (i - 1) * ROW_H, cw, self.side == 1 and i == self.index[1], false)
    end
    -- 右：牧場（捲動）
    text("牧場", rx + 12, y0, 5)
    if #RANCH == 0 then text("（沒有野伴）", rx + 12, y0 + 19, 5) end
    for r = 0, ROWS - 1 do
      local i = self.top + r
      local k = RANCH[i]
      if not k then break end
      kin_row(k, rx, y0 + 18 + r * ROW_H, cw, self.side == 2 and i == self.index[2], self.swap == i)
    end
    if self.top > 1 then for j = 0, 3 do rect(rx + cw - 12 + j, y0 + 10 - j, 7 - j * 2, 1, 5) end end
    if self.top + ROWS - 1 < #RANCH then ui_arrow_down(rx + cw - 12, y0 + 18 + ROWS * ROW_H - 4, 5) end
    -- 下面：說明
    rect(10, 206, 300, 1, 5)
    local hint = self.swap and ("要和隊伍的哪一隻交換？（B 取消）") or "←→ 換邊　A 選　B 離開"
    text(hint, 14, 212, 0)
  end
  ui_push(screen)
end

function ranch_interact()
  ranch_open()
end
