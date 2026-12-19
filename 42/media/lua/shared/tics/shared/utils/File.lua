local CRC32 = require('tics/shared/libs/crc32/crc32')


local File = {}

local LEGACY_ROOT = 'Lua/'

-- Since 42.23 the game writes the files of a mod in Zomboid/mod_storage/<mod id in lowercase>/
-- and reads Zomboid/Lua/ only for a file that is not there yet. Before 42.23 everything is in
-- Zomboid/Lua/. Paths are relative to the Zomboid directory.
local storageRoot
local function StorageRoot()
    if storageRoot == nil then
        local modId = getModStorage ~= nil and getCallingModId ~= nil and getCallingModId() or nil
        storageRoot = modId and ('mod_storage/' .. modId:lower() .. '/') or LEGACY_ROOT
    end
    return storageRoot
end

local function ExistsIn(root, path)
    return serverFileExists('../' .. root .. path)
end

-- in the mod storage or still in Zomboid/Lua
function File.exists(path)
    local root = StorageRoot()
    return ExistsIn(root, path) or (root ~= LEGACY_ROOT and ExistsIn(LEGACY_ROOT, path))
end

function File.createDirectory(path, fileName)
    -- create useless file to ensure the directory is created
    local fullPath
    if fileName then
        fullPath = path .. '/' .. fileName
    else
        fullPath = path .. '/delete_me'
    end
    if ExistsIn(StorageRoot(), fullPath) then
        return
    end
    getFileOutput(fullPath)
    endFileOutput()
end

function File.readAllBytes(path)
    if path == nil then
        print('TICS error: File.readAllBytes: path is nil')
        return
    end
    local file = getFileInput(path)
    if file == nil then
        print('TICS error: File.readAllBytes: could not read avatar file at :"' .. path .. '"')
        return
    end
    local data = {}
    local checksum = CRC32.newcrc32()
    -- in build 42 a Java exception thrown by readUnsignedByte at the end of the file
    -- becomes a Lua error, so we check the remaining bytes before each read instead
    while file:available() > 0 do
        local byte = file:readUnsignedByte()
        checksum:update(byte)
        table.insert(data, byte)
    end
    endFileInput()
    return data, checksum
end

function File.writeAllBytes(data, path)
    local outFile = getFileOutput(path)
    if outFile == nil then
        print('TICS error: File.writeAllBytes: failed to write file in path: ' .. path)
        return
    end
    for _, byte in pairs(data) do
        outFile:writeByte(byte)
    end
    endFileOutput()
end

-- The settings, logs and journal were in Zomboid/Lua/TICS/. Since 42.23 they are in the folder
-- of the mod, without the TICS/ folder: Zomboid/mod_storage/<mod id>/logs/...
local OLD_DATA_DIRECTORY = 'TICS/'

-- path of a directory of the text data files ('logs/', 'settings/', 'journal/')
function File.dataDirectory(name)
    if StorageRoot() == LEGACY_ROOT then
        return OLD_DATA_DIRECTORY .. name
    end
    return name
end

-- Since 42.23 a text data file is moved to its new path the first time it is used: it is copied
-- from TICS/<path> in the mod storage (then deleted there) or in Zomboid/Lua (the game cannot
-- delete there). Lua cannot list directories, so only the files TICS uses are moved.
local checkedForMove = {}
local function MoveOldDataFile(path)
    local root = StorageRoot()
    if root == LEGACY_ROOT or checkedForMove[path] then
        return
    end
    checkedForMove[path] = true
    if ExistsIn(root, path) then
        return
    end
    local oldPath = OLD_DATA_DIRECTORY .. path
    local inStorage = ExistsIn(root, oldPath)
    if not inStorage and not ExistsIn(LEGACY_ROOT, oldPath) then
        return
    end
    local reader = getFileReader(oldPath, false) -- the game reads the mod storage, then Zomboid/Lua
    if reader == nil then
        return
    end
    local writer = getFileWriter(path, true, false)
    if writer == nil then
        reader:close()
        print('TICS error: File: failed to move file "' .. oldPath .. '" to "' .. path .. '"')
        return
    end
    while true do
        local line = reader:readLine()
        if line == nil then
            break
        end
        writer:writeln(line)
    end
    reader:close()
    writer:close()
    if inStorage then
        getModStorage():delete(oldPath)
    end
end

-- reader of a text data file, nil if it does not exist
function File.getReader(path)
    MoveOldDataFile(path)
    return getFileReader(path, false)
end

-- writer of a text data file, it must be closed
function File.getWriter(path, append)
    MoveOldDataFile(path)
    return getFileWriter(path, true, append == true)
end

function File.writeStringWithNewLine(text, path)
    local outFile = File.getWriter(path, true)
    if outFile == nil then
        print('TICS error: File.writeString: failed to write file in path: ' .. path)
        return
    end
    outFile:writeln(text)
    outFile:close()
end

local function AbsolutePath(root, path)
    local absolutePath = getMyDocumentFolder() .. '/' .. root .. path
    return (absolutePath:gsub('\\', '/'):gsub('/+', '/'))
end

-- Absolute path of a file: where the game reads it, so in Zomboid/Lua for a file written
-- before 42.23 that is not in the mod storage, else where it is or will be written.
function File.getAbsolutePath(path)
    local root = StorageRoot()
    if root ~= LEGACY_ROOT and not ExistsIn(root, path) and ExistsIn(LEGACY_ROOT, path) then
        root = LEGACY_ROOT
    end
    return AbsolutePath(root, path)
end

-- Absolute path of the directory where new files are written (the mod storage since 42.23).
function File.getStorageAbsolutePath(path)
    return AbsolutePath(StorageRoot(), path)
end

-- Loads a texture from the files of the mod.
function File.getTexture(path)
    if path == nil then
        return nil
    end
    return getTexture(File.getAbsolutePath(path))
end

-- true if the file does not exist or has no content (File.remove only empties files)
function File.isEmpty(path)
    if not File.exists(path) then
        return true
    end
    local file = getFileInput(path)
    if file == nil then
        return true
    end
    local empty = file:available() <= 0
    endFileInput()
    return empty
end

-- lists the files (not the directories) of a directory, in the mod storage and Zomboid/Lua, nil if it does not exist
function File.listFiles(directory)
    local files = listFilesInZomboidLuaDirectory(directory)
    if files == nil then
        return nil
    end
    local result = {}
    for i = 0, files:size() - 1 do
        table.insert(result, files:get(i))
    end
    return result
end

function File.remove(path) -- we can only erase the bytes of the file, not the file
    File.writeAllBytes({}, path)
end

return File
