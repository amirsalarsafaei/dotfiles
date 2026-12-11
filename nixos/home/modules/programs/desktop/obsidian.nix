{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.custom.obsidian;
  vaultRel = cfg.vaultRel;
  vaultAbs = "${config.home.homeDirectory}/${vaultRel}";

  mkObsidianPlugin =
    name: assets: settings:
    pkgs.runCommand "${name}-plugin-${assets.version}" { } ''
      mkdir -p $out
      cp ${assets.mainJs} $out/main.js
      cp ${assets.manifestJson} $out/manifest.json
      cp ${assets.stylesCss} $out/styles.css
      cp ${builtins.toFile "${name}-data.json" (builtins.toJSON settings)} $out/data.json
    '';

  obsidianGitSettings = {
    commitMessage = "vault backup: {{date}}";
    autoCommitMessage = "vault backup: {{date}}";
    commitMessageScript = "";
    commitDateFormat = "YYYY-MM-DD HH:mm:ss";
    autoSaveInterval = 1;
    autoPushInterval = 10;
    autoPullInterval = 10;
    autoPullOnBoot = true;
    autoCommitOnlyStaged = false;
    disablePush = false;
    pullBeforePush = true;
    squashCommitsBeforePush = false;
    disablePopups = false;
    showErrorNotices = true;
    disablePopupsForNoChanges = false;
    listChangedFilesInMessageBody = false;
    showStatusBar = true;
    updateSubmodules = false;
    syncMethod = "merge";
    mergeStrategy = "none";
    customMessageOnAutoBackup = false;
    autoBackupAfterFileChange = true;
    treeStructure = false;
    refreshSourceControl = true;
    basePath = "";
    differentIntervalCommitAndPush = false;
    changedFilesInStatusBar = false;
    showedMobileNotice = true;
    refreshSourceControlTimer = 7000;
    showBranchStatusBar = true;
    setLastSaveToLastCommit = false;
    submoduleRecurseCheckout = false;
    gitDir = "";
    showFileMenu = true;
    authorInHistoryView = "hide";
    dateInHistoryView = false;
    diffStyle = "split";
    hunks = {
      showSigns = false;
      hunkCommands = false;
      statusBar = "disabled";
    };
    lineAuthor = {
      show = false;
      followMovement = "inactive";
      authorDisplay = "initials";
      showCommitHash = false;
      dateTimeFormatOptions = "date";
      dateTimeFormatCustomString = "YYYY-MM-DD HH:mm";
      dateTimeTimezone = "viewer-local";
      coloringMaxAge = "1y";
      colorNew = {
        r = 255;
        g = 150;
        b = 150;
      };
      colorOld = {
        r = 120;
        g = 160;
        b = 255;
      };
      textColorCss = "var(--text-muted)";
      ignoreWhitespace = false;
    };
    showBranchStatusBarLabel = true;
    refreshSourceControlOnEditorFileChange = true;
    commitAndSync = true;
  };

  obsidianHomepageSettings = {
    version = 5;
    homepages."Main Homepage" = {
      value = "Home.md";
      kind = "File";
      openOnStartup = true;
      openMode = "Keep open notes";
      manualOpenMode = "Keep open notes";
      view = "Editing view (Live Preview)";
      revertView = true;
      openWhenEmpty = true;
      openOnNewTab = false;
      refreshDataview = false;
      autoCreate = false;
      autoScroll = false;
      pin = false;
      commands = [ ];
      alwaysApply = false;
      hideReleaseNotes = true;
    };
    separateMobile = false;
  };

  pluginSources = {
    "obsidian-git" = mkObsidianPlugin "obsidian-git" pkgs.local.obsidian-git-assets obsidianGitSettings;
    "homepage" =
      mkObsidianPlugin "obsidian-homepage" pkgs.local.obsidian-homepage-assets
        obsidianHomepageSettings;
  };

  extraFiles = {
    "community-plugins.json".text = builtins.toJSON [
      "obsidian-tasks-plugin"
      "obsidian-git"
      "obsidian-reminder-plugin"
      "quickadd"
      "homepage"
    ];
    "daily-notes.json".text = builtins.toJSON {
      folder = "daily notes";
      template = "Templates/Daily note.md";
    };
    "templates.json".text = builtins.toJSON {
      folder = "Templates";
    };
  };

  managedFiles = [
    "app.json"
    "appearance.json"
    "core-plugins.json"
    "hotkeys.json"
  ]
  ++ builtins.attrNames extraFiles
  ++ map (name: "plugins/${name}") (builtins.attrNames pluginSources);

  vaultInit = pkgs.writeShellApplication {
    name = "obsidian-vault-init";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.git
    ];
    text = ''
      vault=${lib.escapeShellArg vaultAbs}
      remote=${lib.escapeShellArg cfg.vaultRemote}
      if [ ! -d "$vault/.git" ]; then
        mkdir -p "$vault"
        git init "$vault"
        git -C "$vault" remote add origin "$remote"
        git -C "$vault" fetch origin master
        git -C "$vault" checkout -f master
      else
        current="$(git -C "$vault" remote get-url origin 2>/dev/null || true)"
        if [ "$current" != "$remote" ]; then
          git -C "$vault" remote set-url origin "$remote"
        fi
      fi
    '';
  };
in
{
  options.custom.obsidian = {
    vaultRel = lib.mkOption {
      type = lib.types.str;
      default = "Documents/amirsalar-vault";
      description = "Obsidian vault path relative to home directory.";
    };

    vaultRemote = lib.mkOption {
      type = lib.types.str;
      default = "git@github.com:amirsalarsafaei/obsidian-vault.git";
      description = "Git remote URL for bootstrapping the Obsidian vault.";
    };
  };

  config = {
    home.packages = [ vaultInit ];

    programs.obsidian = {
      enable = true;

      vaults.${vaultRel} = {
        target = vaultRel;
        settings = {
          app = {
            alwaysUpdateLinks = true;
            attachmentFolderPath = "Attachments";
            newFileFolderPath = "Inbox";
            newFileLocation = "folder";
          };
          appearance = { };

          corePlugins = [
            "file-explorer"
            "global-search"
            "switcher"
            "graph"
            "backlink"
            "canvas"
            "outgoing-link"
            "tag-pane"
            "page-preview"
            "daily-notes"
            "templates"
            "note-composer"
            "command-palette"
            "editor-status"
            "bookmarks"
            "outline"
            "word-count"
            "file-recovery"
            "bases"
            "properties"
          ];

          hotkeys = {
            "command-palette:open" = [
              {
                modifiers = [ "Mod" ];
                key = "\\";
              }
            ];
            "daily-notes" = [
              {
                modifiers = [
                  "Mod"
                  "Shift"
                ];
                key = "D";
              }
            ];
            "templates:insert-template" = [
              {
                modifiers = [
                  "Mod"
                  "Shift"
                ];
                key = "T";
              }
            ];
            "quickadd:runQuickAdd" = [
              {
                modifiers = [
                  "Mod"
                  "Shift"
                ];
                key = "N";
              }
            ];
            "homepage:open-homepage" = [
              {
                modifiers = [
                  "Mod"
                  "Shift"
                ];
                key = "H";
              }
            ];
          };

          inherit extraFiles;
        };
      };
    };

    home.activation = {
      obsidianPluginLinks = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
        run mkdir -p $VERBOSE_ARG "${vaultAbs}/.obsidian/plugins"
        ${lib.concatStringsSep "\n" (
          lib.mapAttrsToList (
            name: source: ''run ln -sfn $VERBOSE_ARG ${source} "${vaultAbs}/.obsidian/plugins/${name}"''
          ) pluginSources
        )}
      '';

      obsidianClobberGuard = lib.hm.dag.entryBefore [ "checkLinkTargets" ] ''
        obs="${vaultAbs}/.obsidian"
        ${lib.concatMapStringsSep "\n" (f: ''
          if [ -e "$obs/${f}" ] && [ ! -L "$obs/${f}" ]; then
            run mkdir -p $VERBOSE_ARG "$(dirname "$obs/${f}.pre-nix.bak")"
            run mv $VERBOSE_ARG "$obs/${f}" "$obs/${f}.pre-nix.bak"
          fi
        '') managedFiles}
      '';
    };
  };
}
