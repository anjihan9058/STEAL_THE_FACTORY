# Types, lint, format, all tests and both place files. Takes about half a minute.
Set-Location $PSScriptRoot
lune run tools/build/check @args
exit $LASTEXITCODE
