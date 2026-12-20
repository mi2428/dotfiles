{
  config,
  lib,
  pkgs,
  hostName,
  ...
}:
let
  mkLink = source: {
    force = true;
    inherit source;
  };

  pluginVersions = builtins.fromJSON (
    builtins.readFile ../../files/config/opencode/plugin-versions.json
  );
  slimPlugin = "oh-my-opencode-slim@${pluginVersions.slim}";

  openAIModels = {
    "gpt-5.6-sol".settings.reasoningEffort = "xhigh";
    "gpt-5.6-luna".settings.reasoningEffort = "low";
    "gpt-6-sol".settings.reasoningEffort = "max";
    "gpt-6-luna".settings.reasoningEffort = "low";
  };
  slimOpenAIModels = openAIModels // {
    "gpt-5.6-terra".settings.reasoningEffort = "xhigh";
  };
  workHost = import ../../lib/sakura-work-hosts.nix { inherit hostName; };
  defaultSakuraProvider = if workHost then "sakura-work" else "sakura";
  gatewayUrl = import ../../lib/sakura-gateway-url.nix { inherit hostName; };

  # OpenCode variants must match the gateway's accepted reasoning_effort
  # values. DeepSeek rejects minimal and medium, so alias them to low and high.
  sakuraEfforts = [
    "none"
    "minimal"
    "low"
    "medium"
    "high"
    "xhigh"
    "max"
  ];
  glmVariant = id: {
    inherit id;
    body.reasoning_effort = id;
  };
  deepseekVariant = id: effort: {
    inherit id;
    body.reasoning_effort = effort;
  };
  mkSakuraModel = name: variants: {
    inherit name variants;
    body.reasoning_effort = "max";
    capabilities = {
      tools = true;
      input = [
        "text"
        "image"
      ];
      output = [ "text" ];
      temperature = false;
      reasoning.supported = true;
    };
    compatibility.reasoningField = "reasoning";
    limit = {
      context = 1048575;
      output = 32768;
    };
  };
  mkSakuraProvider = name: baseURL: {
    package = "@opencode/ai/providers/openai-compatible";
    inherit name;
    settings = {
      inherit baseURL;
      timeout = false;
      headerTimeout = false;
      chunkTimeout = false;
    };
    models = {
      "preview/GLM-5.3-Flash" = mkSakuraModel "GLM 5.3 Flash" (map glmVariant sakuraEfforts);
      "preview/DeepSeek-V4.1-Flash-1017" = mkSakuraModel "DeepSeek V4.1 Flash 1017" [
        (deepseekVariant "none" "none")
        (deepseekVariant "minimal" "low")
        (deepseekVariant "low" "low")
        (deepseekVariant "medium" "high")
        (deepseekVariant "high" "high")
        (deepseekVariant "xhigh" "xhigh")
        (deepseekVariant "max" "max")
      ];
    };
  };

  mkProviders = models: {
    openai = { inherit models; };
    sakura = mkSakuraProvider "Sakura" "https://sakura-ai-engine-gateway.tailef845a.ts.net/v1";
  } // lib.optionalAttrs workHost {
    sakura-work = mkSakuraProvider "Sakura Work" gatewayUrl;
  };

  commonPermissions = [
    {
      action = "shell";
      resource = "*";
      effect = "allow";
    }
    {
      action = "shell";
      resource = "sudo *";
      effect = "ask";
    }
    {
      action = "shell";
      resource = "rm -rf *";
      effect = "ask";
    }
    {
      action = "shell";
      resource = "git clean *";
      effect = "ask";
    }
    {
      action = "shell";
      resource = "git reset --hard *";
      effect = "ask";
    }
    {
      action = "shell";
      resource = "git checkout -- *";
      effect = "ask";
    }
    {
      action = "shell";
      resource = "git restore *";
      effect = "ask";
    }
    {
      action = "shell";
      resource = "git push *";
      effect = "ask";
    }
    {
      action = "external_directory";
      resource = "*";
      effect = "ask";
    }
    {
      action = "external_directory";
      resource = "~/obsidian/OpenCode/*";
      effect = "allow";
    }
  ];

  commonOpenCodeConfig = {
    "$schema" = "https://opencode.ai/config.json";
    model = "${defaultSakuraProvider}/preview/GLM-5.3-Flash";
    plugins = [ ];
    update = "disable";
    share = "disabled";
    agents.title.disabled = true;
    lsp = false;
    compaction = {
      auto = true;
      keep.tokens = 15000;
      buffer = 20000;
    };
    experimental.todo = true;
    watcher.ignore = [
      ".git/**"
      ".direnv/**"
      ".devenv/**"
      "node_modules/**"
      "target/**"
      "dist/**"
      "build/**"
      "result"
      "result-*"
    ];
    permissions = commonPermissions;
  };

  ponytailPlugin = {
    package = "${ponytailV2}";
    options.sourceRoot = "${ponytail}";
  };
  advisorPlugin.package = "${../../files/config/opencode/plugins/advisor}";
  advisorPlugin.options.aliases.sol = "openai/gpt-6.1-sol#xhigh";
  mkOpenCodeConfig =
    {
      models ? openAIModels,
      plugins ? [ ],
    }:
    commonOpenCodeConfig
    // {
      plugins = commonOpenCodeConfig.plugins ++ [ advisorPlugin ] ++ plugins;
      providers = mkProviders models;
    };

  chatConfig = commonOpenCodeConfig // {
    providers = mkProviders openAIModels;
    default_agent = "chat";
    permissions = commonPermissions ++ [
      {
        action = "external_directory";
        resource = "*";
        effect = "deny";
      }
    ];
    agents = commonOpenCodeConfig.agents // {
      build.disabled = true;
      plan.disabled = true;
      general.disabled = true;
      explore.disabled = true;
    };
  };

  happierConfig =
    (mkOpenCodeConfig {
      plugins = [ ponytailPlugin ];
    })
    // {
      default_agent = "build";
      agents = commonOpenCodeConfig.agents // {
        general.disabled = true;
        explore.disabled = true;
      };
      permissions = commonPermissions ++ [
        {
          action = "subagent";
          resource = "*";
          effect = "deny";
        }
      ];
      skills = [ "${ponytail}/skills" ];
      instructions = [ "${firstThingsFirstInstruction}" ];
    };

  commonCliConfig = {
    "$schema" = "https://opencode.ai/v2/cli.json";
    theme.name = "catppuccin-mocha-mauve";
    tabs.mode = "off";
    diffs.view = "auto";
    scroll.acceleration = true;
    attention = {
      notifications = true;
      sound = false;
    };
    keybinds."variant.cycle" = "<leader>v";
  };
  todoCliConfig = commonCliConfig // {
    plugins = [ "./tui-plugins/todo" ];
    session = {
      sidebar = "hide";
      verbosity = "high";
      thinking = "show";
      grouping = "none";
      tps = true;
    };
  };
  happierCliConfig = todoCliConfig // {
    keybinds = todoCliConfig.keybinds // {
      "agent.cycle" = "shift+tab";
    };
    session = todoCliConfig.session // {
      permissions = "autoaccept";
    };
  };
  herdrCliConfig = todoCliConfig // {
    plugins = todoCliConfig.plugins ++ [ "./herdr-opencode" ];
  };
  chatCliConfig = commonCliConfig // {
    keybinds = commonCliConfig.keybinds // {
      "agent.list" = "none";
      "agent.cycle" = "none";
      "agent.cycle.reverse" = "none";
    };
  };

  json = pkgs.formats.json { };
  generated = {
    defaultConfig = json.generate "opencode-default.json" (
      (mkOpenCodeConfig {
        plugins = [ ponytailPlugin ];
      })
      // {
        skills = [ "${ponytail}/skills" ];
        default_agent = "build";
        agents = commonOpenCodeConfig.agents // {
          general.permissions = [
            {
              action = "subagent";
              resource = "*";
              effect = "allow";
            }
          ];
          plan.permissions = [
            {
              action = "subagent";
              resource = "*";
              effect = "deny";
            }
            {
              action = "subagent";
              resource = "explore";
              effect = "allow";
            }
          ];
        };
        experimental = commonOpenCodeConfig.experimental // {
          subagent_depth = 2;
        };
        instructions = [
          "${firstThingsFirstInstruction}"
          "${delegationInstruction}"
        ];
      }
    );
    slimConfig = json.generate "opencode-slim.json" (
      (mkOpenCodeConfig {
        models = slimOpenAIModels;
        plugins = [ slimPlugin ];
      })
      // {
        instructions = [ "${firstThingsFirstInstruction}" ];
      }
    );
    chatConfig = json.generate "opencode-chat.json" chatConfig;
    happierConfig = json.generate "opencode-happier.json" happierConfig;
    todoCli = json.generate "opencode-cli.json" todoCliConfig;
    happierCli = json.generate "opencode-happier-cli.json" happierCliConfig;
    herdrCli = json.generate "opencode-herdr-cli.json" herdrCliConfig;
    chatCli = json.generate "opencode-chat-cli.json" chatCliConfig;
  };

  todoOverlayPackageRoot = ../../files/config/opencode/plugins/tui;
  todoOverlayOpenCodePackage = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.config/opencode/tui-plugins/todo";
  ponytailV2 = ../../files/config/opencode/plugins/ponytail-v2;
  firstThingsFirstInstruction = ../../files/config/opencode/policies/first-things-first.md;
  delegationInstruction = ../../files/config/opencode/policies/delegation.md;
  herdrShellEnvPlugin = ../../files/config/opencode/plugins/herdr-shell-env.js;
  sessionTitlePlugin = ../../files/config/opencode/plugins/session-title.js;
  modelDisciplinePlugin = ../../files/config/opencode/plugins/model-discipline.js;
  profileShellEnvPlugin = ../../files/config/opencode/plugins/profile-shell-env.js;
  obsidianExportPlugin = ../../files/config/opencode/plugins/obsidian-export.js;
  obsidianExportSkill = ../../files/agents/skills/obsidian-export;
  showmeSkill = ../../files/agents/skills/showme;
  xrefTraceSkill = ../../files/agents/skills/xref-trace;
  omoWatchSkill = ../../files/agents/skills/omo-watch;
  terminalPaneSkill = ../../files/agents/skills/terminal-pane;
  # The seed lists the base provider; work hosts get their default substituted,
  # the same way omo.jsonc does.
  slimOpenCodePluginConfig =
    if workHost then
      pkgs.writeText "oh-my-opencode-slim.jsonc" (
        lib.replaceStrings
          [ "sakura/" ]
          [ "${defaultSakuraProvider}/" ]
          (builtins.readFile ../../files/config/opencode/profiles/slim/oh-my-opencode-slim.jsonc)
      )
    else
      ../../files/config/opencode/profiles/slim/oh-my-opencode-slim.jsonc;
  ensureOpenCodeServices = ../../../scripts/ensure-opencode-services.sh;

  ponytail = pkgs.applyPatches {
    name = "ponytail-no-comment-prefix";
    src = pkgs.fetchFromGitHub {
      owner = "DietrichGebert";
      repo = "ponytail";
      rev = "0a4dd63ad4541f4f655c4108a295916f3c1d8fda";
      hash = "sha256-8cYggVltBAlZ/Zj4pl1bOu7mQdZFXCmDGW4RSpvRA+w=";
    };
    patches = [ ../../files/config/opencode/ponytail-no-comment-prefix.patch ];
  };

  herdrAgentLayout = pkgs.fetchFromGitHub {
    owner = "mi2428";
    repo = "herdr-agent-layout";
    rev = "8498296a84323f53b31229a3bdb3410ce1ba5cdf";
    hash = "sha256-hSCwYyWEYlurYNn4O0v7XUE5SpuMyEca62aTg5iRBXY=";
  };
  herdrAgentLayoutSkill = "${herdrAgentLayout}/skills/herdr-agent-layout";
in
{
  xdg.configFile = {
    "opencode/AGENTS.md" = mkLink ../../files/config/opencode/AGENTS.md;
    "opencode/commands/en.md" = mkLink ../../files/config/opencode/commands/en.md;
    "opencode/commands/obsidian.md" = mkLink ../../files/config/opencode/commands/obsidian.md;
    "opencode/commands/showme.md" = mkLink ../../files/config/opencode/commands/showme.md;
    "opencode/opencode.jsonc" = mkLink generated.defaultConfig;
    "opencode/cli.json" = mkLink generated.todoCli;
    "opencode/themes/catppuccin-mocha-mauve.json" =
      mkLink ../../files/config/opencode/themes/catppuccin-mocha-mauve.json;

    "opencode-profiles/chat/opencode/agents/chat.md" =
      mkLink ../../files/config/opencode/agents/chat.md;
    "opencode-profiles/chat/opencode/opencode.jsonc" = mkLink generated.chatConfig;
    "opencode-profiles/chat/opencode/cli.json" = mkLink generated.chatCli;
    "opencode-profiles/chat/opencode/themes/catppuccin-mocha-mauve.json" =
      mkLink ../../files/config/opencode/themes/catppuccin-mocha-mauve.json;

    "opencode-profiles/happier/opencode/AGENTS.md" = mkLink ../../files/config/opencode/AGENTS.md;
    "opencode-profiles/happier/opencode/opencode.jsonc" = mkLink generated.happierConfig;
    "opencode-profiles/happier/opencode/cli.json" = mkLink generated.happierCli;
    "opencode-profiles/happier/opencode/themes/catppuccin-mocha-mauve.json" =
      mkLink ../../files/config/opencode/themes/catppuccin-mocha-mauve.json;
    "opencode-profiles/happier/opencode/tui-plugins/todo" = {
      force = true;
      source = todoOverlayOpenCodePackage;
    };

    # Herdr sessions use Build/Plan and a profile-local shared service for child views.
    "opencode-profiles/herdr/opencode/AGENTS.md" = mkLink ../../files/config/opencode/AGENTS.md;
    "opencode-profiles/herdr/opencode/commands/en.md" =
      mkLink ../../files/config/opencode/commands/en.md;
    "opencode-profiles/herdr/opencode/commands/obsidian.md" =
      mkLink ../../files/config/opencode/commands/obsidian.md;
    "opencode-profiles/herdr/opencode/commands/showme.md" =
      mkLink ../../files/config/opencode/commands/showme.md;
    "opencode-profiles/herdr/opencode/opencode.jsonc" = mkLink generated.defaultConfig;
    "opencode-profiles/herdr/opencode/cli.json" = mkLink generated.herdrCli;
    "opencode-profiles/herdr/opencode/herdr-opencode/tui.js" = mkLink (
      config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.config/opencode/herdr-opencode/tui.js"
    );
    "opencode-profiles/herdr/opencode/herdr-tui-session.js" = mkLink (
      config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.config/opencode/herdr-tui-session.js"
    );
    "opencode-profiles/herdr/opencode/themes/catppuccin-mocha-mauve.json" =
      mkLink ../../files/config/opencode/themes/catppuccin-mocha-mauve.json;
    "opencode-profiles/herdr/opencode/tui-plugins/todo" = {
      force = true;
      source = todoOverlayOpenCodePackage;
    };

    # These are config-only profiles: sessions, auth, cache, and state remain
    # shared, while framework plugin registries stay isolated.
    "opencode-profiles/slim/opencode/AGENTS.md" = mkLink ../../files/config/opencode/AGENTS.md;
    "opencode-profiles/slim/opencode/commands/en.md" =
      mkLink ../../files/config/opencode/commands/en.md;
    "opencode-profiles/slim/opencode/commands/obsidian.md" =
      mkLink ../../files/config/opencode/commands/obsidian.md;
    "opencode-profiles/slim/opencode/commands/showme.md" =
      mkLink ../../files/config/opencode/commands/showme.md;
    "opencode-profiles/slim/opencode/opencode.jsonc" = mkLink generated.slimConfig;
    # Slim owns its full-TUI pane manager; never run a second one from this plugin.
    "opencode-profiles/slim/opencode/cli.json" = mkLink (
      json.generate "opencode-slim-cli.json" (
        todoCliConfig
        // {
          plugins = [
            {
              package = "./tui-plugins/todo";
              options.herdrViews = false;
            }
          ];
        }
      )
    );
    "opencode-profiles/slim/opencode/themes/catppuccin-mocha-mauve.json" =
      mkLink ../../files/config/opencode/themes/catppuccin-mocha-mauve.json;
    "opencode-profiles/slim/opencode/tui-plugins/todo" = {
      force = true;
      source = todoOverlayOpenCodePackage;
    };
    "opencode-profiles/slim/opencode/oh-my-opencode-slim.seed.jsonc" = mkLink slimOpenCodePluginConfig;
  };

  home = {
    file = {
      ".agents/skills/ascii-explain" = mkLink ../../files/agents/skills/ascii-explain;
      ".agents/skills/herdr-agent-layout" = mkLink herdrAgentLayoutSkill;
      ".agents/skills/obsidian-export" = mkLink obsidianExportSkill;
      ".agents/skills/showme" = mkLink showmeSkill;
      ".agents/skills/xref-trace" = mkLink xrefTraceSkill;
      ".agents/skills/pr-review" = mkLink ../../files/agents/skills/pr-review;
      ".agents/skills/repo-qa" = mkLink ../../files/agents/skills/repo-qa;
      ".agents/skills/omo-watch" = mkLink omoWatchSkill;
      ".agents/skills/terminal-pane" = mkLink terminalPaneSkill;
      ".local/bin/pane" = mkLink ../../files/agents/skills/terminal-pane/pane.py;
      ".local/bin/hc" = mkLink ../../files/agents/skills/omo-watch/bin/hc;
      ".agents/commands/showme.md" = mkLink ../../files/config/opencode/commands/showme.md;
      ".claude/skills/herdr-agent-layout" = mkLink herdrAgentLayoutSkill;
      ".claude/skills/showme" = mkLink showmeSkill;
      ".codex/skills/showme" = mkLink showmeSkill;
    };

    # The showme-docs skill (the durable-report extension of /showme) is a separate
    # project that installs itself into each harness. home-manager must not own
    # those paths: a store copy would freeze the skill, and a switch would delete
    # a link made by that installer.

    # Install the shared Todo package once. Slim links to this package so it
    # never creates an incompatible duplicate OpenTUI dependency tree.
    activation = {
      installOpenCodeServerPlugins = lib.hm.dag.entryAfter [ "installHerdrAgentIntegrations" ] ''
        install_plugin() {
          local directory="$1" name="$2" source="$3"
          mkdir -p "$directory/plugins"
          if [ ! -L "$directory/plugins/$name.js" ] && cmp -s "$source" "$directory/plugins/$name.js"; then
            return
          fi
          if [ -d "$directory/plugins/$name" ]; then
            rmdir "$directory/plugins/$name"
          fi
          if [ -L "$directory/plugins/$name.js" ]; then
            rm "$directory/plugins/$name.js"
          fi
          install -m 0644 "$source" "$directory/plugins/$name.js"
        }

        default="${config.home.homeDirectory}/.config/opencode"
        profiles="${config.home.homeDirectory}/.config/opencode-profiles"
        install_plugin "$default" herdr-shell-env "${herdrShellEnvPlugin}"
        install_plugin "$default" session-title "${sessionTitlePlugin}"
        install_plugin "$default" model-discipline "${modelDisciplinePlugin}"
        install_plugin "$default" obsidian-export "${obsidianExportPlugin}"
        install_plugin "$profiles/chat/opencode" profile-shell-env "${profileShellEnvPlugin}"
        install_plugin "$profiles/chat/opencode" session-title "${sessionTitlePlugin}"
        install_plugin "$profiles/chat/opencode" model-discipline "${modelDisciplinePlugin}"
        install_plugin "$profiles/happier/opencode" session-title "${sessionTitlePlugin}"
        install_plugin "$profiles/happier/opencode" model-discipline "${modelDisciplinePlugin}"
        install_plugin "$profiles/herdr/opencode" profile-shell-env "${profileShellEnvPlugin}"
        install_plugin "$profiles/herdr/opencode" session-title "${sessionTitlePlugin}"
        install_plugin "$profiles/herdr/opencode" model-discipline "${modelDisciplinePlugin}"
        install_plugin "$profiles/herdr/opencode" obsidian-export "${obsidianExportPlugin}"
        install_plugin "$profiles/herdr/opencode" herdr-shell-env "${herdrShellEnvPlugin}"
        # OC2 state belongs to the visible client, never a shared server's launch pane.
        rm -f "$default/plugins/herdr-agent-state.js" "$profiles/herdr/opencode/plugins/herdr-agent-state.js"
        install_plugin "$profiles/slim/opencode" profile-shell-env "${profileShellEnvPlugin}"
        install_plugin "$profiles/slim/opencode" herdr-shell-env "${herdrShellEnvPlugin}"
        install_plugin "$profiles/slim/opencode" session-title "${sessionTitlePlugin}"
        install_plugin "$profiles/slim/opencode" model-discipline "${modelDisciplinePlugin}"
        install_plugin "$profiles/slim/opencode" obsidian-export "${obsidianExportPlugin}"
      '';

      # Service settings are writable: OpenCode stores generated credentials here.
      # Initialize only missing files, without contacting or restarting any service.
      ensureOpenCodeServiceConfigs = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
        PATH="${lib.makeBinPath [ pkgs.jq ]}:$PATH" sh "${ensureOpenCodeServices}" \
          "${config.home.homeDirectory}/.config/opencode-profiles"
      '';

      installOpenCodeTodoOverlayDeps = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
        todo_overlay_source="${todoOverlayPackageRoot}"
        todo_overlay_package="${config.home.homeDirectory}/.config/opencode/tui-plugins/todo"
        todo_overlay_files=(
          package.json
          bun.lock
          tui.tsx
          hud/layout.tsx
          hud/todo.tsx
          hud/agents.tsx
          hud/shell.tsx
          hud/git.tsx
          lib/execution.ts
          lib/todo-overlay.ts
          lib/herdr-views.ts
        )

        for todo_overlay_file in "''${todo_overlay_files[@]}"; do
          if [ ! -f "$todo_overlay_source/$todo_overlay_file" ]; then
            echo "OpenCode Todo overlay source file is missing: $todo_overlay_source/$todo_overlay_file" >&2
            exit 1
          fi
        done

        mkdir -p "$todo_overlay_package/lib"
        for todo_overlay_file in "''${todo_overlay_files[@]}"; do
          todo_overlay_destination="$todo_overlay_package/$todo_overlay_file"
          rm -f "$todo_overlay_destination"
          mkdir -p "$(dirname "$todo_overlay_destination")"
          cp "$todo_overlay_source/$todo_overlay_file" "$todo_overlay_destination"
        done

        (
          cd "$todo_overlay_package"
          ${pkgs.bun}/bin/bun install --frozen-lockfile --production
        )
      '';

      # Slim's /preset command owns the writable runtime file. Keep a managed seed
      # beside it, warn on drift, and require an explicit reset to overwrite it.
      ensureOpenCodeSlimPluginConfig = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
        slim_seed="${config.home.homeDirectory}/.config/opencode-profiles/slim/opencode/oh-my-opencode-slim.seed.jsonc"
        slim_config="${config.home.homeDirectory}/.config/opencode-profiles/slim/opencode/oh-my-opencode-slim.jsonc"
        if [ -L "$slim_config" ]; then
          rm -f "$slim_config"
        fi
        if [ ! -e "$slim_config" ]; then
          cp "$slim_seed" "$slim_config"
          chmod 0644 "$slim_config"
        elif ! cmp -s "$slim_seed" "$slim_config"; then
          echo "warning: OpenCode Slim runtime config differs from its managed seed" >&2
          echo "warning: inspect with 'oc-slim-config status'; reset explicitly with 'oc-slim-config reset --force'" >&2
        fi
      '';
    };
  };
}
