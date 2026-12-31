local CATEGORY_NAME = "Metrostroi" 
-----------
----КГУ----
-----------
function ulx.kgu_force_false(calling_ply, link)
    local link_safe = link 

    if link_safe == "" then
        ULib.tsayError( calling_ply, "You have not specified a signal!", true ) 
        return
    end
    if Metrostroi.ForceKGUState and Metrostroi.ForceKGUState(link_safe, false) then 
        ulx.fancyLogAdmin( calling_ply, "#A reset KGU #s", link_safe)
    else
        ULib.tsayError( calling_ply, "KGU " .. link_safe .. " not found.", true )
    end
end
local kgu_force_false = ulx.command( CATEGORY_NAME, "ulx kguoff", ulx.kgu_force_false, "!kguoff" )
kgu_force_false:addParam{ type=ULib.cmds.StringArg, hint="SignalLink", ULib.cmds.takeRestOfLine }
kgu_force_false:defaultAccess( ULib.ACCESS_ADMIN )
kgu_force_false:help("KGU Reset. Input signal names (OK133/134)")

function ulx.kgu_force_true(calling_ply, link)
    local link_safe = link

    if link_safe == "" then
        ULib.tsayError( calling_ply, "You have not specified a signal!", true ) 
        return
    end
    if Metrostroi.ForceKGUState and Metrostroi.ForceKGUState(link_safe, true) then
        ulx.fancyLogAdmin( calling_ply, "#A force triggered KGU #s", link_safe)
    else
        ULib.tsayError( calling_ply, "KGU " .. link_safe .. " not found.", true )
    end
end
local kgu_force_true = ulx.command( CATEGORY_NAME, "ulx kguon", ulx.kgu_force_true, "!kguon" )
kgu_force_true:addParam{ type=ULib.cmds.StringArg, hint="SignalLink", ULib.cmds.takeRestOfLine }
kgu_force_true:defaultAccess( ULib.ACCESS_ADMIN )
kgu_force_true:help("Force trigger KGU. Input signal names (OK133/134)")
--------------------------
----Резервные маршруты----
--------------------------
function ulx.sopenr( calling_ply, arg )
    if arg == "" then
        ULib.tsayError( calling_ply, "You have not specified a route!", true ) 
        return
    end
    local chatString = "!sopenr " .. arg
    local success = MSignalSayHook(calling_ply, chatString, true)
    if success then
        ulx.fancyLogAdmin( calling_ply, "#A opened emergency route #s", arg)
    else
        ULib.tsayError( calling_ply, "Route " .. arg .. " not found.", true )
    end
end
local sopenr = ulx.command( CATEGORY_NAME, "ulx sopenr", ulx.sopenr, "!sopenr" )
sopenr:addParam{ type=ULib.cmds.StringArg, hint="Route name", ULib.cmds.takeRestOfLine }
sopenr:defaultAccess( ULib.ACCESS_ALL )
sopenr:help( "Enable auxiliary signals" )


function ulx.scloser( calling_ply, arg )
    if arg == "" then
        ULib.tsayError( calling_ply, "You have not specified a route!", true ) 
        return
    end
    local chatString = "!scloser " .. arg
    local success = MSignalSayHook(calling_ply, chatString, true)
    if success then
        ulx.fancyLogAdmin( calling_ply, "#A closed emergency route #s", arg)
    else
        ULib.tsayError( calling_ply, "Route " .. arg .. " not found.", true )
    end
end
local scloser = ulx.command( CATEGORY_NAME, "ulx scloser", ulx.scloser, "!scloser" )
scloser:addParam{ type=ULib.cmds.StringArg, hint="Route name", ULib.cmds.takeRestOfLine }
scloser:defaultAccess( ULib.ACCESS_ALL )
scloser:help( "Disable auxiliary signals" )

--------------------------
-----------ОРЧ------------
--------------------------
function ulx.orch( calling_ply, arg )
    if arg == "" then
        ULib.tsayError( calling_ply, "You have not specified a route!", true ) 
        return
    end
    local chatString = "!orch " .. arg
    local success = MSignalSayHook(calling_ply, chatString, true)
    if success then
        ulx.fancyLogAdmin( calling_ply, "#A enabled ORCH #s", arg)
    else
        ULib.tsayError( calling_ply, "ORCH " .. arg .. " not found.", true )
    end
end
local orch = ulx.command( CATEGORY_NAME, "ulx orch", ulx.orch, "!orch" )
orch:addParam{ type=ULib.cmds.StringArg, hint="Route name", ULib.cmds.takeRestOfLine }
orch:defaultAccess( ULib.ACCESS_ALL )
orch:help( "Enable ORCH" )


function ulx.rch( calling_ply, arg )
    if arg == "" then
        ULib.tsayError( calling_ply, "You have not specified a route!", true ) 
        return
    end
    local chatString = "!rch " .. arg
    local success = MSignalSayHook(calling_ply, chatString, true)
    if success then
        ulx.fancyLogAdmin( calling_ply, "#A disabled ORCH #s", arg)
    else
        ULib.tsayError( calling_ply, "ORCH " .. arg .. " not found.", true )
    end
end
local rch = ulx.command( CATEGORY_NAME, "ulx rch", ulx.rch, "!rch" )
rch:addParam{ type=ULib.cmds.StringArg, hint="Route name", ULib.cmds.takeRestOfLine }
rch:defaultAccess( ULib.ACCESS_ALL )
rch:help( "Disable ORCH" )
