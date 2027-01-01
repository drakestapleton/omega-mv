<!-- SPDX-License-Identifier: MIT -->
# Cortex Continuity

Start a task in one coding assistant and pick it up in another. Two clients point at one private folder through a small [Model Context Protocol](https://modelcontextprotocol.io/) server. The [companion skill](SKILL.md) tells them when to recall a preference, record a tested fix, or leave a handoff.

For example, ask your first assistant to use project slug `orchard` and remember that the irrigation report uses litres. Start a fresh chat in a second client and ask it to continue the orchard report. Check that it reads the same preference and the latest open step.

The server is a standalone key-value store. Each file holds one JSON string. It runs over standard input and output on Linux ARM64. The included skill supplies the workflow. Automatic recall and saving depend on the client loading and following it. This edition starts empty and works independently of any hosted Cortex service. It provides exact-key reads, conditional writes and portable notes. Semantic search, background transcript capture and access to an existing private Cortex database are outside its scope.

## Build

Use a trusted Linux ARM64 machine with the [Omega](https://omegese.com/) compiler `omc` on PATH. The source archive includes Omega's JSON reader under `seed/json`. Run the following from the archive root or the omega-mv repository root. The commands create a new executable and an empty private folder. Choose a different new directory for each independent trust boundary.

```sh
set -eu
umask 077
project=si/cortex-continuity
home="$HOME/cortex-continuity"
mkdir "$home"
mkdir "$home/notes"
{ printf 'om2\n'; cat seed/json/json.om "$project/continuity.om"; } > "$home/unit.om"
omc --out "$home/continuity" < "$home/unit.om"
chmod 700 "$home/continuity"
```

In a full Omega checkout, the release manifest is `si/release/CURRENT.tsv`. Check the compiler against its `omc_a64_sha256` field. The program uses Linux AArch64 file flags and stat layout. Other platforms can use a trusted SSH connection to that host.

## Connect two assistants

For clients using `mcpServers`, merge this entry with your existing servers. Substitute the two absolute paths printed by `printf '%s\n' "$home/continuity" "$home/notes"`. Keep the program and the data outside the project you are editing.

```json
{
  "mcpServers": {
    "continuity": {
      "command": "/absolute/path/to/continuity",
      "args": ["/absolute/path/to/notes"]
    }
  }
}
```

In Codex, the equivalent user configuration is:

```toml
[mcp_servers.continuity]
command = "/absolute/path/to/continuity"
args = ["/absolute/path/to/notes"]
```

For another machine, use `/usr/bin/ssh` as the command and the following argument list. Use a trusted SSH alias and remote paths without spaces or shell punctuation. Keep the host key check enabled. A dedicated account restricted to the single server command narrows access.

```json
["-T", "-o", "BatchMode=yes", "my-memory-host", "/absolute/path/to/continuity", "/absolute/path/to/notes"]
```

Install `SKILL.md` as the `cortex-continuity` skill in each client, or add its body to that client's personal instructions. Start fresh sessions. For hands-free startup, configure each client to always load this skill for the intended private projects. Keep tool approvals appropriate for your environment. If a client asks for trust, review the command and paths first.

## Verify the installation

Use an empty test folder. The first process saves a handoff. The second reads it and tries a conflicting edit. A final request tries to escape the folder. The check uses `jq` only as an independent test reader.

```sh
mkdir "$home/test"
"$home/continuity" "$home/test" < "$project/write.jsonl" > "$home/first.out"
"$home/continuity" "$home/test" < "$project/resume.jsonl" > "$home/second.out"
jq -es 'length == 3 and .[0].result.capabilities.tools == {} and
  (.[1].result.tools | map(.name)) == ["memory_get","memory_put"] and
  .[2].result.content[0].text == "Saved"' "$home/first.out"
jq -es 'length == 4 and .[0].result.content[0].text == "Irrigation in litres" and
  .[1].result.isError == true and .[2].result == .[0].result and
  .[3].error.code == -32602' "$home/second.out"
```

Both checks print `true`. A real client test should retrieve the same key from a new process without supplying the previous answer.

## Data, safety and recovery

- The server accepts a single absolute directory path. Create it with mode 0700 on a local filesystem with reliable advisory locking and atomic rename. Each note is a private `memory-KEY` file. All connected clients can read or change every key. Application access to the folder is equivalent to access to all notes.
- Supported keys use lowercase ASCII letters, digits, hyphens and underscores. The filesystem component limit leaves 248 bytes for the key. The untrusted transport accepts newline-delimited JSON frames up to 128 KiB and nesting depth 64. Each nonempty encoded note including JSON quotes can occupy up to 32 KiB, leaving room for the prior value and protocol fields. Oversized input produces a visible refusal.
- The server locks the directory and compares decoded text before writing. It flushes a private pending file, renames it into place and flushes the directory. If a crash leaves `.pending`, stop clients, inspect the file privately and move it aside before resuming. Read the current note after any interrupted save.
- Notes are plain text encoded as JSON. Use encrypted storage where appropriate. When a model reads a note, the model provider may receive its contents. Use separate folders and accounts for separate audiences.
- To export, stop writers and copy the private folder with permissions preserved. To forget a key, stop clients and remove its file and retained backup copies. Check client history separately. To uninstall, remove the server entry and skill, then keep or erase the folder as appropriate.

## License

[MIT](../../LICENSE). See [NOTICE](../../NOTICE) for attribution and trademark terms.
