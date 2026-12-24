# The steps of hotbar-manager's in-game run, for amml's runner (docs/ingame.md in amml). The keys and the click are
# posted messages. What the run proves (the pass lines are the mod's log lines):
#   core            `hotbar linked`
#   loader          `event offered` for ui.screen_render, ui.screen_render_under_cursor, input.ui_pointer, ui.screen_changed, inventory.request_done
#   rotation        Alt+D on the HUD gives `rotation done moves=N` (N is printed, not checked: the test world decides it)
#   screen gate     E opens the inventory, then Alt+D gives `rotation ignored reason=screen_open`
#   buttons         `buttons drawn kind=PlayerInventory profile=Classic` and `textures ready count=11`
#   click           a posted click on the drop-filtered button is printed, not checked
#   screen change   Escape gives `screen changed screen=Hud`

# Alt (VK 0x12 = 18) then the key, as the default chords of the mod are Alt+D (VK 0x44 = 68)
alt_chord() { post_chord "18,$1"; }

# Types one chat command: `/` opens the chat with the slash, then the text and Enter
chat_command() {
  local text="$1" i
  post_key 191
  sleep 1
  for (( i = 0; i < ${#text}; i++ )); do
    post_char "${text:$i:1}" > /dev/null
  done
  post_key 13
  sleep 1
}

ingame_play() {
  wait_line modmanager "manager enabled" 180 || true
  wait_line hotbar-manager "hotbar linked" 120 || true
  wait_line loader 'top screen name .*hud_screen' 120 || return 0
  sleep 5
  # the test world is creative; the buttons sit on the classic survival inventory panel
  chat_command "gamemode survival"
  sleep 2
  alive || return 0
  local try screen_open_before place rx ry
  echo "--- rotation on the HUD (Alt+D)"
  for try in 1 2 3; do
    alive || break
    alt_chord 68
    wait_line hotbar-manager "rotation done moves=" 8 && break
  done
  echo "--- inventory (E)"
  post_key 69
  wait_line hotbar-manager "buttons drawn kind=PlayerInventory profile=Classic" 20 || true
  wait_line hotbar-manager "textures ready count=11" 30 || true
  sleep 1
  shot inventory
  echo "--- rotation with the inventory open (Alt+D)"
  screen_open_before=$(count_lines hotbar-manager "rotation ignored reason=screen_open")
  alt_chord 68
  wait_line hotbar-manager "rotation ignored reason=screen_open" 10 "$screen_open_before" || true
  echo "--- click on the drop-filtered button"
  place=$(run_lines hotbar-manager | grep -E "button placed kind=PlayerInventory action=DropFiltered" | tail -n 1 || true)
  rx=$(printf '%s' "$place" | sed -n 's/.* rx=\([0-9.]*\).*/\1/p')
  ry=$(printf '%s' "$place" | sed -n 's/.* ry=\([0-9.]*\).*/\1/p')
  if [ -n "$rx" ] && [ -n "$ry" ]; then
    echo "button centre at $rx $ry of the client area"
    post_click "$rx" "$ry"
    wait_line hotbar-manager "pointer taken action=DropFiltered" 10 || true
    wait_line hotbar-manager "action (done|ignored) action=DropFiltered" 10 || true
  else
    echo "no 'button placed' line for DropFiltered in the hotbar-manager log; the click is not posted"
  fi
  shot after_click
  echo "--- close the inventory (Escape)"
  post_key 27
  wait_line hotbar-manager "screen changed screen=Hud" 10 || true
}

ingame_check() {
  local event log bad name
  check hotbar-manager "hotbar linked" "manager link"
  for event in ui.screen_render ui.screen_render_under_cursor input.ui_pointer ui.screen_changed inventory.request_done; do
    check loader "event offered .*\"$event\"" "event offered $event"
  done
  check hotbar-manager "rotation done moves=" "rotation on the HUD (Alt+D): rotation done"
  check hotbar-manager "rotation ignored reason=screen_open" "rotation with the inventory open: ignored (screen_open)"
  check hotbar-manager "buttons drawn kind=PlayerInventory profile=Classic" "buttons drawn on the player inventory (Classic)"
  check hotbar-manager "textures ready count=11" "button textures ready (11)"
  # A posted mouse message never reaches MouseDevice::feed while the game runs in the background (no `mouse feed
  # thread` line), so the button click is an attended row (A2, A3)
  info "button click" "not checked in game: posted mouse input does not reach the game in the background; attended rows A2 and A3"
  check hotbar-manager "screen changed screen=Hud" "Escape: screen changed to the HUD"
  for log in loader modmanager hotbar-manager; do
    bad=$(count_lines "$log" "area withdrawn")
    if [ "$bad" -eq 0 ]; then ok "no area withdrawn line in the $log log"; else fail "$log log lines" "$bad area withdrawn lines"; fi
  done
  bad=$(count_lines hotbar-manager "the row rotation ended early|the row rotation was not started|the row rotation request never ended|textures did not load|glyph did not load|a listener was re-entered")
  if [ "$bad" -eq 0 ]; then ok "no failed rotation, texture or re-entry line in the hotbar-manager log"; else fail "hotbar log faults" "$bad failed rotation, texture or re-entry lines in the hotbar-manager log"; fi
  for name in inventory after_click; do
    [ -f "$out_dir/$name.png" ] && info "screenshot" "$out_dir/$name.png"
  done
  return 0
}
