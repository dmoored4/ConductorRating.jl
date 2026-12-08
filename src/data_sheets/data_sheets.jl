# Shared by the data-sheet readers. Each data sheet is a CSV with the sheet's values as
# printed, read by the Julia file of the same name; see README.md here.

# Rows of a data-sheet CSV as named tuples of strings, keyed by its header. The files are
# written for this package, without quoted fields, so splitting at commas suffices.
function read_data_sheet(path)
    lines = filter(!isempty, readlines(path))
    header = Tuple(Symbol.(split(first(lines), ',')))
    return map(lines[2:end]) do line
        fields = String.(split(line, ','))
        if length(fields) != length(header)
            throw(ArgumentError("$path: expected $(length(header)) fields, got " *
                                "$(length(fields)) in $(repr(line))"))
        end
        NamedTuple{header}(Tuple(fields))
    end
end

# The row of `rows` whose code word is `code_word`, without regard to case.
function find_code_word(rows, code_word, sheet)
    i = findfirst(row -> lowercase(row.code_word) == lowercase(code_word), rows)
    if i === nothing
        code_words = join((row.code_word for row in rows if row.code_word != "-None-"),
                          ", ")
        throw(ArgumentError("no code word $(repr(code_word)) in the $sheet data sheet; " *
                            "it has $code_words"))
    end
    return rows[i]
end

# The number in `column` of a CSV row, with `unit` attached.
quantity(row, column, unit) = parse(Float64, row[column]) * unit

# A size as printed, with its unit: AWG (`#6`, `1/0`) or kcmil.
size_label(size) = startswith(size, "#") || occursin('/', size) ? "$size AWG" :
                   "$size kcmil"
