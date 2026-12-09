// check_data.mjs — 檢查 data/*.json 彼此對得上（make check 用）
//
// 資料檔是手改的（之後用 Studio 的資料表編輯器），容易打錯字：
// 招式名稱拼錯、遭遇表寫了不存在的野伴……這些錯誤要到遊戲跑到那裡才會出事。
// 這支程式一次檢查全部，錯誤列出來、結束代碼 1。
//
// 用法：node tools/check_data.mjs

import fs from "fs";

const read = (name) => JSON.parse(fs.readFileSync(`data/${name}.json`, "utf8"));
const types = read("types"), moves = read("moves"), species = read("species");
const trainers = read("trainers"), items = read("items");
const encounters = read("encounters"), work = read("work"), facilities = read("facilities"), recipes = read("recipes");
const errors = [];
const err = (msg) => errors.push(msg);
const isInt = (v) => Number.isInteger(v);
const STATS = ["hp", "atk", "def", "spd"];

// 屬性相剋表
for (const [atk, row] of Object.entries(types.chart)) {
  if (!(atk in types.names)) err(`types.json：相剋表的「${atk}」不是屬性`);
  for (const [def, v] of Object.entries(row)) {
    if (!(def in types.names)) err(`types.json：相剋表 ${atk} → 「${def}」不是屬性`);
    if (![0, 1, 2, 4].includes(v)) err(`types.json：相剋表 ${atk} → ${def} 是 ${v}，只能是 0、1、2、4`);
  }
}

// 招式
for (const [key, m] of Object.entries(moves)) {
  const at = `moves.json 的 ${key}（${m.name}）`;
  if (!m.name) err(`${at}：沒有 name`);
  if (!(m.type in types.names)) err(`${at}：屬性「${m.type}」不存在`);
  if (!isInt(m.power) || m.power < 0) err(`${at}：power 要是 0 以上的整數`);
  if (!isInt(m.accuracy) || m.accuracy < 0 || m.accuracy > 100) err(`${at}：accuracy 要是 0–100（0 = 必定命中）`);
  if (!isInt(m.pp) || m.pp < 1) err(`${at}：pp 要是 1 以上的整數`);
  const e = m.effect;
  if (e) {
    if (!["first", "stat", "drain", "status", "recoil"].includes(e.kind)) err(`${at}：effect.kind「${e.kind}」不認得`);
    if (e.kind === "stat") {
      if (!["foe", "self"].includes(e.target)) err(`${at}：effect.target 要是 foe 或 self`);
      if (!["atk", "def", "spd"].includes(e.stat)) err(`${at}：effect.stat 要是 atk、def、spd`);
      if (!isInt(e.stages) || e.stages === 0 || Math.abs(e.stages) > 3) err(`${at}：effect.stages 要是 −3～+3（不是 0）`);
    }
    if (e.kind === "status") {
      if (!["burn", "paralyze", "sleep"].includes(e.status)) err(`${at}：effect.status 要是 burn、paralyze、sleep`);
      if (!isInt(e.chance) || e.chance < 1 || e.chance > 100) err(`${at}：effect.chance 要是 1–100`);
    }
  }
  if (m.power === 0 && !e) err(`${at}：不造成傷害的招式一定要有 effect`);
}

// 戰鬥圖有幾格：直接讀 PNG 檔頭的寬度（第 16–19 byte）
const pngWidth = (f) => fs.readFileSync(f).readUInt32BE(16);
const frontCount = pngWidth("assets/art/kin_front.png") / 64, backCount = pngWidth("assets/art/kin_back.png") / 32;
const spriteUsed = {};

// 野伴
for (const [no, s] of Object.entries(species)) {
  const at = `species.json 的 ${no}（${s.name}）`;
  if (!/^\d\d$/.test(no)) err(`${at}：編號要是兩位數字，例如 "07"`);
  if (!(s.type in types.names)) err(`${at}：屬性「${s.type}」不存在`);
  for (const k of STATS) if (!isInt(s.base?.[k]) || s.base[k] < 1) err(`${at}：base.${k} 要是正整數`);
  if (!isInt(s.sprite) || s.sprite < 0 || s.sprite >= frontCount || s.sprite >= backCount)
    err(`${at}：sprite 要是 0–${Math.min(frontCount, backCount) - 1}（kin_front.png／kin_back.png 的第幾格）`);
  else if (spriteUsed[s.sprite]) err(`${at}：sprite ${s.sprite} 已經給 ${spriteUsed[s.sprite]} 用了`);
  else spriteUsed[s.sprite] = no;
  if (!isInt(s.catch) || s.catch < 1 || s.catch > 255) err(`${at}：catch 要是 1–255`);
  if (s.evolve !== undefined) {
    if (!(s.evolve.to in species)) err(`${at}：evolve.to「${s.evolve.to}」不在 species.json`);
    if (!isInt(s.evolve.level) || s.evolve.level < 2 || s.evolve.level > 50) err(`${at}：evolve.level 要是 2–50`);
  }
  if (!isInt(s.exp) || s.exp < 1) err(`${at}：exp 要是正整數`);
  for (const [w, lv] of Object.entries(s.work || {})) {
    if (!(w in work)) err(`${at}：工作特性「${w}」不在 work.json`);
    if (!isInt(lv) || lv < 1 || lv > 3) err(`${at}：工作 ${w} 的等級要是 1–3`);
  }
  if (!Array.isArray(s.learn) || s.learn.length === 0) err(`${at}：learn 至少要有一招`);
  else {
    if (s.learn[0][0] !== 1) err(`${at}：第 1 級一定要會至少一招`);
    let last = 0;
    for (const [lv, mv] of s.learn) {
      if (!(mv in moves)) err(`${at}：學會的招式「${mv}」不在 moves.json`);
      if (!isInt(lv) || lv < last) err(`${at}：learn 要依等級由小到大排`);
      last = lv;
    }
  }
}

// 遭遇表
for (const [area, t] of Object.entries(encounters)) {
  const at = `encounters.json 的 ${area}`;
  if (!isInt(t.rate) || t.rate < 0 || t.rate > 255) err(`${at}：rate 要是 0–255`);
  for (const e of t.list) {
    if (!(e.species in species)) err(`${at}：野伴「${e.species}」不在 species.json`);
    if (!isInt(e.min) || !isInt(e.max) || e.min < 1 || e.max < e.min || e.max > 50) err(`${at} 的 ${e.species}：等級要 1 ≤ min ≤ max ≤ 50`);
    // weight 可以是 0（只在某些時段出現，例如搧火蝠只在傍晚、晚上）：這時 times 裡至少要有一個大於 0
    if (!isInt(e.weight) || e.weight < 0) err(`${at} 的 ${e.species}：weight 要是 0 以上的整數`);
    else if (e.weight === 0 && !Object.values(e.times || {}).some((v) => v > 0)) err(`${at} 的 ${e.species}：weight 是 0，times 裡又沒有大於 0 的時段，永遠不會出現`);
    // W64c：時段權重、季節倍率（clock.lua 的代號）
    for (const [k, v] of Object.entries(e.times || {})) {
      if (!['morning', 'day', 'evening', 'night'].includes(k)) err(`${at} 的 ${e.species}：times 的 ${k} 不是時段（morning/day/evening/night）`);
      if (!isInt(v) || v < 0) err(`${at} 的 ${e.species}：times.${k} 要是 0 以上的整數`);
    }
    for (const [k, v] of Object.entries(e.seasons || {})) {
      if (!['spring', 'summer', 'autumn', 'winter'].includes(k)) err(`${at} 的 ${e.species}：seasons 的 ${k} 不是季節`);
      if (!isInt(v) || v < 0) err(`${at} 的 ${e.species}：seasons.${k} 要是 0 以上的整數`);
    }
  }
}

// 設施（W44）：facilities.png 第 0 格是空地，sprite 從 1 開始
const facilityCount = pngWidth("assets/art/facilities.png") / 32;
for (const [key, f] of Object.entries(facilities)) {
  const at = `facilities.json 的 ${key}（${f.name}）`;
  if (!f.name) err(`${at}：沒有 name`);
  if (!isInt(f.sort)) err(`${at}：sort 要是整數`);
  if (!(f.work in work)) err(`${at}：工作「${f.work}」不在 work.json`);
  if (!isInt(f.sprite) || f.sprite < 1 || f.sprite >= facilityCount) err(`${at}：sprite 要是 1–${facilityCount - 1}（facilities.png 的第幾格；第 0 格是空地）`);
  if (!f.desc) err(`${at}：沒有 desc`);
  for (const field of ["cost", "output"]) {
    const t = f[field];
    if (!t || typeof t !== "object") { err(`${at}：沒有 ${field}`); continue; }
    for (const [item, n] of Object.entries(t)) {
      if (!(item in items)) err(`${at}：${field} 的「${item}」不在 items.json`);
      else if (items[item].kind !== "material") err(`${at}：${field} 的「${item}」不是材料`);
      if (!isInt(n) || n < 1) err(`${at}：${field}.${item} 要是正整數`);
    }
  }
  if (f.cost && Object.keys(f.cost).length === 0) err(`${at}：cost 至少要一樣材料`);
  // W68：input（每做一個要用掉的材料，可以省略）、unlock（要哪個旗標才能蓋，可以省略）
  for (const [item, n] of Object.entries(f.input || {})) {
    if (!(item in items)) err(`${at}：input 的「${item}」不在 items.json`);
    if (!isInt(n) || n < 1) err(`${at}：input.${item} 要是正整數`);
  }
  if (f.unlock !== undefined && typeof f.unlock !== "string") err(`${at}：unlock 要是旗標名稱（字串）`);
}

// 配方（W47）
for (const [key, r] of Object.entries(recipes)) {
  const at = `recipes.json 的 ${key}`;
  if (!(r.item in items)) err(`${at}：做出來的「${r.item}」不在 items.json`);
  if (!isInt(r.amount) || r.amount < 1) err(`${at}：amount 要是正整數`);
  if (!isInt(r.sort)) err(`${at}：sort 要是整數`);
  if (!r.cost || Object.keys(r.cost).length === 0) err(`${at}：cost 至少要一樣材料`);
  for (const [item, n] of Object.entries(r.cost || {})) {
    if (!(item in items)) err(`${at}：材料「${item}」不在 items.json`);
    if (!isInt(n) || n < 1) err(`${at}：cost.${item} 要是正整數`);
    if (item === r.item) err(`${at}：材料不能是自己`);
  }
  if (r.unlock !== undefined && typeof r.unlock !== "string") err(`${at}：unlock 要是劇情旗標的名字`);
}

// 訓練家
for (const [id, t] of Object.entries(trainers)) {
  const at = `trainers.json 的 ${id}`;
  if (typeof t.name !== "string" || !t.name) err(`${at}：要有 name`);
  for (const k of ["intro", "win", "after"]) if (typeof t[k] !== "string") err(`${at}：要有 ${k}（台詞）`);
  if (!isInt(t.sight) || t.sight < 0 || t.sight > 8) err(`${at}：sight 要是 0–8（往面向看幾格）`);
  if (!isInt(t.notice) || t.notice < 0 || t.notice > 3) err(`${at}：notice 要是 0–3（靠近幾格內一定發現）`);
  if (!Array.isArray(t.party) || t.party.length < 1 || t.party.length > 6) err(`${at}：party 要有 1–6 隻`);
  else for (const p of t.party) {
    if (p.species !== "rival" && !(p.species in species)) err(`${at}：野伴「${p.species}」不在 species.json（"rival" = 剋制主角初始野伴的那一隻）`);
    if (!isInt(p.level) || p.level < 1 || p.level > 50) err(`${at}：等級要 1–50`);
  }
  if (t.gift !== undefined && !(t.gift in items)) err(`${at}：gift「${t.gift}」不在 items.json`);
  if (t.bye !== undefined && typeof t.bye !== "string") err(`${at}：bye 要是台詞`);
  for (const k of ["reply", "intro2"]) if (t[k] !== undefined && typeof t[k] !== "string") err(`${at}：${k} 要是台詞`);
  if (t.money !== undefined && (!isInt(t.money) || t.money < 0)) err(`${at}：money 要是 0 以上的整數`);
}

// 道具
const sorts = {};
for (const [id, it] of Object.entries(items)) {
  const at = `items.json 的 ${id}`;
  if (typeof it.name !== "string" || typeof it.desc !== "string") err(`${at}：要有 name、desc`);
  if (!["heal", "ball", "material", "key"].includes(it.kind)) err(`${at}：kind 只能是 heal、ball、material、key（重要物品）`);
  if (it.kind === "heal" && (!isInt(it.amount) || it.amount < 1)) err(`${at}：heal 要有 amount（正整數）`);
  if (it.kind === "ball" && (!isInt(it.rate) || it.rate < 1)) err(`${at}：ball 要有 rate（倍率，100 = 一般）`);
  if (!isInt(it.price) || it.price < 0) err(`${at}：price 要是 0 以上的整數`);
  if (!isInt(it.sort)) err(`${at}：sort（背包裡的順序）要是整數`);
  else if (sorts[it.sort]) err(`${at}：sort ${it.sort} 和 ${sorts[it.sort]} 重複`); else sorts[it.sort] = id;
}

// 聲音（W77）：程式裡 snd("名字")、play_music("名字") 和 MUSIC_OF_MAP 用到的名字，audio/sfx.json 裡都要有
const sound = JSON.parse(fs.readFileSync("audio/sfx.json", "utf8"));
for (const f of fs.readdirSync("src").filter((f) => f.endsWith(".lua"))) {
  const code = fs.readFileSync(`src/${f}`, "utf8");
  for (const m of code.matchAll(/\bsnd\("([A-Za-z_0-9]+)"\)/g))
    if (!(m[1] in sound.sfx)) err(`src/${f}：音效「${m[1]}」不在 audio/sfx.json`);
  // 招式的聲音是 "move_" .. 屬性
  if (code.includes('snd("move_" ..'))
    for (const ty of Object.keys(types.names)) if (!(`move_${ty}` in sound.sfx)) err(`audio/sfx.json：少了屬性「${ty}」的招式音效 move_${ty}`);
  for (const m of code.matchAll(/\bplay_music\("([A-Za-z_0-9]+)"/g))
    if (!(m[1] in sound.music)) err(`src/${f}：音樂「${m[1]}」不在 audio/sfx.json`);
  const table = code.match(/MUSIC_OF_MAP = \{([^}]*)\}/);
  if (table) for (const m of table[1].matchAll(/= "([A-Za-z_0-9]+)"/g))
    if (!(m[1] in sound.music)) err(`src/${f}：MUSIC_OF_MAP 的音樂「${m[1]}」不在 audio/sfx.json`);
}

if (errors.length) {
  console.log(`資料檔有 ${errors.length} 個問題：`);
  for (const e of errors) console.log("  ✗ " + e);
  process.exit(1);
}

console.log(`✓ 資料檔：${Object.keys(species).length} 種野伴、${Object.keys(moves).length} 招、${Object.keys(encounters).length} 張遭遇表、${Object.keys(trainers).length} 位訓練家、${Object.keys(items).length} 種道具、${Object.keys(facilities).length} 種設施、${Object.keys(recipes).length} 個配方，彼此都對得上`);
