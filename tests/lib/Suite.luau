--!strict
-- A tiny test runner. `test` must pass. `knownBug` documents a bug from
-- docs/production/bugs.md that is still open: it may fail without failing the run,
-- and the run says so when it starts passing, so the entry can be closed.

local Suite = { passed = 0, failed = 0, open = 0, fixed = 0 }

local function attempt(body: () -> ()): (boolean, string)
	local ok, message = xpcall(body, function(err)
		return tostring(err)
	end)
	return ok, tostring(message)
end

function Suite.test(name: string, body: () -> ())
	local ok, message = attempt(body)
	if ok then
		Suite.passed += 1
		print(`  pass   {name}`)
	else
		Suite.failed += 1
		print(`  FAIL   {name}\n         {message}`)
	end
end

function Suite.knownBug(id: string, name: string, body: () -> ())
	local ok, message = attempt(body)
	if ok then
		Suite.fixed += 1
		print(`  FIXED  {id} {name}\n         Change knownBug to test, and close {id} in docs/production/bugs.md`)
	else
		Suite.open += 1
		print(`  open   {id} {name}\n         {message}`)
	end
end

function Suite.equal(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(`{what}: expected {expected}, got {actual}`, 2)
	end
end

function Suite.near(actual: number, expected: number, tolerance: number, what: string)
	if math.abs(actual - expected) > tolerance then
		error(string.format("%s: expected %.3f (+/- %.3f), got %.3f", what, expected, tolerance, actual), 2)
	end
end

function Suite.noErrors(world: any)
	if #world.errors > 0 then
		error(`{#world.errors} server error(s), first: {world.errors[1]}`, 2)
	end
end

return Suite
