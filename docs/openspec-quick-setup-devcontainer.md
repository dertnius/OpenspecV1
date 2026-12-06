# OpenSpec quick setup: devcontainer on a restricted network

For DevPod, Linux, VS Code and Copilot CLI, with npm going only through an internal registry. One script does everything on every container start.

## Files

Copy the `.devcontainer/` folder from this project into your repo:

| File | What it does |
|---|---|
| `devcontainer.json` | Runs the script on `postStartCommand` as the container user. Passes `NPM_TOKEN` in from your machine. |
| `setup-openspec.sh` | Configures npm, installs OpenSpec and Copilot CLI, runs `openspec init`, writes the log and prints the tree. |
| `openspec-setup.env` | Your settings: registry, CA, proxy, pinned versions. No secrets. Commit it. |
| `.gitattributes` | Keeps `.sh` files LF. CRLF breaks bash. |

## 1. Fill in the settings (once)

In `openspec-setup.env`, set:
- `NPM_REGISTRY_URL`: required.
- `CORP_CA_PEM`: leave it empty. The script finds the right CA by itself (see Behavior). Set a path only if auto-detection fails.
- `HTTP_PROXY_URL`: if npm needs a proxy.
- `OPENSPEC_VERSION` and `COPILOT_VERSION`: leave them empty to get the newest stable version published at least `MIN_AGE_DAYS` ago (default 14), so releases still in registry quarantine are never installed. Set a version to pin it exactly.

In `devcontainer.json`, set:
- `image`: an internal image with Node.js 22+.
- `remoteUser`: the container user.

## 2. Set the token on your machine and start

```bash
export NPM_TOKEN=...            # PowerShell: $env:NPM_TOKEN = "..."
devpod up .
```

The token is never written to disk. `~/.npmrc` contains the literal text `${NPM_TOKEN}`, and npm reads the real value from the environment.

## 3. Read the result

```bash
cat ~/devcontainer-postStartCommand.log
```

The end of the log shows an ASCII tree of what is installed, then any warnings and errors:

```
OpenSpec devcontainer setup
|-- run
|   |-- event                               postStartCommand
|   `-- duration                            2s
|-- npm config (~/.npmrc: written)
|-- global npm packages
|   |-- @fission-ai/openspec                2.3.0 (installed)
|   `-- @github/copilot                     ... (installed)
|       `-- login                           manual, once: run 'copilot' then /login
`-- workspace /workspaces/<repo>
    |-- openspec/                           created
    |-- skills (project)                    7 in /workspaces/<repo>/.agents/skills
    `-- validate                            passed

RESULT: OK
```

Each error ends with a hint (`-> registry not reachable; check NPM_REGISTRY_URL ...`). The script exits with code 1 if there were errors.

## 4. Once per container: sign in to Copilot

```bash
copilot      # then /login, then /skills to see the openspec skills
```

Copilot CLI must be able to reach GitHub. The npm settings don't cover that.

## Behavior

- **On every start:** steps that are already done are skipped, so a normal start takes about 1 second and makes no network calls.
- **After a version change** in `openspec-setup.env`: the script installs the new version and runs `openspec update`.
- **Missing skills:** if `openspec/` exists but `.agents/skills/` is gone, the script runs `openspec init` again to restore them. That's safe to do.
- **CA auto-detection** (when `CORP_CA_PEM` is empty): Node.js doesn't use the system trust store, so the script tests the registry with Node's own CA list first. If that fails, it tries the system bundles (`/etc/ssl/certs/ca-certificates.crt` and similar), then each file in `/usr/local/share/ca-certificates` and `/etc/pki/ca-trust/source/anchors`. DER files are converted to PEM. The first file that works is used for `NODE_EXTRA_CA_CERTS` and npm's `cafile`, and is saved to `~/.config/openspec-setup/ca-path`, so later starts skip the check. A later TLS error clears that saved result. If nothing works, the error names the CA that issued the registry's certificate, so you know what to ask for. Set `CORP_CA_PEM=none` to turn this off.
- **Registry down:** after the first network error, the remaining installs are skipped instead of waiting for another timeout.
- **Root:** running as root is an error. Set `ALLOW_ROOT=1` to override.
- **Manual run:** `bash .devcontainer/setup-openspec.sh manual` writes `~/devcontainer-manual.log`.

Commit `openspec/` and `.agents/skills/`.
