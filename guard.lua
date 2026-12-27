-- The resource only runs under its original name.
local NAME = '6bl1nd9_ppshop'
local current = GetCurrentResourceName()
NameIsValid = current == NAME

if not NameIsValid and IsDuplicityVersion() then
    print(("^1[ppshop] This resource was renamed to '%s'. Rename the folder back to '%s', the shop will not start until then.^7"):format(current, NAME))
    CreateThread(function()
        Wait(0)
        StopResource(current)
    end)
end
