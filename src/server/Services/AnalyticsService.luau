--!strict
-- STUB written by the lead so the project boots end to end. The owning
-- engineer replaces the body; the public signatures are the contract
-- (docs/ARCHITECTURE.md §6) and must stay compatible.

local AnalyticsService = {}

function AnalyticsService.funnel(_player: Player, _funnelName: string, _step: number, _stepName: string) end

function AnalyticsService.custom(_player: Player, _eventName: string, _value: number?, _fields: { [string]: string }?) end

return AnalyticsService
