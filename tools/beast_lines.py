"""How the shipped beast lists are written: one line of text a beast.

`Data/Compendium.lua` and `Data/ForeverBeasts.lua` keep their long lists as
text, and `Compendium.Rows` there reads a line back into a row the first time
the Compendium is asked for. A list never opened then costs only its text.
`tools/make_compendium.py` and `tools/forever_beasts.py` both write with this.

A line holds the fields in order with "|" between them, empty where a beast
has none, and ";" between the parts of a list. Empty fields at the end are
left off.
"""

BEAST_FIELDS = ["id", "name", "family", "min", "max", "rank", "zone", "x", "y",
                "spawns", "speed", "instance", "also", "respawn"]
SEEN_FIELDS = ["name", "zone", "x", "y", "min", "max"]
# Never use these inside a name or a zone: they would end the field or the text.
MARKS = ("|", ";", "\n", "[", "]", "\\")


def _word(value):
    if isinstance(value, float):
        return str(int(value)) if value == int(value) else f"{value:g}"
    text = str(value)
    if any(mark in text for mark in MARKS):
        raise ValueError(f"{text!r} holds a mark the beast lines use")
    return text


def line(row, fields):
    """One beast as a line of text."""
    extra = set(row) - set(fields)
    if extra:
        raise ValueError(f"no field for {sorted(extra)}")
    words = []
    for field in fields:
        value = row.get(field)
        if value is None or value == "":
            words.append("")
        elif isinstance(value, (list, tuple)):
            words.append(";".join(_word(part) for part in value))
        else:
            words.append(_word(value))
    return "|".join(words).rstrip("|")


def fields_lua(fields):
    return "{ " + ", ".join(f'"{field}"' for field in fields) + " }"


# The reader, written into Data/Compendium.lua by make_compendium.py.
READER = '''\
-- The lists below are text, one beast a line, and are read the first time
-- the Compendium asks: a table for every beast took far more memory, held
-- from login whether or not anyone looked. "|" stands between fields, in the
-- order given beside each text, and ";" between the parts of a list.
local WORDS = { name = true, zone = true, rank = true, instance = true }
local LISTS = { also = true, respawn = true }

--- The rows of a beast text, new tables each time.
function Compendium.Rows(text, fields)
    local rows = {}
    for line in text:gmatch("[^\\n]+") do
        local row, at = {}, 0
        for word in (line .. "|"):gmatch("([^|]*)|") do
            at = at + 1
            local field = fields[at]
            if word ~= "" and field then
                if LISTS[field] then
                    local list = {}
                    for part in word:gmatch("[^;]+") do list[#list + 1] = tonumber(part) or part end
                    row[field] = list
                elseif WORDS[field] then
                    row[field] = word
                else
                    row[field] = tonumber(word)
                end
            end
        end
        rows[#rows + 1] = row
    end
    return rows
end
'''
