-- chi_runtime.lua — Chi language runtime (pure Lua)
-- Requires: utf8 (global), chistr (global) — loaded before this file

-- String constructor
function chi_new_string(value)
    return tostring(value)
end

-- String conversion
function chi_tostring(value)
    local t = type(value)
    if t == 'function' then
        return '<function>'
    elseif t == 'nil' then
        return 'unit'
    else
        return tostring(value)
    end
end

-- Type checking
function chi_is_float(value)
    if type(value) == "number" then
        local f = value % 1
        if f ~= 0 then
            return true
        end
    end
    return false
end

function chi_is_int(value)
    if type(value) == "number" then
        local f = value % 1
        if f == 0 then
            return true
        end
    end
    return false
end

function chi_is_record(value)
    local meta = getmetatable(value)
    if meta then
        return meta.isRecord or false
    end
    return false
end

function chi_is_array(value)
    local meta = getmetatable(value)
    if meta then
        return meta.isArray or false
    end
    return false
end

-- I/O
chi_print = function(to_show, flush)
    io.write(chi_tostring(to_show))
    if not flush then io.flush() end
end

chi_println = function(to_show, flush)
    io.write(chi_tostring(to_show), "\n")
    if not flush then io.flush() end
end

-- Module loading
chi_reload_module = function(module)
    package.loaded[module] = nil
    require(module)
end

chi_load_module = function(path)
    local f=io.open(path,'r')
    if f == nil then
        chi_println("Error!")
    end
    local r=f:read('a')
    f:close()
    local loader, error = load(r)
    if loader == nil then
        chi_println('Error loading ' .. path .. ':')
        chi_println(error)
    else
        loader()
    end
end

-- Iterates a string by code point: yields (1-based character position, character).
function chi_string_chars(s)
    local codes = utf8.codes(s)
    local index = 0
    return function()
        local _, cp = codes()
        if cp == nil then return nil end
        index = index + 1
        return index, utf8.char(cp)
    end
end

-- Byte offsets of the characters of the two most recently indexed strings:
-- offsets[k - 1] is where character k starts, offsets[n] is #s + 1.
local ffi = require("ffi")
local idx_s1, idx_off1, idx_n1
local idx_s2, idx_off2, idx_n2

local function string_offsets(s)
    local n = utf8.len(s)
    local offsets = ffi.new("int32_t[?]", n + 1)
    local k = 0
    for pos in utf8.codes(s) do
        offsets[k] = pos
        k = k + 1
    end
    offsets[n] = #s + 1
    return offsets, n
end

-- s[i]: the character at code point position i; a negative i counts from the end.
function chi_string_index(s, i)
    local offsets, n
    if s == idx_s1 then
        offsets, n = idx_off1, idx_n1
    elseif s == idx_s2 then
        offsets, n = idx_off2, idx_n2
        idx_s1, idx_off1, idx_n1, idx_s2, idx_off2, idx_n2 = s, offsets, n, idx_s1, idx_off1, idx_n1
    else
        offsets, n = string_offsets(s)
        idx_s1, idx_off1, idx_n1, idx_s2, idx_off2, idx_n2 = s, offsets, n, idx_s1, idx_off1, idx_n1
    end
    local k = i < 0 and n + i + 1 or i
    if k < 1 or k > n or k ~= math.floor(k) then
        error("string index " .. i .. " is out of range for a string of length " .. n, 2)
    end
    return string.sub(s, offsets[k - 1], offsets[k] - 1)
end

-- Record iteration
function chi_record_pairs(record)
    local f,s,i = pairs(record)
    local next = function(state, last)
        local k,v = f(state, last)
        if k then
            return k, v
        else
            return k, v
        end
    end
    return next, s, i
end

-- Metatables
array_meta_table = {
    isArray = true,
    __tostring = function(arr)
        local s = {}
        for _, v in ipairs(arr) do
            table.insert(s, chi_tostring(v))
        end
        return "[" .. table.concat(s, ", ") .. "]"
    end
}

function chi_new_array(...)
    local array = { ... }
    setmetatable(array, array_meta_table)
    return array
end

record_meta_table = {
    isRecord = true,
    __tostring = function(rec)
        local s = {}
        for k, v in pairs(rec) do
            table.insert(s, chi_tostring(k) .. ": " .. chi_tostring(v))
        end
        return "{" .. table.concat(s, ", ") .. "}"
    end
}

-- Per-variant metatables for `data` constructors, memoised by variant name.
-- Each clones the record metatable behavior (isRecord = true so a variant
-- value is still a valid record for field access / chi_is_record, plus the
-- record __tostring) and adds the nominal variant tag that `is`/`as` check.
local __chi_variant_metas = {}
function chi_variant_meta(name)
    local m = __chi_variant_metas[name]
    if m == nil then
        m = {
            isRecord = true,
            variantName = name,
            __tostring = record_meta_table.__tostring
        }
        __chi_variant_metas[name] = m
    end
    return m
end

function chi_is_variant(value, name)
    local meta = getmetatable(value)
    if meta then
        return meta.variantName == name
    end
    return false
end

-- Global chi namespace (used by define)
chi = {}

-- Package definition helper
function define(module, package, name, public, mutable, type, value)
    local p = chi[module][package]
    p._package[name] = {
        public = public,
        mutable = mutable,
        type = type,
        value = value
    }
end

-- Effect handling
function chi_handle_effect(co, resumeValue, handlers)
    local ok, effectName, effectArgs = coroutine.resume(co, resumeValue)
    if not ok then
        -- A message a module's handler mapped inside the coroutine keeps the
        -- marker that stops outer handlers from mapping it again.
        local maps = __chi_line_maps
        if maps then
            for level = 0, 2 do
                local info = debug.getinfo(co, level, "f")
                if info and info.func == maps.rethrow then maps.rethrow(effectName) end
            end
        end
        error(effectName, 0)
    end
    if coroutine.status(co) == "dead" then
        return effectName
    end
    local handler = handlers[effectName]
    if handler ~= nil then
        local result = handler(effectArgs)
        return chi_handle_effect(co, result, handlers)
    else
        local outerResult = coroutine.yield(effectName, effectArgs)
        return chi_handle_effect(co, outerResult, handlers)
    end
end

-- Type decoder (for Lua-literal type format)
function chi_decode_type(spec)
    return load("return " .. spec)()
end

-- Standalone mode stub for chi_compile
if not chi_compile then
    chi_compile = function()
        error("chi_compile not available in standalone mode")
    end
end

-- Bootstrap packages
-- Type strings use the Lua table literal format (no JVM dependency)
local _T_fn_any_unit       = '{tag="fn",types={{tag="any"},{tag="unit"}},typeParams={},defaults=0}'
local _T_fn_string_string  = '{tag="fn",types={{tag="string"},{tag="string"}},typeParams={},defaults=0}'
local _T_fn_string_any     = '{tag="fn",types={{tag="string"},{tag="any"}},typeParams={},defaults=0}'
local _T_fn_string_a       = '{tag="fn",types={{tag="string"},{tag="var",name="a",level=1}},typeParams={"a"},defaults=0}'
local _T_fn_string_unit    = '{tag="fn",types={{tag="string"},{tag="unit"}},typeParams={},defaults=0}'
local _T_fn_any_string     = '{tag="fn",types={{tag="any"},{tag="string"}},typeParams={},defaults=0}'

package.loaded['std/lang'] = {
    _types = {},
    _package = {
        println    = { public=true, mutable=false, type=_T_fn_any_unit },
        print      = { public=true, mutable=false, type=_T_fn_any_unit },
        compileLua = { public=true, mutable=false, type=_T_fn_string_string },
        eval       = { public=true, mutable=false, type=_T_fn_string_any },
        embedLua   = { public=true, mutable=false, type=_T_fn_string_a },
        luaExpr    = { public=true, mutable=false, type=_T_fn_string_a },
        reload     = { public=true, mutable=false, type=_T_fn_string_unit },
        loadModule = { public=true, mutable=false, type=_T_fn_string_unit },
    },
    print = chi_print,
    println = chi_println,
    compileLua = function(chi_code) return chi_compile(chi_code) end,
    eval = function(chi_code)
        local code, err = chi_compile(chi_code)
        if not code then
            error("eval: compilation failed: " .. (err or "unknown compilation error"), 2)
        end
        return load(code)()
    end,
    reload = chi_reload_module,
    loadModule = chi_load_module
}

package.loaded['std/lang.any'] = {
    _package = {
        toString = { public=true, mutable=false, type=_T_fn_any_string }
    },
    _types = {},
    toString = chi_tostring
}

package.loaded['user/default'] = {
    _package = {},
    _types = {}
}
