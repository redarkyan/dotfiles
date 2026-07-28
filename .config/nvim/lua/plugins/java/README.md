# Java / jdtls configuration

Bazel-aware Java LSP setup built on [nvim-jdtls](https://github.com/mfussenegger/nvim-jdtls) and LazyVim's Java extra.

## Files

| File | Purpose |
|---|---|
| `jdtls.lua` | jdtls server config, Bazel root detection, automatic classpath generation |
| `config.lua` | `google-java-format` integration and statusline component |
| `../../jdtls_refresh.lua` | jdtls project reload helpers and `:JdtlsRefreshClasspath` cache/workspace reset |
| `../../../scripts/bazel-jdtls-classpath.sh` | Shell script called by `jdtls.lua` to build a Bazel target and extract transitive JARs |

## Requirements

- **Java 25** managed by [SDKMAN](https://sdkman.io/) — jdtls is launched with the first installed `~/.sdkman/candidates/java/25*` candidate, falling back to `current` only if no Java 25 candidate is installed. The current Mason jdtls bundle requires Java 25 at launch.
- **jdtls** installed by Mason (`:MasonInstall jdtls`).
- **google-java-format** installed by Mason (`:MasonInstall google-java-format`).
- **Bazel** in `$PATH` — required only for Bazel projects; Maven/Gradle projects work without it.

## How it works

### Non-Bazel projects (Maven, Gradle, plain Git)

jdtls starts normally with the nearest `mvnw`, `gradlew`, or `.git` directory as the project root. No extra setup needed.

### Bazel projects

On first open of a Java file inside a Bazel package (`BUILD.bazel` present):

1. A stub `.project` / `.classpath` is written to the package root so jdtls starts in project mode immediately.
2. After a 2-second debounce (to let jdtls initialise), the nearest `java_library` target in that package is located via `bazel query`.
3. `scripts/bazel-jdtls-classpath.sh` builds that target and uses `bazel cquery` to collect all transitive compile JARs.
4. `.classpath` is overwritten with the real JARs and jdtls is asked to reload project configuration without stopping the language server.

On subsequent opens the `.classpath` already contains JARs, so no rebuild occurs.

Build progress is shown in the statusline as `built/total` while the Bazel build runs.

The generated `.project` and `.classpath` files live inside the Bazel package directory. Add them to `.gitignore` (or `.git/info/exclude`) if your repo does not already ignore them:

```
.project
.classpath
.nvim/
```

## Commands

| Command | Description |
|---|---|
| `:JdtlsRefreshClasspath` | Delete `.project` / `.classpath`, stop jdtls, wait for shutdown, delete the package workspace and classpath cache, then restart jdtls through the Java `FileType` autocmd. Use this after adding or changing Bazel dependencies. |
| `:JdtlsBuildLog` | Open the Bazel build log (`~/.cache/nvim/jdtls-bazel/build.log`) in a bottom split with auto-reload. Useful for diagnosing classpath build failures. |

## Formatting

Formatting is handled by **google-java-format** via `none-ls`; jdtls's built-in formatter is disabled. Format with LazyVim's standard format command or on save if formatting on save is enabled.

Pass `--skip-reflowing-long-strings` by default to avoid unwanted rewrapping of string literals.

## Customisation

**Change the Java version** — keep the launcher runtime new enough for the installed Mason jdtls bundle, then edit the runtime entry in `jdtls.lua`:

```lua
local java_home = jdtls_java_home()
opts.settings.java.configuration.runtimes = {
  { name = java_runtime_name(java_home), path = java_home, default = true },
}
```

**Target selection** — the script picks the first `java_library` rule in `//pkg:all`, falling back to any java rule. If your package uses a different rule type, adjust the pattern in `find_bazel_target` inside `jdtls.lua`.

**Classpath cache** — cached classpath files are stored in `~/.cache/nvim/jdtls-bazel/` keyed by workspace + target. Delete this directory to force a cold rebuild on next open.
