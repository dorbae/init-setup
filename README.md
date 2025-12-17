# Laptop Initial Setup Script

A bootstrap script that automatically configures the development environment for macOS and Linux (Debian/RHEL family) laptops.

## Features

This script automatically installs and configures the following development tools:

- **Base Dependencies**: Essential packages and tools
- **Python**: Python and related tools
- **Node.js**: Node.js LTS version installation via NVM
- **Java**: Two Java versions installation via SDKMAN (default: 17-tem, 21-tem)
- **Go**: Latest Go version installation via GVM
- **Ansible**: Ansible installation of specified version (default: 2.8.12)
- **Container Runtime**: 
  - macOS: Colima
  - Linux: Docker CE
- **macOS Apps**: App installation via Homebrew Cask and Mac App Store
- **Brewfile**: Homebrew configuration export/import

## Supported OS

- **macOS** (Darwin)
- **Linux**:
  - Debian family: Ubuntu, Debian
  - RHEL family: RHEL, CentOS, Fedora, Rocky Linux, AlmaLinux, Oracle Linux

## Installation

1. Clone the repository or download:
```bash
git clone <repository-url>
cd init-setup
```

Or if you downloaded a ZIP file:
```bash
unzip init-setup.zip
cd init-setup
```

2. Verify script execution permissions (automatically set):
```bash
chmod +x bootstrap.sh
```

## Usage

### Basic Usage

Run all modules with default settings:
```bash
./bootstrap.sh
```

### Options

#### Module Selection

**`--only <list>`**
- Run only the specified modules (comma-separated)
- Available modules: `base`, `python`, `node`, `java`, `ansible`, `go`, `containers`, `macapps`, `brewfile`

```bash
./bootstrap.sh --only base,python,node
```

**`--skip <list>`**
- Skip the specified modules (comma-separated)
- Available modules: `base`, `python`, `node`, `java`, `ansible`, `go`, `containers`, `macapps`, `brewfile`

```bash
./bootstrap.sh --skip go
```

#### Java Configuration

**`--java <v1,v2>`**
- Specify two Java versions to install via SDKMAN
- Default: `17-tem,21-tem`
- You can use `latest` or version numbers only (e.g., `21` → automatically converted to `21-tem`)

```bash
./bootstrap.sh --java 17-tem,21-tem
./bootstrap.sh --java latest,17-tem
./bootstrap.sh --java 11,21
```

#### Node.js Configuration

**`--node <mode>`**
- Specify Node.js installation mode via NVM
- Default: `lts`
- Currently supported: `lts` only

```bash
./bootstrap.sh --node lts
```

#### Ansible Configuration

**`--ansible-version <v>`**
- Specify Ansible version to install
- Default: `2.8.12`

```bash
./bootstrap.sh --ansible-version 2.8.12
```

#### Profile Configuration

**`--profile <name>`**
- Select a profile preset
- Default: `personal`
- Available: `work`, `personal`
- The list of macOS apps to install varies by profile

```bash
./bootstrap.sh --profile work
./bootstrap.sh --profile personal
```

#### macOS App Configuration

**`--cask <list>`**
- Specify the list of macOS apps to install via Homebrew Cask (comma-separated)
- Note: `magnet` and `runcat` are automatically installed via Mac App Store (mas)

**Default app list (personal):**
`dbeaver-community`, `arc`, `slack`, `cursor`, `iterm2`, `wireshark-app`, `wireshark-chmodbpf`, `visual-studio-code`, `obsidian`, `notion`, `offset-explorer`, `aldente`, `runcat`, `magnet`, `postman`

**Default app list (work):**
Above list + `figma`, `zeplin`

```bash
./bootstrap.sh --cask dbeaver-community,arc,slack,cursor
```

**`--appdir <path>`**
- Specify the directory to install Cask apps
- Default: `/Applications`

```bash
./bootstrap.sh --appdir /Applications
```

**`--no-permission-guidance`**
- Do not display macOS permission guidance messages after app installation

```bash
./bootstrap.sh --no-permission-guidance
```

#### Brewfile Management

**`--brewfile-export [path]`**
- Export current Homebrew configuration to Brewfile
- Default: `Brewfile`

```bash
./bootstrap.sh --brewfile-export
./bootstrap.sh --brewfile-export my-brewfile
```

**`--brewfile-import [path]`**
- Import and install from Brewfile
- Default: `Brewfile`

```bash
./bootstrap.sh --brewfile-import
./bootstrap.sh --brewfile-import my-brewfile
```

#### Other Options

**`--dry-run`**
- Print commands that would be executed without actually installing

```bash
./bootstrap.sh --dry-run
```

**`-h, --help`**
- Show help message

```bash
./bootstrap.sh --help
```

## Examples

### Full Installation (Default Settings)
```bash
./bootstrap.sh
```

### Run Specific Modules Only
```bash
./bootstrap.sh --only base,python,node
```

### Skip Specific Modules
```bash
./bootstrap.sh --skip go
```

### Specify Java Versions
```bash
./bootstrap.sh --java 17-tem,21-tem
./bootstrap.sh --java latest,17-tem
```

### Install macOS Apps Only
```bash
./bootstrap.sh --only macapps
```

### Install with Custom App List
```bash
./bootstrap.sh --only macapps --cask dbeaver-community,arc,slack
```

### Install with Work Profile
```bash
./bootstrap.sh --profile work
```

### Export Brewfile
```bash
./bootstrap.sh --brewfile-export
```

### Import Brewfile
```bash
./bootstrap.sh --brewfile-import
```

### Dry Run (Test)
```bash
./bootstrap.sh --dry-run
```

## Module Descriptions

### base
Install base dependencies and essential packages

### python
Install Python and related tools

### node
Install Node.js LTS version via NVM

### java
Install two Java versions via SDKMAN

### ansible
Install Ansible of specified version

### go
Install latest Go version via GVM

### containers
Install container runtime
- macOS: Colima
- Linux: Docker CE

### macapps
Install macOS apps (Homebrew Cask and Mac App Store)

### brewfile
Export/import Homebrew configuration

## Notes

1. **Open New Terminal**: After installation completes, open a new terminal to ensure nvm/gvm/sdkman PATH initialization is properly reflected.

2. **Permission Requests**: Some apps on macOS may require permission approval in System Settings after installation.

3. **Container Runtime**:
   - macOS: Colima only
   - Linux: Docker CE only

4. **On Error**: The script automatically stops on error and displays the filename, line number, and failed command.

5. **Dry Run Mode**: It is recommended to check the execution plan with the `--dry-run` option before actual installation.

## Project Structure

```
init-setup/
├── bootstrap.sh          # Main script
├── lib/                  # Common libraries
│   ├── common.sh        # Common functions
│   ├── detect.sh        # OS detection
│   └── pkgs.sh          # Package management
└── modules/              # Module-specific scripts
    ├── ansible.sh
    ├── brewfile.sh
    ├── containers.sh
    ├── go_gvm.sh
    ├── java_sdkman.sh
    ├── macos_apps.sh
    ├── node_nvm.sh
    └── python.sh
```
