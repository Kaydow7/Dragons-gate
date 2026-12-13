-- ================================================================
-- Title: github.lua
-- Purpose: Download the public release metadata and, on request, its installer.
-- Author: Kc and project contributors
-- Notes: No credentials, game information or profile data are sent.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM
local modules = ...
local github = {}
local name, url = modules.packageName, modules.githubUrl
local maxBytes = 4 * 1024 * 1024

-- [PSEUDO] The download source is fixed HTTPS. The checksum catches a truncated
-- file or an older cached package while a release is propagating.
local function checksum(data)
    local a, b = 1, 0
    for i = 1, #data do
        a = (a + data:byte(i)) % 65521
        b = (b + a) % 65521
    end
    return string.format("%04x%04x", b, a)
end

local function readBytes(path, limit)
    local file = io.open(path, "rb")
    if not file then return nil end
    local bytes = file:read(limit + 1)
    file:close()
    if bytes and #bytes <= limit then return bytes end
end

--- Create an isolated download queue for one editor instance.
---@param cache string Folder outside the installed package.
function github.new(cache)
    local self, current, sequence = {}, nil, 0
    local session = tostring(self):gsub("[^%w]", "")

    local function disarm(request)
        if request.timer then killTimer(request.timer) end
        for _, id in ipairs(request.handlers) do killAnonymousEventHandler(id) end
        current = nil
    end

    function self.cancel()
        if not current then return end
        local request = current
        disarm(request)
        os.remove(request.path)
    end

    local function download(file, limit, callback)
        if type(downloadFile) ~= "function" then return callback(nil, "Mudlet downloads unavailable.") end
        sequence = sequence + 1
        local path = cache .. "/" .. session .. "-" .. sequence .. ".part"
        local request = {path = path, handlers = {}}
        current = request
        local function finish(problem)
            if current ~= request then return end
            disarm(request)
            local bytes
            if not problem then bytes = readBytes(path, limit) end
            os.remove(path)
            if not bytes then return callback(nil, problem or "Invalid download size.") end
            callback(bytes)
        end
        request.handlers[1] = registerAnonymousEventHandler("sysDownloadDone", function(_, target)
            if target == path then finish() end
        end)
        request.handlers[2] = registerAnonymousEventHandler("sysDownloadError", function(_, _, target)
            if target == path then finish("Cannot download " .. file .. " from GitHub.") end
        end)
        request.timer = tempTimer(30, function()
            request.timer = nil
            finish("GitHub download timed out.")
        end)
        local ok, started = pcall(downloadFile, path, url .. "/" .. file)
        if not ok or not started then finish("Mudlet could not start the GitHub download.") end
    end

    function self.check(callback)
        download(name .. "-release.txt", 128, function(bytes, issue)
            if not bytes then return callback(nil, issue) end
            local version, size, sum = bytes:match("^(%d+%.%d+%.%d+) (%d+) (%x+)%s*$")
            size = tonumber(size)
            if not version or #version > 40 or not size or size < 100 or size > maxBytes or #sum ~= 8 then
                return callback(nil, "GitHub returned invalid release information.")
            end
            callback({version = version, size = size, checksum = sum})
        end)
    end

    function self.fetch(release, callback)
        download(name .. ".mpackage", release.size, function(bytes, issue)
            if not bytes then return callback(nil, issue) end
            if #bytes ~= release.size or checksum(bytes) ~= release.checksum then
                return callback(nil, "The download does not match the GitHub release. Try again later.")
            end
            -- [PSEUDO] Only write into this updater's cache. Keep the installed
            -- package intact until its replacement passes the local checks too.
            local function save(filename, value)
                local file = io.open(cache .. "/" .. filename, "wb")
                if not file then return false end
                local written = file:write(value)
                return file:close() and written
            end
            if not save(name .. ".mpackage", bytes)
                or not save(name .. "-version.txt", release.version .. "\n") then
                return callback(nil, "Could not save the downloaded update.")
            end
            callback(cache)
        end)
    end
    return self
end
return github
-- [PSEUDO] END PROGRAM
