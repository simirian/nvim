-- simirian's Neovim
-- file explorer plugin

-- Credit where it's due, this plugin was heavily inspired by peer plugins like
-- dirbuf and oil. It just aims to be smaller and perhaps a little simpler.

local async = require("async")

vim.g.loaded_netrw = 1
vim.g.loaded_netrwPlugin = 1
vim.g.loaded_nvim_dir_plugin = 1 -- nvim added a *new* file explorer for some reason

local augroup = vim.api.nvim_create_augroup("fex", { clear = true })
local ns = vim.api.nvim_create_namespace("fex")

--- Map of buffer numbers to threads. This is required because vim buffers can't
--- store async routines.
--- @type table<integer, Async>
local upthreads = {}

--- Stores a temporary buffer number.
--- @type integer | nil
local _tmp_buffer

--- Returns the fex temporary buffer.
--- @return integer
local function tmp_buffer()
  if _tmp_buffer then return _tmp_buffer end
  _tmp_buffer = vim.api.nvim_create_buf(false, true)
  return _tmp_buffer
end

--- Creates a file or directory if the path ends in '/'. The path must not yet
--- exist. Parent directories will be created as needed.
--- @param path string The path to create.
local function mk(path)
  local em = "FEXE5: filesystem error when creating " .. path .. ": "
  local parent = vim.fs.normalize(path):match(".*/")
  if not vim.uv.fs_stat(parent) then
    mk(parent .. "/")
  end
  if path:sub(#path) == "/" then
    local _, err = vim.uv.fs_mkdir(path, 493) -- 755
    assert(not err, em .. (err or ""))
  else
    local fd, err = vim.uv.fs_open(path, "a", 420) -- 644
    assert(fd, em .. (err or ""))
    _, err = vim.uv.fs_close(fd)
    assert(not err, em .. (err or ""))
  end
end

--- Copies a source file or directory to a destination. The destination must not
--- yet exist. Parent directories will be created as needed.
--- @param src string Location of the source to be copied.
--- @param dst string Location to place  acopy of the source.
local function cp(src, dst)
  local em = "FEXE5: filesystem error when copying " .. src .. " to " .. dst .. ": "
  local parent = vim.fs.normalize(dst):match(".*/")
  if not vim.uv.fs_stat(parent) then
    local _, err = mk(parent .. "/")
    assert(not err, em .. (err or ""))
  end
  local function cp(src, dst, type) --- @diagnostic disable-line: redefined-local
    if type == "file" then
      local _, err = vim.uv.fs_copyfile(src, dst)
      assert(not err, em .. (err or ""))
    elseif type == "directory" then
      local _, err = vim.uv.fs_mkdir(dst, 493)
      assert(not err, em .. (err or ""))
      for fname, ftype in vim.fs.dir(src) do
        cp(src .. "/" .. fname, dst .. "/" .. fname, ftype)
      end
    elseif type == "link" then
      local target, err = vim.uv.fs_readlink(src)
      assert(target, em .. (err or ""))
      _, err = vim.uv.fs_symlink(target, dst)
      assert(not err, em .. (err or ""))
    end
  end
  local stat, err = vim.uv.fs_lstat(src)
  assert(stat, em .. (err or ""))
  cp(src, dst, stat.type)
end

--- Moves a source file to the destination location. The destination must not
--- yet exist. Parent directories will be created as needed.
--- @param src string Location of the source to be moved.
--- @param dst string Location to move the source to.
local function mv(src, dst)
  local parent = vim.fs.normalize(dst):match(".*/")
  if not vim.uv.fs_stat(parent) then
    mk(parent .. "/")
  end
  local _, err = vim.uv.fs_rename(src, dst)
  assert(not err, "FEXE5: filesystem error when moving " .. src .. " to " .. dst .. ": " .. (err or ""))
end

--- Removes a file at the given path from the file ssytem.
--- @param path string The path to be removed.
local function rm(path)
  local em = "FEXE5: filesystem error when removing " .. path .. ": "
  local function rm(path, type) --- @diagnostic disable-line: redefined-local
    if type == "directory" then
      for fname, ftype in vim.fs.dir(path) do
        rm(path .. "/" .. fname, ftype)
      end
      local _, err = vim.uv.fs_rmdir(path)
      assert(not err, em .. (err or ""))
      -- delete fex buffers when they're removed from the filesystem
      local bufnr = vim.fn.bufnr(path)
      if bufnr ~= -1 then
        upthreads[bufnr]:abort()
        upthreads[bufnr] = nil
      end
    else
      local _, err = vim.uv.fs_unlink(path)
      assert(not err, em .. (err or ""))
    end
  end
  local stat, err = vim.uv.fs_stat(path)
  assert(stat, em .. (err or ""))
  rm(path, stat.type)
end

--- Map from ids to names.
--- @type table<integer, string>
local names = {}

--- Map from names to ids.
--- @type table<string, integer>
local ids = {}

--- Keeps track of the next free id.
--- @type integer
local nextid = 1

--- Swaps betwen a file's name and id.
--- @param item string|integer The item to swap.
--- @return string|integer
local function swapnameid(item)
  if type(item) == "number" then
    return names[item]
  elseif ids[item] then
    return ids[item]
  else
    names[nextid] = item --[[@as string]]
    ids[item] = nextid
    nextid = nextid + 1
    return nextid - 1
  end
end

--- Updates a fex directory buffer.
--- @param bufnr integer The buffer to update.
local function dir_sync(bufnr)
  local bufname = vim.api.nvim_buf_get_name(bufnr)
  local stat = vim.uv.fs_stat(bufname)
  if not stat or stat.type ~= "directory" then
    vim.api.nvim_buf_delete(bufnr, { force = true })
    return
  end
  if upthreads[bufnr] then
    upthreads[bufnr]:abort()
  end
  vim.b[bufnr].fex_loading = true
  upthreads[bufnr] = async(function()
    vim.api.nvim_buf_clear_namespace(bufnr, ns, 0, -1)
    local children = {}
    -- get and filter children
    local fd, err = vim.uv.fs_scandir(bufname)
    assert(fd, "FEXE5: filesystem error when reading " .. bufname .. ": " .. (err or ""))
    local fname, ftype = vim.uv.fs_scandir_next(fd)
    while fname do
      coroutine.yield()
      local path = vim.fs.normalize(bufname .. "/" .. fname)
      local dir = ftype == "directory" and 1 or 0
      local ttype
      if ftype == "link" then
        ttype = vim.uv.fs_stat(path).type
        dir = ttype == "directory" and 1 or 0
      end
      if vim.b[bufnr].fex_showhidden or fname:sub(1, 1) ~= "." then
        table.insert(children, { name = fname, path = path, type = ftype, ttype = ttype, dir = dir })
      end
      fname, ftype = vim.uv.fs_scandir_next(fd)
    end
    -- if ftype is a string, then we have a fail, if it's nil then we just hit the last item
    assert(type(ftype) ~= "string", "FEXE5: filesystem error when reading " .. bufname .. ": " .. (ftype or ""))
    -- sort children
    table.sort(children, function(a, b) return a.dir == b.dir and a.name < b.name or a.dir > b.dir end)
    vim.b[bufnr].fex_visible = children
    -- make lines
    local lines = vim.tbl_map(function(child)
      coroutine.yield()
      return ("/%x\t%s"):format(swapnameid(child.path), child.name)
    end, children)
    -- set lines
    local ul = vim.bo[bufnr].ul
    vim.bo[bufnr].ul = -1
    vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, lines)
    vim.bo[bufnr].ul = ul
    vim.bo[bufnr].modified = false
    vim.b[bufnr].fex_loading = false
    -- set marks
    for i, line in ipairs(lines) do
      coroutine.yield()
      local ico, hl
      if children[i].type == "directory" then
        ico, hl = "", "Directory"
      elseif children[i].dir == 1 then
        ico, hl = "", "Directory"
      else
        ico, hl = require("icons").get(line:match("\t(.*)"))
      end
      vim.api.nvim_buf_set_extmark(bufnr, ns, i - 1, 0, {
        virt_text = { { ico .. " ", hl } },
        virt_text_pos = "inline",
        line_hl_group = children[i].dir == 1 and "Directory" or nil,
        end_col = line:find("\t", 1, false) - 1,
        conceal = "",
        invalidate = true,
      })
    end
    -- update cursor position in current buffer
    if vim.bo.ft == "fex" then
      local line = vim.api.nvim_get_current_line()
      local cursor = vim.api.nvim_win_get_cursor(0)
      local col = line:find("\t", 1, true) or 0
      vim.api.nvim_win_set_cursor(0, { cursor[1], col })
    end
  end)
  upthreads[bufnr]:run()
end

local function dir_update(bufnr)
  local bufname = vim.api.nvim_buf_get_name(bufnr)
  local stat = vim.uv.fs_stat(bufname)
  if not stat or stat.type ~= "directory" then
    vim.cmd.buffer(tmp_buffer())
    vim.api.nvim_buf_delete(bufnr, {force = true})
    vim.cmd.edit(bufname)
  else
    dir_sync(bufnr)
  end
end

--- Map from source ids to a set of destinations. An id of 0 indicates that a
--- file is completely new.
--- @type table<integer, table<string, true>>
local changes = {}

--- Map from target names to the number of times that target has been specified.
--- @type table<string, integer>
local targets = {}

--- Adds all files in a fex buffer to the changes listing.
--- @param bufnr integer The buffer to get the changes of.
--- @return boolean ok
local function dir_add_changes(bufnr)
  local bufname = vim.api.nvim_buf_get_name(bufnr)
  local ok = true
  for _, line in ipairs(vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)) do
    if not line:match("^%s*$") then
      local id, name = 0, line
      if line:sub(1, 1) == "/" then
        id, name = line:match("^/([%da-f]*)\t(.*)$")
        id = tonumber(id --[[@as string]] or "", 16)
      end
      if id and name then
        changes[id] = changes[id] or {}
        name = vim.fs.normalize(bufname .. "/" .. name) .. line:match("/?$")
        changes[id][name] = true
        targets[name] = targets[name] or {}
        targets[name][1] = targets[name][1] and targets[name][1] + 1 or 1
        if id == 0 then
          targets[name][0] = true
        else
          targets[name][swapnameid(id)] = true
        end
      else
        vim.notify("FEXE1: malformed line in fex buffer " .. bufname .. ": " .. line, vim.log.levels.ERROR, {})
        ok = false
      end
    end
  end
  for _, child in ipairs(vim.b[bufnr].fex_visible) do
    local id = swapnameid(vim.fs.normalize(bufname .. "/" .. child.name))
    changes[id] = changes[id] or {}
  end
  return ok
end

local function add_changes()
  local ok = true
  for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
    if vim.b[bufnr].fex_loading then
      vim.notify("FEXE6: fex buffer is loading: " .. vim.api.nvim_buf_get_name(bufnr))
      return false
    end
    if vim.b[bufnr].fex_visible then
      if not dir_add_changes(bufnr) then
        ok = false
      end
    end
  end
  return ok
end

--- Checks if the changes the user has made to fex buffers are all valid.
--- @return boolean valid
local function validate()
  local errors = {}
  local srcnames = {}
  for srcid, dstset in pairs(changes) do
    if srcid ~= 0 then
      local src = swapnameid(srcid)
      local t1 = next(dstset)     -- if this isn't the name then there was a move/delete
      local t2 = next(dstset, t1) -- if this exists then there there was a copy
      if t2 or t1 ~= src then
        table.insert(srcnames, src)
      end
    end
  end
  -- ensure no changes are made within a modified directory
  for i, src in ipairs(srcnames) do
    for j, subsrc in ipairs(srcnames) do
      if i ~= j and subsrc:find(src .. "/", 1, true) == 1 then
        table.insert(errors, "FEXE2: modified child of modified directory: " .. subsrc .. " in " .. src)
      end
    end
    for target, srcs in pairs(targets) do
      if src ~= target and target:find(src .. "/", 1, true) == 1 and srcs[target] ~= true then
        table.insert(errors, "FEXE2: modified child of modified directory: " .. target .. " in " .. src)
      end
    end
  end
  -- ensure all sources actually exist
  for _, src in ipairs(srcnames) do
    local _, err = vim.uv.fs_stat(src)
    if err then
      table.insert(errors, "FEXE3: source does not exist: " .. src .. " with " .. err)
    end
  end
  -- ensure no target is specified twice
  for target, srcs in pairs(targets) do
    if srcs[1] > 1 then
      table.insert(errors, "FEXE4: multiply defined target: " .. target)
    end
  end
  -- ensure no files which aren't managed by fex get overwritten
  for target in pairs(targets) do
    local parent = target:match("(.*/).+/?$")
    local bufnr = vim.fn.bufnr(parent)
    if bufnr == -1 then
      local stat = vim.uv.fs_stat(target)
      if stat then
        table.insert(errors, "FEXE7: foreign file overwrite: " .. target)
      end
    end
  end
  if next(errors) then
    table.insert(errors, "Use `:h FEXE#` to learn more about fex errors.")
    vim.notify(table.concat(errors, "\n"), vim.log.levels.ERROR, {})
  end
  return not next(errors)
end

--- Confirms the changes to be made with the user.
--- @return boolean confirmed
local function confirm()
  local msg = "Commit these changes to the file system?\n"
  for srcid, dstset in pairs(changes) do
    if srcid == 0 then
      for dst in pairs(dstset) do
        msg = ("%smk %s\n"):format(msg, dst)
      end
    else
      local src = swapnameid(srcid)
      local copy = vim.deepcopy(dstset)
      local keep = copy[src] or false
      copy[src] = nil
      local strs = {}
      for dst in pairs(copy) do
        if keep or next(copy, dst) then
          table.insert(strs, ("cp %s %s\n"):format(src, dst))
        else
          table.insert(strs, ("mv %s %s\n"):format(src, dst))
        end
      end
      if not next(strs) and not keep then
        table.insert(strs,("rm %s\n"):format(src))
      end
      msg = msg .. table.concat(strs)
    end
  end
  return vim.fn.confirm(msg, "Yes\nNo", 2) == 1
end

--- Commits changes to the file system.
local function commit()
  local fnames = {}
  for srcid, dstset in pairs(changes) do
    if srcid ~= 0 then
      local src = swapnameid(srcid) --[[@as string]]
      if next(dstset) then
        if targets[src] and not dstset[src] then
          fnames[srcid] = os.tmpname()
          mv(src, fnames[srcid])
        else
          fnames[srcid] = src
        end
      else
        rm(src)
        changes[srcid] = nil
      end
    end
  end
  for srcid, dstset in pairs(changes) do
    if srcid == 0 then
      for dst in pairs(dstset) do
        mk(dst)
      end
    else
      local src = fnames[srcid]
      local keep = dstset[src] or false
      dstset[src] = nil
      for dst in pairs(dstset) do
        if keep or next(dstset, dst) then
          cp(src, dst)
        else
          mv(src, dst)
        end
      end
    end
  end
end

local function update()
  for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
    if vim.bo[bufnr].filetype == "fex" then
      dir_update(bufnr)
    end
  end
end

--- Tries to update the file system based on the contents of fex buffers.
local function sync()
  changes = {}
  targets = {}
  if not add_changes() then return end
  if not validate() then return end
  if not confirm() then return end
  commit()
  update()
end

--- Tests if a buffer is a directory.
--- @param bufnr integer The buffer to test.
--- @return boolean
local function test(bufnr)
  local stat = vim.uv.fs_stat(vim.api.nvim_buf_get_name(bufnr))
  return stat ~= nil and stat.type == "directory"
end

--- Sets up a fex buffer.
local function dir_setup(bufnr)
  local bufname = vim.api.nvim_buf_get_name(bufnr)
  local normname = vim.fs.normalize(bufname)
  if bufname ~= normname then
    bufname = normname
    vim.api.nvim_buf_set_name(bufnr, bufname)
  end
  vim.api.nvim_create_autocmd("BufReadCmd", {
    desc = "Update fex directory buffers on read.",
    group = augroup,
    buffer = bufnr,
    callback = function() dir_update(bufnr) end,
  })
  vim.api.nvim_create_autocmd("BufWriteCmd", {
    desc = "Sync fex directories on write.",
    group = augroup,
    buffer = bufnr,
    callback = sync,
  })
  vim.keymap.set("", "<cr>", function()
    local line = vim.api.nvim_get_current_line()
    local name = line:sub(1, 1) == "/" and line:match("\t(.*)") or line
    if not name or name:match("^%s*$") then
      vim.notify("fex: cannot open file", vim.log.levels.ERROR, {})
      return
    end
    local path = vim.fs.normalize(vim.api.nvim_buf_get_name(0) .. "/" .. name)
    vim.uv.fs_lstat(path, function(_, stat)
      if stat and stat.type == "link" then
        vim.uv.fs_realpath(path, function(err, realpath)
          assert(not err, err)
          vim.schedule(function() vim.cmd.edit(vim.fn.fnamemodify(realpath, ":.")) end)
        end)
      else
        vim.schedule(function() vim.cmd.edit(vim.fn.fnamemodify(path, ":.")) end)
      end
    end)
  end, { desc = "Open the item under the cursor.", buffer = bufnr })
  vim.keymap.set("", "gh", function()
    vim.b[bufnr].fex_showhidden = not vim.b[bufnr].fex_showhidden
    dir_update(bufnr)
  end, { desc = "Toggle hidden files in fex buffer.", buffer = bufnr })
  vim.keymap.set("n", "cc", "0f\tlC", { desc = "Quickly rename a file.", buffer = bufnr })
  vim.bo[bufnr].bufhidden = "hide"
  vim.bo[bufnr].swapfile = false
  vim.bo[bufnr].tabstop = 8
  vim.bo[bufnr].filetype = "fex"
  vim.b[bufnr].icon = { "", "Directory"}
  dir_update(bufnr)
end

--- Sets the conceal properties for a window with a fex buffer.
--- @param winnr integer The window to apply settings to.
local function setconceal(winnr)
  if vim.wo[winnr].cole ~= 3 then
    vim.w[winnr].cole = vim.wo[winnr].cole
    vim.wo[winnr].cole = 3
  end
  if vim.wo[winnr].cocu ~= "nvic" then
    vim.w[winnr].cocu = vim.wo[winnr].cocu
    vim.wo[winnr].cocu = "nvic"
  end
end

--- Unsets the conceal properties for a window with a fex buffer.
--- @param winnr integer The window to apply settings to.
local function unsetconceal(winnr)
  if vim.w[winnr].cole then
    vim.wo[winnr].cole = vim.w[winnr].cole
    vim.w[winnr].cole = nil
  end
  if vim.w[winnr].cocu then
    vim.wo[winnr].cocu = vim.w[winnr].cocu
    vim.w[winnr].cocu = nil
  end
end

vim.api.nvim_create_autocmd("BufNew", {
  desc = "Set up fex buffers when they are opened.",
  group = augroup,
  callback = function(e)
    if test(e.buf) then
      dir_setup(e.buf)
    end
  end,
})

vim.api.nvim_create_autocmd("VimEnter", {
  desc = "Bind fex buffers after vim startup.",
  group = augroup,
  once = true,
  callback = function()
    for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
      if test(bufnr) then
        dir_setup(bufnr)
      end
    end
    for _, winnr in ipairs(vim.api.nvim_list_wins()) do
      if vim.bo[vim.api.nvim_win_get_buf(winnr)].ft == "fex" then
        setconceal(winnr)
      end
    end
  end,
})

vim.api.nvim_create_autocmd("BufWinEnter", {
  desc = "Conceal in fex buffers.",
  group = augroup,
  callback = function()
    if vim.bo.ft == "fex" then
      setconceal(0)
    else
      unsetconceal(0)
    end
  end,
})

vim.api.nvim_create_autocmd({ "BufDelete", "BufUnload", "BufWipeout" }, {
  desc = "Remove fex data associated with a buffer when it's removed.",
  group = augroup,
  callback = function()
    if vim.bo.ft == "fex" then
      local bufnr = vim.api.nvim_get_current_buf()
      if upthreads[bufnr] then
        upthreads[bufnr]:abort()
        upthreads[bufnr] = nil
      end
    end
  end,
})

vim.api.nvim_create_autocmd({ "BufEnter", "WinEnter" }, {
  callback = function()
    if vim.bo.ft == "fex" then
      local line = vim.api.nvim_get_current_line()
      if line == "" then return end
      local cursor = vim.api.nvim_win_get_cursor(0)
      local col = line:find("\t", 1, true) or 0
      vim.api.nvim_win_set_cursor(0, { cursor[1], col })
    end
  end,
})
