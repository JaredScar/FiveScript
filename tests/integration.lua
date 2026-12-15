-- Resource watcher: two user resources load together, and stopping one leaves the other.

FSS_TestFiles.pack_a = {
    ["scripts/a.fss"] = [[
on player command "packa":
    set global {pack} to "a"
on custom event "packs":
    set global {seen_a} to 1
]],
}
FSS_TestFiles.pack_b = {
    ["scripts/b.fss"] = [[
on player command "packb":
    set global {pack} to "b"
on custom event "packs":
    set global {seen_b} to 1
]],
}
FSS_TestMeta.pack_a = { "scripts/a.fss" }
FSS_TestMeta.pack_b = { "scripts/b.fss" }
FSS_TestResourceList = { "fivescript", "pack_a", "pack_b" }
FSS_TestState.fivescript = "started"
FSS_TestState.pack_a = "started"
FSS_TestState.pack_b = "started"

TriggerEvent("onResourceStart", "fivescript")

FiveScript_Globals.pack = nil
FiveScript_Globals.seen_a = nil
FiveScript_Globals.seen_b = nil
FSS_TestGameTimer = 90000
FSS_Invoke("packa", 1, {})
FSS_Invoke("packb", 1, {})
TriggerEvent("fivescript:custom:packs")

FSS_Check("watcher loads two resources", FiveScript_Globals.seen_a == 1 and FiveScript_Globals.seen_b == 1)
FSS_Check("watcher registers both commands", FSS_TestCommands.packa ~= nil and FSS_TestCommands.packb ~= nil)

TriggerEvent("onResourceStop", "pack_a")
FiveScript_Globals.pack = "none"
FiveScript_Globals.seen_a = 0
FiveScript_Globals.seen_b = 0
FSS_TestGameTimer = 99000
FSS_Invoke("packa", 1, {})
FSS_Invoke("packb", 1, {})
TriggerEvent("fivescript:custom:packs")

FSS_Check("stopping one watched resource keeps the other",
    FiveScript_Globals.pack == "b" and FiveScript_Globals.seen_a == 0 and FiveScript_Globals.seen_b == 1,
    tostring(FiveScript_Globals.pack) .. "/" .. tostring(FiveScript_Globals.seen_a) .. "/" .. tostring(FiveScript_Globals.seen_b))

print(string.format("FSS_RESULT passed=%d failed=%d", FSS_PASS, FSS_FAIL))
