-- Controlla soltanto se il file RTF specifico e ancora aperto in Word.
-- La porzione che fa riferimento al dizionario Word viene compilata a runtime.
-- Se anche un solo documento non ha un percorso leggibile NON dedurre CLOSED.
-- Evita inoltre la coercizione «as text» nel contesto di Microsoft Word.
on run argv
    if (count of argv) is not 1 then error "Manca il percorso RTF" number -50
    set expectedPath to item 1 of argv as text

    set linesOfScript to {¬
        "tell application id \"com.microsoft.Word\"", ¬
        "    set openPaths to {}", ¬
        "    set documentCount to count of documents", ¬
        "    repeat with documentIndex from 1 to documentCount", ¬
        "        try", ¬
        "            set end of openPaths to posix full name of document documentIndex", ¬
        "        on error errorText number errorCode", ¬
        "            if errorCode is -1700 then", ¬
        "                set end of openPaths to missing value", ¬
        "            else", ¬
        "                error errorText number errorCode", ¬
        "            end if", ¬
        "        end try", ¬
        "    end repeat", ¬
        "end tell", ¬
        "return openPaths"}
    set AppleScript's text item delimiters to linefeed
    set scriptText to linesOfScript as text
    set AppleScript's text item delimiters to ""
    set openPaths to run script scriptText

    set unreadablePath to false
    repeat with documentPath in openPaths
        try
            set rawPath to contents of documentPath
            if rawPath is missing value then
                set unreadablePath to true
            else
                set readablePath to rawPath as text
                if readablePath is expectedPath then return "OPEN"
            end if
        on error errorText number errorCode
            if errorCode is -1700 then
                set unreadablePath to true
            else
                error errorText number errorCode
            end if
        end try
    end repeat

    -- Con un documento non identificabile non possiamo certificare la chiusura
    -- del target. Restituiamo -1700 e lasciamo decidere al controller il retry.
    if unreadablePath then error "Word ha restituito un percorso non leggibile" number -1700
    return "CLOSED"
end run
