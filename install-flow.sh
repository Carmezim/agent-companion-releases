#!/bin/bash
# Install the public standalone Flow binary on an Apple Silicon Mac.
set -eu
set -o pipefail

fail() { printf 'Flow install: %s\n' "$*" >&2; exit 1; }

activate_flow() {
    # This lock is shared with Flow's release installer. Hold it only for
    # activation, with the identity recorded before the download started.
    /usr/bin/perl -MFcntl=:DEFAULT,:flock,:mode -e '
      my ($root, $binary, $launcher, $staged, $before) = @ARGV;
      my @root_info = lstat($root);
      die "Flow install: The installation directory changed. Retry.\n"
        unless @root_info && S_ISDIR($root_info[2]) && $root_info[4] == $>;
      my $path = "$root/.flow-install.lock";
      my $lock;
      my $owns_name = 0;
      sub valid_lock {
        my ($info) = @_;
        return @$info && S_ISREG($info->[2]) && $info->[3] == 1 &&
          $info->[4] == $> && $info->[7] == 0 && !($info->[2] & 0022);
      }
      sub owns_path {
        my ($lock, $path) = @_;
        my @opened = stat($lock);
        my @named = lstat($path);
        return valid_lock(\@opened) && valid_lock(\@named) &&
          $opened[0] == $named[0] && $opened[1] == $named[1];
      }
      END {
        # Keep the descriptor and its lock open while removing this name.
        if ($owns_name && owns_path($lock, $path)) {
          unlink($path) or warn "Flow install: Cannot remove the installation lock: $!\n";
        }
      }
      sysopen($lock, $path, O_RDWR | O_CREAT | O_NOFOLLOW | O_NONBLOCK, 0600)
        or die "Flow install: Cannot open the installation lock: $!\n";
      unless (flock($lock, LOCK_EX | LOCK_NB)) {
        die "Flow install: Another installation is running. Retry when it finishes.\n"
          if $!{EWOULDBLOCK} || $!{EAGAIN};
        die "Flow install: Cannot lock the installation: $!\n";
      }
      die "Flow install: The installation lock changed or is invalid.\n" unless owns_path($lock, $path);
      $owns_name = 1;
      my @active = lstat($binary);
      die "Flow install: Cannot inspect the active binary: $!\n" unless @active || $!{ENOENT};
      die "Flow install: Unexpected file at $binary.\n"
        if @active && (!S_ISREG($active[2]) || $active[4] != $>);
      my $identity = @active ? join(":", @active[0, 1, 7, 9, 10]) : "absent";
      die "Flow install: The installation changed during download. Retry.\n" if $identity ne $before;
      my @command = lstat($launcher);
      my $created = 0;
      if (@command) {
        die "Flow install: The launcher changed during download. Retry.\n"
          unless S_ISLNK($command[2]) && (readlink($launcher) // "") eq $binary;
      } else {
        die "Flow install: Cannot inspect the launcher: $!\n" unless $!{ENOENT};
        die "Flow install: Found a binary without its launcher. Inspect $binary before retrying.\n" if @active;
        symlink($binary, $launcher) or die "Flow install: Cannot create $launcher: $!\n";
        $created = 1;
      }
      unless (rename($staged, $binary)) {
        my $reason = "$!";
        unlink($launcher) if $created && (readlink($launcher) // "") eq $binary;
        die "Flow install: Could not replace the binary: $reason\n";
      }
    ' "$@"
}

screen_watcher_exists() {
    local sessions
    sessions=$(/usr/bin/screen -ls 2>/dev/null || :)
    /usr/bin/awk '$1 ~ /^[0-9]+[.]flow-pr$/ && /\((Detached|Attached)\)/ { found=1 } END { exit !found }' <<< "$sessions"
}

offer_background() {
    local binary=$1 config="${FLOW_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/flow/config.json}"
    [[ -f $config ]] || return 0
    local reply
    printf '\nStart watching pull requests in the background now? [y/N] '
    IFS= read -r reply </dev/tty || return 0
    case $reply in y|Y|yes|YES) ;; *) return 0 ;; esac
    if [[ ! -x /usr/bin/screen ]]; then
        printf 'Screen is unavailable. Run "%s" pr watch in a terminal.\n' "$binary"
        return 0
    fi
    if screen_watcher_exists; then
        printf 'A Screen session named flow-pr already exists. Check it with screen -ls.\n'
        return 0
    fi
    if /usr/bin/screen -c /dev/null -dmS flow-pr "$binary" pr watch </dev/tty && /bin/sleep 2 && screen_watcher_exists; then
        printf 'The background terminal is running. Use screen -r flow-pr to see the watcher.\n'
        printf 'Press Ctrl+A, then D to leave it running, or Ctrl+C in the watcher to stop it.\n'
    else
        printf 'The background watcher did not stay open. Run "%s" pr watch in a terminal.\n' "$binary" >&2
    fi
}

main() {
    case ${1:-} in
        --help|-h) printf 'Usage: bash install-flow.sh [--no-setup]\nInstalls Flow in ~/.local/bin and opens setup when a terminal is available.\n'; return ;;
        ''|--no-setup) ;;
        *) fail 'Expected --no-setup or no arguments.' ;;
    esac
    [[ $# -le 1 ]] || fail 'Expected at most one argument.'
    [[ $(/usr/bin/uname -s) == Darwin && ( $(/usr/bin/uname -m) == arm64 || $(/usr/sbin/sysctl -n hw.optional.arm64 2>/dev/null) == 1 ) ]] || fail 'Flow requires an Apple Silicon Mac.'
    local os_version
    os_version=$(/usr/bin/sw_vers -productVersion)
    [[ ${os_version%%.*} -ge 13 ]] || fail 'Flow requires macOS 13 or newer.'
    [[ ${HOME:-} == /* && -d $HOME && -O $HOME ]] || fail 'Set HOME to your home directory.'

    local root="$HOME/.local/share/flow-standalone" bin="$HOME/.local/bin"
    local launcher="$bin/flow" binary="$root/flow" release_url tag asset=flow-macos-arm64.tar.gz
    local repo=https://github.com/Carmezim/agent-companion-releases
    if [[ -L $root || ( -e $root && ( ! -d $root || ! -O $root ) ) ]]; then fail "Choose another location for the existing $root first."; fi
    if [[ -e $launcher || -L $launcher ]]; then
        if [[ ! -L $launcher || $(/usr/bin/readlink "$launcher") != "$binary" ]]; then
            fail "$launcher already exists. If it belongs to Agent Companion, run agents --update and then flow setup. Otherwise keep it or move it before retrying."
        fi
    fi
    /bin/mkdir -p "$root" "$bin"
    if [[ -L $binary || ( -e $binary && ( ! -f $binary || ! -O $binary ) ) ]]; then fail "Unexpected file at $binary."; fi
    local before=absent
    if [[ -e $binary ]]; then before=$(/usr/bin/stat -Lf '%d:%i:%z:%m:%c' "$binary"); fi
    # A single stable launcher handles both first installs and atomic upgrades.
    # Only a binary in this installer's dedicated directory can be replaced.
    stage=$(/usr/bin/mktemp -d "$root/.install.XXXXXXXX")
    trap '/bin/rm -rf -- "$stage"' EXIT
    trap 'exit 1' HUP INT TERM
    release_url=$(/usr/bin/curl --proto '=https' --proto-redir '=https' --connect-timeout 10 --max-time 120 -fsSLI -o /dev/null -w '%{url_effective}' "$repo/releases/latest") || fail 'Could not find the latest public release. Check your connection and retry.'
    tag=${release_url##*/}
    [[ $tag =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ && $release_url == "$repo/releases/tag/$tag" ]] || fail 'GitHub returned an unexpected release URL.'
    local base="$repo/releases/download/$tag"
    printf 'Downloading Flow %s…\n' "$tag"
    for file in SHA256SUMS "$asset"; do
        /usr/bin/curl --proto '=https' --proto-redir '=https' --connect-timeout 10 --max-time 120 -fsSL --retry 2 "$base/$file" -o "$stage/$file" || fail "Could not download $file for $tag. Retry the install."
    done
    (
        cd "$stage"
        /usr/bin/awk -v asset="$asset" '$2 == asset { count++; hash=$1 } END { if (count != 1 || length(hash) != 64 || hash ~ /[^0-9a-f]/) exit 1; print hash "  " asset }' SHA256SUMS |
            /usr/bin/shasum -a 256 -c -
    ) || fail 'The download did not match its published checksum. Rerun the install.'
    [[ $(/usr/bin/tar -tzf "$stage/$asset") == flow ]] || fail 'Unexpected archive contents.'
    /usr/bin/tar -xOzf "$stage/$asset" flow > "$stage/flow"
    /bin/chmod 755 "$stage/flow"
    local version
    version=$("$stage/flow" --version) || fail 'The downloaded binary could not start.'
    [[ $version == "flow ${tag#v} "* || $version == "flow ${tag#v}" ]] || fail 'The binary version differs from the release.'
    # A retry recognizes our own launcher even if the first install stopped before the rename.
    activate_flow "$root" "$binary" "$launcher" "$stage/flow" "$before"
    printf 'Installed %s\n' "$version"
    local command=flow interactive=false
    if [[ ${1:-} != --no-setup && -t 1 && -t 2 ]] && /usr/bin/perl -MPOSIX -e 'exit((POSIX::tcgetpgrp(1) // -1) == getpgrp(0) ? 0 : 1)' && ( : </dev/tty ) 2>/dev/null; then interactive=true; fi
    if [[ $(type -P flow || true) != "$launcher" ]]; then
        printf -v command '%q' "$launcher"
        # Expand HOME and PATH when the user starts their shell.
        # shellcheck disable=SC2016
        local profile="${ZDOTDIR:-$HOME}/.zprofile" path_line='export PATH="$HOME/.local/bin:$PATH"' reply
        printf 'To use flow by name in this shell, run:\n  %s\n' "$path_line"
        if $interactive && [[ ${SHELL:-} == */zsh && $profile == /* && ! -L $profile && ( ! -e $profile || ( -f $profile && -O $profile && -w $profile ) ) ]]; then
            if ! /usr/bin/grep -Fxq "$path_line" "$profile" 2>/dev/null; then
                printf 'Add this to %s for future zsh login terminals? [y/N] ' "$profile"
                IFS= read -r reply </dev/tty || reply=''
                case $reply in y|Y|yes|YES) printf '\n%s\n' "$path_line" >> "$profile" || fail "Could not update $profile." ;; esac
            fi
        fi
    fi
    if $interactive; then
        printf '\nOpening Flow setup…\n'
        "$binary" setup </dev/tty
        offer_background "$binary"
    else
        printf 'To choose your repositories, run:\n  %s setup\n' "$command"
    fi
}

main "$@"
