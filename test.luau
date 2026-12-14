--!strict
-- Lune test runner: `lune run test`. Every spec is a table of named cases;
-- a case passes unless it errors. A new spec file needs one line below.

local process = require("@lune/process")

local specs = {
	require("./tests/FightData.spec"),
	require("./tests/FighterFSM.spec"),
	require("./tests/HitResolver.spec"),
	require("./tests/InputBuffer.spec"),
	require("./tests/DealerAnims.spec"),
	require("./tests/CasinoData.spec"),
	require("./tests/CustomAnims.spec"),
}

local failures = 0
local passed = 0

for _, spec in specs do
	for name, case in spec do
		local ok, err = pcall(case)
		if ok then
			passed += 1
			print(("PASS  %s"):format(name))
		else
			failures += 1
			print(("FAIL  %s\n      %s"):format(name, tostring(err)))
		end
	end
end

print(("\n%d passed, %d failed"):format(passed, failures))
if failures > 0 then
	process.exit(1)
end
