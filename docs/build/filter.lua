-- Turns the kit's fenced divs into HTML. Each block is documented, and used, in the example document.
--
--   ::: warning / ::: note                         callout
--   ::: {.collapse #id summary="..." note="..."}   any content, folded
--   ::: {.code-from src=FILE [part=NAME] [lines=A-B] [lang=sql] [summary="..."]}
--                                                  code read from FILE, folded; the div's own text
--                                                  (meaning, calculation) sits above the code
--   ::: steps                                      an ordered list drawn as a numbered timeline
--   ::: catalogue                                  folded groups of tables with one search box
--   ::: matrix                                     a table whose ticks are centred (CSS only)
--   ![](diagrams/x.svg){.diagram}                  SVG inlined so it takes the page's theme and font
--
-- Code lives once, in its own file. A part is marked in that file with two comment lines of their own,
-- in whatever comment syntax the language uses. Marker lines never show on the page.
--     -- docs:begin load-orders        # docs:begin load-orders        // docs:begin load-orders
--     -- docs:end load-orders          # docs:end load-orders          // docs:end load-orders

local function esc(s)
  return (tostring(s or ''):gsub('&', '&amp;'):gsub('<', '&lt;'):gsub('>', '&gt;'):gsub('"', '&quot;'))
end

local function inline_md(text)
  if not text or text == '' then return '' end
  local html = pandoc.write(pandoc.read(text, 'markdown'), 'html')
  return (html:gsub('^%s*<p>', ''):gsub('</p>%s*$', ''))
end

local function id_attr(el)
  return el.identifier ~= '' and (' id="' .. esc(el.identifier) .. '"') or ''
end

local function wrap(open, blocks, close)
  local out = { pandoc.RawBlock('html', open) }
  for _, b in ipairs(blocks) do out[#out + 1] = b end
  out[#out + 1] = pandoc.RawBlock('html', close)
  return out
end

-- A marker line holds only a comment opener, the marker and an optional comment closer, so a marker that
-- trails real code is never mistaken for one (that code would silently vanish from the page).
local function marker(line, kind, name)
  local rest = line:match('^%s*%S*%s*docs:' .. kind .. '%s+(.-)%s*$')
  if not rest then return false end
  rest = rest:gsub('%s*%*/$', ''):gsub('%s*%-%->$', '')
  return rest == name
end

local function is_marker(line)
  return line:match('^%s*%S*%s*docs:begin%s') or line:match('^%s*%S*%s*docs:end%s')
end

local function read_code(src, part, lines)
  local f = assert(io.open(src, 'r'), 'code-from: cannot open ' .. src)
  local all = {}
  for l in f:lines() do all[#all + 1] = l end
  f:close()
  local first, last = 1, #all
  if part then
    first, last = nil, nil
    for i, l in ipairs(all) do
      if marker(l, 'begin', part) then
        assert(not first, 'code-from: part "' .. part .. '" begins twice in ' .. src)
        first = i + 1
      elseif first and not last and marker(l, 'end', part) then
        last = i - 1
      end
    end
    assert(first, 'code-from: no "docs:begin ' .. part .. '" line in ' .. src)
    assert(last, 'code-from: no "docs:end ' .. part .. '" line after its begin in ' .. src)
  elseif lines then
    local a, b = lines:match('^(%d+)%-(%d+)$')
    assert(a, 'code-from: lines must look like 10-30')
    first, last = tonumber(a), tonumber(b)
    assert(first >= 1 and first <= last and last <= #all,
      'code-from: lines ' .. lines .. ' are outside 1-' .. #all .. ' in ' .. src)
  end
  local out, indent = {}, nil
  for i = first, last do
    if not is_marker(all[i]) then
      out[#out + 1] = all[i]
      local lead = all[i]:match('^(%s*)%S')
      if lead and (not indent or #lead < #indent) then indent = lead end
    end
  end
  -- A part cut from inside a function or class keeps its shape but loses the shared indent.
  if indent and #indent > 0 then
    for k, l in ipairs(out) do out[k] = l:sub(1, #indent) == indent and l:sub(#indent + 1) or l:gsub('^%s+', '') end
  end
  return table.concat(out, '\n'), #out
end

local function callout(el, kind, label)
  return wrap('<aside class="callout ' .. kind .. '" role="note"><span class="ctag">' .. label .. '</span>',
    el.content, '</aside>')
end

local function collapse(el)
  local a = el.attributes
  local only_code = #el.content == 1 and el.content[1].t == 'CodeBlock'
  return wrap(string.format('<details class="fold%s"%s><summary><span class="clabel">%s</span><span class="mm">%s</span></summary>',
    only_code and ' code' or '', id_attr(el), inline_md(a.summary), inline_md(a.note)), el.content, '</details>')
end

local function code_from(el)
  local a = el.attributes
  assert(a.src, 'code-from: needs src=')
  local code, n = read_code(a.src, a.part, a.lines)
  local lang = a.lang or a.src:match('%.(%w+)$') or ''
  local summary = a.summary and inline_md(a.summary)
    or ('<code>' .. esc(a.part or a.src:match('[^/]+$')) .. '</code>')
  local out = { pandoc.RawBlock('html', string.format(
    '<details class="fold code"%s><summary><span class="clabel">%s</span><span class="mm">%s · %d %s</span></summary><div class="code-body">',
    id_attr(el), summary, esc(lang), n, n == 1 and 'line' or 'lines')) }
  for _, b in ipairs(el.content) do out[#out + 1] = b end
  out[#out + 1] = pandoc.RawBlock('html', '<pre class="src"><code>' .. esc(code) .. '</code></pre></div></details>')
  return out
end

local function steps(el)
  local list = el.content[1]
  assert(list and list.t == 'OrderedList', 'steps: needs one numbered list')
  local items = {}
  for i, item in ipairs(list.content) do
    local body = pandoc.write(pandoc.Pandoc(item), 'html')
    items[#items + 1] = string.format('<li><span class="sn" aria-hidden="true">%d</span><div class="sb">%s</div></li>', i, body)
  end
  return pandoc.RawBlock('html', '<ol class="steps">' .. table.concat(items) .. '</ol>')
end

function Div(el)
  if not FORMAT:match('html') then return nil end
  local c = el.classes
  if c:includes('warning') then return callout(el, 'warning', 'Warning') end
  if c:includes('note') then return callout(el, 'note', 'Note') end
  if c:includes('collapse') then return collapse(el) end
  if c:includes('code-from') then return code_from(el) end
  if c:includes('steps') then return steps(el) end
  if c:includes('catalogue') then
    return wrap('<div class="catalogue"' .. id_attr(el) .. '>', el.content, '</div>')
  end
end

-- Inline local SVGs: an <img> could not see the page's colour tokens, so a diagram would not follow
-- the dark theme. Classes on the image (small) pass to the wrapper. Ids inside each inlined copy get a
-- per-copy prefix, so the same SVG used twice, or two templates with the same marker id, cannot collide.
local svg_count = 0
function Image(el)
  if not FORMAT:match('html') or not el.src:match('%.svg$') or el.src:match('^%a+:') then return nil end
  local f = assert(io.open(el.src, 'r'), 'diagram not found: ' .. el.src)
  local svg = f:read('a'):gsub('<%?xml.-%?>', ''):gsub('<!%-%-.-%-%->', ''):gsub('^%s+', '')
  f:close()
  svg_count = svg_count + 1
  local pre = 'd' .. svg_count .. '-'
  local own = {}
  for i in svg:gmatch(' id="([^"]+)"') do own[i] = true end
  local function ref(i) return own[i] and (pre .. i) or i end
  svg = svg:gsub(' id="([^"]+)"', ' id="' .. pre .. '%1"')
    :gsub('url%(#([^)]+)%)', function (i) return 'url(#' .. ref(i) .. ')' end)
    :gsub('href="#([^"]+)"', function (i) return 'href="#' .. ref(i) .. '"' end)
  return pandoc.RawInline('html', '<span class="svg ' .. table.concat(el.classes, ' ') .. '">' .. svg .. '</span>')
end

-- A link to another kit document (a .md that starts with front matter) points at its built HTML;
-- check.py reports it if that page has not been built yet. Other .md links, a README for one, stay as they are.
function Link(l)
  if not FORMAT:match('html') or l.target:match('^%a+:') then return nil end
  local file, frag = l.target:match('^(.-)%.md(#?.*)$')
  if not file then return nil end
  local f = io.open(file .. '.md', 'r')
  if not f then return nil end
  local head = f:read('l'); f:close()
  if head ~= '---' then return nil end
  l.target = file .. '.html' .. frag
  return l
end

-- HTML comments are notes for the people editing the Markdown; they never reach the reader.
function RawBlock(el)
  if el.format == 'html' and el.text:match('^%s*<!%-%-.*%-%->%s*$') then return {} end
end

-- Let the browser size table columns. Pipe tables with long rows otherwise get fixed widths
-- from their dash counts, which squeezes some columns into a word per line.
function Table(t)
  for i, cs in ipairs(t.colspecs) do t.colspecs[i] = { cs[1], pandoc.ColWidthDefault } end
  return t
end
