-- HalleyMac 0.4.3: verifica in sola lettura del percorso POSIX del documento Word.
-- Prima conta i documenti, poi interroga ciascuno singolarmente.
-- Non considera errori di Word come "CLOSED": l'errore risale al programma.
on run argv
    if (count of argv) is not 1 then error "Manca il percorso RTF" number -50
    set expectedPath to item 1 of argv as text

    tell application id "com.microsoft.Word"
        set documentCount to count of documents
        if documentCount is 0 then return "CLOSED"
        repeat with documentIndex from 1 to documentCount
            -- 'posix full name' e' la proprieta' dei documenti di Word
            -- che restituisce il percorso assoluto in formato POSIX.
            set currentPath to (posix full name of document documentIndex) as text
            if currentPath is expectedPath then return "OPEN"
        end repeat
    end tell
    return "CLOSED"
end run
