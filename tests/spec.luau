-- Runs one spec file: lune run tests/spec <unit/name | integration/name>
local process = require("@lune/process")
local Test = require("./harness/Test")
local name = process.args[1] or error("usage: lune run tests/spec unit/capture")
local spec = require("./" .. name .. ".spec")
local _, failed = Test.run(name, spec)
process.exit(if #failed > 0 then 1 else 0)
