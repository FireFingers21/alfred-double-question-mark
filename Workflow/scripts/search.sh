#!/bin/zsh --no-rcs

modifiers='[
    { "key": "Shift", "symbol": "⇧", "value": 131072 },
    { "key": "Control", "symbol": "⌃", "value": 262144 },
    { "key": "Option", "symbol": "⌥", "value": 524288 },
    { "key": "Command", "symbol": "⌘", "value": 1048576 }
]'

# List Workflow Objects
prefs=("${alfred_preferences}/workflows"/*/prefs.plist(N))
workflows=("${alfred_preferences}/workflows"/*/info.plist(N))
plutil -convert json -o - "${prefs[@]}" "${workflows[@]}" | \
jq -cs \
   --argjson prefs_count "${#prefs[@]}" \
   --arg alfred_workflow_data "${alfred_workflow_data:h}" \
   --arg alfred_workflow_cache "${alfred_workflow_cache:h}" \
   --argjson modifiers "${modifiers}" \
   --argjson useWorkflowName "${useWorkflowName}" \
   --argjson useHotkeys "${useHotkeys}" \
   --argjson useKeywords "${useKeywords}" \
   --argjson useNotes "${useNotes}" \
   --argjson useTitle "${useTitle}" \
   --argjson useSubtext "${useSubtext}" \
   --argjson useScriptfile "${useScriptfile}" \
   --slurpfile objectDict "objectDict.json" \
   --slurpfile history "${HOME}/Library/Application Support/Alfred/history.json" \
'($ARGS.positional[0:$prefs_count]) as $prefs_dirs |
($ARGS.positional[$prefs_count:]) as $workflow_dirs |
(.[0:$prefs_count] | to_entries | map({($prefs_dirs[.key] | split("/") | last): .value}) | add // {}) as $prefs_data |
($history[0].preferences.workflows // [] | INDEX(to_entries[]; .value) | map_values(.key)) as $ranks |
{
    "items": .[$prefs_count:] | to_entries | map(
    ($workflow_dirs[.key]) as $workflow_dir |
    ($workflow_dir | split("/") | last) as $workflow_uid |
    ($prefs_data[$workflow_uid] // {}) as $workflow_prefs |
    (.value.objects[]) as $workflow_objects |
    (.value.name) as $workflow_name |
    (.value.description) as $workflow_description |
    (.value.uidata[$workflow_objects.uid].note) as $object_note |
    (.value.userconfigurationconfig // [] | INDEX(.variable)) as $userconfig |
    ([$workflow_objects | select(.type | startswith("alfred.workflow.input")).config | select(.keyword and .keyword != "").keyword | gsub("\\{var:(?<name>[^}]+)\\}"; .name as $name | $workflow_prefs[$name] // $userconfig[$name].config.default // "{var:\($name)}")]) as $workflow_keywords |
    ($workflow_objects.type | $objectDict[0][.] // {}) as $workflow_object_meta |
    ($workflow_object_meta.name // $workflow_objects.type) as $object_name |
    ($workflow_object_meta.category // $workflow_objects.type) as $object_category |
    ($workflow_objects | (.config | .title // .name // .text | if . != "" then . else $object_name end) // $object_name | gsub("\\{const:alfred_workflow_name\\}"; $workflow_name) | gsub("\\{const:alfred_workflow_description\\}"; $workflow_description) | gsub("\\{var:(?<name>[^}]+)\\}"; .name as $name | $workflow_prefs[$name] // $userconfig[$name].config.default // "{var:\($name)}")) as $object_title |
    ($workflow_objects | (.config.subtext | if . != "" then . else $object_name end) // $object_name | gsub("\\{const:alfred_workflow_name\\}"; $workflow_name) | gsub("\\{const:alfred_workflow_description\\}"; $workflow_description) | gsub("\\{var:(?<name>[^}]+)\\}"; .name as $name | $workflow_prefs[$name] // $userconfig[$name].config.default // "{var:\($name)}")) as $object_subtext |
    (if ($workflow_objects.config.hotmod > 0) then (
        "  –  " + ([$modifiers[] | select((($workflow_objects.config.hotmod / .value) | floor) % 2 == 1) | .symbol] | join("") + $workflow_objects.config.hotstring)
    ) else "" end) as $hotkey_combo |
    (if ($workflow_objects.config.hotmod > 0) then (
        [$modifiers[] | select((($workflow_objects.config.hotmod / .value) | floor) % 2 == 1) | "\""+.key] + [$workflow_objects.config.hotstring+"\""] | join(" ")
    ) else "" end) as $hotkey_combo_words |
    {
        "title": "\($object_title)\($hotkey_combo)\($workflow_keywords[0] | if . then "  –  \(.)" else "" end)",
        "subtitle": "\($workflow_name)  >  \($object_category)  >  \($object_name) \($object_note | if . then "(\(.))" else "" end)",
        "arg": "alfredpreferences://navigateto/workflows>workflow>\($workflow_uid)>\($workflow_objects.uid)",
        "match": [
            $object_name, "#"+($object_category),
            (if ($useWorkflowName == 1) then "@"+$workflow_name else "" end),
            (if ($useHotkeys == 1) then $hotkey_combo_words else "" end),
            (if ($useKeywords == 1) then $workflow_keywords[0] else "" end),
            (if ($useNotes == 1) then $object_note else "" end),
            (if ($useTitle == 1) then $object_title else "" end),
            (if ($useSubtext == 1) then $object_subtext else "" end),
            (if ($useScriptfile == 1) then $workflow_objects.config.scriptfile else "" end)
        ] | map(select(.)) | join(" "),
        "icon": {"path": "\($workflow_dir)/icon.png"},
        "history_rank": ($ranks[$workflow_uid] // 10),
        "category_rank": ($workflow_object_meta.category_rank),
        "workflow_rank": ($workflow_name)
    }) | sort_by(.history_rank, .workflow_rank, .category_rank)
}' --args "${prefs[@]:h}" "${workflows[@]:h}"