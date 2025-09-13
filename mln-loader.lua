-- mln-loader.lua: A robust mpv plugin that uses an external 'mln' utility
-- to resolve and play .mln media link files.
--
-- It uses the `on_load` hook for proactive, immediate handling, and the
-- `on_load_failed` hook as a resilient fallback.

local utils = require 'mp.utils'

-- Primary handler for the 'on_load' event.
-- This runs BEFORE mpv attempts to demux the file.
function on_load_handler()
    local path = mp.get_property("path")

    -- If the file to be loaded is not an .mln file, do nothing.
    if not path or not path:match("%.mln$") then
        return
    end

    mp.osd_message("Proactively resolving .mln file...")

    -- The 'mln' script is smart enough to handle a file path directly.
    local res = utils.subprocess({ args = {"mln", "-v", path} })

    if res.status == 0 then
        local media_path = res.stdout:match("^%s*(.-)%s*$")
        if media_path ~= "" then
            -- Success! Immediately stop loading the .mln file and
            -- load the real media file instead.
            mp.set_property("stream-open-filename", media_path, "replace")
        else
            mp.osd_message("Error: 'mln' utility returned an empty path.")
        end
    else
        mp.osd_message("mln utility error:\n" .. (res.stderr or "Unknown error"))
    end
end

-- Fallback handler for the 'on_load_failed' event.
-- This runs only if mpv has already tried and failed to open the file.
function on_load_failed_handler()
    local path = mp.get_property("path")

    -- If the file that failed was not an .mln file, do nothing.
    if not path or not path:match("%.mln$") then
        return
    end

    mp.osd_message("Fallback: Resolving failed .mln file...")

    local res = utils.subprocess({ args = {"mln", path} })

    if res.status == 0 then
        local media_path = res.stdout:match("^%s*(.-)%s*$")
        if media_path ~= "" then
            -- Success! We can't use 'loadfile' here, so we tell the loader
            -- to retry with the new, correct filename.
            mp.osd_message("Redirecting to: " .. media_path)
            mp.set_property("stream-open-filename", "file://" .. media_path)
        else
            mp.osd_message("Error: 'mln' utility returned an empty path on fallback.")
        end
    else
        mp.osd_message("mln utility error on fallback:\n" .. (res.stderr or "Unknown error"))
    end
end

-- Register both event handlers. 'on_load' is the primary, 'on_load_failed' is the safety net.
mp.add_hook("on_load", 0, on_load_handler)
mp.add_hook("on_load_fail", 0, on_load_failed_handler)
