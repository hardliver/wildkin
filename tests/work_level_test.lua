-- work_level_test.lua：Lv20 以上工作等級 +1，最高 3（W81）
do
  local a = kin_new("01", 19)   -- 芽角羊：種田 1（看 species.json）
  local w = next(DATA.species["01"].work)
  local base = DATA.species["01"].work[w]
  assert(kin_work_level(a, w) == base, "Lv19 是種類本來的工作等級")
  a.level = 20
  assert(kin_work_level(a, w) == math.min(base + 1, 3), "Lv20 工作 +1")
  assert(kin_work_level(a, "no_such_work") == 0, "不會的工作還是 0（不會因為等級變成會）")
  -- 已經 3 的不會超過 3
  for no, sp in pairs(DATA.species) do
    for wk, lv in pairs(sp.work or {}) do
      local k = kin_new(no, 50)
      assert(kin_work_level(k, wk) <= 3, "工作等級最高 3")
    end
  end
  print("ok: 工作等級 Lv20 +1")
end
