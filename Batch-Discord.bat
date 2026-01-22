@echo off
title Terminal Discord Chat



                REM ============================================================
                REM                       STARTUP CODE
                REM ============================================================



Echo Loading Settings...
mkdir "%APPDATA%\Terminal_Discord_Chat" 2>nul
mkdir "%APPDATA%\Terminal_Discord_Chat\AuthKey" 2>nul
attrib +h "%APPDATA%\Terminal_Discord_Chat\AuthKey" 2>nul

mkdir "%TEMP%\Terminal_Discord_Chat" 2>nul
mkdir "%TEMP%\Terminal_Discord_Chat\settings" 2>nul

REM --SETUP AUTH KEY--
SET AuthKey_FilePath=%APPDATA%\Terminal_Discord_Chat\AuthKey\AuthKey.txt

REM Check if AuthKey file exists
if not exist "%AuthKey_FilePath%" goto :PromptAuthKey

REM Decrypt AuthKey for use (file stays encrypted)
FOR /F "tokens=*" %%i IN ('powershell -Command "$Path = \"%AuthKey_FilePath%\"; try { $key = [byte[]](1..32); $Encrypted = (Get-Content -Raw $Path); $Secure = (ConvertTo-SecureString -String $Encrypted -Key $key); $BSTR = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($Secure); $Decrypted = [System.Runtime.InteropServices.Marshal]::PtrToStringAuto($BSTR); [System.Runtime.InteropServices.Marshal]::ZeroFreeBSTR($BSTR); Write-Output $Decrypted } catch { Write-Output \"\" }"') DO SET Auth_Key=%%i

if "%Auth_Key%"=="" goto :PromptAuthKey
goto :AuthKeyDone

REM Prompt user for AuthKey
:PromptAuthKey
cls
Echo First time setup: Please enter your Discord AuthKey (from browser dev tools):
Echo Need help? Type /? to see the help menu.
SET /p Auth_Key=^>^>

REM Encrypt and save the AuthKey
powershell -Command "$Path = '%AuthKey_FilePath%'; $AuthKey = '%Auth_Key%'; $key = [byte[]](1..32); $Secure = (ConvertTo-SecureString -String $AuthKey -AsPlainText -Force); $Encrypted = (ConvertFrom-SecureString -SecureString $Secure -Key $key); Set-Content -Path $Path -Value $Encrypted"
attrib +h "%AuthKey_FilePath%" 2>nul
Echo AuthKey saved and encrypted!
timeout /t 2 /nobreak > NUL

:AuthKeyDone



                REM ============================================================
                REM                     SETUP VARIABLES
                REM ============================================================



REM --Friend's Discord Channel ID (will be set when selecting friend)--
SET Friend_ID=""
SET AuthKey="%Auth_Key%"

REM --GET HEADERS FOR DISCORD API--
SET Headers="Authorization: %AuthKey%"

REM --File Paths to store--
SET Previous_Messages_FILE_PATH="%TEMP%\Terminal_Discord_Chat\previous_messages.json"
SET DM_Channels_FILE_PATH="%TEMP%\Terminal_Discord_Chat\dm_channels.json"



                REM ============================================================
                REM                       MAIN MENU
                REM ============================================================



REM --Main Menu Selection Board--
:MainMenu
cls
Echo    Select an option:
Echo _________________________________
Echo ?). Help Menu (Read If you're New)
Echo 0). Exit
Echo 1). Select Friend to Chat With
Echo 2). Open Discord (Application)
Echo 3). Settings
Echo __________________________________
Set /p option=^>^> 

if "%option%"=="?" GOTO:HelpMenu
if "%option%"=="0" GOTO:EOF
if "%option%"=="00" (START "" "%~f0" & EXIT)
if "%option%"=="1" GOTO:SelectFriend
if "%option%"=="2" (GOTO:OpenDiscord)
if "%option%"=="3" GOTO:SettingsMenu
if "%option%"=="" GOTO:MainMenu
GOTO:MainMenu



                REM ============================================================
                REM                    SELECT FRIEND
                REM ============================================================



:SelectFriend
cls
SET Page=1
SET PageSize=10

:DisplayFriendsPage
cls
Echo Fetching your DM channels...

REM Get all DM channels (only once)
if not exist %DM_Channels_FILE_PATH% (
    curl -s -X GET "https://discord.com/api/v9/users/@me/channels" -H %Headers% > %DM_Channels_FILE_PATH%
)

REM Display friends list with pagination
Echo.
Echo Your DM Channels (sorted by recent activity) - Page %Page%
Echo __________________________________
powershell -Command ^
    "[Console]::OutputEncoding = [System.Text.Encoding]::UTF8; " ^
    "$json = Get-Content '%DM_Channels_FILE_PATH%' | ConvertFrom-Json; " ^
    "$sorted = $json | Where-Object { $_.type -eq 1 } | Sort-Object { [long]$_.last_message_id } -Descending; " ^
    "$pageSize = %PageSize%; " ^
    "$page = %Page%; " ^
    "$startIndex = ($page - 1) * $pageSize; " ^
    "$endIndex = $startIndex + $pageSize - 1; " ^
    "$totalPages = [Math]::Ceiling($sorted.Count / $pageSize); " ^
    "$paginated = $sorted[$startIndex..$endIndex]; " ^
    "$i = $startIndex + 1; " ^
    "$paginated | ForEach-Object { " ^
    "$username = $_.recipients[0].username; " ^
    "$displayName = $_.recipients[0].global_name; " ^
    "$name = if ($displayName) { $username + ' (' + $displayName + ')' } else { $username }; " ^
    "Write-Host ($i.ToString() + '. ' + $name); " ^
    "$i++ }; " ^
    "Write-Host ''; " ^
    "Write-Host ('Page ' + $page + ' of ' + $totalPages)"

Echo __________________________________
Echo.
Echo "Commands: '>' next page, '<' previous page, '/..' return to menu"
SET FriendSelection=
SET /p FriendSelection=Select friend number or command: 

if /i "%FriendSelection%"=="/.." (
    del %DM_Channels_FILE_PATH% 2>nul
    SET FriendSelection=""
    GOTO:MainMenu
)
if /i "%FriendSelection%"=="/." (
    del %DM_Channels_FILE_PATH% 2>nul
    SET FriendSelection=""
    GOTO:MainMenu
)
if "%FriendSelection%"=="" (
    SET FriendSelection=""
    GOTO:DisplayFriendsPage
)
if /i "%FriendSelection%"==">" (
    SET /a Page+=1
    GOTO:DisplayFriendsPage
)
if /i "%FriendSelection%"=="<" (
    if %Page% GTR 1 (
        SET /a Page-=1
    )
    GOTO:DisplayFriendsPage
)

REM Get the selected friend's channel ID and username
FOR /F "tokens=*" %%i IN ('powershell -Command "$json = Get-Content '%DM_Channels_FILE_PATH%' | ConvertFrom-Json; $sorted = $json | Where-Object { $_.type -eq 1 } | Sort-Object { [long]$_.last_message_id } -Descending; $selected = $sorted[%FriendSelection% - 1]; Write-Output $selected.id"') DO SET Friend_ID=%%i

FOR /F "tokens=*" %%i IN ('powershell -Command "$json = Get-Content '%DM_Channels_FILE_PATH%' | ConvertFrom-Json; $sorted = $json | Where-Object { $_.type -eq 1 } | Sort-Object { [long]$_.last_message_id } -Descending; $selected = $sorted[%FriendSelection% - 1]; Write-Output $selected.recipients[0].username"') DO SET Friend_Username=%%i

REM Clean up and update URL
del %DM_Channels_FILE_PATH% 2>nul
SET URL="https://discord.com/api/v9/channels/%Friend_ID%/messages"

Echo.
Echo Selected friend: %Friend_Username% (Channel ID: %Friend_ID%)
timeout /t 2 /nobreak > NUL

GOTO:GetPreviousMessages



                REM ============================================================
                REM               RETRIEVE AND DISPLAY MESSAGES
                REM ============================================================



REM --GET PREVIOUS MESSAGES--
:GetPreviousMessages
cls
curl -s -X GET %URL% -H %Headers% > %Previous_Messages_FILE_PATH%

REM Get current user's ID (cache it if not set)
if not defined Current_User_ID (
    FOR /F "tokens=*" %%i IN ('curl -s -X GET "https://discord.com/api/v9/users/@me" -H %Headers% ^| powershell -Command "$json = $input | ConvertFrom-Json; Write-Output $json.id"') DO SET Current_User_ID=%%i
)

REM --DISPLAY PREVIOUS MESSAGES--
powershell -Command ^
    "[Console]::OutputEncoding = [System.Text.Encoding]::UTF8; " ^
    "$json = Get-Content '%Previous_Messages_FILE_PATH%' | ConvertFrom-Json;" ^
    "$sorted = $json | Sort-Object -Property timestamp;" ^
    "$currentUserId = '%Current_User_ID%';" ^
    "$myMsgCount = 1;" ^
    "$sorted | ForEach-Object { " ^
    "$isCurrentUser = $_.author.id -eq $currentUserId;" ^
    "$prefix = if ($isCurrentUser) { '(' + $myMsgCount + ') '; $myMsgCount++ } else { '' };" ^
    "if ($_.attachments -and $_.attachments.Count -gt 0) { " ^
    "Write-Host ($prefix + $_.author.username + ': [MEDIA] ' + $_.attachments[0].url) " ^
    "} else { " ^
    "Write-Host ($prefix + $_.author.username + ': ' + $_.content) " ^
    "}; " ^
    "Write-Host }"
    Echo __________________________________________________________________



                  REM ============================================================
                  REM               SEND NEW MESSAGE TO DISCORD
                  REM ============================================================



REM --SEND NEW MESSAGE--
Echo ">> Commands: '/..' main menu, Type /? for more commands <<"
SET /p User_Input=Enter your message: 


if "%User_Input%"=="/.." (
   SET User_Input=""
   GOTO:MainMenu
)

if "%User_Input%"=="/." (
    SET User_Input=""
    GOTO:SelectFriend
)

if "%User_Input%"=="/?" (
    SET User_Input=""
    GOTO:HelpMenu
)

REM Check if user wants to delete a message
echo %User_Input% | findstr /b /i "^/del " >nul
if %errorlevel%==0 (
    GOTO:DeleteMessage
)

REM Check if user wants to edit a message
echo %User_Input% | findstr /b /i "^/edit " >nul
if %errorlevel%==0 (
    GOTO:EditMessage
)

REM Check if user wants to upload a file
echo %User_Input% | findstr /b /i "^/file " >nul
if %errorlevel%==0 (
    GOTO:UploadFile
)

REM Send normal message
curl -s -X POST -H "Content-Type: application/json" -d "{\"content\": \"%User_Input%\"}" %URL% -H %Headers% > NUL
SET User_Input=""
GOTO:GetPreviousMessages



                  REM ============================================================
                  REM                    EDIT A MESSAGE
                  REM ============================================================



:EditMessage
REM Extract message number from "/edit #"
FOR /F "tokens=2" %%a IN ("%User_Input%") DO SET MessageNum=%%a

REM Get current user's ID (cache it if not set)
if not defined Current_User_ID (
    FOR /F "tokens=*" %%i IN ('curl -s -X GET "https://discord.com/api/v9/users/@me" -H %Headers% ^| powershell -Command "$json = $input | ConvertFrom-Json; Write-Output $json.id"') DO SET Current_User_ID=%%i
)

REM Get the message ID and check ownership
FOR /F "tokens=*" %%i IN ('powershell -Command "$json = Get-Content '%Previous_Messages_FILE_PATH%' | ConvertFrom-Json; $sorted = $json | Sort-Object -Property timestamp; $currentUserId = '%Current_User_ID%'; $myMsgIndex = 0; $targetIndex = %MessageNum% - 1; foreach ($msg in $sorted) { if ($msg.author.id -eq $currentUserId) { if ($myMsgIndex -eq $targetIndex) { Write-Output $msg.id; break; } $myMsgIndex++; } }"') DO SET Message_ID=%%i

REM Check if we found a valid message
if not defined Message_ID (
    Echo Invalid message number or not your message!
    timeout /t 2 /nobreak > NUL
    SET User_Input=""
    GOTO:GetPreviousMessages
)

REM Get the new content for the message
Echo.
SET New_Content=
SET /p New_Content=Enter new message content: 

if "%New_Content%"=="" (
    Echo Edit cancelled - no content provided.
    timeout /t 2 /nobreak > NUL
    SET User_Input=""
    SET Message_ID=
    GOTO:GetPreviousMessages
)

REM Save new content to temp file to avoid special character issues
echo %New_Content%> "%TEMP%\Terminal_Discord_Chat\edit_message.txt"

REM Edit the message using PowerShell
powershell -Command ^
    "$content = Get-Content '%TEMP%\Terminal_Discord_Chat\edit_message.txt' -Raw;" ^
    "$content = $content.TrimEnd();" ^
    "$body = @{content=$content} | ConvertTo-Json;" ^
    "Invoke-RestMethod -Uri 'https://discord.com/api/v9/channels/%Friend_ID%/messages/%Message_ID%' -Method Patch -Headers @{Authorization='%AuthKey%'} -Body $body -ContentType 'application/json' | Out-Null"

Echo Message edited!
timeout /t 1 /nobreak > NUL
SET User_Input=""
SET New_Content=
SET Message_ID=
GOTO:GetPreviousMessages



                  REM ============================================================
                  REM                    DELETE MESSAGE(S)
                  REM ============================================================



:DeleteMessage
REM Get current user's ID (cache it if not set)
if not defined Current_User_ID (
    FOR /F "tokens=*" %%i IN ('curl -s -X GET "https://discord.com/api/v9/users/@me" -H %Headers% ^| powershell -Command "$json = $input | ConvertFrom-Json; Write-Output $json.id"') DO SET Current_User_ID=%%i
)

REM Use PowerShell to handle multiple message deletions
powershell -Command ^
    "$input = '%User_Input%';" ^
    "$numbers = $input -replace '^/del ', '' -split ' ';" ^
    "$json = Get-Content '%Previous_Messages_FILE_PATH%' | ConvertFrom-Json;" ^
    "$sorted = $json | Sort-Object -Property timestamp;" ^
    "$currentUserId = '%Current_User_ID%';" ^
    "$deletedCount = 0;" ^
    "$deniedCount = 0;" ^
    "foreach ($num in $numbers) {" ^
    "if ($num -match '^(\d+)-(\d+)$') {" ^
    "$start = [int]$matches[1];" ^
    "$end = [int]$matches[2];" ^
    "for ($i = $start; $i -le $end; $i++) {" ^
    "$msg = $sorted[$i - 1];" ^
    "if ($msg.author.id -eq $currentUserId) {" ^
    "$url = 'https://discord.com/api/v9/channels/%Friend_ID%/messages/' + $msg.id;" ^
    "Invoke-RestMethod -Uri $url -Method Delete -Headers @{Authorization='%AuthKey%'} -ErrorAction SilentlyContinue | Out-Null;" ^
    "$deletedCount++;" ^
    "} else { $deniedCount++; }" ^
    "}" ^
    "} else {" ^
    "$msg = $sorted[[int]$num - 1];" ^
    "if ($msg.author.id -eq $currentUserId) {" ^
    "$url = 'https://discord.com/api/v9/channels/%Friend_ID%/messages/' + $msg.id;" ^
    "Invoke-RestMethod -Uri $url -Method Delete -Headers @{Authorization='%AuthKey%'} -ErrorAction SilentlyContinue | Out-Null;" ^
    "$deletedCount++;" ^
    "} else { $deniedCount++; }" ^
    "}" ^
    "};" ^
    "Write-Host ('Deleted: ' + $deletedCount + ' messages');" ^
    "if ($deniedCount -gt 0) { Write-Host ('Skipped: ' + $deniedCount + ' (not your messages)') }"

timeout /t 2 /nobreak > NUL
SET User_Input=""
GOTO:GetPreviousMessages



                  REM ============================================================
                  REM                    UPLOAD FILE
                  REM ============================================================



:UploadFile
REM Extract file path from "/file path"
SET FilePath=%User_Input:~6%
SET FilePath=%FilePath:"=%

REM Check if file exists
if not exist "%FilePath%" (
    Echo File not found: %FilePath%
    timeout /t 2 /nobreak > NUL
    SET User_Input=""
    GOTO:GetPreviousMessages
)

Echo Uploading file...

REM Use PowerShell to upload the file
powershell -Command "$filePath = '%FilePath%'; $url = 'https://discord.com/api/v9/channels/%Friend_ID%/messages'; $headers = @{Authorization='%AuthKey%'}; Add-Type -AssemblyName System.Net.Http; $httpClient = New-Object System.Net.Http.HttpClient; $httpClient.DefaultRequestHeaders.Add('Authorization', '%AuthKey%'); $multipart = New-Object System.Net.Http.MultipartFormDataContent; $fileStream = [System.IO.File]::OpenRead($filePath); $fileName = [System.IO.Path]::GetFileName($filePath); $fileContent = New-Object System.Net.Http.StreamContent($fileStream); $multipart.Add($fileContent, 'files[0]', $fileName); $payloadJson = @{}; $jsonContent = New-Object System.Net.Http.StringContent(($payloadJson | ConvertTo-Json), [System.Text.Encoding]::UTF8, 'application/json'); $multipart.Add($jsonContent, 'payload_json'); try { $response = $httpClient.PostAsync($url, $multipart).Result; if ($response.IsSuccessStatusCode) { Write-Host 'File uploaded successfully!'; } else { Write-Host ('Upload failed: ' + $response.StatusCode); } } catch { Write-Host ('Error: ' + $_.Exception.Message); } finally { $fileStream.Close(); $httpClient.Dispose(); }"

timeout /t 2 /nobreak > NUL
SET User_Input=""
SET FilePath=
GOTO:GetPreviousMessages



                  REM ============================================================
                  REM                 OPENS DISCORD APPLICATION
                  REM ============================================================



:OpenDiscord
cls
Echo Starting Discord...
start "" "discord://discord.com/channels/@me/%Friend_ID%"
Echo Discord should open to your DM. Start the call manually from there.
timeout /t 2 /nobreak > NUL
GOTO:MainMenu



                  REM ============================================================
                  REM                     HELP MENU
                  REM ============================================================



:HelpMenu
SET HelpPage=1

:DisplayHelpPage
cls

if "%HelpPage%"=="1" (
    Echo "  Terminal Discord Chat Help Menu - Page 1/5                                                   "
    Echo "  _________________________________                                                            "
    Echo "  MAIN MENU OPTIONS:                                                                           "
    Echo "  ?). Help Menu (This Menu)                                                                    "
    Echo "  0). Exit the application                                                                     "
    Echo "  00). Restart the application                                                                 "
    Echo "  1). Select Friend to Chat With                                                               "
    Echo "  2). Open Discord (Application)                                                               "
    Echo "  3). Settings                                                                                 "
    Echo "  _________________________________                                                            "
    Echo "  CHAT COMMANDS:                                                                               "
    Echo "   /..                           - Return to Main Menu                                         "
    Echo "   /.                            - Go Back to Previous Menu                                    "
    Echo "   /?                            - Show this Help Menu                                         "
    Echo "   /del [number]                 - Delete your message by number (e.g., /del 1)                "
    Echo "   /edit [number]                - Edit your message by number (e.g., /edit 1)                 "
    Echo "   /file [path]                  - Upload a file (e.g., /file C:\image.png)                    "
    Echo "  _________________________________                                                            "
    Echo "  HOW TO USE:                                                                                  "
    Echo "  1. From the Main Menu, select '1' to choose a friend to chat with.                           "
    Echo "  2. Select a friend from the list. (e.g., Use '>' or '<' to navigate)                         "
    Echo "  3. View previous messages in the chat.                                                       "
    Echo "  4. Type your message and press Enter to send.                                                "
    Echo "  5. Use commands above for special actions.                                                   "
    Echo "  _________________________________                                                            "
)

if "%HelpPage%"=="2" (
    Echo "  Terminal Discord Chat Help Menu - Page 2/5                                                   "
    Echo "  _________________________________                                                            "
    Echo "  HOW TO GET YOUR DISCORD AUTH KEY:                                                            "
    Echo "  1. Open Discord in your browser (Make sure it's logged in)                                   "
    Echo "  2. Press ctrl + shift + i/Right-Click > Inspect Element within Discord.                      "
    Echo "  3. Go to the Network tab.                                                                    "
    Echo "  4. Send a message in any channel or DM's, and look for a request called 'messages'.          "
    Echo "  5. There are Two types of Headers, Request Headers and Response Headers.                     "
    Echo "  6. Look under Request Headers for 'authorization'.                                           "
    Echo "  7. Copy the long string next to 'authorization' (This is your Auth Key).                     "
    Echo "  8. Paste it into the Terminal Discord Chat when prompted.                                    "
    Echo "     If there's no prompt, go to Settings (option 3 from Main Menu).                           "
    Echo.
    Echo "  [WARNING] DO NOT SHARE THIS KEY WITH ANYONE!                                                 "
    Echo "  IT ALLOWS FULL ACCESS TO YOUR ACCOUNT!                                                       "
    Echo "  _________________________________                                                            "
)

if "%HelpPage%"=="3" (
    Echo "  Terminal Discord Chat Help Menu - Page 3/5                                                   "
    Echo "  _________________________________                                                            "
    Echo "  F^&Q:                                                                                        "
    Echo.
    Echo "  Q: Why am I being asked for my Auth Key?                                                     "
    Echo "  A: Discord's API requires authentication to access your DMs. The Auth Key allows the         "
    Echo "     script to act on your behalf.                                                             "
    Echo "     Your key is stored encrypted on your machine for security.                                "
    Echo.
    Echo "  Q: Am I going to get Hacked?                                                                 "
    Echo "  A: As long as you keep your Auth Key private and do not share it with anyone, your           "
    Echo "     account should remain secure.                                                             "
    Echo "     The script does not transmit your key anywhere; it only uses it locally to access         "
    Echo "     Discord's API.                                                                            "
    Echo "     Your Auth key is stored in an encrypted file on your computer.                            "
    Echo "     [WARNING] If you share your Auth Key with others, they can access your account!           "
    Echo "     [REMINDER] You are responsible for keeping your Auth Key secure.                          "
    Echo "  _________________________________                                                            "
)

if "%HelpPage%"=="4" (
    Echo "  Terminal Discord Chat Help Menu - Page 4/5                                                   "
    Echo "  _________________________________                                                            "
    Echo "  F^&Q (continued):                                                                            "
    Echo.
    Echo "  Q: Is this against Discord's Terms of Service?                                               "
    Echo "  A: Short answer: Yes, using self-bots or automating user accounts is against Discord's       "
    Echo "     Terms of Service.                                                                         "
    Echo "     Long answer: While many users employ self-bots for personal use, it's important to        "
    Echo "     understand the risks involved.                                                            "
    Echo "     This script is NOT, I repeat NOT, Automated Spam or Botting tool. It is a simple          "
    Echo "     interface to access your DMs to chat with friends.                                        "
    Echo "     The script does not perform any mass messaging or spamming actions. Use responsibly.      "
    Echo "     Discord's API has a limit rate on how many requests can be made in a short period.        "
    Echo "     Excessive use may lead to temporary or permanent bans.                                    "
    Echo "     Use this tool at your own risk. I am not responsible for any actions taken against        "
    Echo "     your account by Discord.                                                                  "
    Echo.
    Echo "  Q: Who developed this script?                                                                "
    Echo "  A: This script was developed by an independent developer for personal use.                   "
    Echo "     This script was developed for me (The Developer) to chat with my friends via Discord      "
    Echo "     through a terminal interface.                                                             "
    Echo "     The reason for its creation was to have a lightweight chat interface without needing      "
    Echo "     to open the full Discord application.                                                     "
    Echo "     I created it because Discord can be resource-heavy, or take to long to load. So I         "
    Echo "     wanted a simple way to chat to My friends without slowing down my computer.               "
    Echo "     Feel free to modify and use the script as you see fit, but please respect Discord's       "
    Echo "     Terms of Service. (DO NOT USE FOR MALICIOUS PURPOSES)                                     "
    Echo "  _________________________________                                                            "
)

if "%HelpPage%"=="5" (
    Echo "  Terminal Discord Chat Help Menu - Page 5/5                                                   "
    Echo "  _________________________________                                                            "
    Echo "  F^&Q (continued):                                                                            "
    Echo.
    Echo "  Q: Can I contribute to the development of this script?                                       "
    Echo "  A: Absolutely! Feel free to fork the script, make improvements, and share your changes       "
    Echo "     with the community.                                                                       "
    Echo "     This must be said first though: I do not plan to actively maintain or update this         "
    Echo "     script.                                                                                   "
    Echo "     If the script becomes bigger than I expected, I may consider it. But for now, it's a      "
    Echo "     personal project.                                                                         "
    Echo "     However, I welcome contributions from others who wish to enhance its functionality or     "
    Echo "     fix bugs.                                                                                 "
    Echo "     Please ensure that any contributions comply with Discord's Terms of Service.              "
    Echo "     [IMPORTANT] I WILL BLOCK ANY MALICIOUS PULL REQUESTS OR CHANGES THAT GO AGAINST           "
    Echo "     DISCORD'S TOS.                                                                            "
    Echo.
    Echo "  Q: Where can I find more information about Discord's API and Terms of Service?               "
    Echo "  A: You can find Discord's API documentation at https://discord.com/developers/docs/intro     "
    Echo "     and their Terms of Service at https://discord.com/terms                                   "
    Echo "     Under 'YOUR DISCORD ACCOUNT' section. Paragraph 2, it says 'You are responsible for       "
    Echo "     the security of your account' I will not be held responsible for YOUR Discord account.    "
    Echo.
    Echo "  Note: I Strongly recommend to use this script the way it is intended - as a simple chat      "
    Echo "        interface.                                                                             "
    Echo "  _________________________________                                                            "
)

Echo.
Echo Commands: '>' next page, '<' previous page, '/..' return to main menu
SET HelpNav=
SET /p HelpNav=^>^> 

if /i "%HelpNav%"=="/.." (
    SET HelpPage=1
    GOTO:MainMenu
)
if "%HelpNav%"=="" GOTO:DisplayHelpPage
if /i "%HelpNav%"==">" (
    if %HelpPage% LSS 5 SET /a HelpPage+=1
    GOTO:DisplayHelpPage
)
if /i "%HelpNav%"=="<" (
    if %HelpPage% GTR 1 SET /a HelpPage-=1
    GOTO:DisplayHelpPage
)
GOTO:DisplayHelpPage



                     REM ============================================================
                     REM                     SETTINGS MENU
                     REM ============================================================



:SettingsMenu
cls
Echo Settings Menu
Echo _________________________________
Echo 0). Return to Main Menu
Echo 1). Change Auth Key
Echo _________________________________
Echo.
SET /p option=^>^> 
IF "%option%"=="0" GOTO:MainMenu
IF "%option%"=="1" GOTO:PromptAuthKey
GOTO:SettingsMenu



                    REM ============================================================
                    REM                     EXIT SCRIPT
                    REM ============================================================