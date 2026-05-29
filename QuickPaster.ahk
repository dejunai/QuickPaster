#Requires AutoHotkey v2.0
Persistent ; Keeps the script running in the system tray

; Create a global variable to hold our menu
global SnippetMenu := Menu()

; -------------------------------------------------------------------------
; 1. SYSTEM TRAY SETUP
; -------------------------------------------------------------------------
; Add our custom GUI launcher to the tray menu
A_TrayMenu.Add() ; Adds a separator line
A_TrayMenu.Add("Manage Snippets", ShowManager)
A_TrayMenu.Default := "Manage Snippets" ; Makes double-clicking the tray icon open the GUI

; Load the snippets for the first time when the app starts
LoadSnippets()

; -------------------------------------------------------------------------
; 2. CORE APP LOGIC (Loading & Pasting)
; -------------------------------------------------------------------------
LoadSnippets() {
    global SnippetMenu
    SnippetMenu := Menu() ; Create a fresh, empty menu

    ; If the file doesn't exist yet, create an empty one
    if !FileExist("snippets.txt") {
        FileAppend("", "snippets.txt")
    }

    loop read, "snippets.txt" {
        if (A_LoopReadLine = "")
            continue

        ; Split by the first "|" character (Max parts = 2)
        parts := StrSplit(A_LoopReadLine, "|", , 2)

        if (parts.Length >= 2) {
            title := Trim(parts[1])
            value := Trim(parts[2])
            SnippetMenu.Add(title, PasteSnippet.Bind(value))
        }
    }
}

PasteSnippet(value, ItemName, ItemPos, MyMenu) {
    oldClip := A_Clipboard
    A_Clipboard := value
    Sleep 50
    Send "^v"
    Sleep 150
    A_Clipboard := oldClip
}

; Global Hotkey: Ctrl + Right-Click
^RButton:: {
    SnippetMenu.Show()
}

; -------------------------------------------------------------------------
; 3. THE GRAPHICAL USER INTERFACE (GUI)
; -------------------------------------------------------------------------
; Create the main window
global ManagerGui := Gui(, "Snippet Manager")
ManagerGui.OnEvent("Close", (*) => ManagerGui.Hide()) ; Hide instead of exiting the app

; Add Input Fields
ManagerGui.Add("Text", "w280", "Title:")
global TitleEdit := ManagerGui.Add("Edit", "w280")

ManagerGui.Add("Text", "w280 y+10", "Value:")
global ValueEdit := ManagerGui.Add("Edit", "w280 r3") ; 'r3' makes it 3 rows tall for longer text

; Add Control Buttons
AddBtn := ManagerGui.Add("Button", "w135 x10 y+10", "Add / Update")
AddBtn.OnEvent("Click", AddSnippet)

DelBtn := ManagerGui.Add("Button", "w135 x+10", "Delete Selected")
DelBtn.OnEvent("Click", DeleteSnippet)

; Add the Table (ListView)
global LV := ManagerGui.Add("ListView", "r10 w280 x10 y+15", ["Title", "Value"])
LV.ModifyCol(1, 100) ; Set Title column width
LV.ModifyCol(2, 175) ; Set Value column width
LV.OnEvent("Click", SelectSnippet) ; When you click a row, put it in the edit boxes

; Add Save Button
SaveBtn := ManagerGui.Add("Button", "w280 x10 y+15", "Save and Close")
SaveBtn.OnEvent("Click", SaveSnippets)

; -------------------------------------------------------------------------
; 4. GUI FUNCTIONS
; -------------------------------------------------------------------------
ShowManager(*) {
    LV.Delete() ; Clear the table before loading

    ; Read the file and populate the table
    loop read, "snippets.txt" {
        if (A_LoopReadLine = "")
            continue
        parts := StrSplit(A_LoopReadLine, "|", , 2)
        if (parts.Length >= 2)
            LV.Add("", Trim(parts[1]), Trim(parts[2]))
    }

    ; Clear the input boxes and show the window
    TitleEdit.Value := ""
    ValueEdit.Value := ""
    ManagerGui.Show()
}

AddSnippet(*) {
    title := Trim(TitleEdit.Value)
    val := Trim(ValueEdit.Value)

    if (title = "" or val = "") {
        MsgBox("Please enter both a title and a value.", "Missing Info")
        return
    }

    ; Check if the title already exists in the table to update it
    rowToUpdate := 0
    loop LV.GetCount() {
        if (LV.GetText(A_Index, 1) = title) {
            rowToUpdate := A_Index
            break
        }
    }

    if (rowToUpdate > 0)
        LV.Modify(rowToUpdate, "", title, val) ; Update existing row
    else
        LV.Add("", title, val) ; Add new row

    ; Clear inputs after adding
    TitleEdit.Value := ""
    ValueEdit.Value := ""
}

DeleteSnippet(*) {
    selectedRow := LV.GetNext(0)
    if (selectedRow > 0) {
        LV.Delete(selectedRow)
        TitleEdit.Value := ""
        ValueEdit.Value := ""
    } else {
        MsgBox("Please click a snippet in the list to delete.", "No Selection")
    }
}

SelectSnippet(*) {
    selectedRow := LV.GetNext(0)
    if (selectedRow > 0) {
        TitleEdit.Value := LV.GetText(selectedRow, 1)
        ValueEdit.Value := LV.GetText(selectedRow, 2)
    }
}

SaveSnippets(*) {
    fileContent := ""

    ; Loop through every row in the table and build our text file string
    loop LV.GetCount() {
        t := LV.GetText(A_Index, 1)
        v := LV.GetText(A_Index, 2)

        ; Remove any accidental pipe characters from the title to prevent data corruption
        t := StrReplace(t, "|", "-")

        fileContent .= t . "|" . v . "`n"
    }

    ; Overwrite snippets.txt
    f := FileOpen("snippets.txt", "w")
    f.Write(fileContent)
    f.Close()

    ; Rebuild the Ctrl+Right-Click menu so it is instantly up to date
    LoadSnippets()

    ; Hide the GUI
    ManagerGui.Hide()
}
