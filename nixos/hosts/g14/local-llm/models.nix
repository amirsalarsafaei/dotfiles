{ lib, pkgs }:
let
  port = 18080;
  litellmPort = 18081;
  apiBase = "http://127.0.0.1:${toString port}";
  localProxyKey = "sk-local";

  requestTimeout = 600;
  longRequestTimeout = 1800;
  healthCheckTimeout = 600;

  modelDir = "/var/lib/llama-models";
  currentModelPath = "${modelDir}/current.gguf";
  currentModelEnv = "${modelDir}/current.env";

  defaultProfile = {
    gpuLayers = 999;
    nCpuMoe = 7;
    threads = 8;
    threadsBatch = 12;
    ubatch = 1024;
    ctxSize = 131072;
    parallel = 2;
    batch = 2048;
    cacheTypeK = "q8_0";
    cacheTypeV = "q8_0";
    mlock = true;
    cacheRam = 8192;
    moeCacheMib = 0;
    specType = "none";
    specDraftN = 2;
    pleCpu = false;
    loadMode = "auto";
    lazyMode = "auto";
    reasoning = "auto";
  };

  models = {
    qwen4 = {
      id = "qwen4-35b-a3b";
      file = "Qwen4-35B-A3B-UD-Q3_K_XL-00001-of-00002.gguf";
      aliases = [
        "compact"
        "default"
        "fast"
        "a3b"
        "qwen4"
      ];
      profile = {
        gpuLayers = 999;
        nCpuMoe = 16;
        threads = 12;
        threadsBatch = 12;
        ubatch = 512;
        ctxSize = 65536;
        parallel = 2;
        cacheTypeK = "q8_0";
        cacheTypeV = "q8_0";
        mlock = false;
        cacheRam = 2048;
        moeCacheMib = 512;
        specType = "draft-mtp";
        specDraftN = 2;
        pleCpu = true;
        loadMode = "mmap";
        lazyMode = "on";
        reasoning = "off";
      };
    };
    qwen38 = {
      id = "qwen3.8-27b";
      file = "Qwen3.8-27B-Q5_K_M.gguf";
      aliases = [
        "smart"
        "dense"
        "qwen3.8"
        "qwen3.8-q5"
      ];
      profile = {
        gpuLayers = 46;
        nCpuMoe = 0;
        threads = 12;
        ubatch = 512;
        ctxSize = 65536;
      };
    };
  };

  defaultModel = models.qwen4.file;
  localModel = models.qwen4.id;
  localModelFast = "${localModel}-nothink";

  modelRules = map (m: m.profile // { pattern = m.file; }) (lib.attrValues models);

  profileRules = modelRules ++ [
    (models.qwen4.profile // { pattern = "Qwen4-35B-A3B*"; })
    (models.qwen38.profile // { pattern = "Qwen3.8-27B-Q5_K_M*"; })
    {
      pattern = "Qwen3.6-27B-*";
      gpuLayers = 44;
      nCpuMoe = 0;
      threads = 12;
      ubatch = 512;
      ctxSize = 65536;
    }
    {
      pattern = "Laguna-XS-*";
      nCpuMoe = 0;
      threads = 12;
      ubatch = 512;
    }
    {
      pattern = "*UD*";
      nCpuMoe = 16;
      threads = 12;
      ubatch = 512;
    }
    {
      pattern = "*Quality*";
      nCpuMoe = 16;
      threads = 12;
      ubatch = 512;
      ctxSize = 150000;
    }
    {
      pattern = "*";
      inherit (defaultProfile) nCpuMoe threads ubatch;
    }
  ];

  modelAliases =
    lib.foldl' (
      acc: m:
      acc
      // {
        ${m.id} = m.file;
      }
      // lib.listToAttrs (
        map (alias: {
          name = alias;
          value = m.file;
        }) m.aliases
      )
    ) { } (lib.attrValues models)
    // {
      quality = "Qwen3.6-35B-A3B-APEX-I-Quality.gguf";
      apex = "Qwen3.6-35B-A3B-APEX-I-Quality.gguf";
      ud = "Qwen3.6-35B-A3B-UD-Q4_K_XL.gguf";
      "27b" = "Qwen3.6-27B-UD-Q4_K_XL.gguf";
      qwen27b = "Qwen3.6-27B-UD-Q4_K_XL.gguf";
      "qwen3.6-27b" = "Qwen3.6-27B-UD-Q4_K_XL.gguf";
      laguna = "Laguna-XS-2.1-Q4_K_M.gguf";
      laguna-xs = "Laguna-XS-2.1-Q4_K_M.gguf";
    };

  flag = b: if b then "1" else "0";

  profileCase = lib.concatMapStringsSep "\n    " (
    r:
    let
      p = defaultProfile // r;
    in
    "${r.pattern}) gpu_layers=${toString p.gpuLayers} n_cpu_moe=${toString p.nCpuMoe} threads=${toString p.threads} ubatch=${toString p.ubatch} ctx_size=${toString p.ctxSize} parallel=${toString p.parallel} threads_batch=${toString p.threadsBatch} batch=${toString p.batch} cache_type_k=${p.cacheTypeK} cache_type_v=${p.cacheTypeV} mlock=${flag p.mlock} cache_ram=${toString p.cacheRam} moe_cache_mib=${toString p.moeCacheMib} spec_type=${p.specType} spec_draft_n=${toString p.specDraftN} ple_cpu=${flag p.pleCpu} load_mode=${p.loadMode} lazy_mode=${p.lazyMode} reasoning=${p.reasoning} ;;"
  ) profileRules;

  aliasCase = lib.concatStringsSep "\n    " (
    lib.mapAttrsToList (
      name: target: "${lib.escapeShellArg name}) input=${lib.escapeShellArg target} ;;"
    ) modelAliases
  );

  shellLibFile = pkgs.writeText "local-llm-lib.sh" ''
    select_profile() {
      parallel=${toString defaultProfile.parallel}
      threads_batch=${toString defaultProfile.threadsBatch}
      batch=${toString defaultProfile.batch}
      ctx_size=${toString defaultProfile.ctxSize}
      gpu_layers=${toString defaultProfile.gpuLayers}
      n_cpu_moe=${toString defaultProfile.nCpuMoe}
      threads=${toString defaultProfile.threads}
      ubatch=${toString defaultProfile.ubatch}
      cache_type_k=${defaultProfile.cacheTypeK}
      cache_type_v=${defaultProfile.cacheTypeV}
      mlock=${flag defaultProfile.mlock}
      cache_ram=${toString defaultProfile.cacheRam}
      moe_cache_mib=${toString defaultProfile.moeCacheMib}
      spec_type=${defaultProfile.specType}
      spec_draft_n=${toString defaultProfile.specDraftN}
      ple_cpu=${flag defaultProfile.pleCpu}
      load_mode=${defaultProfile.loadMode}
      lazy_mode=${defaultProfile.lazyMode}
      reasoning=${defaultProfile.reasoning}
      case "$1" in
        ${profileCase}
      esac
    }

    apply_env_overrides() {
      local model_name="$1"
      if [ "''${LLM_MODEL_NAME:-}" = "$model_name" ]; then
        gpu_layers="''${LLM_GPU_LAYERS:-$gpu_layers}"
        n_cpu_moe="''${LLM_N_CPU_MOE:-$n_cpu_moe}"
        threads="''${LLM_THREADS:-$threads}"
        threads_batch="''${LLM_THREADS_BATCH:-$threads_batch}"
        batch="''${LLM_BATCH:-$batch}"
        ubatch="''${LLM_UBATCH:-$ubatch}"
        ctx_size="''${LLM_CTX_SIZE:-$ctx_size}"
        parallel="''${LLM_PARALLEL:-$parallel}"
        cache_type_k="''${LLM_CACHE_TYPE_K:-$cache_type_k}"
        cache_type_v="''${LLM_CACHE_TYPE_V:-$cache_type_v}"
        mlock="''${LLM_MLOCK:-$mlock}"
        cache_ram="''${LLM_CACHE_RAM:-$cache_ram}"
        moe_cache_mib="''${LLM_MOE_CACHE_MIB:-$moe_cache_mib}"
        spec_type="''${LLM_SPEC_TYPE:-$spec_type}"
        spec_draft_n="''${LLM_SPEC_DRAFT_N:-$spec_draft_n}"
        ple_cpu="''${LLM_PLE_CPU:-$ple_cpu}"
        load_mode="''${LLM_LOAD_MODE:-$load_mode}"
        lazy_mode="''${LLM_LAZY_MODE:-$lazy_mode}"
        reasoning="''${LLM_REASONING:-$reasoning}"
      fi
    }

    resolve_model_alias() {
      local input="$1"
      case "''${input,,}" in
        ${aliasCase}
      esac
      printf '%s\n' "$input"
    }

    activate_model() {
      local model_path="$1" verb="$2" name ngl_display
      name="$(basename "$model_path")"
      select_profile "$name"
      ln -sfn "$model_path" ${lib.escapeShellArg currentModelPath}
      cat > ${lib.escapeShellArg currentModelEnv} <<EOF
    LLM_MODEL_NAME=$name
    LLM_GPU_LAYERS=$gpu_layers
    LLM_N_CPU_MOE=$n_cpu_moe
    LLM_CTX_SIZE=$ctx_size
    LLM_PARALLEL=$parallel
    LLM_THREADS=$threads
    LLM_THREADS_BATCH=$threads_batch
    LLM_BATCH=$batch
    LLM_UBATCH=$ubatch
    LLM_CACHE_TYPE_K=$cache_type_k
    LLM_CACHE_TYPE_V=$cache_type_v
    LLM_MLOCK=$mlock
    LLM_CACHE_RAM=$cache_ram
    LLM_MOE_CACHE_MIB=$moe_cache_mib
    LLM_SPEC_TYPE=$spec_type
    LLM_SPEC_DRAFT_N=$spec_draft_n
    LLM_PLE_CPU=$ple_cpu
    LLM_LOAD_MODE=$load_mode
    LLM_LAZY_MODE=$lazy_mode
    LLM_REASONING=$reasoning
    EOF
      systemctl restart llama-swap.service
      ngl_display="$gpu_layers"
      [ "$gpu_layers" -lt 0 ] && ngl_display=auto
      echo "$verb: $name (ngl=$ngl_display, n-cpu-moe=$n_cpu_moe, ctx=$ctx_size, parallel=$parallel, ubatch=$ubatch, cache=$cache_type_k/$cache_type_v)"
    }
  '';
in
{
  inherit
    port
    litellmPort
    apiBase
    localProxyKey
    requestTimeout
    longRequestTimeout
    healthCheckTimeout
    modelDir
    currentModelPath
    currentModelEnv
    defaultModel
    localModel
    localModelFast
    shellLibFile
    ;
}
