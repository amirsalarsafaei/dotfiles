{
  lib,
  pkgs,
  spec,
  llamaCppCuda,
}:
let
  mkTool =
    name: extraInputs: text:
    pkgs.writeShellApplication {
      inherit name text;
      excludeShellChecks = [
        "SC1091"
        "SC2154"
      ];
      runtimeInputs = [ pkgs.coreutils ] ++ extraInputs;
    };

  sourceLib = "source ${spec.shellLibFile}";
in
{
  llm-switch = mkTool "llm-switch" [ pkgs.systemd ] ''
    ${sourceLib}
    if [ "$#" -ne 1 ]; then
      cat >&2 <<USAGE
    Usage: llm-switch <alias|model.gguf|/path/to/model.gguf>

    Switch llama-swap to a GGUF already in ${spec.modelDir}.
    Use llm-import ~/Downloads/model.gguf first for files under /home.
    USAGE
      exit 2
    fi

    input="$(resolve_model_alias "$1")"

    case "$input" in
      */*) model_path="$input" ;;
      *) model_path="${spec.modelDir}/$input" ;;
    esac

    if [ ! -f "$model_path" ]; then
      echo "Model not found: $model_path" >&2
      exit 1
    fi

    model_path="$(readlink -f "$model_path")"
    case "$model_path" in
      ${spec.modelDir}/*.gguf) ;;
      *)
        echo "Model must be a .gguf under ${spec.modelDir}: $model_path" >&2
        exit 1
        ;;
    esac

    base="$(basename "$model_path")"
    part_no=""
    if [[ "$base" =~ -([0-9]{5})-of-[0-9]{5}\.gguf$ ]]; then
      part_no="''${BASH_REMATCH[1]}"
    fi
    if [ -n "$part_no" ] && [ "$((10#$part_no))" -ne 1 ]; then
      echo "Use the first shard of a split GGUF: $base" >&2
      exit 1
    fi

    activate_model "$model_path" "llama-swap now uses"
  '';

  llm-import = mkTool "llm-import" [ pkgs.systemd ] ''
    ${sourceLib}
    if [ "$#" -lt 1 ] || [ "$#" -gt 2 ]; then
      cat >&2 <<USAGE
    Usage: llm-import <path/to/model.gguf> [stored-name.gguf]

    Copies a GGUF into ${spec.modelDir}, points current.gguf at it, and restarts llama-swap.
    USAGE
      exit 2
    fi

    source_path="$1"
    if [ ! -f "$source_path" ]; then
      echo "Model not found: $source_path" >&2
      exit 1
    fi

    name="''${2:-$(basename "$source_path")}"
    case "$name" in
      *.gguf) ;;
      *)
        echo "Stored name must end in .gguf: $name" >&2
        exit 1
        ;;
    esac

    source_dir="$(dirname "$source_path")"
    source_base="$(basename "$source_path")"
    stored_prefix="''${name%.gguf}"

    if [[ "$source_base" =~ ^(.+)-([0-9]{5})-of-([0-9]{5})\.gguf$ ]]; then
      source_prefix="''${BASH_REMATCH[1]}"
      total="''${BASH_REMATCH[3]}"
      stored_prefix="''${stored_prefix%-*-of-*}"
      parts_total=$((10#$total))
      for ((part = 1; part <= parts_total; part++)); do
        part_name="$(printf '%s-%05d-of-%05d.gguf' "$stored_prefix" "$part" "$parts_total")"
        source_part="$(printf '%s-%05d-of-%05d.gguf' "$source_prefix" "$part" "$parts_total")"
        install -D -m0644 "''${source_dir}/''${source_part}" "${spec.modelDir}/''${part_name}"
      done
      name="$(printf '%s-%05d-of-%05d.gguf' "$stored_prefix" 1 "$parts_total")"
    else
      install -D -m0644 "$source_path" "${spec.modelDir}/$name"
    fi

    activate_model "${spec.modelDir}/$name" "Imported and selected"
  '';

  llm-list = mkTool "llm-list" [ ] ''
    ${sourceLib}
    current=""
    [ -e "${spec.currentModelPath}" ] && current="$(readlink -f "${spec.currentModelPath}")"
    for model_path in ${spec.modelDir}/*.gguf; do
      [ -e "$model_path" ] || continue
      base="$(basename "$model_path")"
      case "$base" in
        current.gguf) continue ;;
        *-00001-of-*.gguf) ;;
        *-0*-of-*.gguf) continue ;;
      esac
      select_profile "$base"
      marker=" "
      [ "$(readlink -f "$model_path")" = "$current" ] && marker="*"
      printf '%s %-55s ngl=%s moe=%s ctx=%s ub=%s spec=%s ple=%s\n' \
        "$marker" "$base" "$gpu_layers" "$n_cpu_moe" "$ctx_size" "$ubatch" "$spec_type" "$ple_cpu"
    done
  '';

  llm-status = mkTool "llm-status" [ pkgs.curl pkgs.jq pkgs.systemd ] ''
    ${sourceLib}
    if [ -e "${spec.currentModelPath}" ]; then
      model_name="$(basename "$(readlink -f "${spec.currentModelPath}")")"
      select_profile "$model_name"
      printf 'model: %s\n' "$model_name"
      printf 'profile: ngl=%s moe=%s ctx=%s ub=%s spec=%s ple=%s reasoning=%s\n' \
        "$gpu_layers" "$n_cpu_moe" "$ctx_size" "$ubatch" "$spec_type" "$ple_cpu" "$reasoning"
    else
      printf 'model: missing\n'
    fi

    if [ -s "${spec.currentModelEnv}" ]; then
      cat "${spec.currentModelEnv}"
    else
      printf 'env: defaults\n'
    fi

    printf 'service: %s\n' "$(systemctl is-active llama-swap.service || true)"

    if models_json="$(curl -fsS ${spec.apiBase}/v1/models 2>/dev/null)"; then
      jq -r '.data[]?.id | "api_model: " + .' <<< "$models_json"
    else
      printf 'api: unavailable\n'
    fi
  '';

  llm-curl = mkTool "llm-curl" [ pkgs.curl pkgs.jq ] ''
    model="${spec.localModel}"
    max_tokens=512
    temperature=0.2
    system_prompt="You are a concise local coding assistant."
    raw=false
    no_think=false

    usage() {
      cat <<USAGE
    Usage: llm-curl [--model MODEL] [--max-tokens N] [--temp N] [--system TEXT] [--no-think] [--raw] [prompt...]

    Sends one OpenAI-compatible chat completion request to ${spec.apiBase}/v1.
    If no prompt is provided as arguments, stdin is used.
    USAGE
    }

    while [ "$#" -gt 0 ]; do
      case "$1" in
        --model)      model="''${2:?missing value for --model}"; shift 2 ;;
        --max-tokens) max_tokens="''${2:?missing value for --max-tokens}"; shift 2 ;;
        --temp | --temperature)
                      temperature="''${2:?missing value for --temp}"; shift 2 ;;
        --system)     system_prompt="''${2:?missing value for --system}"; shift 2 ;;
        --no-think | --nothink) no_think=true; shift ;;
        --raw)        raw=true; shift ;;
        -h | --help)  usage; exit 0 ;;
        --)           shift; break ;;
        -*)           echo "Unknown option: $1" >&2; usage >&2; exit 2 ;;
        *)            break ;;
      esac
    done

    if [ "$#" -gt 0 ]; then prompt="$*"; else prompt="$(cat)"; fi
    if [ -z "$prompt" ]; then
      echo "Prompt is empty" >&2
      exit 2
    fi

    response="$(
      jq -n \
        --arg model "$model" \
        --arg system_prompt "$system_prompt" \
        --arg prompt "$prompt" \
        --argjson max_tokens "$max_tokens" \
        --argjson temperature "$temperature" \
        --argjson no_think "$no_think" \
        '{
          model: $model,
          temperature: $temperature,
          max_tokens: $max_tokens,
          messages: [
            { role: "system", content: $system_prompt },
            { role: "user", content: $prompt }
          ]
        } + (
          if $no_think then
            { chat_template_kwargs: { enable_thinking: false } }
          else
            {}
          end
        )' \
        | curl -fsS ${spec.apiBase}/v1/chat/completions \
            -H 'Content-Type: application/json' \
            -H 'Authorization: Bearer ${spec.localProxyKey}' \
            --data-binary @-
    )"

    if [ "$raw" = true ]; then
      printf '%s\n' "$response"
    else
      jq -r '.choices[0].message.content' <<< "$response"
    fi
  '';

  llm-bench-current = mkTool "llm-bench-current" [ llamaCppCuda ] ''
    ${sourceLib}
    if [ ! -e "${spec.currentModelPath}" ]; then
      echo "No selected model. Run: sudo llm-import ~/Downloads/model.gguf" >&2
      exit 1
    fi

    model_name="$(basename "$(readlink -f "${spec.currentModelPath}")")"
    select_profile "$model_name"
    apply_env_overrides "$model_name"

    args=()
    [ "$gpu_layers" -ge 0 ] && args+=(-ngl "$gpu_layers")
    [ "$n_cpu_moe" -gt 0 ] && args+=(--n-cpu-moe "$n_cpu_moe")
    [ "$load_mode" != auto ] && args+=(-lm "$load_mode")
    [ "$lazy_mode" != auto ] && args+=(-lzm "$lazy_mode")
    [ "$ple_cpu" = 1 ] && args+=(-ot per_layer_token_embd=CPU)

    exec llama-bench \
      -m "${spec.currentModelPath}" \
      "''${args[@]}" \
      -fa on \
      -ctk "$cache_type_k" \
      -ctv "$cache_type_v" \
      -t "$threads" \
      -b "$batch" \
      -ub "$ubatch" \
      -r 3 \
      "$@"
  '';

  llm-config-bench = mkTool "llm-config-bench" [ llamaCppCuda ] ''
    ${sourceLib}
    model_input="''${1:-current}"
    shift || true

    usage() {
      cat <<USAGE
    Usage: llm-config-bench [current|alias|model.gguf|/path/to/model.gguf] [llama-bench args...]

    Benchmarks several llama.cpp configs for one model. Aliases include: compact, qwen4, smart, quality, ud, 27b.
    Models must already be in ${spec.modelDir}; import one with: sudo llm-import ~/Downloads/model.gguf
    USAGE
    }

    case "$model_input" in
      -h | --help)
        usage
        exit 0
        ;;
    esac

    if [ "''${model_input,,}" = "current" ]; then
      input="${spec.currentModelPath}"
    else
      input="$(resolve_model_alias "$model_input")"
    fi

    case "$input" in
      */*) model_path="$input" ;;
      *) model_path="${spec.modelDir}/$input" ;;
    esac

    if [ ! -f "$model_path" ]; then
      echo "Model not found: $model_path" >&2
      exit 1
    fi

    model_name="$(basename "$model_path")"
    select_profile "$model_name"

    candidates=(
      "$gpu_layers:$n_cpu_moe:$threads:$ubatch:$ctx_size:$cache_type_k:$cache_type_v:profile"
      "$gpu_layers:$n_cpu_moe:$threads:512:$ctx_size:$cache_type_k:$cache_type_v:ub512"
      "$gpu_layers:$n_cpu_moe:$threads:1024:$ctx_size:$cache_type_k:$cache_type_v:ub1024"
      "$gpu_layers:$n_cpu_moe:$threads:2048:$ctx_size:$cache_type_k:$cache_type_v:ub2048"
      "$gpu_layers:$n_cpu_moe:8:$ubatch:$ctx_size:$cache_type_k:$cache_type_v:t8"
      "$gpu_layers:$n_cpu_moe:12:$ubatch:$ctx_size:$cache_type_k:$cache_type_v:t12"
    )

    case "$model_name" in
      *Qwen4*)
        candidates+=(
          "$gpu_layers:24:$threads:$ubatch:$ctx_size:$cache_type_k:$cache_type_v:moe24"
          "$gpu_layers:20:$threads:$ubatch:$ctx_size:$cache_type_k:$cache_type_v:moe20"
          "$gpu_layers:16:$threads:$ubatch:$ctx_size:$cache_type_k:$cache_type_v:moe16"
          "$gpu_layers:12:$threads:$ubatch:$ctx_size:$cache_type_k:$cache_type_v:moe12"
        )
        ;;
      *27B*)
        candidates+=(
          "50:0:$threads:$ubatch:$ctx_size:$cache_type_k:$cache_type_v:ngl50"
          "45:0:$threads:$ubatch:$ctx_size:$cache_type_k:$cache_type_v:ngl45"
          "40:0:$threads:$ubatch:$ctx_size:$cache_type_k:$cache_type_v:ngl40"
          "35:0:$threads:$ubatch:$ctx_size:$cache_type_k:$cache_type_v:ngl35"
        )
        ;;
      *UD*)
        candidates+=(
          "$gpu_layers:20:$threads:$ubatch:$ctx_size:$cache_type_k:$cache_type_v:moe20"
          "$gpu_layers:18:$threads:$ubatch:$ctx_size:$cache_type_k:$cache_type_v:moe18"
          "$gpu_layers:14:$threads:$ubatch:$ctx_size:$cache_type_k:$cache_type_v:moe14"
          "$gpu_layers:12:$threads:$ubatch:$ctx_size:$cache_type_k:$cache_type_v:moe12"
        )
        ;;
      *)
        candidates+=(
          "$gpu_layers:10:$threads:$ubatch:$ctx_size:$cache_type_k:$cache_type_v:moe10"
          "$gpu_layers:8:$threads:$ubatch:$ctx_size:$cache_type_k:$cache_type_v:moe8"
          "$gpu_layers:7:$threads:$ubatch:$ctx_size:$cache_type_k:$cache_type_v:moe7"
          "$gpu_layers:6:$threads:$ubatch:$ctx_size:$cache_type_k:$cache_type_v:moe6"
        )
        ;;
    esac

    seen=":"
    for candidate in "''${candidates[@]}"; do
      IFS=: read -r candidate_ngl candidate_moe candidate_threads candidate_ubatch candidate_ctx candidate_ctk candidate_ctv label <<< "$candidate"
      key="$candidate_ngl:$candidate_moe:$candidate_threads:$candidate_ubatch:$candidate_ctx:$candidate_ctk:$candidate_ctv"
      case "$seen" in
        *":$key:"*) continue ;;
      esac
      seen="$seen$key:"

      printf '\n## %s: ngl=%s n-cpu-moe=%s threads=%s ubatch=%s ctx=%s cache=%s/%s\n' \
        "$label" "$candidate_ngl" "$candidate_moe" "$candidate_threads" "$candidate_ubatch" \
        "$candidate_ctx" "$candidate_ctk" "$candidate_ctv"

      args=()
      [ "$candidate_ngl" -ge 0 ] && args+=(-ngl "$candidate_ngl")
      [ "$candidate_moe" -gt 0 ] && args+=(--n-cpu-moe "$candidate_moe")
      [ "$load_mode" != auto ] && args+=(-lm "$load_mode")
      [ "$lazy_mode" != auto ] && args+=(-lzm "$lazy_mode")
      [ "$ple_cpu" = 1 ] && args+=(-ot per_layer_token_embd=CPU)

      if ! llama-bench \
        -m "$model_path" \
        "''${args[@]}" \
        -fa on \
        -ctk "$candidate_ctk" -ctv "$candidate_ctv" \
        -t "$candidate_threads" \
        -b "$batch" \
        -ub "$candidate_ubatch" \
        -r 3 \
        "$@"; then
        echo "failed: $label" >&2
      fi
    done
  '';

  llm-quality-bench = mkTool "llm-quality-bench" [ pkgs.curl pkgs.jq ] ''
    out_dir="''${1:-$HOME/.local/share/llm-quality-bench/$(date +%Y%m%d-%H%M%S)}"
    mkdir -p "$out_dir"

    model="$(curl -fsS ${spec.apiBase}/v1/models | jq -r '.data[0].id // "${spec.localModel}"')"

    run_prompt() {
      jq -n --arg model "$model" --arg prompt "$2" '{
        model: $model,
        temperature: 0.2,
        top_p: 0.8,
        max_tokens: 1600,
        messages: [
          { role: "system",
            content: "You are a careful coding assistant. Be concise, correct, and explain important tradeoffs." },
          { role: "user", content: $prompt }
        ]
      }' \
        | curl -fsS ${spec.apiBase}/v1/chat/completions \
            -H 'Content-Type: application/json' \
            -H 'Authorization: Bearer ${spec.localProxyKey}' \
            --data-binary @- \
        | tee "$out_dir/$1.json" \
        | jq -r '.choices[0].message.content' > "$out_dir/$1.md"
    }

    run_prompt "01_debugging" "Find the bug in this Go code, explain why it happens, and provide a corrected version:\n\npackage main\n\nimport \"fmt\"\n\nfunc main() {\n\titems := []string{\"a\", \"b\", \"c\"}\n\tptrs := []*string{}\n\tfor _, item := range items {\n\t\tptrs = append(ptrs, &item)\n\t}\n\tfor _, ptr := range ptrs {\n\t\tfmt.Println(*ptr)\n\t}\n}"
    run_prompt "02_repo_change" "Design a minimal implementation plan for adding a NixOS helper command that switches a root-owned GGUF symlink and restarts a systemd service. Include edge cases and validation steps."
    run_prompt "03_tool_calling" "You need to edit a dotfiles repo safely. The user asks: 'make Hyprland float all Steam popups'. Ask at most one clarifying question only if necessary, then give the exact kind of file/search steps you would perform."
    run_prompt "04_reasoning" "A local llama.cpp server has 16 GB VRAM, 32 GB RAM, a 35B MoE GGUF, 128k context, q8 KV, and --parallel 2. Explain how you would tune GPU layer offload, CPU MoE layers, and context size without causing CUDA OOM."

    {
      echo "# LLM quality bench"
      echo
      echo "Model: $model"
      echo "Output: $out_dir"
      echo
      for file in "$out_dir"/*.md; do
        echo "## $(basename "$file" .md)"
        echo
        cat "$file"
        echo
      done
    } > "$out_dir/summary.md"

    echo "$out_dir/summary.md"
  '';
}
