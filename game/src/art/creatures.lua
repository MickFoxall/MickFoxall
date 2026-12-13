-- Procedural "big" sprites for battles: the query creature and Bella's back view.

local M = {}

-- 40x40 Tax-Code Gremlin
function M.gremlin(p)
  local body, shade, hi = "#2cc4b5", "#1d8f86", "#7fe8dc"
  -- ears
  p:poly({ 9, 20, 2, 6, 15, 15 }, body)
  p:poly({ 31, 20, 38, 6, 25, 15 }, body)
  p:poly({ 9, 18, 5, 10, 13, 15 }, "#c637c9")
  p:poly({ 31, 18, 35, 10, 27, 15 }, "#c637c9")
  -- feet
  p:ellipse(13, 35, 5, 3, shade)
  p:ellipse(27, 35, 5, 3, shade)
  -- body
  p:ellipse(20, 24, 14, 12, body)
  p:ellipse(20, 29, 12, 6, shade)
  p:ellipse(20, 27, 9, 6, "#5fd6c9")
  p:ellipse(15, 17, 4, 2, hi)
  -- spots
  p:ellipse(9, 26, 1.6, 1.6, "#c637c9")
  p:ellipse(31, 25, 1.6, 1.6, "#c637c9")
  p:ellipse(27, 31, 1.2, 1.2, "#c637c9")
  -- eyes
  p:ellipse(14.5, 21, 4.5, 5, "#ffffff")
  p:ellipse(25.5, 21, 4.5, 5, "#ffffff")
  p:ellipse(16, 22, 2.2, 2.6, "#0a0818")
  p:ellipse(27, 22, 2.2, 2.6, "#0a0818")
  p:px(15, 20, "#ffffff"); p:px(26, 20, "#ffffff")
  -- brows (cheeky)
  p:hline(10, 15, 15, "#0a0818"); p:px(16, 16, "#0a0818")
  p:hline(25, 30, 15, "#0a0818"); p:px(24, 16, "#0a0818")
  -- grin + fangs
  p:hline(14, 26, 29, "#0a0818")
  p:px(13, 28, "#0a0818"); p:px(27, 28, "#0a0818")
  p:px(16, 30, "#ffffff"); p:px(23, 30, "#ffffff")
  -- the tax code card it clutches
  p:rect(28, 26, 11, 8, "#0a0818")
  p:rect(29, 27, 9, 6, "#f4f0ff")
  p:hline(30, 36, 28, "#6e6894")
  p:hline(30, 34, 30, "#6e6894")
  p:rect(35, 30, 2, 2, "#d6405a")
  -- claw over card
  p:ellipse(29, 31, 2, 2, body)
  p:outline("#0a0818")
end

-- 48x40 Bella, seen from behind (battle)
function M.bisonBack(p)
  local furD, fur, mane, maneHi = "#2e1a36", "#4a2c4f", "#6e3d66", "#8a5282"
  local horn, hornD = "#efe3cf", "#bfae94"
  -- body (lower, darker) with a shaggy hem
  p:ellipse(24, 33, 22, 8, furD)
  for x = 3, 45, 3 do p:ellipse(x, 37 + (x % 2), 1.6, 2.4, furD) end
  -- shoulder hump (mane)
  p:ellipse(24, 25, 17, 10, fur)
  p:ellipse(24, 23, 14, 8, mane)
  -- ears + horns
  p:ellipse(12, 14, 3.5, 2.2, furD)
  p:ellipse(36, 14, 3.5, 2.2, furD)
  p:line(15, 11, 8, 8, 2.2, horn)
  p:line(8, 8, 6, 2, 1.5, horn)
  p:px(6, 0, hornD); p:px(6, 1, hornD); p:px(9, 9, hornD); p:px(10, 10, hornD)
  p:line(33, 11, 40, 8, 2.2, horn)
  p:line(40, 8, 42, 2, 1.5, horn)
  p:px(42, 0, hornD); p:px(42, 1, hornD); p:px(39, 9, hornD); p:px(38, 10, hornD)
  -- back of the head
  p:ellipse(24, 13, 10, 8, mane)
  p:ellipse(24, 10, 7, 4, maneHi)
  -- shaggy strokes
  for i = 0, 9 do
    local x = 12 + i * 2.7
    p:line(x, 17 + (i % 2), x + 1, 23 + (i % 3), 0.5, maneHi)
  end
  for i = 0, 6 do
    local x = 15 + i * 3
    p:line(x, 6 + (i % 2), x, 10, 0.5, "#9a6292")
  end
  -- sunglasses arms hooked over the ears
  p:hline(11, 15, 13, "#f05cc8")
  p:hline(33, 37, 13, "#f05cc8")
  p:px(10, 14, "#f05cc8"); p:px(38, 14, "#f05cc8")
  -- powder
  p:speckle(2, 4, 44, 36, "#c637c9", 0.025, true)
  p:speckle(2, 4, 44, 36, "#d6405a", 0.015, true)
  p:speckle(8, 4, 32, 20, "#f0b3e6", 0.01, true)
  p:outline("#0a0818")
end

return M
