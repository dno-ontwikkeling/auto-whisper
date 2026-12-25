# Releasing

Every push to `main` runs `.github/workflows/release.yml`: it tags the next semantic version from the Conventional Commit messages (`feat:` minor, `fix:` patch, `!` major; anything else makes no release), publishes the app, builds the Inno Setup installer and attaches `AutoWhisper-Setup.exe` to a GitHub pre-release. **Promote Release** turns a pre-release into the stable release.

## Code signing with Azure Artifact Signing

Signing is switched on by a repository **variable**. Until it is set the workflow builds unsigned files, so releases work before the Azure account exists.

### One-time Azure setup

1. Create an Artifact Signing account and a certificate profile, and complete identity validation (Azure portal, *Artifact Signing*).
2. Create an app registration (or user-assigned managed identity) for GitHub and give it the **Artifact Signing Certificate Profile Signer** role on the signing account (or on the certificate profile).
3. Add a federated credential to it for GitHub Actions: organization `dno-ontwikkeling`, repository `AutoWhisper`, entity type *Branch*, branch `main`. No client secret is needed.

### Repository settings

Settings > Secrets and variables > Actions:

| Kind | Name | Value |
|------|------|-------|
| Secret | `AZURE_CLIENT_ID` | the app registration's application (client) ID |
| Secret | `AZURE_TENANT_ID` | your Entra tenant ID |
| Secret | `AZURE_SUBSCRIPTION_ID` | the subscription that holds the signing account |
| Variable | `AZURE_SIGNING_ENDPOINT` | the account's regional endpoint, for example `https://weu.codesigning.azure.net/` |
| Variable | `AZURE_SIGNING_ACCOUNT` | the signing account name (**setting this turns signing on**) |
| Variable | `AZURE_SIGNING_PROFILE` | the certificate profile name |

The next release then signs every `.exe` and `.dll` in the published app before it goes into the installer, and signs the installer itself, both with an RFC 3161 timestamp from `http://timestamp.acs.microsoft.com`. To switch signing off again, delete the `AZURE_SIGNING_ACCOUNT` variable.

Signed builds remove the "unknown publisher" SmartScreen warning once Windows has seen the certificate profile's reputation; a profile with a validated organization identity builds it quickly.

### What gets signed

- The app's own files before they go into the installer (`DeskSwitch.exe`, or every `.exe` and `.dll` in the published AutoWhisper folder), with the `azure/artifact-signing-action`.
- The setup program **and the uninstaller** that Inno Setup writes at install time. Inno signs both itself through `scripts/Sign-File.ps1`, which calls Microsoft's [`sign`](https://github.com/dotnet/sign) tool (installed by the workflow). The GitHub Action alone cannot do this, because the uninstaller does not exist until a user installs.
- A final **Verify signatures** step fails the release if a file is not validly signed.

To build a signed installer on your own machine: install the `sign` tool (`dotnet tool install --global --prerelease sign`), run `az login`, set `AZURE_SIGNING_ENDPOINT`, `AZURE_SIGNING_ACCOUNT` and `AZURE_SIGNING_PROFILE`, then add `/DSigning=1 "/Sazsign=powershell.exe -NoProfile -ExecutionPolicy Bypass -File <full path>\scripts\Sign-File.ps1 $f"` to the `ISCC.exe` command.
