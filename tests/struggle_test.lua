-- struggle_test.lua：掙扎（2026-12-09 總檢查）
--   雙方四招的次數都用完：以前每回合只有「次數用完了」，戰鬥永遠不會結束

do
  local a, b = kin_new("12", 20), kin_new("12", 20)   -- 礫殼犰狳對礫殼犰狳（防禦高，最拖）
  for _, m in ipairs(a.moves) do m.pp = 0 end
  for _, m in ipairs(b.moves) do m.pp = 0 end
  local bt = battle_new({ a }, { b }, { trainer = "測試" })
  assert(battle_must_struggle(a), "四招都沒次數：要掙扎")
  local turns, recoil = 0, false
  while not bt.over and turns < 200 do
    turns = turns + 1
    for _, e in ipairs(battle_step(bt, { kind = "move", index = 0 }, battle_ai(bt, 2))) do
      if e.kind == "recoil" then recoil = true end
      if e.kind == "use" then assert(e.move == "struggle", "沒次數時對手也要掙扎") end
    end
  end
  assert(bt.over, "雙方都掙扎，戰鬥要在 200 回合內結束（跑了 " .. turns .. " 回合）")
  assert(recoil, "掙扎要有反作用力")
  for _, m in ipairs(a.moves) do assert(m.pp == 0, "掙扎不扣次數、也不會變成負的") end
  print("ok: 掙扎（" .. turns .. " 回合結束）")
end
