if checkMSAblacklist() then return end
AddCSLuaFile("cl_font.lua")
AddCSLuaFile("cl_init.lua")
AddCSLuaFile("shared.lua")
include("shared.lua")
util.AddNetworkString "metrostroi-signal"
util.AddNetworkString "metrostroi-signal-state"

local function matchRouteMask(routeName, mask)
    if not routeName or not mask then return false end
    routeName = routeName:upper()
    mask = mask:upper()
    if mask == "*" then return true end
    local pattern = mask:gsub("[%-%+%?%.%[%]%^%$%(%)%%]", "%%%1"):gsub("%*", ".*")
    return string.find(routeName, "^" .. pattern .. "$") ~= nil
end

local function GetActiveResRoute(route)
	if not route or not route.ResRoutes then return nil end
	if route.ActiveResIndex and route.ResRoutes[route.ActiveResIndex] then
		return route.ResRoutes[route.ActiveResIndex]
	end
	if route.ResIsOpened and route.ResRoutes[1] then
		return route.ResRoutes[1]
	end
	return nil
end

-- Возвращает эффективное значение поля резервного маршрута с fallback на основной
local function GetRouteField(route, field)
	if not route then return nil end
	local res = GetActiveResRoute(route)
	if res then
		local val = res[field]
		if val ~= nil and val ~= "" then
			return val
		end
	end
	return route[field]
end

local function FindResRouteByMask(route, mask)
	if not route or not route.ResRoutes or #route.ResRoutes == 0 then return nil end
	-- Равноправный проход по всем резервным маршрутам текущего основного маршрута
	for idx, res in ipairs(route.ResRoutes) do
		if res.RouteName and matchRouteMask(res.RouteName, mask) then
			return idx, res
		end
	end
	return nil
end

function ENT:OpenRoute(route)
	self.LastOpenedRoute = route
	local r = self.Routes and self.Routes[route]
	if not r then return end

	r.ResIsOpened = false
	r.ActiveResIndex = nil
	if r.Manual then r.IsOpened = true end

	local switchesStr = GetRouteField(r, "Switches")
	if not switchesStr or switchesStr == "" then return end
	local Switches = string.Explode(",", switchesStr)

	for i1 = 1, #Switches do
		if not Switches[i1] or Switches[i1] == "" then continue end
		local SwitchState = Switches[i1]:sub(-1, -1) == "-"
		local SwitchName = Switches[i1]:sub(1, -2)
		local sw = Metrostroi.GetSwitchByName(SwitchName)
		if not sw then print(self.Name, "switch not found") continue end
		if SwitchState ~= (sw:GetSignal() ~= 0) then
			sw:SendSignal(SwitchState and "alt" or "main", nil, true)
		end
	end
end

local function ApplyRouteSwitches(sig, switchesStr, toMain)
	if not switchesStr or switchesStr == "" then return end
	for _, raw in ipairs(string.Explode(",", switchesStr)) do
		if not raw or raw == "" then continue end
		local last = raw:sub(-1, -1)
		local swName = (last == "-" or last == "+") and raw:sub(1, -2) or raw
		local sw = Metrostroi.GetSwitchByName(swName)
		if not IsValid(sw) then print(sig.Name, "switch not found", swName) continue end

		if toMain then
			if sw:GetSignal() ~= 0 then
				sw:SendSignal("main", nil, true)
			end
		else
			local wantAlt = (last == "-")
			if wantAlt ~= (sw:GetSignal() ~= 0) then
				sw:SendSignal(wantAlt and "alt" or "main", nil, true)
			end
		end
	end
end

function ENT:OpenRouteRes(route, resIdx)
	
	self.LastOpenedRoute = route
	local r = self.Routes and self.Routes[route]
	if not r or not r.ResRoutes or #r.ResRoutes == 0 then
		print("No emergency routes for route", route)
		return
	end

	-- Если маршрут не Emer (или Emer уже открыт), делаем его текущим, чтобы не улететь в -1
	if not r.Emer or r.IsOpened then
		self.Route = route
	end

	local idx = resIdx or r.ActiveResIndex or 1
	local res = r.ResRoutes[idx]
	if not res then return end

	r.ActiveResIndex = idx
	r.ResIsOpened = true

	if res.Switches and res.Switches ~= "" then
		ApplyRouteSwitches(self, res.Switches, false)
	end
end


function ENT:CloseRouteRes(route, resIdx)
	local r = self.Routes and self.Routes[route]
	if not r then return end
	if (self.Route == route or not self.Route) and r.ResIsOpened then
		if not resIdx or r.ActiveResIndex == resIdx then
			r.ResIsOpened = false
			r.ActiveResIndex = nil
		end
	else
		print("Main route not opened")
	end
end


function ENT:CloseRoute(route)
	local r = self.Routes and self.Routes[route]
	if not r then return end
	r.ResIsOpened = false
	r.ActiveResIndex = nil
	if r.Manual then r.IsOpened = false end

	local switchesStr = GetRouteField(r, "Switches")
	if not switchesStr or switchesStr == "" then return end
	local Switches = string.Explode(",", switchesStr)

	for i1 = 1, #Switches do
		if not Switches[i1] or Switches[i1] == "" then continue end
		local SwitchName = Switches[i1]:sub(1, -2)
		local sw = Metrostroi.GetSwitchByName(SwitchName)
		if not sw then print(self.Name, "switch not found") continue end
		if SwitchState ~= (sw:GetSignal() ~= 0) then
			sw:SendSignal("main", nil, true)
		end
	end
end

function ENT:OPF(route,oc)
	if oc == true then
		self.OPFTrue = true
	else
		self.OPFTrue = false
	end
end

function MSignalSayHook(ply, comm, fromULX)
	--if ulx and not fromULX then return end
	for i,sig in pairs(ents.FindByClass("gmod_track_signal")) do
		local comm = comm
		if comm:sub(1,7) == "!orch " then
			comm = comm:sub(8,-1):upper()
            comm = string.Explode(":", comm)
            local found = false
			if sig.OPFValue and sig.OPFName and matchRouteMask(sig.OPFName, comm[1]) then
				sig:OPF(k,true)
				found = true
            end
            if found then return true end
		elseif comm:sub(1,7) == "!rch " then
			comm = comm:sub(8,-1):upper()
            comm = string.Explode(":", comm)
            local mask = comm[1]
            local found = false
			if sig.OPFValue and sig.OPFName and matchRouteMask(sig.OPFName, mask) then
				sig:OPF(k,false)
				found = true
            end
            if found then return true end
		elseif comm:sub(1,8) == "!sactiv " then
			comm = comm:sub(9,-1):upper()

			comm = string.Explode(":",comm)
			if sig.Routes then
				for k,v in pairs(sig.Routes) do
					if (v.RouteName and v.RouteName:upper() == comm[1] or comm[1] == "*") and v.Emer then
						if sig.LastOpenedRoute and k ~= sig.LastOpenedRoute then sig:CloseRoute(sig.LastOpenedRoute) end
						v.IsOpened = true
						break
					end
				end
			end
		elseif comm:sub(1,10) == "!sdeactiv " then
			comm = comm:sub(11,-1):upper()
			comm = string.Explode(":",comm)
			if sig.Routes then
				for k,v in pairs(sig.Routes) do
					if (v.RouteName and v.RouteName:upper() == comm[1] or comm[1] == "*") and v.Emer then
						v.IsOpened = false
						v.ResIsOpened = false
						v.ActiveResIndex = nil
						if sig.Route == k then
							sig.Sig = ""
							sig.Colors = ""
							sig:SetNW2String("Signal", "")
						end
						break
					end
				end
			end
		elseif comm:sub(1, 8) == "!sopenr " then
			comm = comm:sub(9, -1):upper()
			comm = string.Explode(":", comm)
			local mask = comm[1]
			local anyFound = false

			for _, sig in pairs(ents.FindByClass("gmod_track_signal")) do
				if sig.Routes then
					for k, v in pairs(sig.Routes) do
						local resIdx = FindResRouteByMask(v, mask)
						if resIdx then
							if mask:find("%*") then
								sig:OpenRouteRes(k, resIdx)
							else
								if not v.Manual then
									sig:OpenRouteRes(k, resIdx)
								else
									sig:OpenRoute(k)
									timer.Simple(2, function()
										if IsValid(sig) then sig:OpenRouteRes(k, resIdx) end
									end)
								end
							end
							anyFound = true
							break
						end
					end
				end
			end

			if anyFound then return true end

		elseif comm:sub(1, 9) == "!scloser " then
			comm = comm:sub(10, -1):upper()
			comm = string.Explode(":", comm)
			local mask = comm[1]
			local found = false
			local anyFound = false
			if sig.Routes then
				for k, v in pairs(sig.Routes) do
					local resIdx = FindResRouteByMask(v, mask)
					if resIdx or (mask == "*" and v.ResIsOpened) then
						if mask:find("%*") then
							sig:CloseRouteRes(k)
						else
							if not v.Manual then
								sig:CloseRouteRes(k, resIdx)
							else
								sig:CloseRouteRes(k, resIdx)
								sig:CloseRoute(k)
							end
						end
						anyFound = true
						break
					end
				end
			end
			if anyFound then return true end

		elseif comm:sub(1,8) == "!sclose " then
			comm = comm:sub(9,-1):upper()
			comm = string.Explode(":",comm)
			local mask = comm[1]
			local currentRouteIdx = sig.Route or 1
			if comm[1] == sig.Name then
				if sig.Routes[1] and sig.Routes[1].Manual then
					sig:CloseRoute(1)
				else
					if not sig.Close then
						sig.Close = true
					end
					if sig.InvationSignal then
						sig.InvationSignal = false
					end
					if (sig.LastOpenedRoute and sig.LastOpenedRoute == 1) or sig.Routes[1].Repeater then
						sig:CloseRoute(1)
					else
						sig:OpenRoute(1)
					end
				end
			elseif sig.Routes then
				for k,v in pairs(sig.Routes) do
					if v.RouteName and v.RouteName:upper() == comm[1] then
						if sig.LastOpenedRoute and sig.LastOpenedRoute ~= k then sig:CloseRoute(sig.LastOpenedRoute) end
						sig:CloseRoute(k)
					end
				end
			end
		elseif comm:sub(1,7) == "!sopen " then
			comm = comm:sub(8,-1):upper()
			comm = string.Explode(":",comm)
			if comm[1] == sig.Name then
				if comm[2] then
					if sig.NextSignals[comm[2]] then
						local Route
						for k,v in pairs(sig.Routes) do
							if v.NextSignal == comm[2] then Route = k break end
						end
						sig:OpenRoute(Route)
					end
				else
					if sig.Routes[1] and sig.Routes[1].Manual then
						sig:OpenRoute(1)
					elseif sig.Close then
						sig.Close = false
					end
				end
			elseif sig.Routes then
				for k,v in pairs(sig.Routes) do
					if v.RouteName and v.RouteName:upper() == comm[1] then
						if sig.LastOpenedRoute and k ~= sig.LastOpenedRoute then sig:CloseRoute(sig.LastOpenedRoute) end
						sig:OpenRoute(k)
					end
				end
			end
		elseif comm:sub(1,7) == "!sopps " then
			comm = comm:sub(8,-1):upper()
			comm = string.Explode(":",comm)
			if comm[1] == sig.Name then
				sig.InvationSignal = true
			end
		elseif comm:sub(1,7) == "!sclps " then
			comm = comm:sub(8,-1):upper()
			comm = string.Explode(":",comm)
			if comm[1] == sig.Name then
				sig.InvationSignal = false
			end
		elseif comm:sub(1,7) == "!senao " then
			comm = comm:sub(8,-1):upper()
			comm = string.Explode(":",comm)
			if comm[1] == sig.Name then
				if sig.AODisabled then sig.AODisabled = false end
			end
		elseif comm:sub(1,8) == "!sdisao " then
			comm = comm:sub(9,-1):upper()
			comm = string.Explode(":",comm)
			if comm[1] == sig.Name then
				if sig.ARSSpeedLimit == 2 then sig.AODisabled = true end
			end
		end
	end
end
hook.Add("PlayerSay","metrostroi-signal-say", function(ply, comm) MSignalSayHook(ply,comm) end)
local function StringSetChar(str, index, char)
    if index < 1 or index > #str then return str end
    return str:sub(1,index-1) .. char .. str:sub(index+1)
end
function ENT:Initialize()
	self:SetModel(self.TrafficLightModels[self.SignalType or 0].ArsBox.model)
	self.Sprites = {}
	self.Sig = ""
	self.FreeBS = 1
	self.OldBSState = 1
	self.OutputARS = 1
	self.EnableDelay = {}
	self.PostInitalized = true

	self.Controllers = nil
	self.OccupiedOld = false
	self.ControllerLogicCheckOccupied = false
	self.ControllerLogicOverride325Hz = false
	self.Override325Hz = false

	self.KGUActive = false
    self.KGULenseIndex = 0
end
function ENT:SetKGUOverride(active, lense, arscode)
    self.KGUActive = active
    self.KGU = active -- Для отображения буквы "К" на маршрутнике (в вашем коде это уже есть)
    
    if active then
        self.KGULenseIndex = tonumber(lense) or 0
    else
        self.KGULenseIndex = 0
    end
end
function ENT:PreInitalize()
	if self.Sprites then
		for k,v in pairs(self.Sprites) do
			SafeRemoveEntity(v)
			self.Sprites[k] = nil
		end
	end
	self.NextSignals = {}
	--self.Switches = {}
	local showError = Metrostroi.IsMapLoading == true
	for k,v in ipairs(self.Routes) do
		if v.NextSignal == "" then
			self.NextSignals[""] = nil--self
		elseif v.NextSignal == "*" then
		else
			if not v.NextSignal then
				--ErrorNoHalt(Format("Metrostroi: No next signal name in signal %s! Check it now!\n", self.Name))
			else
				self.NextSignals[v.NextSignal] = Metrostroi.GetSignalByName(v.NextSignal)
				if not self.NextSignals[v.NextSignal] then
					--print(Format("Metrostroi: Signal %s, signal not found(%s)", self.Name, v.NextSignal))
				end
			end
		end
	end
	self.MU = false
	for k,v in ipairs(self.Lenses) do
		if v:find("M") then self.MU = true break end
	end
end
function ENT:PostInitalize()
	if not self.Routes or #self.Routes == 0 then print(self, "NEED SETUP") return end
	for k,v in ipairs(self.Routes) do
		if v.NextSignal == "*" and self.TrackPosition then
			local sig
			local cursig = self
			while true do
				cursig = Metrostroi.GetARSJoint(cursig.TrackPosition.node1,cursig.TrackPosition.x,cursig.TrackDir,false)
				if not IsValid(cursig) then break end
				sig = cursig
				if not cursig.PassOcc then break end
			end
			if IsValid(sig) then
				self.NextSignals["*"] = sig
			else
				print(Format("Metrostroi: Signal %s, cant automaticly find signal", self.Name))
			end
		end
	end
	local pos = self.TrackPosition
	local node = pos and pos.node1 or nil
	self.Node = node

	self.SwitchesFunction = {}
	self.Switches = {}
	self.ResSwitches = {}

	local function collectSw(str)
		local tbl = {}
		if not str or str == "" then return tbl end
		for _, raw in ipairs(string.Explode(",", str)) do
			if not raw or raw == "" then continue end
			local last = raw:sub(-1, -1)
			local name = (last == "-" or last == "+") and raw:sub(1, -2) or raw
			local sw = Metrostroi.GetSwitchByName(name)
			if not IsValid(sw) then
				print(Format("%s, switch not found(%s)", self.Name, name))
				continue
			end
			table.insert(tbl, { n = name, s = (last == "-") })
		end
		return tbl
	end

	for i = 1, #self.Routes do
		local r = self.Routes[i]
		self.Switches[i] = collectSw(r.Switches)
		self.ResSwitches[i] = {}
		if r.ResRoutes then
			for rIdx, res in ipairs(r.ResRoutes) do
				if type(res) == "table" and res.Switches and res.Switches ~= "" then
					self.ResSwitches[i][rIdx] = collectSw(res.Switches)
				end
			end
		end

		if #self.Switches[i] > 0 or next(self.ResSwitches[i]) ~= nil then
			self.SwitchesFunction[i] = function()
				local route = self.Routes[i]
				local list

				if route and route.ResIsOpened then
					-- Если резерв открыт, он заменяет стрелки основного маршрута
					list = self.ResSwitches[i] and self.ResSwitches[i][route.ActiveResIndex or 1]
					if not list or #list == 0 then
						return true
					end
				else
					list = self.Switches[i]
				end

				for _, item in ipairs(list) do
					local sw = Metrostroi.GetSwitchByName(item.n)
					if not IsValid(sw) then continue end
					if item.s ~= (sw:GetSignal() > 0) then
						return false
					end
				end
				return true
			end
		end
	end
	for k, v in pairs(self.Routes) do
		if v.Lights and v.Lights ~= "" then
			v.LightsExploded = string.Explode("-", v.Lights)
		else
			v.LightsExploded = nil
		end

		if v.ResRoutes then
			for _, res in ipairs(v.ResRoutes) do
				if type(res) == "table" and res.Lights and res.Lights ~= "" then
					res.LightsExploded = string.Explode("-", res.Lights)
				else
					res.LightsExploded = nil
				end
			end
		end
	end

	if not self.RouteNumberSetup or not self.RouteNumberSetup:find("W") then
		self.GoodInvationSignal = 0
		local index = 1
		for k, v in ipairs(self.Lenses) do
			if v != "M" then
				for i = 1, #v do
					local char = v:sub(i, i)
					if char != "X" then
						if char == "W" then 
							self.GoodInvationSignal = index 
						end
						index = index + 1
					end
				end
			end
		end
	else
		self.GoodInvationSignal = -1
	end
	if self.SignalType >= 3 and self.SignalType <= 7 then
		self:SetNoDraw(true)
	elseif self.Left then
		self:SetModel("models/metrostroi/signals/mus/ars_box_mittor.mdl")
	else
		self:SetModel("models/metrostroi/signals/mus/ars_box.mdl")
	end
	self.PostInitalized = false
end

function ENT:OnRemove()
	Metrostroi.UpdateSignalEntities()
	Metrostroi.PostSignalInitialize()
end

function ENT:GetARS(ARSID,Force1_5,Force2_6)
	if self.OverrideTrackOccupied then return ARSID == 2 end
	if not self.ARSSpeedLimit then return false end
	local nxt = self.ARSNextSpeedLimit == 2 and 0 or self.ARSNextSpeedLimit ~= 1 and self.ARSNextSpeedLimit
	return self.ARSSpeedLimit == ARSID or ((self.TwoToSix and not Force1_5 or Force2_6) and nxt and nxt == ARSID and self.ARSSpeedLimit > nxt)
end
--[[ function ENT:GetRS()
	if not self.TwoToSix or not self.ARSSpeedLimit then return false end
	--if self.ARSSpeedLimit == 1 or self.ARSSpeedLimit == 2 then return false end
	if self.ARSSpeedLimit <= 2 then return false end
	return self.OverrideTrackOccupied  or self.ARSSpeedLimit == 0 or (not self.ARSNextSpeedLimit or self.ARSNextSpeedLimit == 1) or self.ARSSpeedLimit <= self.ARSNextSpeedLimit
end--]]

function ENT:GetRS()
	if self.OverrideTrackOccupied or not self.TwoToSix or not self.ARSSpeedLimit then return false end
	--if self.ARSSpeedLimit == 1 or self.ARSSpeedLimit == 2 then return false end
	if self.ARSSpeedLimit ~= 0 and self.ARSSpeedLimit== 2 then return false end
	if self.ControllerLogic and self.ControllerLogicOverride325Hz then return self.Override325Hz end
	return (self.ARSSpeedLimit > 4 or self.ARSSpeedLimit == 4 and (self.RS_325Hz or self.Approve0)) and (not self.ARSNextSpeedLimit or self.ARSNextSpeedLimit >= self.ARSSpeedLimit)
end

function ENT:Get325HzAproove0()
	if self.OverrideTrackOccupied or not self.ARSSpeedLimit then return false end
	return self.ARSSpeedLimit == 0 and (self.SPB_325Hz or self.Approve0)
end

function ENT:GetMaxARS()
	local ARSCodes = self.Routes[1].ARSCodes
	if not self.Routes[1] or not ARSCodes then return 1 end
	return tonumber(ARSCodes[#ARSCodes]) or 1
end
function ENT:GetMaxARSNext()
	local Routes = self.NextSignalLink and self.NextSignalLink.Routes or self.Routes
	local ARSCodes = Routes[1] and Routes[1].ARSCodes
	local code = tonumber(ARSCodes[#ARSCodes]) or 1
	local This = self:GetMaxARS()
	if not ARSCodes then return This end
	if code > This then return This end
	--if not ARSCodes then return 1 end
	return tonumber(ARSCodes[#ARSCodes]) or 1
end

function ENT:CheckOccupation()
	if not self.Close then --not self.OverrideTrackOccupied and
		if self.Node and  self.TrackPosition then
			self.Occupied,self.OccupiedBy,self.OccupiedByNow = Metrostroi.IsTrackOccupied(
				self.Node,
				self.TrackPosition.x,
				self.TrackPosition.forward,
				self.ARSOnly and "ars" or "light",
				self
			)
		end
		if self.Routes[self.Route] and self.Routes[self.Route].Manual then
			self.Occupied = self.Occupied or not self.Routes[self.Route].IsOpened
		end
		if self.OccupiedByNowOld ~= self.OccupiedByNow then
			self.InvationSignal = false
			self.AODisabled = false
			self.OccupiedByNowOld = self.OccupiedByNow
			for k, v in pairs( ents.FindByClass( "gmod_track_arm" )) do
                local RealOccupied = false
                if IsEntity(self.OccupiedBy) then
                    RealOccupied = true
                end
                v:OnOccupationSig(self.Name,RealOccupied,self.OccupiedBy)
				
                if self.Colors ~= nil then
                    v:UpdateSignal(self.Name,self.Colors)
                end
            end
		end
	else
		self.NextSignalLink = nil
		self.Occupied = self.Close or self.KGU --self.OverrideTrackOccupied or
	end
end
function ENT:ARSLogic(tim)
	tim = 0
	if not self.Routes or not self.NextSignals then return end

	local function getActiveRes(r)
		if not r or not r.ResIsOpened or not r.ResRoutes then return nil end
		return r.ResRoutes[r.ActiveResIndex or 1] or r.ResRoutes[1]
	end

	local function getField(r, field, oldResField)
		local res = getActiveRes(r)
		if res and res[field] ~= nil and res[field] ~= "" then
			return res[field]
		end
		if r and r.ResIsOpened and oldResField and r[oldResField] ~= nil and r[oldResField] ~= "" then
			return r[oldResField]
		end
		return r and r[field] or nil
	end

	local curRoute = self.Routes[self.Route or 1]
	if curRoute and not curRoute.Repeater then
		self:CheckOccupation()
		if self.Occupied and curRoute.Manual then
			curRoute.IsOpened = false
		end
		if self.Occupied or not self.NextSignalLink or not self.NextSignalLink.FreeBS then
			self.FreeBS = 0
		else
			self.FreeBS = math.min(25, self.NextSignalLink.FreeBS + 1)
		end
		if self.FreeBS - (self.OldBSState or self.FreeBS) > 1 then
			local Free = self.FreeBS
			timer.Simple(tim + 0.1, function()
				if not IsValid(self) then return end
				if self.NextSignalLink and self.NextSignalLink.FreeBS + 1 - self.OldBSState > 1 then
					self.FreeBS = Free
					self.OldBSState = Free
				end
			end)
			self.FreeBS = self.OldBSState
		end
		self.OldBSState = self.FreeBS
		if self.FreeBS == 1 then
			self.OccupiedBy = self
		elseif self.FreeBS > 1 then
			self.AutostopEnt = nil
		end
		if self.OccupiedByNow ~= self.AutostopEnt and self.AutostopEnt ~= self.CurrentAutostopEnt then
			self.AutostopEnt = nil
		end
	end

	if self.OldRoute ~= self.Route then
		self.InvationSignal = false
		self.AODisabled = false
		self.OldRoute = self.Route
	end

	self.NextSignalLink = nil

	if #self.Routes == 1 and (self.Routes[1].Switches == "" or not self.Routes[1].Switches) then
		local r1 = self.Routes[1]
		if self.OPFTrue == true then
			self.NextSignalLink = self.NextSignals[self.OPFNextSignal]
		else
			local nextSig = getField(r1, "NextSignal", "ResRouteNextSignal")
			self.NextSignalLink = nextSig and self.NextSignals[nextSig] or nil
		end
		self.Route = 1
	else
		local route
		for i = 1, #self.Routes do
			local r = self.Routes[i]
			local allowed = (not r.Manual and not r.Emer) or r.IsOpened
			if allowed and (not self.SwitchesFunction[i] or self.SwitchesFunction[i]()) then
				route = i
			end
		end
		if not route then
			for i, r in ipairs(self.Routes) do
				if r.ResIsOpened and (not r.Emer or r.IsOpened) then
					route = i
					break
				end
			end
		end

		if self.Route ~= route and (not route or not self.Routes[route] or not self.Routes[route].Emer) then
			self.Route = route
			self.NextSignalLink = false
		else
			self.Route = route
			local r = self.Routes[route or 1]
			if self.OPFTrue == true then
				self.NextSignalLink = self.NextSignals[self.OPFNextSignal]
			elseif r then
				local nextSig = getField(r, "NextSignal", "ResRouteNextSignal")
				self.NextSignalLink = nextSig and self.NextSignals[nextSig] or nil
			else
				self.NextSignalLink = nil
			end
		end
	end

	if self.NextSignalLink == nil and self.Occupied then
		self.NextSignalLink = self
		self.FreeBS = 0
	end

	local activeRouteObj = self.Routes[self.Route]
	if activeRouteObj then
		if activeRouteObj.Repeater then
			self.RealName = IsValid(self.NextSignalLink) and self.NextSignalLink.Name or self.Name
			self.ARSSpeedLimit = IsValid(self.NextSignalLink) and self.NextSignalLink.ARSSpeedLimit or 1
			self.ARSNextSpeedLimit = IsValid(self.NextSignalLink) and self.NextSignalLink.ARSNextSpeedLimit or 1
			self.FreeBS = IsValid(self.NextSignalLink) and self.NextSignalLink.FreeBS or 0
		else
			self.RealName = self.Name
			local ARSCodes = (self.OPFTrue == true) and self.OPFARSCodes or getField(activeRouteObj, "ARSCodes", "ResRouteARSCodes")
			if ARSCodes then
				self.ARSNextSpeedLimit = IsValid(self.NextSignalLink) and self.NextSignalLink.ARSSpeedLimit or tonumber(ARSCodes[1])
				self.ARSSpeedLimit = tonumber(ARSCodes[math.min(#ARSCodes, self.FreeBS + 1)]) or 0
				if self.AODisabled and self.ARSSpeedLimit ~= 2 then self.AODisabled = false end
				if (self.InvationSignal or self.AODisabled) and self.ARSSpeedLimit == 2 then
					self.ARSSpeedLimit = 0
					self.SPB_325Hz = true
				end
			end
		end
	end

	if self.NextSignalLink ~= false and (self.Occupied or not self.NextSignalLink or not self.NextSignalLink.FreeBS) then
		local r = self.Routes[self.Route or 1]
		if r and r.Manual then r.IsOpened = false end
	end
end


function ENT:Think(my)
	if self.PostInitalized then return end
	--DEBUG
	if Metrostroi.SignalDebugCV:GetBool() then
		self:SetNW2Bool("Debug",true)
		local next = self.NextSignalLink
		local pos = self.TrackPosition
		local prev = self.PrevSig
		if next then
			next.PrevSig = self
			local nextpos = self.NextSignalLink.TrackPosition
			self:SetNW2String("NextSignalName",next.Name)
			if pos and nextpos then
				self:SetNW2Float("DistanceToNext",nextpos.x - pos.x)
			else
				self:SetNW2Float("DistanceToNext",0)
			end
			self:SetNW2Int("NextPosID",nextpos and nextpos.path and nextpos.path.id or 0)
			self:SetNW2Float("NextPos",nextpos and nextpos.x or 0)
		else
			self:SetNW2String("NextSignalName","N/A")
			self:SetNW2Float("DistanceToNext",0)
			self:SetNW2Float("NextPos",0)
			self:SetNW2Float("NextPosID",0)
		end
		if prev then
			local prevpos = prev.TrackPosition
			if pos and prevpos then
				self:SetNW2Float("DistanceToPrev",-prevpos.x + pos.x)
			else
				self:SetNW2Float("DistanceToPrev",0)
			end
			self:SetNW2String("PrevSignalName",self.PrevSig.Name)
			self:SetNW2Int("PrevPosID",prevpos and prevpos.path and prevpos.path.id or 0)
			self:SetNW2Float("PrevPos",prevpos and prevpos.x or 0)
		else
			self:SetNW2String("PrevSignalName","N/A")
			self:SetNW2Int("PrevPosID",0)
			self:SetNW2Float("PrevPos",0)
		end
		self:SetNW2Float("Pos",pos and pos.x or 0)
		self:SetNW2Int("PosID",pos and pos.path and pos.path.id or 0)

		local activeResIdx = nil
		local curRouteIdx = self.Route or -1
		if self.Routes and self.Routes[self.Route] and self.Routes[self.Route].ResIsOpened then
			activeResIdx = self.Routes[self.Route].ActiveResIndex or 1
		end

		self:SetNW2Int("CurrentRoute", curRouteIdx)
		self:SetNW2Int("CurrentResRoute", activeResIdx or 0)
		self:SetNW2String("CurrentRouteLabel", activeResIdx and (curRouteIdx .. "." .. activeResIdx) or tostring(curRouteIdx))

		self:SetNW2Bool("CurrentRoute",self.Route or -1)
		self:SetNW2Bool("Occupied",self.Occupied)
		self:SetNW2Int("ArsThis",self.ARSSpeedLimit)
		self:SetNW2Int("ArsNext",self.ARSNextSpeedLimit)
		self:SetNW2Bool("2/6",self.TwoToSix)
		self:SetNW2Int("FreeBS",self.FreeBS)
		--self:SetNW2Bool("CLCheckOcc",false)
		self:SetNW2Bool("LinkedToController",self.Controllers ~= nil)
		self:SetNW2Int("ControllersNumber",self.Controllers ~= nil and #self.Controllers or -1)
		self:SetNW2Bool("BlockedByController",self.ControllerLogic)
		self:SetNW2Bool("Red",self.Red)
		for i=0,8 do
			if i==3 or i==5 then continue end
			self:SetNW2Bool("CurrentARS"..i,self:GetARS(i))
		end
		self:SetNW2Bool("CurrentARS325",self:GetRS())
		self:SetNW2Bool("CurrentARS325_2",self:Get325HzAproove0())
	end
	if not self.ControllerLogic then
		
		if not self.Routes or #self.Routes == 0 then
			ErrorNoHalt(Format("Metrostroi:Signal %s don't have a routes!\n",self.Name))
			return
		end
		if not self.Routes[self.Route or 1] then
			ErrorNoHalt(Format("Metrostroi:Signal %s have a null %s route!!\n",self.Name,self.Route))
			return
		end

		self.PrevTime = self.PrevTime or 0
		--if (CurTime() - self.PrevTime) > 1.0 then
			self.PrevTime = CurTime()+math.random(0.5,1.5)
			self:ARSLogic(self.PrevTime - CurTime())
		--end
		self.RouteNumberOverrite = nil
		local number = ""
		local Route = self.Routes[self.Route or 1]
		local activeRes = Route.ResIsOpened and GetActiveResRoute(Route) or nil
		local IndValue   = (activeRes and activeRes.Ind and activeRes.Ind ~= "") and activeRes.Ind or (Route.Ind or "")
		local EnRouValue = (activeRes and activeRes.EnRou ~= nil) and activeRes.EnRou or (Route.EnRou or false)
		local NSRou      = (activeRes and activeRes.NSRou and activeRes.NSRou ~= "") and activeRes.NSRou or (Route.NSRou or "")
		local NextSig = ""
		if NSRou != "" then
			NextSig = Metrostroi.SignalEntitiesByName[NSRou]
		end
		if self.MU or self.ARSOnly or (self.RouteNumberSetup and self.RouteNumberSetup ~= "") or (self.RouteNumber and self.RouteNumber ~= "") then
			if self.NextSignalLink then
				local MU_permission = self.InvationSignal or (EnRouValue and not self.Red) or self.ARSOnly
				local RouteSigOverR = self.RouteNumberOverriteRaw
				local NextRoutOverR = self.NextSignalLink.RouteNumberOverriteRaw
				local NuRouFromNext = (NextRoutOverR and NextRoutOverR ~= "" and NextRoutOverR ~= "-1")
									and NextRoutOverR or self.NextSignalLink.RouteNumber
				if MU_permission and (not VersionSignal or VersionSignal < 1.9) then
					local isNextEmpty = (NuRouFromNext == nil or NuRouFromNext == "" or NuRouFromNext == "-1")
					if self.NextSignalLink.Red or isNextEmpty then
						self.RouteNumberOverriteRaw = IndValue
					else
						self.RouteNumberOverriteRaw = NuRouFromNext
					end
					number = number..self.RouteNumberOverriteRaw
				elseif MU_permission then
					if NSRou == "" or NextSig == nil or NextSig.Red then
						number = number..IndValue
					elseif (NextSig.ARSOnly == false or (NextSig.ARSSpeedLimit != 0 and NextSig.ARSSpeedLimit != 2)) and NextSig.Routes[NextSig.Route or 1].Ind != nil then
						if NextSig.Routes[NextSig.Route or 1].Ind:lower() == "d" then
							number = number..IndValue..NextSig.Routes[NextSig.Route or 1].Ind
						else
							number = number..NextSig.Routes[NextSig.Route or 1].Ind
						end
					else
						number = number..IndValue
					end
				else
					number = ""
					self.RouteNumberOverriteRaw = self.RouteNumber
				end
				
				self.RouteNumberOverrite = number
			else
				self.RouteNumberOverrite = self.RouteNumber
			end
		end
		
		if self.InvationSignal and self.GoodInvationSignal == -1 then
			number = number.."W"
		end
		if self.KGU then number = "k" end
		if number then self:SetNW2String("Number",number) end
		if self.Occupied ~= self.OccupiedOld then
			hook.Run("Metrostroi.Signaling.ChangeRCState", self.Name, self.Occupied, self)
			self.OccupiedOld = self.Occupied
		end	

		if self.ARSOnly then
			if self.Sprites then
				for k,v in pairs(self.Sprites) do
					SafeRemoveEntity(v)
					self.Sprites[k] = nil
				end
				if self.ARSOnly and self.Sprites then
					self.Sprites = nil
				end
			end
			self:SetNW2String("Signal","")
			self.AutoEnabled = not self.ARSOnly
			return
		end

		self.AutoEnabled = false
		self.Red = nil
		local Route = self.Routes[self.Route or 1]
		local activeRes = Route.ResIsOpened and GetActiveResRoute(Route) or nil
		local index = 1
		local offset = self.RenderOffset[self.SignalType] or Vector(0,0,0)
		self.Sig = ""
		self.Colors = ""
		local resLights = activeRes and activeRes.Lights
		local hasResLights = resLights and resLights ~= ""

		local function returnEmptySignal()
			self.Sig = ""
			self.Colors = ""
			self:SetNW2String("Signal", "")
			if not self.AutostopPresent then self:SetNW2Bool("Autostop", false) end
			self:NextThink(CurTime() + 0.75)
			return true
		end

		if Route.ResIsOpened then
			if not hasResLights and (not Route.Lights or Route.Lights == "") then return returnEmptySignal() end
		else
			if not Route.Lights or Route.Lights == "" then return returnEmptySignal() end
		end

		local currentExploded = {}
		if self.OPFTrue == true and self.OPFValue and self.OPFLights then
			currentExploded = string.Explode("-", self.OPFLights)
		elseif Route.ResIsOpened and hasResLights then
			currentExploded = activeRes.LightsExploded or string.Explode("-", resLights)
		else
			currentExploded = Route.LightsExploded or (Route.Lights and string.Explode("-", Route.Lights) or {})
		end
		for k,v in ipairs(self.Lenses) do
			if Route.Repeater and IsValid(self.NextSignalLink) then
				if Route.ResIsOpened then
					if not hasResLights and (not Route.Lights or Route.Lights == "") then break end
				elseif not Route.Lights or Route.Lights == "" then
					break
				end
			end
			for i = 1, #v do
				local char = v:sub(i, i) 
				if char == "X" then
					self.Sig = self.Sig .. "0"
				else
					local LightID = IsValid(self.NextSignalLink) and math.min(#currentExploded, self.FreeBS + 1) or 1
					local AverageState =
						currentExploded[LightID]:find(tostring(index)) or 
						((char == "W" and self.InvationSignal and self.GoodInvationSignal == index) and 1 or 0)
					local MustBlink =
						(char == "W" and self.InvationSignal and self.GoodInvationSignal == index) or 
						(AverageState > 0 and currentExploded[LightID][AverageState + 1] == "b")

					self.Sig = self.Sig .. (AverageState > 0 and (MustBlink and 2 or 1) or 0)
					if AverageState > 0 then
						if self.GoodInvationSignal ~= index then 
							self.Colors = self.Colors .. (MustBlink and char:lower() or char:upper()) 
						end
						if char == "R" then
							self.AutoEnabled = not self.NonAutoStop
							self.Red = true
						end
					end
					index = index + 1
				end
			end
		end
		if self.KGUActive then
			self.ARSSpeedLimit = 0
			self.SPB_325Hz = true
			
			local active_idx = {}
			if self.KGULenseIndex and self.KGULenseIndex > 0 then
				local s = tostring(self.KGULenseIndex)
				for i = 1, #s do
					local num = tonumber(s:sub(i, i))
					if num then active_idx[num] = true end
				end
			end
			local total_chars = 0
			for _, v in ipairs(self.Lenses or {}) do 
				if v ~= "M" then total_chars = total_chars + #v end
			end
			self.Sig = string.rep("0", total_chars)
			self.Colors = string.rep(" ", total_chars)
			local logical_index = 0
			local phys_index = 0

			for _, v in ipairs(self.Lenses or {}) do
				if v ~= "M" then
					for i = 1, #v do
						phys_index = phys_index + 1
						local char = v:sub(i, i)
						if char ~= "X" then
							logical_index = logical_index + 1
							if active_idx[logical_index] then
								self.Sig = StringSetChar(self.Sig, phys_index, "1")
								if logical_index == 1 then
									self.Red = true
								end
							end
						else
						end
					end
				end
			end
			if not self.NonAutoStop then
				self.AutoEnabled = true
			end
		end
	end
	if self.Controllers then
		for k,v in pairs(self.Controllers) do
			if self.Sig ~= v.Sig then
				local Route = self.Routes[self.Route or 1]
				local LightID = IsValid(self.NextSignalLink) and math.min(#Route.LightsExploded,self.FreeBS+1) or 1
				local lights = Route.LightsExploded[LightID]
				v:TriggerOutput("LenseEnabled",self,Route.LightsExploded[LightID])
				v.Sig = self.Sig
			end
			if v.OldIS ~= self.InvationSignal then
				if self.InvationSignal then
					v:TriggerOutput("LenseEnabled",self,"I")
				else
					v:TriggerOutput("LenseDisabled",self,"I")
				end
				v.OldIS = self.InvationSignal
			end
		end
	end
	self:SetNW2String("Signal",self.Sig)
	if not self.AutostopPresent then self:SetNW2Bool("Autostop",self.AutoEnabled) end
	self:NextThink(CurTime() + 0.75)
	return true
end
--Net functions
--Send update, if parameters have been changed
function ENT:SendUpdate(ply)
	net.Start("metrostroi-signal")
		net.WriteEntity(self)
		net.WriteInt(self.SignalType or 0, 4)
		net.WriteString(self.Name or "NOT LOADED")
		net.WriteString(self.ARSOnly and "ARSOnly" or self.LensesStr)
		net.WriteString((self.SignalType == 0 or self.SignalType == 5 or self.SignalType == 7) and self.RouteNumberSetup or "")
		net.WriteBool(self.Left)
		net.WriteBool(self.BigLetter or false)
		net.WriteBool(self.StationTrack or false)
		net.WriteBool(self.RCAutostop or false)
		net.WriteBool(self.NovosibSig or false)
		net.WriteBool(self.SPbSig or false)
		net.WriteBool(self.RCMirror or false)
		net.WriteBool(self.Shield or false)
		net.WriteBool(self.Cap or false)
		net.WriteBool(self.Double)
		net.WriteBool(self.DoubleL)
		net.WriteBool(not self.NonAutoStop)
		net.WriteBool(self.NewAutostop or false)
		net.WriteFloat(self.NewAuDistance or 1)
		net.WriteString(self.BoxName or "")
		net.WriteString(self.BoxNameStart or "")
	if ply then net.Send(ply) else net.Broadcast() end
end

--On receive update request, we send update
net.Receive("metrostroi-signal", function(_, ply)
	local ent = net.ReadEntity()
	if not IsValid(ent) or not ent.SendUpdate then return end
	ent:SendUpdate(ply)
end)

--Metrostroi.OptimisationPatch()