<!-- SPDX-License-Identifier: MIT -->
# Cortex Continuity

Start in one coding assistant and resume in another. Point both clients at one private folder through the same [Model Context Protocol](https://modelcontextprotocol.io/) server. A startup hook can supply context before the first turn. Test runners can record successful checks directly. The [companion skill](SKILL.md) covers the judgment calls, including which preferences, decisions and discoveries deserve to be kept.

This edition starts empty. It stores JSON strings locally, independently of any hosted Cortex account. It does not scrape conversations. Give each project or trusted group its own directory. The project name selects notes within a directory. It does not restrict access.

## Build

Use the matching Omega compiler on PATH as omc. In a full checkout, check the compiler for the build host against si/release/CURRENT.tsv. From the archive root or omega-mv root, create a new installation with a private data folder.

```sh
set -eu
umask 077
project=si/cortex-continuity
home="$HOME/cortex-continuity"
mkdir "$home"
mkdir "$home/notes"
case "$(uname -s)-$(uname -m)" in
  Linux-aarch64) target=a64linux; os=linux ;;
  Linux-x86_64) target=x86linux; os=linux ;;
  Darwin-arm64) target=a64macos; os=mac ;;
  *) echo "Use a supported host over SSH"; exit 1 ;;
esac
{ printf 'target %s\nom2\n' "$target"
  cat seed/json/json.om "$project/$os.om" "$project/context.om" "$project/offline.om" "$project/continuity.om"
} > "$home/unit.om"
omc --out "$home/continuity" < "$home/unit.om"
chmod 700 "$home/continuity"
if [ "$os" = mac ]; then codesign -f -s - "$home/continuity"; fi
```

To connect from Windows to a remote server, use ssh.exe as the client command in the remote example below.

## Windows x64 preview

This is the offline server. It uses the experimental x86win backend. The current standard Omega release lacks that target. The following cross-build requires a compiler that supports x86win. The source for that backend is in the omega-mv development history at cf9d58b73f. To reproduce the preview, apply windows-diagnostics.patch from the preview archive to that separate checkout before rebuilding the compiler. The archive includes the combined source as server.om.

```sh
project=si/cortex-continuity
{ printf 'target x86win\nom2\n'
  cat seed/json/json.om "$project/windows.om" "$project/context.om" "$project/offline.om" "$project/continuity.om"
} > continuity-win.om
omc --out continuity.exe < continuity-win.om
```

For testing, create an empty local NTFS directory inside your user profile. In Properties, Security, verify the folder and its new files are private to your account and trusted system administrators. Windows uses inherited access permissions. The server checks the file type, write bit and identity, but cannot check the Windows access list. Avoid shared folders, sync drives and junctions. Use synthetic notes until you have verified the build on Windows.

Use the full path to continuity.exe as the command. Pass the notes folder as its only argument. Use an absolute drive path without a trailing slash. For example, in the JSON below substitute your own locations.

```json
{
  "mcpServers": {
    "continuity": {
      "command": "C:/Users/Example/Tools/continuity.exe",
      "args": ["C:/Users/Example/AppData/Local/Continuity/notes"]
    }
  }
}
```

In Command Prompt, from the directory containing the executable and test files, replace the example path with your empty folder. These checks create a synthetic handoff, try a stale update and read the result in a new process.

```bat
continuity.exe C:/Users/Example/AppData/Local/Continuity/notes < write.jsonl
continuity.exe C:/Users/Example/AppData/Local/Continuity/notes < resume.jsonl
continuity.exe C:/Users/Example/AppData/Local/Continuity/notes session orchard
```

Look for Saved, a conflict on the stale update, and Irrigation in litres in the final result.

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

## Automatic recall and learning

For a trusted private project, merge the following SessionStart entry into the client's existing hooks. For Codex, use the hooks.json of a dedicated profile. Replace the example paths and orchard slug. The hook always loads these notes before the first prompt, so disable it for fresh starts and shared workspaces. Clients that accept plain startup text can run the same command with recall in place of session. Configure the hook on the same host as the notes or use the SSH command above with session and the project slug appended.

```json
{
  "hooks": {
    "SessionStart": [{
      "hooks": [{
        "type": "command",
        "command": "/absolute/path/to/continuity /absolute/path/to/notes session orchard"
      }]
    }]
  }
}
```

Attach the following command to the success event of a trusted check. A shell runner can put it after the real check with &&. Replace irrigation_regression with a meaningful public-safe label, such as cache_reset_restores_login. The caller is responsible for reporting success truthfully.

```sh
"$home/continuity" "$home/notes" passed orchard irrigation_regression
```

This automatically replaces verified_orchard with the latest reported pass and checks it by reading it back. The command takes no logs or chat text. Keep that key for this event. A failed check should skip the event. This is a record of an earlier pass, never proof that the current version works. The other four notes retain the user's preferences, project handoff, decisions and lessons. Saving arbitrary discoveries still requires an assistant that follows the skill or another trusted producer.

## Search

Call memory_search with project and query. Search covers preferences and the project's handoff_, decisions_, lessons_ and verified_ keys. Each result is a key followed by its text. Custom keys remain available through memory_get. The offline build uses whole ASCII words and the small concept vocabulary in context.om. It never connects to an encoder.

For neural search on Linux ARM64, start the trusted Omega BGE worker from realizer/embed_worker in a full Omega checkout. Use its build instructions, a compatible local OMBG01 model and vocabulary. The source ZIP excludes model weights. Verify the worker on the same machine first.

```sh
curl -fsS http://127.0.0.1:18081/health
```

Check for weightsLoaded true and neural_bert_cpu mode. To opt in, replace offline.om with neural.om in the build command. Only enable this on a private machine where you control that port. Each search sends the query and the five scoped notes to that local process. The server ranks the available notes by the dot product of the worker's normalized vectors and returns them in order. Ranking can be wrong, especially for short notes. Check the text before using it. Inputs over 4095 bytes, unavailable weights and invalid responses produce an error. The worker tokenizes up to its model context length.

## Verify the installation

Use an empty test folder. The first process saves a handoff. The second reads it and tries a conflicting edit. A final request tries to escape the folder. The check uses `jq` only as an independent test reader.

```sh
mkdir "$home/test"
"$home/continuity" "$home/test" < "$project/write.jsonl" > "$home/first.out"
"$home/continuity" "$home/test" < "$project/resume.jsonl" > "$home/second.out"
jq -es 'length == 3 and .[0].result.capabilities.tools == {} and
  (.[1].result.tools | map(.name)) == ["memory_get","memory_put","memory_search"] and
  .[2].result.content[0].text == "Saved"' "$home/first.out"
jq -es 'length == 4 and .[0].result.content[0].text == "Irrigation in litres" and
  .[1].result.isError == true and .[2].result == .[0].result and
  .[3].error.code == -32602' "$home/second.out"
```

Both checks print `true`. A real client test should retrieve the same key from a new process without supplying the previous answer.

With the offline build, run search.jsonl against the same test folder. WATERING finds the irrigation handoff. The next two queries give no matches and the last request is refused. Run the passed example against the test folder and run session orchard against it to verify that the hook includes the saved label. With the neural build, run rank.jsonl on a separate empty folder. Check which note comes first for each paraphrase and inspect the alternatives.

## Data, safety and recovery

- The first argument is an absolute directory path. On Unix, create it with mode 0700 on a local filesystem with reliable advisory locking and atomic rename. Each note is a private `memory-KEY` file. All connected clients can read or change every key. Application access to the folder is equivalent to access to all notes.
- Supported keys use lowercase ASCII letters, digits, hyphens and underscores. The filesystem component limit leaves 248 bytes for the key. The untrusted transport accepts newline-delimited JSON frames up to 128 KiB and nesting depth 64. Each nonempty encoded note including JSON quotes can occupy up to 32 KiB, leaving room for the prior value and protocol fields. Oversized input produces a visible refusal.
- On Linux the server locks the directory. On macOS and Windows it creates an exclusive .continuity-lock file. A busy lock returns an error. After a crash, move a leftover lock aside only after all clients have stopped. The server checks file identities and compares decoded text before writing. It flushes a private pending file, renames it into place and requests a directory flush where supported. If a crash leaves `.pending`, stop clients, inspect the file privately and move it aside before resuming. Read the current note after any interrupted save.
- Notes are plain text encoded as JSON. Use encrypted storage where appropriate. When a model reads a note, the model provider may receive its contents. Use separate folders and accounts for separate audiences.
- To export, stop writers and copy the private folder with permissions preserved. To forget a key, stop clients and remove its file and retained backup copies. Check client history separately. To uninstall, remove the server entry and skill, then keep or erase the folder as appropriate.

## License

[MIT](../../LICENSE). See [NOTICE](../../NOTICE) for attribution and trademark terms.
