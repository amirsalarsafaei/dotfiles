{
  config,
  lib,
  pkgs,
  spec,
  llamaCppCuda,
}:
let
  llamaServerCurrent = pkgs.writeShellApplication {
    name = "llama-server-current";
    excludeShellChecks = [
      "SC1091"
      "SC2154"
    ];
    runtimeInputs = [
      pkgs.coreutils
      llamaCppCuda
    ];
    text = ''
      source ${spec.shellLibFile}

      port="''${1:?missing llama-swap port}"
      model_name="$(basename "$(readlink -f "${spec.currentModelPath}")")"
      select_profile "$model_name"
      apply_env_overrides "$model_name"

      args=()
      [ "$gpu_layers" -ge 0 ] && args+=(-ngl "$gpu_layers")
      [ "$n_cpu_moe" -gt 0 ] && args+=(--n-cpu-moe "$n_cpu_moe")
      [ "$load_mode" != auto ] && args+=(--load-mode "$load_mode")
      [ "$lazy_mode" != auto ] && args+=(--lazy-mode "$lazy_mode")
      [ "$ple_cpu" = 1 ] && args+=(-ot per_layer_token_embd=CPU)
      [ "$moe_cache_mib" -gt 0 ] && args+=(--moe-cache-mib "$moe_cache_mib")
      [ "$spec_type" != none ] && args+=(--spec-type "$spec_type" --spec-draft-n-max "$spec_draft_n")
      [ "$reasoning" != auto ] && args+=(--reasoning "$reasoning")

      exec llama-server \
        --host 127.0.0.1 --port "$port" \
        -m "${spec.currentModelPath}" \
        --alias "${spec.localModel}" \
        "''${args[@]}" \
        -fa on \
        --cache-type-k "$cache_type_k" \
        --cache-type-v "$cache_type_v" \
        --ctx-size "$ctx_size" \
        --parallel "$parallel" --kv-unified \
        --batch-size "$batch" \
        --ubatch-size "$ubatch" \
        --threads "$threads" \
        --threads-batch "$threads_batch" \
        --timeout "''${LLM_REQUEST_TIMEOUT:-${toString spec.longRequestTimeout}}" \
        --cache-reuse 256 \
        --cache-ram "$cache_ram" \
        --temp 0.3 --top-p 0.9 --top-k 40 --min-p 0.05 \
        --jinja --reasoning-preserve --no-ui --metrics
    '';
  };
in
{
  systemd.tmpfiles.rules = [
    "d ${spec.modelDir} 0755 root root - -"
    "f ${spec.currentModelEnv} 0644 root root - -"
    "L ${spec.currentModelPath} - - - - ${spec.modelDir}/${spec.defaultModel}"
  ];

  services.llama-swap = {
    enable = true;
    listenAddress = "127.0.0.1";
    inherit (spec) port;
    openFirewall = false;
    package = pkgs.llama-swap;
    settings = {
      inherit (spec) healthCheckTimeout;
      logLevel = "info";

      models.${spec.localModel} = {
        cmd = "${lib.getExe llamaServerCurrent} \${PORT}";
        aliases = [ spec.localModelFast ];
        proxy = "http://127.0.0.1:\${PORT}";
        timeouts = {
          connect = 60;
          keepalive = 0;
          responseHeader = 0;
          tlsHandshake = 10;
          idleConn = 0;
        };
      };
    };
  };

  services.litellm = {
    enable = true;
    port = spec.litellmPort;
    settings = {
      model_list = [
        {
          model_name = spec.localModel;
          litellm_params = {
            model = "openai/${spec.localModel}";
            api_base = "${spec.apiBase}/v1";
            api_key = spec.localProxyKey;
            extra_body.chat_template_kwargs.enable_thinking = true;
            timeout = spec.longRequestTimeout;
            stream_timeout = spec.longRequestTimeout;
          };
        }
        {
          model_name = spec.localModelFast;
          litellm_params = {
            model = "openai/${spec.localModelFast}";
            api_base = "${spec.apiBase}/v1";
            api_key = spec.localProxyKey;
            extra_body.chat_template_kwargs.enable_thinking = false;
            timeout = spec.requestTimeout;
            stream_timeout = spec.requestTimeout;
          };
        }
      ];

      router_settings = {
        routing_strategy = "simple-shuffle";
        num_retries = 2;
        timeout = spec.longRequestTimeout;
        fallbacks = [ ];
        context_window_fallbacks = [ ];
      };

      litellm_settings = {
        telemetry = false;
        drop_params = true;
        use_chat_completions_url_for_anthropic_messages = true;
        success_callback = [ ];
        failure_callback = [ ];
        request_timeout = spec.longRequestTimeout;
      };

      general_settings = {
        master_key = spec.localProxyKey;
        store_model_in_db = false;
      };
    };
  };

  systemd.services = {
    llama-swap = {
      serviceConfig = {
        ProcSubset = lib.mkForce "all";
        EnvironmentFile = lib.mkForce [ "-${spec.currentModelEnv}" ];
        LimitMEMLOCK = "infinity";
        Nice = -5;
        IOSchedulingClass = "best-effort";
        IOSchedulingPriority = 0;
        Environment = [ "CUDA_CACHE_DISABLE=1" ];
      };
    };

    litellm = {
      after = [ "llama-swap.service" ];
      wants = [ "llama-swap.service" ];
    };

    open-webui = lib.mkIf config.services.open-webui.enable {
      after = [ "litellm.service" ];
      wants = [ "litellm.service" ];
    };
  };

  services.open-webui = {
    enable = true;
    environment = {
      SCARF_NO_ANALYTICS = "True";
      DO_NOT_TRACK = "True";
      ANONYMIZED_TELEMETRY = "False";
      ENABLE_PERSISTENT_CONFIG = "False";
      ENABLE_OPENAI_API = "True";
      OPENAI_API_BASE_URL = "http://127.0.0.1:${toString spec.litellmPort}/v1";
      OPENAI_API_BASE_URLS = "http://127.0.0.1:${toString spec.litellmPort}/v1";
      OPENAI_API_KEY = spec.localProxyKey;
      OPENAI_API_KEYS = spec.localProxyKey;
      ENABLE_OLLAMA_API = "False";
      OFFLINE_MODE = "true";
    };
  };
}
