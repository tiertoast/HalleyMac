-- Legge solo i documenti aperti in Word per identificare la chiusura dell'RTF.
-- Le istruzioni specifiche di Word vengono interpretate solo all'esecuzione.
-- Gli errori vengono propagati; non trattare un errore come "CLOSED".
on run argv
    if (count of argv) is not 1 then error "Manca il percorso RTF" number -50
    set expectedPath to item 1 of argv as text

    set linesOfScript to {¬
        "tell application id \"com.microsoft.Word\"", ¬
        "    set openPaths to {}", ¬
        "    set documentCount to count of documents", ¬
        "    repeat with documentIndex from 1 to documentCount", ¬
        "        set end of openPaths to (posix full name of document documentIndex) as text", ¬
        "    end repeat", ¬
        "end tell", ¬
        "return openPaths"}
    set AppleScript's text item delimiters to linefeed
    set scriptText to linesOfScript as text
    set AppleScript's text item delimiters to ""
    set openPaths to run script scriptText

    repeat with documentPath in openPaths
        if (contents of documentPath) is expectedPath then return "OPEN"
    end repeat
    return "CLOSED"
end run
