def flat: (. // "") | tostring | gsub("\\s+"; " ") | sub("^ "; "") | sub(" $"; "");
def clip($n): if length > $n then .[0:$n - 1] + "…" else . end;
def base: (. // "") | tostring | sub("/+$"; "") | split("/") | last // "";
def act($verb; $object): {verb: $verb, object: ($object | flat | clip(64))};

def activity:
  (.toolCall.args // {}) as $in
  | (.toolCall.name // "") as $tool
  | if $tool == "run_command" then act("run"; $in.toolSummary // ($in.CommandLine // "" | split("\n") | first))
    elif $tool == "read_file" then act("read"; $in.Path | base)
    elif $tool == "write_file" then act("write"; $in.Path | base)
    elif $tool == "edit_file" then act("edit"; $in.Path | base)
    elif $tool == "search_web" then act("search web"; $in.query)
    elif $tool == "invoke_subagent" then act("delegate"; $in.Role // $in.TypeName // "")
    elif $tool == "ask_question" then act("ask"; $in.questions[0].question // "")
    elif $tool == "call_mcp_tool" then act(($in.ServerName // "mcp") | gsub("_"; " ") | ascii_downcase; ($in.ToolName // "") | gsub("_"; " "))
    elif $tool | startswith("mcp_") then
      ($tool | split("_")) as $parts
      | act($parts[1] // "mcp"; $parts[2:] | join(" "))
    else act($tool | gsub("_"; " ") | ascii_downcase; "")
    end;

($cur[0] // {}) as $raw
| (if ($raw | type) == "object" then $raw else {} end) as $all
| (.conversationId // "") as $id
| (.hookEventName // "") as $event
| if $id == "" then $all
  else
    ($all[$id] // {started: $now, tools: 0, agents: 0, state: "idle", since: $now}) as $old
    | ((.cwd // "") | if . != "" then . else (.workspacePaths[0] // $old.cwd // "") end) as $cwd
    | ($old + {at: $now, variant: $variant, realm: $realm, cwd: $cwd, project: ($cwd | base), mode: ($old.mode // "auto")}
        + (if $zsession != "" and $zpane != "" then {zellij: {session: $zsession, pane: $zpane}} else {} end)
        + (if (.lastUserInput | flat | length) > 0 then {prompt: (.lastUserInput | flat | clip(96))} else {} end)) as $base
    | (if $event == "SessionStart" then
         $base + {state: "idle", since: $now}
       elif $event == "PreInvocation" then
         $base + {state: "working", since: (if $old.state == "working" then ($old.since // $now) else $now end), verb: "think", object: ""}
       elif $event == "PreToolUse" then
         (if (.toolCall.name // "") == "ask_question" then "waiting" else "working" end) as $state
         | $base + activity + {state: $state, tools: (($old.tools // 0) + 1)}
         + (if $old.state != $state then {since: $now} else {} end)
       elif $event == "PostToolUse" then
         $base + (if $old.state == "waiting" then {state: "working", since: $now} else {} end)
       elif $event == "Stop" then
         if (.terminationReason // "") == "ERROR" then
           $base + {state: "error", since: $now, verb: "failed", object: (.error | flat | clip(64)), agents: 0}
         else
           $base + {state: "idle", since: $now, verb: "done", object: "", agents: 0}
         end
       else $base
       end) as $next
    | (if $next.zellij == null then $all else $all | with_entries(select(.key == $id or .value.zellij != $next.zellij)) end)
      + {($id): $next}
  end
| with_entries(select($now - (.value.at // 0) < 43200000))
