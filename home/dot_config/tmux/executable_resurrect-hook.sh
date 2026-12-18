#!/usr/bin/env bash
# tmux-resurrect hooks for the parts the plugin can't restore on its own.
#
#   resurrect-hook.sh save <resurrect_file>     (post-save-layout)
#   resurrect-hook.sh restore <resurrect_file>  (post-restore-all)
#
# save: pin every Claude Code pane to its conversation, so restore runs
# `claude --resume <id>` instead of the saved bare command.
# restore: re-host the stack tab-sessions (see stack-session.sh) in their
# workspace panes, and restart the workmux sidebar.
#
# Resurrect file format: tab-separated, a pane line is
# pane, session, window, window_active, window_flags, pane_index, title, dir,
# pane_active, pane_command, :full_command.
set -euo pipefail

save() {
  local file="$1" map
  # Claude Code writes ~/.claude/sessions/<pid>.json with its pane in "tmux"
  # as session:@window.%pane. The pane id is stable, the rest may be stale.
  map="$(
    jq -r 'select(.tmux) | "\(.pid) \(.tmux | split(".")[-1]) \(.sessionId)"' ~/.claude/sessions/*.json 2>/dev/null |
      while read -r pid pane sid; do
        kill -0 "$pid" 2>/dev/null || continue
        # Claude writes the transcript on the first message: without one there
        # is nothing to resume, so start fresh.
        compgen -G ~/.claude/projects/"*/$sid.jsonl" >/dev/null || sid=""
        tmux display -p -t "$pane" "#{session_name}	#{window_index}	#{pane_index}	$sid" 2>/dev/null || :
      done
  )"
  [ -n "$map" ] || return 0
  awk -F'\t' -v OFS='\t' '
    NR == FNR { sid[$1 FS $2 FS $3] = $4; next }
    $1 == "pane" && ($2 FS $3 FS $6) in sid { s = sid[$2 FS $3 FS $6]; $11 = ":claude" (s == "" ? "" : " --resume " s) }
    { print }
  ' <(printf '%s\n' "$map") "$file" >"$file.tmp"
  mv "$file.tmp" "$file"
}

restore() {
  local file="$1" target old pane wid s
  local -a hosts=() sidebars=()

  # Resolve everything to pane ids first: killing sidebar panes renumbers the
  # pane indexes the resurrect file refers to.
  while IFS=$'\t' read -r target old; do
    pane="$(tmux display -p -t "$target" '#{pane_id} #{window_id}' 2>/dev/null)" && hosts+=("$pane $old")
  done < <(awk -F'\t' '$1 == "pane" && match($11, /attach -t =stack-[^ ]+/) {
    print $2 ":" $3 "." $6 "\t" substr($11, RSTART + 11, RLENGTH - 11) }' "$file")
  # The sidebar runs workmux as the pane process itself, so resurrect saves
  # no child command for it.
  while IFS=$'\t' read -r target; do
    pane="$(tmux display -p -t "$target" '#{pane_id} #{session_name}' 2>/dev/null)" && sidebars+=("$pane")
  done < <(awk -F'\t' '$1 == "pane" && $10 == "workmux" && $11 == ":" { print $2 ":" $3 "." $6 }' "$file")

  # A tab-session is named after its hosting window id, which a restore
  # changes. Park every stack-* name first so renames can't collide.
  tmux list-sessions -f '#{m:stack-*,#{session_name}}' -F '#{session_name}' | while read -r s; do
    tmux rename-session -t "=$s" "_$s"
  done
  for s in "${hosts[@]}"; do
    read -r pane wid old <<<"$s"
    tmux rename-session -t "=_$old" "stack-${wid#@}" 2>/dev/null || continue
    tmux send-keys -t "$pane" "~/.config/tmux/stack-session.sh" Enter
  done
  # ponytail: an unhosted tab-session can't exist live (destroy-unattached),
  # so drop leftovers instead of naming them.
  tmux list-sessions -f '#{m:_stack-*,#{session_name}}' -F '#{session_name}' | while read -r s; do
    tmux kill-session -t "=$s"
  done

  for s in "${sidebars[@]}"; do tmux kill-pane -t "${s%% *}"; done
  # workmux scopes --session to $TMUX_PANE, else to the attached client's
  # session, which mid-restore can be any session.
  printf '%s\n' "${sidebars[@]}" | awk 'NF { print $2 }' | sort -u | while read -r s; do
    TMUX_PANE="$(tmux list-panes -s -t "=$s" -F '#{pane_id}' | head -1)" workmux sidebar --session on
  done
}

"$@"
