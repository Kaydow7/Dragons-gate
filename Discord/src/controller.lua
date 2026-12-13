-- ================================================================
-- Title: controller.lua
-- Purpose: Coordinate drafts, live previews, explicit Apply and game updates.
-- Author: Kc and project contributors
-- Notes: Window visibility, Expanded and the applied Discord values are independent.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM
local modules = ...
local model, service = modules.model, modules.discordService
local main, help, theme = modules.mainWindow, modules.helpWindow, modules.theme
local controller = {}

local function report(text)
    echo("[Discord Presence] " .. text .. "\n")
end

function controller.new()
    local app, editor, guide = {}, nil, nil
    local game, problem, snapshot = service.read()
    local draft, applied = model.newDraft(game), nil
    local isExpanded, isDirty, isOpen, isHelpOpen, isStopped = false, false, false, false, false
    local message, pulse, pending, lastSecond, lastFont, clearStatus
    local isRendering, availableVersion = false, nil
    local presets = {exploring = "Exploring", hunting = "Hunting", crafting = "Crafting"}

    local function markDirty()
        isDirty, message = true, nil
    end

    local function collect()
        if not isOpen then return false end
        local changed = false
        for key, value in pairs(main.read(editor)) do
            if draft[key] ~= value then
                draft[key], draft.mode, changed = value, "custom", true
                if key == "minutes" then draft.isCountdownResetRequested = true end
            end
        end
        if changed then markDirty() end
        return changed
    end

    local function reset()
        if clearStatus then
            draft = model.clearedDraft()
            if editor then main.clear(editor) end
        elseif applied and applied.form.mode == "custom" then
            draft = model.copy(applied.form)
        else
            draft = model.newDraft(game)
        end
        isDirty, message = false, nil
    end

    local function preview(now)
        if draft.mode == "cleared" then
            return {draft = draft, gameName = "", isExpanded = isExpanded,
                preview = {}, clock = "Session timer", message = message or clearStatus}
        end
        local gameName = game and game.game or "Waiting for game data"
        local lines = {gameName}
        local target = model.resolve(draft, game, applied, now)
        local clock = draft.timerMode == "off" and "Session timer" or "Session timer: unavailable"
        local function add(text)
            if text ~= "" then lines[#lines + 1] = text:sub(1, 512) end
        end
        add(draft.details)
        add(draft.activity)
        if target then
            if target.partyMax > 0 then add("Party: " .. target.partySize .. " of " .. target.partyMax) end
            if target.endTime > 0 then
                clock = "Return in: " .. model.duration(target.endTime - now)
                add(clock)
            elseif draft.isRestartRequested then
                clock = "Session timer: restart on Apply"
            elseif target.startTime > 0 then
                clock = "Session timer: " .. model.duration(now - target.startTime)
            end
        elseif draft.isCountdownEnabled then
            clock = "Check return time and other fields"
        end
        return {draft = draft, gameName = gameName, isExpanded = isExpanded,
            preview = lines, clock = clock, message = message or (isDirty and "Changes not applied") or problem or
            (draft.mode == "game" and "Following game" or "Custom active")}
    end

    local function render(metrics, forceHelp)
        if isRendering or (not isOpen and not isHelpOpen) then return end
        metrics = metrics or theme.profile()
        local now = os.time()
        -- [PSEUDO] Qt can raise another resize while applying the new font.
        isRendering = true
        local ok, err = pcall(function()
            if isOpen then main.render(editor, metrics, preview(now), availableVersion) end
            if isHelpOpen and (forceHelp or lastFont ~= metrics.key) then help.render(guide, metrics) end
        end)
        isRendering = false
        if not ok then error(err, 0) end
        lastSecond, lastFont = now, metrics.key
    end

    function app.setAvailableVersion(version)
        collect()
        availableVersion = version
        render()
    end

    function app.isBusy()
        collect()
        return isDirty or pending ~= nil or (applied ~= nil and applied.form.mode == "custom")
    end

    local function cancelPulse()
        if pulse then killTimer(pulse); pulse = nil end
    end

    local function cancelPending()
        if pending then killTimer(pending); pending = nil end
    end

    local function stopAndClear()
        -- [PSEUDO] Drop the saved override before touching Discord. Future GMCP
        -- packets may refresh the restore snapshot, never the cleared form.
        cancelPending()
        applied = nil
        clearStatus = service.clear()
        reset()
        render()
    end

    local function closeHelp()
        if isHelpOpen then isHelpOpen = false; guide:close() end
    end

    function app.close()
        cancelPulse()
        closeHelp()
        if isOpen then isOpen = false; editor:close() end
        reset()
    end

    -- [PSEUDO] Poll only visible windows. Never submit or republish from the UI timer.
    local function tick()
        pulse = nil
        if isStopped then return end
        if isOpen and not windowVisible(main.name) then app.close(); return end
        if isHelpOpen and not windowVisible(help.name) then closeHelp() end
        if not isOpen and not isHelpOpen then return end
        local metrics = theme.profile()
        if collect() or metrics.key ~= lastFont or (isOpen and os.time() ~= lastSecond) then
            render(metrics, false)
        end
        pulse = tempTimer(0.35, tick)
    end

    function app.show(isHelp)
        if isStopped then return end
        if not Geyser or not Geyser.TextEdit or not Geyser.ScrollBox
            or not Geyser.TextEdit.setTabMovesFocus or type(getUserWindowSize) ~= "function" then
            report("This editor needs Geyser TextEdit with Tab support, ScrollBox and getUserWindowSize.")
            return
        end
        local metrics = theme.profile()
        if isOpen then collect() end
        if isHelp then
            guide = guide or help.new(metrics, app.action)
            guide.window:show()
            isHelpOpen = true
        else
            if not isOpen then reset() end
            editor = editor or main.new(metrics, app.action)
            editor.window:show()
            isOpen = true
        end
        render(metrics, true)
        if not pulse then pulse = tempTimer(0.35, tick) end
    end

    local function applyDraft()
        if draft.isCountdownEnabled and applied and applied.endTime <= os.time() then
            draft.isCountdownResetRequested = true
        end
        local target, issue = model.resolve(draft, game, applied, os.time())
        if not target then message = issue; return end
        local success, feedback = service.apply(target)
        message = feedback
        if success then
            cancelPending()
            clearStatus = nil
            applied, draft, isDirty = target, model.copy(target.form), false
        end
    end

    function app.action(action)
        if isStopped then return end
        if action == "back" then closeHelp(); app.show(false); return end
        if not isOpen then return end
        if action == "stopClear" then stopAndClear(); return end
        collect()
        -- [PSEUDO] A keystroke may precede the next display refresh. Read it before
        -- deciding whether the empty form's disabled buttons should ignore a click.
        if draft.mode == "cleared" and (action == "apply" or action == "cancel") then return end
        if action == "close" then app.close(); return end
        if action == "help" then app.show(true); return end
        if action == "expanded" then
            isExpanded = not isExpanded
        elseif action == "apply" then
            applyDraft()
        elseif action == "cancel" then
            reset()
        elseif action == "invite" then
            local _, feedback = service.invite(snapshot.Info.inviteurl)
            message = feedback .. (isDirty and " Changes not applied." or "")
        elseif action == "follow" or action == "restore" then
            if game then
                draft = model.newDraft(game)
                markDirty()
            else
                message = problem or "Waiting for the game."
            end
        else
            draft.mode = "custom"
            if presets[action] then
                draft.activity = presets[action]
            elseif action == "party" then
                draft.isPartyEnabled = not draft.isPartyEnabled
            elseif action == "countdown" then
                draft.isCountdownEnabled = not draft.isCountdownEnabled
                draft.isCountdownResetRequested = draft.isCountdownEnabled
            elseif action == "gameTime" or action == "restart" then
                draft.isCountdownEnabled = false
                draft.timerMode = action == "restart" and "restart" or "game"
                draft.isRestartRequested = action == "restart"
            end
            markDirty()
        end
        render()
    end

    function app.resized(_, _, _, name)
        if isRendering then return end
        if (isOpen and name == main.name) or (isHelpOpen and name == help.name) then
            collect()
            render(nil, name == help.name)
        end
    end

    function app.updated(event)
        if isStopped then return end
        collect()
        game, problem, snapshot = service.read(snapshot, event)
        if game and draft.mode == "game" then draft = model.newDraft(game) end
        if game and applied and applied.form.mode == "custom" and not pending then
            -- [PSEUDO] Let Mudlet process the GMCP packet first. Reuse absolute times
            -- and only the last successful Apply, even with pending edits on screen.
            pending = tempTimer(0, function()
                pending = nil
                if isStopped or not game or not applied or applied.form.mode ~= "custom" then return end
                local target = model.copy(applied)
                if target.form.timerMode == "game" and not target.form.isCountdownEnabled then
                    target.startTime = game.startTime
                end
                if target.endTime <= os.time() then target.endTime = 0 end
                local success, feedback = service.apply(target)
                if not success then
                    applied = nil
                    message = "Custom updates stopped. " .. feedback
                    report(message)
                    render()
                end
            end)
        end
        render()
    end

    function app.disconnect()
        cancelPending()
        applied, game, snapshot = nil, nil, {Info = {}, Status = {}}
        problem = "Waiting for Discord data from the game."
        app.close()
        isExpanded = false
    end

    function app.shutdown()
        if isStopped then return end
        isStopped = true
        app.close()
        cancelPending()
        if editor then editor:destroy() end
        if guide then guide:destroy() end
    end

    function app.handleCommand(input)
        if isStopped then return end
        local action = tostring(input or ""):lower():match("^%s*(.-)%s*$")
        if action == "close" then app.close(); return end
        if action == "clear" then
            stopAndClear()
            if not isOpen then report(clearStatus) end
            return
        end
        if action == "off" then
            applied = nil
            cancelPending()
            app.close()
            report("Custom updates stopped. The next game update controls your presence.")
            return
        end
        if action == "" or action == "show" or action == "help" then
            local ok, err = pcall(app.show, action == "help")
            if not ok then
                app.close()
                report("Could not open the form. " .. tostring(err))
            end
            return
        end
        report("Use .discord [show|help|clear|close|off|status|update].")
    end
    return app
end
return controller
-- [PSEUDO] END PROGRAM
