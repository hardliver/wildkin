-- ranch_test.lua：牧場（2026-12-09 總檢查）
--   存檔失敗不能讓遊戲停掉；牧場、隊伍、設施都滿的時候，存檔要放得進 16 KB；野外技能的提示要指到牧場

do
  local saved = { party, RANCH, FACILITY, FLAGS, SAVE_SLOT, BAG, DEX }
  dbg_chapter(5, "01")
  SAVE_SLOT = 1

  -- 最滿的情況：隊伍 6、牧場 RANCH_MAX、營地 6 塊空地各 3 隻在工作（等級 50、4 招）
  local nos = {}
  for no in pairs(DATA.species) do nos[#nos + 1] = no end
  table.sort(nos)
  local function big(i) return kin_new(nos[i % #nos + 1], 50) end
  party, RANCH = {}, {}
  for i = 1, 6 do party[i] = big(i) end
  for i = 1, RANCH_MAX do RANCH[i] = big(i) end
  FACILITY = {}
  for i = 1, 6 do FACILITY["camp:" .. i .. ":1"] = { kind = "lumber", workers = { big(i), big(i + 1), big(i + 2) }, acc = { wood = 47 } } end
  for i, k in ipairs(party) do k.shiny = (i % 2 == 0) or nil end
  for no in pairs(DATA.species) do dex_caught(no) end
  for key in pairs(DATA.items) do BAG[key] = 99 end
  assert(game_save(), "最滿的時候也要存得進去（16 KB）")
  assert(ranch_full(), "隊伍 6、牧場 " .. RANCH_MAX .. " 隻：滿了")

  -- 存檔太大：回傳 false，不能讓遊戲停掉
  for i = 1, 150 do RANCH[#RANCH + 1] = big(i) end
  local ok = game_save()
  assert(ok == false, "存檔超過 16 KB 時要回傳 false")

  -- 野外技能的提示：會發電的在牧場 → 叫玩家到牧場的柵欄帶
  party = { kin_new("05", 30) }
  RANCH = { kin_new("10", 20) }
  FACILITY = {}
  local hint = field_skill_hint("power")
  assert(hint and hint:find("牧場的柵欄"), "提示要說到牧場的柵欄：" .. tostring(hint))

  -- 營地地圖要有牧場的柵欄
  local found = false
  for _, o in ipairs(MAPOBJ.camp) do if o.type == "ranch" then found = true end end
  assert(found, "營地要有牧場的柵欄（type = ranch）")

  party, RANCH, FACILITY, FLAGS, SAVE_SLOT, BAG, DEX = table.unpack(saved)
  print("ok: 牧場")
end
